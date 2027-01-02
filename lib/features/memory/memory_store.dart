import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

enum MemoryCategory { preference, project, technical, general }

/// One remembered fact, local only, with provenance and confidence.
class MemoryEntry {
  const MemoryEntry(
    this.text, {
    this.category = MemoryCategory.general,
    this.confidence = 0.8,
    this.source = 'user',
    this.createdMs = 0,
    this.expiresMs,
  });
  final String text;
  final MemoryCategory category;
  final double confidence; // 0..1
  final String source;
  final int createdMs;
  final int? expiresMs; // temporary memories auto-forget after this
  bool get expired =>
      expiresMs != null && DateTime.now().millisecondsSinceEpoch > expiresMs!;
  Map<String, dynamic> toJson() => {
    'text': text,
    'category': category.name,
    'confidence': confidence,
    'source': source,
    'createdMs': createdMs,
    'expiresMs': expiresMs,
  };
  static MemoryEntry fromJson(Map<String, dynamic> j) => MemoryEntry(
    '${j['text'] ?? ''}',
    category:
        MemoryCategory.values.asNameMap()[j['category']] ??
        MemoryCategory.general,
    confidence: (j['confidence'] as num?)?.toDouble() ?? 0.8,
    source: '${j['source'] ?? 'user'}',
    createdMs: (j['createdMs'] as num?)?.toInt() ?? 0,
    expiresMs: (j['expiresMs'] as num?)?.toInt(),
  );
}

/// Persistent personal memory, local only. User can view/edit/delete.
/// Structured entries with relevance retrieval; old plain notes migrate.
class MemoryStore {
  MemoryStore(this._prefs);
  final SharedPreferences _prefs;
  static const _key = 'personalMemory';
  static const _keyV2 = 'personalMemoryV2';

  static const maxEntries = 500;
  static const maxTextChars = 2000;

  /// Corruption-tolerant read: bad rows are skipped, duplicates removed,
  /// and a wholly unreadable v2 falls back to the v1 notes (migration /
  /// crash recovery) instead of crashing or losing everything.
  List<MemoryEntry> entries() {
    final raw = _prefs.getStringList(_keyV2);
    final seen = <String>{};
    final out = <MemoryEntry>[];
    void add(MemoryEntry e) {
      final text = e.text.trim();
      if (text.isEmpty || e.expired || !seen.add(text)) return;
      out.add(e);
    }

    if (raw != null) {
      for (final r in raw) {
        try {
          final decoded = jsonDecode(r);
          if (decoded is Map) {
            add(MemoryEntry.fromJson(decoded.cast<String, dynamic>()));
          }
        } catch (_) {
          /* skip corrupted row, keep the rest */
        }
      }
      if (out.isNotEmpty) return out.take(maxEntries).toList();
    }
    for (final n in _prefs.getStringList(_key) ?? []) {
      add(MemoryEntry(n));
    }
    return out.take(maxEntries).toList();
  }

  Future<void> _save(List<MemoryEntry> entries) async {
    final seen = <String>{};
    final live = entries
        .where((e) => !e.expired && seen.add(e.text.trim()))
        .take(maxEntries)
        .toList();
    await _prefs.setStringList(_keyV2, [
      for (final e in live) jsonEncode(e.toJson()),
    ]);
    await _prefs.setStringList(_key, [for (final e in live) e.text]);
  }

  List<String> all() => [for (final e in entries()) e.text];

  /// Adds a note. A note about the same subject (same words before ':')
  /// replaces the older one and is reported as a contradiction resolved.
  Future<bool> addEntry(MemoryEntry entry) async {
    if (entry.text.trim().isEmpty || entry.text.length > maxTextChars) {
      return false;
    }
    final subject = entry.text.split(':').first.trim().toLowerCase();
    final existing = entries();
    final contradiction =
        subject.length > 3 &&
        existing.any(
          (e) =>
              e.text.split(':').first.trim().toLowerCase() == subject &&
              e.text != entry.text,
        );
    final kept = existing
        .where(
          (e) =>
              e.text != entry.text &&
              !(contradiction &&
                  e.text.split(':').first.trim().toLowerCase() == subject),
        )
        .toList();
    await _save([...kept, entry]);
    return contradiction;
  }

  Future<void> add(
    String note, {
    MemoryCategory category = MemoryCategory.general,
    double confidence = 0.8,
    String source = 'user',
    Duration? ttl,
  }) => addEntry(
    MemoryEntry(
      note.trim(),
      category: category,
      confidence: confidence,
      source: source,
      createdMs: DateTime.now().millisecondsSinceEpoch,
      expiresMs: ttl == null
          ? null
          : DateTime.now().add(ttl).millisecondsSinceEpoch,
    ),
  );

  Future<void> remove(String note) async =>
      _save(entries().where((e) => e.text != note).toList());

  static Set<String> _tokens(String s) => s
      .toLowerCase()
      .split(RegExp(r'[^a-z0-9áéíóúâêôãõç]+'))
      .where((t) => t.length > 2)
      .toSet();

  /// Relevance retrieval: token overlap weighted by confidence and recency.
  List<MemoryEntry> relevant(
    String query, {
    int limit = 5,
    MemoryCategory? category,
  }) {
    final q = _tokens(query);
    final scored = <(double, MemoryEntry)>[];
    for (final e in entries()) {
      if (category != null && e.category != category) continue;
      final overlap = q.intersection(_tokens(e.text)).length;
      if (q.isNotEmpty && overlap == 0) continue;
      final ageDays = e.createdMs == 0
          ? 30
          : (DateTime.now().millisecondsSinceEpoch - e.createdMs) / 86400000;
      final recency = ageDays < 7 ? 0.3 : (ageDays > 180 ? -0.2 : 0.0);
      scored.add((overlap + e.confidence + recency, e));
    }
    scored.sort((a, b) => b.$1.compareTo(a.$1));
    return [for (final s in scored.take(limit)) s.$2];
  }

  /// Entries not refreshed in [days]: candidates for review/forgetting.
  List<MemoryEntry> stale({int days = 180}) => entries()
      .where(
        (e) =>
            e.createdMs > 0 &&
            DateTime.now().millisecondsSinceEpoch - e.createdMs >
                days * 86400000,
      )
      .toList();

  List<String> search(String q) => [
    for (final e in relevant(q, limit: 50)) e.text,
  ];

  String context() =>
      all().isEmpty ? '' : '\nRemember about the user: ${all().join('; ')}';

  /// Only the memories relevant to this question go to the model.
  String contextFor(String query) {
    final rel = relevant(query);
    return rel.isEmpty
        ? ''
        : '\nRemember about the user: ${rel.map((e) => e.text).join('; ')}';
  }
}
