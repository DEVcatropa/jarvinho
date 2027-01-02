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
    confidence: ((j['confidence'] as num?)?.toDouble() ?? 0.8).clamp(0, 1),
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

  List<MemoryEntry> entries() {
    final raw = _prefs.getStringList(_keyV2);
    final seen = <String>{};
    final out = <MemoryEntry>[];
    void add(MemoryEntry e) {
      if (!e.expired && e.text.trim().isNotEmpty && seen.add(e.text.trim())) {
        out.add(e);
      }
    }

    if (raw != null) {
      // One corrupted record must not break memory (or the chat).
      for (final r in raw) {
        try {
          final decoded = jsonDecode(r);
          if (decoded is Map) {
            add(MemoryEntry.fromJson(decoded.cast<String, dynamic>()));
          }
        } catch (_) {}
      }
      if (out.isNotEmpty) return out;
      // Wholly unreadable v2: fall back to v1 notes (crash recovery).
    }
    for (final n in _prefs.getStringList(_key) ?? []) {
      add(MemoryEntry(n));
    }
    return out;
  }

  Future<void> _save(List<MemoryEntry> entries) async {
    final seen = <String>{};
    final live = entries
        .where((e) => !e.expired && seen.add(e.text.trim()))
        .toList();
    await _prefs.setStringList(_keyV2, [
      for (final e in live) jsonEncode(e.toJson()),
    ]);
    await _prefs.setStringList(_key, [for (final e in live) e.text]);
  }

  List<String> all() => [for (final e in entries()) e.text];

  /// Adds a note. A note about the same subject (same words before ':')
  /// replaces the older one and is reported as a contradiction resolved.
  static const maxEntries = 200;
  static const maxTextChars = 500;
  static const _genericSubjects = {
    'nota',
    'note',
    'obs',
    'info',
    'http',
    'https',
  };

  Future<bool> addEntry(MemoryEntry entry) async {
    if (entry.text.trim().isEmpty) return false;
    if (entry.text.length > maxTextChars) {
      entry = MemoryEntry(
        entry.text.substring(0, maxTextChars),
        category: entry.category,
        confidence: entry.confidence.clamp(0, 1),
        source: entry.source,
        createdMs: entry.createdMs,
        expiresMs: entry.expiresMs,
      );
    }
    final subject = entry.text.split(':').first.trim().toLowerCase();
    final existing = entries();
    // Generic prefixes ("nota: ...") are not subjects: replacing on them
    // silently deleted unrelated memories (audit 2027-01-02).
    final contradiction =
        subject.length > 3 &&
        !_genericSubjects.contains(subject) &&
        existing.any(
          (e) =>
              e.category == entry.category &&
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
    final all = [...kept, entry];
    await _save(
      all.length > maxEntries ? all.sublist(all.length - maxEntries) : all,
    );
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

  String context() {
    final joined = all().join('; ');
    if (joined.isEmpty) return '';
    final capped = joined.length > 2000 ? joined.substring(0, 2000) : joined;
    return '\nRemember about the user: $capped';
  }

  /// Only the memories relevant to this question go to the model.
  String contextFor(String query) {
    final rel = relevant(query);
    return rel.isEmpty
        ? ''
        : '\nRemember about the user: ${rel.map((e) => e.text).join('; ')}';
  }
}
