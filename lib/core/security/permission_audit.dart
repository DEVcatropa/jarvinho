import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../security.dart';

/// One row of the permission audit report: tool x operation x last use.
class PermissionAuditEntry {
  const PermissionAuditEntry({
    required this.tool,
    required this.operation,
    this.lastUsedAt,
    this.useCount = 0,
    this.deniedCount = 0,
    this.revoked = false,
    this.revokedAt,
  });
  final String tool;
  final Operation operation;
  final DateTime? lastUsedAt;
  final int useCount;
  final int deniedCount;
  final bool revoked;
  final DateTime? revokedAt;

  PermissionAuditEntry copyWith({
    DateTime? lastUsedAt,
    int? useCount,
    int? deniedCount,
    bool? revoked,
    DateTime? Function()? revokedAt,
  }) => PermissionAuditEntry(
    tool: tool,
    operation: operation,
    lastUsedAt: lastUsedAt ?? this.lastUsedAt,
    useCount: useCount ?? this.useCount,
    deniedCount: deniedCount ?? this.deniedCount,
    revoked: revoked ?? this.revoked,
    revokedAt: revokedAt != null ? revokedAt() : this.revokedAt,
  );

  Map<String, dynamic> toJson() => {
    'tool': tool,
    'op': operation.name,
    'lastUsedMs': lastUsedAt?.millisecondsSinceEpoch,
    'useCount': useCount,
    'deniedCount': deniedCount,
    'revoked': revoked,
    'revokedMs': revokedAt?.millisecondsSinceEpoch,
  };

  static PermissionAuditEntry? fromJson(Map<String, dynamic> j) {
    final tool = j['tool'];
    final operation = Operation.values.asNameMap()[j['op']];
    if (tool is! String || tool.isEmpty || operation == null) return null;
    DateTime? at(Object? ms) =>
        ms is num ? DateTime.fromMillisecondsSinceEpoch(ms.toInt()) : null;
    return PermissionAuditEntry(
      tool: tool,
      operation: operation,
      lastUsedAt: at(j['lastUsedMs']),
      useCount: (j['useCount'] as num?)?.toInt() ?? 0,
      deniedCount: (j['deniedCount'] as num?)?.toInt() ?? 0,
      revoked: j['revoked'] == true,
      revokedAt: at(j['revokedMs']),
    );
  }
}

/// Persisted permission audit registry (backlog #10).
///
/// Records every tool use/denial by operation, reports tool x operation x
/// last use, and lets the user revoke a tool+operation in one action.
/// Revocation is checked at execution time (tool loop), so it takes effect
/// immediately and survives restarts. Corrupt storage fails closed:
/// [isRevoked] reports true for everything and mutations refuse, rather
/// than silently dropping revocations. Only an explicit user reset
/// ([resetCorrupt]) clears corrupt data.
class PermissionAuditRegistry {
  PermissionAuditRegistry(this._prefs, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  PermissionAuditRegistry.inMemory({DateTime Function()? now})
    : _prefs = null,
      _now = now ?? DateTime.now;

  final SharedPreferences? _prefs;
  final DateTime Function() _now;
  static const _storageKey = 'permissionAuditV1';
  static const maxEntries = 500;

  List<PermissionAuditEntry>? _memory;
  Future<void> _tail = Future.value();

  Future<T> _serialized<T>(Future<T> Function() body) {
    final result = _tail.then((_) => body());
    _tail = result.then((_) {}, onError: (_) {});
    return result;
  }

  static String _cleanTool(String tool) =>
      capText(redactSecrets(tool.trim()), 120);

  /// Null means corrupt storage.
  List<PermissionAuditEntry>? _load() {
    final prefs = _prefs;
    if (prefs == null) return _memory ??= [];
    final raw = prefs.getStringList(_storageKey);
    if (raw == null) return [];
    final entries = <PermissionAuditEntry>[];
    for (final record in raw) {
      try {
        final decoded = jsonDecode(record);
        if (decoded is! Map) return null;
        final entry = PermissionAuditEntry.fromJson(
          decoded.cast<String, dynamic>(),
        );
        if (entry == null) return null;
        entries.add(entry);
      } catch (_) {
        return null;
      }
    }
    return entries;
  }

  Future<bool> _save(List<PermissionAuditEntry> entries) async {
    final prefs = _prefs;
    if (prefs == null) {
      _memory = entries;
      return true;
    }
    try {
      return await prefs.setStringList(_storageKey, [
        for (final e in entries) jsonEncode(e.toJson()),
      ]);
    } catch (_) {
      return false;
    }
  }

  bool get isCorrupt => _load() == null;

  /// Report rows sorted by tool, then operation. Empty when corrupt —
  /// check [isCorrupt] to distinguish "nothing recorded" from damage.
  List<PermissionAuditEntry> report() {
    final entries = _load();
    if (entries == null) return const [];
    return [...entries]..sort((a, b) {
      final byTool = a.tool.compareTo(b.tool);
      return byTool != 0
          ? byTool
          : a.operation.index.compareTo(b.operation.index);
    });
  }

  PermissionAuditEntry? entry(String tool, Operation operation) {
    final clean = _cleanTool(tool);
    for (final e in report()) {
      if (e.tool == clean && e.operation == operation) return e;
    }
    return null;
  }

  /// Fail closed on corrupt storage: everything counts as revoked until
  /// the user explicitly resets the registry.
  bool isRevoked(String tool, Operation operation) {
    if (isCorrupt) return true;
    return entry(tool, operation)?.revoked ?? false;
  }

  Future<bool> _mutate(
    String tool,
    Operation operation,
    PermissionAuditEntry Function(PermissionAuditEntry current) update,
  ) => _serialized(() async {
    final clean = _cleanTool(tool);
    if (clean.isEmpty) return false;
    final entries = _load();
    if (entries == null) return false;
    final index = entries.indexWhere(
      (e) => e.tool == clean && e.operation == operation,
    );
    if (index < 0 && entries.length >= maxEntries) return false;
    final current = index >= 0
        ? entries[index]
        : PermissionAuditEntry(tool: clean, operation: operation);
    final updated = update(current);
    if (index >= 0) {
      entries[index] = updated;
    } else {
      entries.add(updated);
    }
    return _save(entries);
  });

  Future<bool> recordUse(String tool, Operation operation) => _mutate(
    tool,
    operation,
    (e) => e.copyWith(lastUsedAt: _now(), useCount: e.useCount + 1),
  );

  Future<bool> recordDenied(String tool, Operation operation) => _mutate(
    tool,
    operation,
    (e) => e.copyWith(deniedCount: e.deniedCount + 1),
  );

  /// Revokes one tool+operation. Creates the row if never used, so a
  /// pre-emptive revocation also sticks.
  Future<bool> revoke(String tool, Operation operation) => _mutate(
    tool,
    operation,
    (e) => e.copyWith(revoked: true, revokedAt: () => _now()),
  );

  /// Explicit user action to undo a revocation. Never called implicitly.
  Future<bool> restore(String tool, Operation operation) => _mutate(
    tool,
    operation,
    (e) => e.copyWith(revoked: false, revokedAt: () => null),
  );

  /// User-confirmed reset of corrupt storage. This is the only way out of
  /// the fail-closed state, and it discards revocation history — the UI
  /// must say so before calling it.
  Future<bool> resetCorrupt() => _serialized(() async {
    if (!isCorrupt) return false;
    return _save([]);
  });
}
