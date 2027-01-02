import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../security.dart';
import 'sha256.dart';

/// Outcome of claiming an idempotency key before a sensitive operation.
enum IdempotencyClaim {
  /// First time this key was seen: the caller may execute, exactly once.
  claimed,

  /// Same key, same operation and payload already claimed/executed:
  /// this is a replay and must be refused.
  replay,

  /// Same key reused for a different operation or payload: refused, the
  /// key was already spent on something else.
  conflict,

  /// The registry could not be read or persisted (corruption, full, write
  /// failure). Fail closed: the caller must not execute.
  unavailable,
}

/// Operations whose accidental repetition can cause harm and therefore
/// require an idempotency claim. Reads and plain network fetches do not.
bool isSensitiveOperation(Operation operation) => switch (operation) {
  Operation.write || Operation.delete || Operation.execute => true,
  Operation.read || Operation.network => false,
};

/// Canonical JSON (sorted keys, recursively) so argument maps that differ
/// only in key order fingerprint identically, while any value change —
/// including nested — changes the fingerprint.
String canonicalJson(Object? value) {
  if (value is Map) {
    final keys = value.keys.map((k) => '$k').toList()..sort();
    return '{${keys.map((k) => '${jsonEncode(k)}:${canonicalJson(value[k])}').join(',')}}';
  }
  if (value is Iterable) return '[${value.map(canonicalJson).join(',')}]';
  return jsonEncode(value);
}

/// Local, persisted registry of executed sensitive operations (backlog #8,
/// replay protection).
///
/// The caller claims a key *before* executing; the claim is persisted
/// first, so a crash mid-operation still blocks a replay after restart.
/// Only SHA-256 hashes of scope/key/fingerprint are stored — never the raw
/// key, arguments or payload. Corrupt or full storage fails closed
/// ([IdempotencyClaim.unavailable]) instead of silently forgetting history
/// and allowing a replay. Completed entries expire after [ttl]; reserved
/// (claimed but never completed) entries never expire, because their
/// outcome is unknown.
class IdempotencyRegistry {
  IdempotencyRegistry(
    this._prefs, {
    DateTime Function()? now,
    this.maxEntries = 500,
    this.ttl = const Duration(days: 30),
  }) : _now = now ?? DateTime.now;

  /// Process-local registry (same semantics, no persistence). Used as the
  /// default guard inside one execution and in tests.
  IdempotencyRegistry.inMemory({
    DateTime Function()? now,
    this.maxEntries = 500,
    this.ttl = const Duration(days: 30),
  }) : _prefs = null,
       _now = now ?? DateTime.now;

  final SharedPreferences? _prefs;
  final DateTime Function() _now;
  final int maxEntries;
  final Duration ttl;
  static const _storageKey = 'idempotencyRegistryV1';

  List<Map<String, dynamic>>? _memory;
  Future<void> _tail = Future.value();

  Future<T> _serialized<T>(Future<T> Function() body) {
    final result = _tail.then((_) => body());
    _tail = result.then((_) {}, onError: (_) {});
    return result;
  }

  /// Null means the stored registry is corrupt: callers must fail closed.
  List<Map<String, dynamic>>? _load() {
    final prefs = _prefs;
    if (prefs == null) return _memory ??= [];
    final raw = prefs.getStringList(_storageKey);
    if (raw == null) return [];
    final entries = <Map<String, dynamic>>[];
    for (final record in raw) {
      try {
        final decoded = jsonDecode(record);
        if (decoded is! Map) return null;
        final entry = decoded.cast<String, dynamic>();
        if (entry['h'] is! String ||
            entry['f'] is! String ||
            entry['op'] is! String ||
            entry['at'] is! num) {
          return null;
        }
        entries.add(entry);
      } catch (_) {
        return null;
      }
    }
    return entries;
  }

  Future<bool> _save(List<Map<String, dynamic>> entries) async {
    final prefs = _prefs;
    if (prefs == null) {
      _memory = entries;
      return true;
    }
    try {
      return await prefs.setStringList(_storageKey, [
        for (final e in entries) jsonEncode(e),
      ]);
    } catch (_) {
      return false;
    }
  }

  String _keyHash(String scope, String key) =>
      sha256OfString('$scope\u0000$key');

  /// Claims [key] within [scope] for [operation] with payload
  /// [fingerprint] (any string describing the exact operation, e.g. a
  /// patch integrity hash or canonical tool arguments; only its hash is
  /// stored). Execute only on [IdempotencyClaim.claimed].
  Future<IdempotencyClaim> claim({
    required String scope,
    required String key,
    required Operation operation,
    required String fingerprint,
  }) => _serialized(() async {
    if (scope.trim().isEmpty || key.trim().isEmpty) {
      return IdempotencyClaim.unavailable;
    }
    final entries = _load();
    if (entries == null) return IdempotencyClaim.unavailable;
    final nowMs = _now().millisecondsSinceEpoch;
    // Expire only completed entries; a reserved entry has unknown outcome.
    entries.removeWhere(
      (e) =>
          e['state'] == 'completed' &&
          nowMs - (e['at'] as num).toInt() > ttl.inMilliseconds,
    );
    final hash = _keyHash(scope, key);
    final fingerprintHash = sha256OfString(fingerprint);
    for (final entry in entries) {
      if (entry['h'] != hash) continue;
      final sameOperation =
          entry['op'] == operation.name && entry['f'] == fingerprintHash;
      return sameOperation
          ? IdempotencyClaim.replay
          : IdempotencyClaim.conflict;
    }
    if (entries.length >= maxEntries) return IdempotencyClaim.unavailable;
    entries.add({
      'h': hash,
      'f': fingerprintHash,
      'op': operation.name,
      'state': 'reserved',
      'at': nowMs,
    });
    // Persist before returning: if this write fails the operation must
    // not run, because a later replay would not be detected.
    if (!await _save(entries)) return IdempotencyClaim.unavailable;
    return IdempotencyClaim.claimed;
  });

  /// Marks a claimed key completed (eligible for TTL expiry). Unknown keys
  /// are ignored; a failed write leaves the entry reserved, which is the
  /// safe direction.
  Future<void> complete({required String scope, required String key}) =>
      _serialized(() async {
        final entries = _load();
        if (entries == null) return;
        final hash = _keyHash(scope, key);
        var changed = false;
        for (final entry in entries) {
          if (entry['h'] == hash && entry['state'] != 'completed') {
            entry['state'] = 'completed';
            entry['at'] = _now().millisecondsSinceEpoch;
            changed = true;
          }
        }
        if (changed) await _save(entries);
      });

  /// Number of remembered keys, or -1 when storage is corrupt.
  int get size => _load()?.length ?? -1;
}
