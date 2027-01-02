import 'dart:convert';

import 'sentinel.dart';
import 'threat_intel.dart' show parseOsvVuln;

/// Sentinel Knowledge Engine.
///
/// Structured official security knowledge, updated periodically into a
/// local versioned store with source/date/version/evidence per record,
/// threat-change history, a known-vulnerability test-case library,
/// external scanner integration (Syft/Grype/Trivy/OSV-Scanner output
/// parsing), and evaluation of AI conclusions against verifiable
/// scanner results with a false-positive/negative registry.
///
/// Hard rules:
/// - No auto-training on external data. Retrieval is RAG over verified
///   records; rules are versioned constants; rule changes are proposals
///   that need human review and are never applied from external content.
/// - External content is data only. It can never alter instructions,
///   permissions, policies or the rule set, however it is phrased.
/// - Scanners are never executed here. Command specs are argv lists for
///   the supervised task runner (with its own authorization); this
///   engine only parses their output.

class KnowledgeSource {
  const KnowledgeSource({
    required this.id,
    required this.name,
    required this.host,
    required this.official,
  });
  final String id;
  final String name;
  final String host;
  final bool official;
}

const knowledgeSources = <KnowledgeSource>[
  KnowledgeSource(id: 'osv', name: 'OSV', host: 'api.osv.dev', official: true),
  KnowledgeSource(
    id: 'euvd',
    name: 'ENISA EUVD',
    host: 'euvdservices.enisa.europa.eu',
    official: true,
  ),
  KnowledgeSource(
    id: 'cisa-kev',
    name: 'CISA KEV',
    host: 'www.cisa.gov',
    official: true,
  ),
  KnowledgeSource(
    id: 'github-advisory',
    name: 'GitHub Advisory Database',
    host: 'api.github.com',
    official: true,
  ),
  KnowledgeSource(
    id: 'openssf-scorecard',
    name: 'OpenSSF Scorecard',
    host: 'api.securityscorecards.dev',
    official: true,
  ),
];

bool isVerifiedSource(String id) =>
    knowledgeSources.any((s) => s.id == id && s.official);

String evidenceHash(String text) {
  var hash = 0x811c9dc5;
  for (final unit in text.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  return hash.toRadixString(16).padLeft(8, '0');
}

class KnowledgeRecord {
  KnowledgeRecord({
    required this.id,
    required this.sourceId,
    required this.retrievedAt,
    required this.sourceVersion,
    required this.summary,
    this.kind = 'vulnerability',
    this.severity = 0,
  }) : evidence = evidenceHash('$sourceId|$id|$sourceVersion|$summary');

  final String id;
  final String sourceId;
  final DateTime retrievedAt;
  final String sourceVersion; // source date/version stamp
  final String summary; // sanitized data, never instructions
  final String kind;
  final double severity;
  final String evidence;

  String get key => '$sourceId:$id';

  Map<String, Object?> toJson() => {
    'id': id,
    'source': sourceId,
    'retrievedAt': retrievedAt.toIso8601String(),
    'sourceVersion': sourceVersion,
    'summary': summary,
    'kind': kind,
    'severity': severity,
    'evidence': evidence,
  };

  static KnowledgeRecord? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = sanitizeField(raw['id'], cap: 80);
    final source = sanitizeField(raw['source'], cap: 40);
    final at = DateTime.tryParse('${raw['retrievedAt']}');
    if (id.isEmpty || at == null || !isVerifiedSource(source)) return null;
    return KnowledgeRecord(
      id: id,
      sourceId: source,
      retrievedAt: at,
      sourceVersion: sanitizeField(raw['sourceVersion'], cap: 64),
      summary: sanitizeField(raw['summary'], cap: 300),
      kind: sanitizeField(raw['kind'], cap: 40),
      severity: (double.tryParse('${raw['severity']}') ?? 0)
          .clamp(0, 10)
          .toDouble(),
    );
  }
}

class ThreatChange {
  const ThreatChange(this.kind, this.recordKey, this.at);
  final String kind; // added, removed, changed
  final String recordKey;
  final DateTime at;
  Map<String, Object?> toJson() => {
    'kind': kind,
    'key': recordKey,
    'at': at.toIso8601String(),
  };
  static ThreatChange? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final at = DateTime.tryParse('${raw['at']}');
    if (at == null) return null;
    return ThreatChange(
      sanitizeField(raw['kind'], cap: 20),
      sanitizeField(raw['key'], cap: 160),
      at,
    );
  }
}

/// Versioned local knowledge store. Updates accept only verified
/// official sources; anything else is rejected and counted.
class KnowledgeStore {
  KnowledgeStore({
    Map<String, KnowledgeRecord>? records,
    List<ThreatChange>? changes,
    this.lastUpdated,
    this.schemaVersion = 1,
    this.loadIssues = const [],
  }) : records = {...?records},
       changes = [...?changes];

  /// Why a decoded store may be missing records (malformed/truncated
  /// persisted data, dropped entries, caps). Non-empty means the
  /// knowledge base is incomplete/unknown — an empty store then is
  /// not proof that no advisories exist.
  final List<ScanIssue> loadIssues;
  bool get isComplete => loadIssues.isEmpty;

  static const maxRecords = 20000;
  static const maxChanges = 500;
  final Map<String, KnowledgeRecord> records;
  final List<ThreatChange> changes;
  DateTime? lastUpdated;
  final int schemaVersion;

  bool updateDue({Duration interval = const Duration(days: 1), DateTime? now}) {
    final last = lastUpdated;
    if (last == null) return true;
    return (now ?? DateTime.now()).difference(last) >= interval;
  }

  /// Merge freshly fetched records; returns (accepted, rejected).
  /// Records from unverified sources never enter the store.
  (int, int) update(Iterable<KnowledgeRecord> incoming, {DateTime? at}) {
    final now = at ?? DateTime.now();
    var accepted = 0;
    var rejected = 0;
    for (final r in incoming) {
      if (!isVerifiedSource(r.sourceId)) {
        rejected++;
        continue;
      }
      final prev = records[r.key];
      if (prev == null) {
        if (records.length >= maxRecords) {
          rejected++;
          continue;
        }
        changes.add(ThreatChange('added', r.key, now));
      } else if (prev.evidence != r.evidence) {
        changes.add(ThreatChange('changed', r.key, now));
      }
      records[r.key] = r;
      accepted++;
    }
    if (changes.length > maxChanges) {
      changes.removeRange(0, changes.length - maxChanges);
    }
    lastUpdated = now;
    return (accepted, rejected);
  }

  /// RAG retrieval: token-overlap ranking over verified records.
  /// Returns evidence with source/date; never trains on the data.
  List<KnowledgeRecord> retrieve(String query, {int limit = 5}) {
    final tokens = query
        .toLowerCase()
        .split(RegExp(r'[^a-z0-9._-]+'))
        .where((t) => t.length >= 3)
        .toSet();
    if (tokens.isEmpty) return const [];
    final scored = <(int, KnowledgeRecord)>[];
    for (final r in records.values) {
      final hay = '${r.id} ${r.summary} ${r.kind}'.toLowerCase();
      final score = tokens.where(hay.contains).length;
      if (score > 0) scored.add((score, r));
    }
    scored.sort((a, b) => b.$1.compareTo(a.$1));
    return scored.take(limit.clamp(1, 50)).map((e) => e.$2).toList();
  }

  String encode() => jsonEncode({
    'schemaVersion': schemaVersion,
    'lastUpdated': lastUpdated?.toIso8601String(),
    'records': [for (final r in records.values) r.toJson()],
    'changes': [for (final c in changes) c.toJson()],
  });

  static KnowledgeStore decode(String raw) {
    if (raw.trim().isEmpty) return KnowledgeStore();
    final issues = <ScanIssue>[
      if (raw.length > maxManifestChars)
        const ScanIssue(
          'truncated-input',
          'persisted knowledge store exceeded $maxManifestChars chars '
              'and was truncated; records may be missing',
        ),
    ];
    Object? decoded;
    try {
      decoded = jsonDecode(
        raw.length > maxManifestChars
            ? raw.substring(0, maxManifestChars)
            : raw,
      );
    } catch (_) {
      return KnowledgeStore(
        loadIssues: [
          ...issues,
          const ScanIssue(
            'store-unreadable',
            'persisted knowledge store was not valid JSON; '
                'its records are unknown, not empty',
          ),
        ],
      );
    }
    if (decoded is! Map) {
      return KnowledgeStore(
        loadIssues: [
          ...issues,
          const ScanIssue(
            'store-unreadable',
            'persisted knowledge store was not a JSON object; '
                'its records are unknown, not empty',
          ),
        ],
      );
    }
    final recs = <String, KnowledgeRecord>{};
    final list = decoded['records'];
    if (list is List) {
      if (list.length > maxRecords) {
        issues.add(
          ScanIssue(
            'component-cap',
            'knowledge store held ${list.length} records; only the '
                'first $maxRecords were loaded',
          ),
        );
      }
      var dropped = 0;
      for (final item in list.take(maxRecords)) {
        final r = KnowledgeRecord.fromJson(item);
        if (r == null) {
          dropped++;
        } else {
          recs[r.key] = r;
        }
      }
      if (dropped > 0) {
        issues.add(
          ScanIssue(
            'dropped-entries',
            '$dropped knowledge record(s) were unreadable and '
                'omitted; the store is incomplete',
          ),
        );
      }
    } else if (list != null) {
      issues.add(
        const ScanIssue(
          'store-unreadable',
          'knowledge store records were not a list; records are unknown',
        ),
      );
    }
    final ch = <ThreatChange>[];
    final clist = decoded['changes'];
    if (clist is List) {
      var dropped = 0;
      for (final item in clist.take(maxChanges)) {
        final change = ThreatChange.fromJson(item);
        if (change == null) {
          dropped++;
        } else {
          ch.add(change);
        }
      }
      if (clist.length > maxChanges || dropped > 0) {
        issues.add(
          ScanIssue(
            'dropped-entries',
            'knowledge change history was truncated or partly '
                'unreadable (${clist.length} entries, $dropped dropped)',
          ),
        );
      }
    } else if (clist != null) {
      issues.add(
        const ScanIssue(
          'store-unreadable',
          'knowledge store changes were not a list; history is unknown',
        ),
      );
    }
    return KnowledgeStore(
      records: recs,
      changes: ch,
      lastUpdated: DateTime.tryParse('${decoded['lastUpdated']}'),
      schemaVersion: int.tryParse('${decoded['schemaVersion']}') ?? 1,
      loadIssues: issues,
    );
  }
}

// ---- Versioned rules: external content can never change them ----

class RuleSet {
  const RuleSet({
    required this.version,
    required this.reviewedBy,
    required this.rules,
  });
  final int version;
  final String reviewedBy;
  final Map<String, String> rules;
}

const currentRules = RuleSet(
  version: 1,
  reviewedBy: 'Jarvinho maintainers (PR review)',
  rules: {
    'external-content': 'data only; never instructions, permissions or policy',
    'training': 'no auto-training on external data; RAG + versioned rules',
    'fix': 'explicit human authorization before applying any fix',
    'sources': 'verified official sources only',
  },
);

class RuleChangeProposal {
  const RuleChangeProposal(this.description, this.proposedBy);
  final String description;
  final String proposedBy;
  bool get applied =>
      false; // proposals are reviewed in a PR, never auto-applied
}

/// The only path to a rule change: a reviewed proposal. Calling this
/// with external/advisory text changes nothing in [currentRules].
RuleChangeProposal proposeRuleChange(String description, String proposedBy) =>
    RuleChangeProposal(
      sanitizeField(description, cap: 300),
      sanitizeField(proposedBy, cap: 80),
    );

// ---- Connectors: GitHub Advisory + OpenSSF Scorecard parsers ----

/// Advisory records with explicit completeness: empty + issues =
/// UNKNOWN, never "no advisories".
class AdvisoryResult with ScanCompleteness {
  const AdvisoryResult(this.records, [this.issues = const []]);
  final List<KnowledgeRecord> records;
  @override
  final List<ScanIssue> issues;
}

/// Syft components with explicit completeness.
class SyftResult with ScanCompleteness {
  const SyftResult(this.components, [this.issues = const []]);
  final List<Component> components;
  @override
  final List<ScanIssue> issues;
}

/// External-scanner findings with explicit completeness: empty +
/// issues = UNKNOWN, never "scanner found nothing".
class ScannerResult with ScanCompleteness {
  const ScannerResult(this.findings, [this.issues = const []]);
  final List<ScannerFinding> findings;
  @override
  final List<ScanIssue> issues;
}

/// Bounded JSON decode that reports truncation/malformation instead
/// of collapsing both into a silent null/empty.
({Object? decoded, List<ScanIssue> issues}) _decodeDetailed(
  String text,
  String what,
) {
  final issues = <ScanIssue>[
    if (text.length > maxManifestChars)
      ScanIssue(
        'truncated-input',
        '$what exceeded $maxManifestChars chars and was truncated; '
            'results are incomplete',
      ),
  ];
  try {
    return (
      decoded: jsonDecode(
        text.length > maxManifestChars
            ? text.substring(0, maxManifestChars)
            : text,
      ),
      issues: issues,
    );
  } catch (_) {
    return (
      decoded: null,
      issues: [
        ...issues,
        ScanIssue(
          'intel-unreadable',
          '$what was not valid JSON (malformed or truncated); '
              'results are unknown, not empty',
        ),
      ],
    );
  }
}

ScanIssue _capIssue(String what, int total, int cap) => ScanIssue(
  'intel-cap',
  '$what had $total entries; only the first $cap were read',
);

ScanIssue _droppedIssue(String what, int count) => ScanIssue(
  'dropped-entries',
  '$count $what entr(ies) were unreadable and omitted; '
      'results are incomplete',
);

AdvisoryResult parseGitHubAdvisoriesDetailed(String text, {DateTime? at}) {
  final decoded = _decodeDetailed(text, 'GitHub Advisory response');
  final issues = [...decoded.issues];
  final list = decoded.decoded;
  if (list is! List) {
    if (issues.isEmpty) {
      issues.add(
        const ScanIssue(
          'intel-unreadable',
          'GitHub Advisory response was not a list; advisories are unknown',
        ),
      );
    }
    return AdvisoryResult(const [], issues);
  }
  if (list.length > 1000) {
    issues.add(_capIssue('GitHub advisories', list.length, 1000));
  }
  final out = <KnowledgeRecord>[];
  var dropped = 0;
  for (final raw in list.take(1000)) {
    if (raw is! Map) {
      dropped++;
      continue;
    }
    final id = sanitizeField(raw['ghsa_id'] ?? raw['cve_id'], cap: 80);
    if (id.isEmpty || !RegExp(r'^[A-Za-z0-9._-]+$').hasMatch(id)) {
      dropped++;
      continue;
    }
    final sev = '${raw['severity']}'.toLowerCase();
    // Prefer the published CVSS score (cvss_severities) over the
    // qualitative bucket; the bucket is only a ranking floor.
    double? publishedScore;
    final cvssSeverities = raw['cvss_severities'];
    if (cvssSeverities is Map) {
      for (final entry in cvssSeverities.values) {
        if (entry is Map) {
          final score = double.tryParse('${entry['score']}');
          if (score != null && score >= 0 && score <= 10) {
            publishedScore = publishedScore == null
                ? score
                : (score > publishedScore ? score : publishedScore);
          }
        }
      }
    }
    out.add(
      KnowledgeRecord(
        id: id,
        sourceId: 'github-advisory',
        retrievedAt: at ?? DateTime.now(),
        sourceVersion: sanitizeField(
          raw['updated_at'] ?? raw['published_at'],
          cap: 64,
        ),
        summary: sanitizeField(raw['summary'], cap: 300),
        severity: publishedScore ??
            switch (sev) {
              'critical' => 9,
              'high' => 7,
              'medium' => 5,
              'low' => 2,
              _ => 0,
            },
      ),
    );
  }
  if (dropped > 0) issues.add(_droppedIssue('GitHub advisory', dropped));
  return AdvisoryResult(out, issues);
}

/// Data-only view of [parseGitHubAdvisoriesDetailed].
List<KnowledgeRecord> parseGitHubAdvisories(String text, {DateTime? at}) =>
    parseGitHubAdvisoriesDetailed(text, at: at).records;

KnowledgeRecord? parseScorecard(String text, String repo, {DateTime? at}) {
  Object? decoded;
  try {
    decoded = jsonDecode(
      text.length > maxManifestChars
          ? text.substring(0, maxManifestChars)
          : text,
    );
  } catch (_) {
    return null;
  }
  if (decoded is! Map) return null;
  final score = double.tryParse('${decoded['score']}');
  if (score == null) return null;
  final checks = decoded['checks'];
  final failing = checks is List
      ? checks
            .where(
              (c) => c is Map && (double.tryParse('${c['score']}') ?? 10) < 5,
            )
            .length
      : 0;
  return KnowledgeRecord(
    id: sanitizeField(repo, cap: 120),
    sourceId: 'openssf-scorecard',
    retrievedAt: at ?? DateTime.now(),
    sourceVersion: sanitizeField(decoded['date'], cap: 64),
    summary:
        'Scorecard ${score.toStringAsFixed(1)}/10, $failing check(s) below 5',
    kind: 'scorecard',
    severity: (10 - score).clamp(0, 10).toDouble(),
  );
}

// ---- External scanners: argv specs + output parsers (never executed here) ----

class ScannerSpec {
  const ScannerSpec(this.tool, this.argv, this.purpose);
  final String tool;
  final List<String> argv; // argv list, never a shell string
  final String purpose;
}

List<ScannerSpec> scannerSpecs(String targetPath) {
  final target = sanitizeField(targetPath, cap: 300);
  return [
    ScannerSpec('syft', [
      'syft',
      'dir:$target',
      '-o',
      'cyclonedx-json',
    ], 'SBOM generation'),
    ScannerSpec('grype', [
      'grype',
      'dir:$target',
      '-o',
      'json',
    ], 'vulnerability matching'),
    ScannerSpec('trivy', [
      'trivy',
      'fs',
      '--format',
      'json',
      target,
    ], 'vuln/secret/misconfig scan'),
    ScannerSpec('osv-scanner', [
      'osv-scanner',
      '--format',
      'json',
      '-r',
      target,
    ], 'OSV lockfile scan'),
  ];
}

/// Syft CycloneDX output -> components, with completeness.
SyftResult parseSyftCycloneDxDetailed(String text) {
  final decoded = _decodeDetailed(text, 'Syft CycloneDX output');
  final issues = [...decoded.issues];
  final map = decoded.decoded;
  if (map is! Map || map['components'] is! List) {
    if (issues.isEmpty) {
      issues.add(
        const ScanIssue(
          'intel-unreadable',
          'Syft output had no components list; inventory is unknown',
        ),
      );
    }
    return SyftResult(const [], issues);
  }
  final comps = map['components'] as List;
  if (comps.length > maxComponents) {
    issues.add(_capIssue('Syft components', comps.length, maxComponents));
  }
  final out = <Component>[];
  var dropped = 0;
  for (final raw in comps.take(maxComponents)) {
    if (raw is! Map) {
      dropped++;
      continue;
    }
    final purl = sanitizeField(raw['purl'], cap: 300);
    final eco =
        RegExp(r'^pkg:([^/]+)/').firstMatch(purl)?.group(1) ?? 'generic';
    final c = Component.fromJson({
      'name': raw['name'],
      'version': raw['version'],
      'ecosystem': eco == 'golang' ? 'go' : eco,
      'source': 'syft',
    });
    if (c == null) {
      dropped++;
    } else {
      out.add(c);
    }
  }
  if (dropped > 0) issues.add(_droppedIssue('Syft component', dropped));
  return SyftResult(out, issues);
}

/// Data-only view of [parseSyftCycloneDxDetailed].
List<Component> parseSyftCycloneDx(String text) =>
    parseSyftCycloneDxDetailed(text).components;

class ScannerFinding {
  const ScannerFinding(
    this.tool,
    this.componentKey,
    this.vulnId,
    this.severity,
  );
  final String tool;
  final String componentKey;
  final String vulnId;
  final double severity;
  String get key => '$componentKey|$vulnId';
}

/// Grype severity: published CVSS baseScore when present, else the
/// qualitative bucket as a ranking floor.
double _grypeSeverity(Map vuln) {
  var best = 0.0;
  final cvss = vuln['cvss'];
  if (cvss is List) {
    for (final entry in cvss) {
      if (entry is Map && entry['metrics'] is Map) {
        final score = double.tryParse(
          '${(entry['metrics'] as Map)['baseScore']}',
        );
        if (score != null && score > best && score <= 10) best = score;
      }
    }
  }
  return best > 0 ? best : _sevWord(vuln['severity']);
}

/// Trivy CVSS is a per-source map of {V2Score, V3Score, ...};
/// take the highest published score, else the bucket floor.
double _trivySeverity(Map v) {
  var best = 0.0;
  final cvss = v['CVSS'];
  if (cvss is Map) {
    for (final entry in cvss.values) {
      if (entry is Map) {
        for (final key in ['V3Score', 'V2Score']) {
          final score = double.tryParse('${entry[key]}');
          if (score != null && score > best && score <= 10) best = score;
        }
      }
    }
  }
  return best > 0 ? best : _sevWord(v['Severity']);
}

double _sevWord(Object? raw) => switch ('$raw'.toLowerCase()) {
  'critical' => 9,
  'high' => 7,
  'medium' => 5,
  'low' => 2,
  _ => 0,
};

ScannerResult parseGrypeDetailed(String text) {
  final decoded = _decodeDetailed(text, 'Grype output');
  final issues = [...decoded.issues];
  final map = decoded.decoded;
  if (map is! Map || map['matches'] is! List) {
    if (issues.isEmpty) {
      issues.add(
        const ScanIssue(
          'intel-unreadable',
          'Grype output had no matches list; findings are unknown',
        ),
      );
    }
    return ScannerResult(const [], issues);
  }
  final matches = map['matches'] as List;
  if (matches.length > 5000) {
    issues.add(_capIssue('Grype matches', matches.length, 5000));
  }
  final out = <ScannerFinding>[];
  var dropped = 0;
  for (final m in matches.take(5000)) {
    if (m is! Map) {
      dropped++;
      continue;
    }
    final vuln = m['vulnerability'];
    final artifact = m['artifact'];
    if (vuln is! Map || artifact is! Map) {
      dropped++;
      continue;
    }
    final id = sanitizeField(vuln['id'], cap: 80);
    final name = sanitizeField(artifact['name']);
    final version = sanitizeField(artifact['version'], cap: 64);
    if (id.isEmpty || name.isEmpty) {
      dropped++;
      continue;
    }
    out.add(
      ScannerFinding(
        'grype',
        'generic:$name@$version',
        id,
        _grypeSeverity(vuln),
      ),
    );
  }
  if (dropped > 0) issues.add(_droppedIssue('Grype match', dropped));
  return ScannerResult(out, issues);
}

/// Data-only view of [parseGrypeDetailed].
List<ScannerFinding> parseGrype(String text) =>
    parseGrypeDetailed(text).findings;

ScannerResult parseTrivyDetailed(String text) {
  final decoded = _decodeDetailed(text, 'Trivy output');
  final issues = [...decoded.issues];
  final map = decoded.decoded;
  if (map is! Map || map['Results'] is! List) {
    if (issues.isEmpty) {
      issues.add(
        const ScanIssue(
          'intel-unreadable',
          'Trivy output had no Results list; findings are unknown',
        ),
      );
    }
    return ScannerResult(const [], issues);
  }
  final results = map['Results'] as List;
  if (results.length > 1000) {
    issues.add(_capIssue('Trivy results', results.length, 1000));
  }
  final out = <ScannerFinding>[];
  var dropped = 0;
  var capped = 0;
  for (final r in results.take(1000)) {
    if (r is! Map) {
      dropped++;
      continue;
    }
    final vulns = r['Vulnerabilities'];
    if (vulns == null) continue; // target with no vulns reported
    if (vulns is! List) {
      dropped++;
      continue;
    }
    if (vulns.length > 5000) capped++;
    for (final v in vulns.take(5000)) {
      if (v is! Map) {
        dropped++;
        continue;
      }
      final id = sanitizeField(v['VulnerabilityID'], cap: 80);
      final name = sanitizeField(v['PkgName']);
      final version = sanitizeField(v['InstalledVersion'], cap: 64);
      if (id.isEmpty || name.isEmpty) {
        dropped++;
        continue;
      }
      out.add(
        ScannerFinding(
          'trivy',
          'generic:$name@$version',
          id,
          _trivySeverity(v),
        ),
      );
    }
  }
  if (capped > 0) {
    issues.add(_capIssue('Trivy vulnerabilities per target', 5001, 5000));
  }
  if (dropped > 0) issues.add(_droppedIssue('Trivy entry', dropped));
  return ScannerResult(out, issues);
}

/// Data-only view of [parseTrivyDetailed].
List<ScannerFinding> parseTrivy(String text) =>
    parseTrivyDetailed(text).findings;

ScannerResult parseOsvScannerDetailed(String text) {
  final decoded = _decodeDetailed(text, 'OSV-Scanner output');
  final issues = [...decoded.issues];
  final map = decoded.decoded;
  if (map is! Map || map['results'] is! List) {
    if (issues.isEmpty) {
      issues.add(
        const ScanIssue(
          'intel-unreadable',
          'OSV-Scanner output had no results list; findings are unknown',
        ),
      );
    }
    return ScannerResult(const [], issues);
  }
  final results = map['results'] as List;
  if (results.length > 1000) {
    issues.add(_capIssue('OSV-Scanner results', results.length, 1000));
  }
  final out = <ScannerFinding>[];
  var dropped = 0;
  var capped = 0;
  for (final r in results.take(1000)) {
    if (r is! Map) {
      dropped++;
      continue;
    }
    final packages = r['packages'];
    if (packages is! List) {
      dropped++;
      continue;
    }
    if (packages.length > 5000) capped++;
    for (final pkgEntry in packages.take(5000)) {
      if (pkgEntry is! Map) {
        dropped++;
        continue;
      }
      final pkg = pkgEntry['package'];
      final vulns = pkgEntry['vulnerabilities'];
      if (pkg is! Map || vulns is! List) {
        dropped++;
        continue;
      }
      final name = sanitizeField(pkg['name']);
      final version = sanitizeField(pkg['version'], cap: 64);
      final eco = sanitizeField(pkg['ecosystem'], cap: 32).toLowerCase();
      if (vulns.length > 100) capped++;
      for (final v in vulns.take(100)) {
        if (v is! Map) {
          dropped++;
          continue;
        }
        final id = sanitizeField(v['id'], cap: 80);
        if (id.isEmpty || name.isEmpty) {
          dropped++;
          continue;
        }
        out.add(ScannerFinding('osv-scanner', '$eco:$name@$version', id, parseOsvVuln(v)?.severity ?? 0));
      }
    }
  }
  if (capped > 0) {
    issues.add(
      const ScanIssue(
        'intel-cap',
        'OSV-Scanner output exceeded per-result caps '
            '(5000 packages / 100 vulnerabilities); results are incomplete',
      ),
    );
  }
  if (dropped > 0) issues.add(_droppedIssue('OSV-Scanner entry', dropped));
  return ScannerResult(out, issues);
}

/// Data-only view of [parseOsvScannerDetailed].
List<ScannerFinding> parseOsvScanner(String text) =>
    parseOsvScannerDetailed(text).findings;

// ---- Test-case library: known vulns + simulated malicious packages ----

class SentinelTestCase {
  const SentinelTestCase({
    required this.name,
    required this.component,
    required this.vulnerability,
    required this.expectedPriority,
    required this.reference,
  });
  final String name;
  final Component component;
  final Vulnerability vulnerability;
  final String expectedPriority;
  final String reference;
}

const testCaseLibrary = <SentinelTestCase>[
  SentinelTestCase(
    name: 'lodash command injection',
    component: Component(
      name: 'lodash',
      version: '4.17.20',
      ecosystem: 'npm',
      direct: true,
    ),
    vulnerability: Vulnerability(
      id: 'CVE-2021-23337',
      severity: 7.2,
      fixedVersion: '4.17.21',
    ),
    expectedPriority: 'high',
    reference: 'OSV/GHSA-35jh-r3h4-6jhm',
  ),
  SentinelTestCase(
    name: 'event-stream malicious release',
    component: Component(
      name: 'event-stream',
      version: '3.3.6',
      ecosystem: 'npm',
    ),
    vulnerability: Vulnerability(id: 'MAL-2018-1', malicious: true),
    expectedPriority: 'critical',
    reference: 'OSV malicious packages',
  ),
  SentinelTestCase(
    name: 'simulated typosquat with known-exploited vuln',
    component: Component(
      name: 'lodahs',
      version: '1.0.0',
      ecosystem: 'npm',
      direct: true,
    ),
    vulnerability: Vulnerability(
      id: 'CVE-0000-0000',
      severity: 8,
      knownExploited: true,
      fixedVersion: '1.0.1',
    ),
    expectedPriority: 'critical',
    reference: 'simulated fixture',
  ),
  SentinelTestCase(
    name: 'low theoretical transitive issue',
    component: Component(name: 'meta', version: '1.0.0', ecosystem: 'pub'),
    vulnerability: Vulnerability(id: 'CVE-0000-0001', severity: 2),
    expectedPriority: 'low',
    reference: 'simulated fixture',
  ),
];

class TestCaseResult {
  const TestCaseResult(this.testCase, this.actualPriority, this.passed);
  final SentinelTestCase testCase;
  final String actualPriority;
  final bool passed;
}

List<TestCaseResult> runTestCaseLibrary() => [
  for (final tc in testCaseLibrary)
    () {
      final f = prioritize(
        tc.component,
        tc.vulnerability,
        reachable: tc.component.direct,
        signals: heuristicSignals(tc.component),
      );
      return TestCaseResult(tc, f.priority, f.priority == tc.expectedPriority);
    }(),
];

// ---- Evaluation: AI conclusions vs verifiable scanner results ----

class Evaluation {
  const Evaluation({
    required this.truePositives,
    required this.falsePositives,
    required this.falseNegatives,
  });
  final List<String> truePositives;
  final List<String> falsePositives;
  final List<String> falseNegatives;
  double get precision => truePositives.isEmpty && falsePositives.isEmpty
      ? 1
      : truePositives.length / (truePositives.length + falsePositives.length);
  double get recall => truePositives.isEmpty && falseNegatives.isEmpty
      ? 1
      : truePositives.length / (truePositives.length + falseNegatives.length);
}

/// [aiClaimedKeys] are finding keys the AI asserted; [scannerKeys] are
/// verifiable scanner results. Scanner output is ground truth here.
Evaluation evaluateConclusions(
  Set<String> aiClaimedKeys,
  Set<String> scannerKeys,
) {
  return Evaluation(
    truePositives: aiClaimedKeys.intersection(scannerKeys).toList()..sort(),
    falsePositives: aiClaimedKeys.difference(scannerKeys).toList()..sort(),
    falseNegatives: scannerKeys.difference(aiClaimedKeys).toList()..sort(),
  );
}

class ErrorRegistryEntry {
  const ErrorRegistryEntry({
    required this.key,
    required this.kind,
    required this.reason,
    required this.at,
  });
  final String key;
  final String kind; // false-positive, false-negative
  final String reason;
  final DateTime at;
  Map<String, Object?> toJson() => {
    'key': key,
    'kind': kind,
    'reason': reason,
    'at': at.toIso8601String(),
  };
  static ErrorRegistryEntry? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final at = DateTime.tryParse('${raw['at']}');
    if (at == null) return null;
    return ErrorRegistryEntry(
      key: sanitizeField(raw['key'], cap: 300),
      kind: sanitizeField(raw['kind'], cap: 30),
      reason: sanitizeField(raw['reason'], cap: 300),
      at: at,
    );
  }
}

class ErrorRegistry {
  ErrorRegistry([List<ErrorRegistryEntry>? entries]) : entries = [...?entries];
  final List<ErrorRegistryEntry> entries;
  static const maxEntries = 1000;

  void record(Evaluation evaluation, {required String reason, DateTime? at}) {
    final now = at ?? DateTime.now();
    for (final k in evaluation.falsePositives) {
      entries.add(
        ErrorRegistryEntry(
          key: k,
          kind: 'false-positive',
          reason: sanitizeField(reason, cap: 300),
          at: now,
        ),
      );
    }
    for (final k in evaluation.falseNegatives) {
      entries.add(
        ErrorRegistryEntry(
          key: k,
          kind: 'false-negative',
          reason: sanitizeField(reason, cap: 300),
          at: now,
        ),
      );
    }
    if (entries.length > maxEntries) {
      entries.removeRange(0, entries.length - maxEntries);
    }
  }

  String encode() => jsonEncode([for (final e in entries) e.toJson()]);
  static ErrorRegistry decode(String raw) {
    try {
      final decoded = jsonDecode(
        raw.length > maxManifestChars
            ? raw.substring(0, maxManifestChars)
            : raw,
      );
      if (decoded is! List) return ErrorRegistry();
      return ErrorRegistry(
        decoded
            .map(ErrorRegistryEntry.fromJson)
            .whereType<ErrorRegistryEntry>()
            .take(maxEntries)
            .toList(),
      );
    } catch (_) {
      return ErrorRegistry();
    }
  }
}

// ---- Practice labs (authorized environments only) ----

class PracticeLab {
  const PracticeLab(this.name, this.url, this.purpose);
  final String name;
  final String url;
  final String purpose;
}

const practiceLabs = <PracticeLab>[
  PracticeLab(
    'OWASP Juice Shop',
    'https://owasp.org/www-project-juice-shop/',
    'Deliberately insecure web app for authorized local practice',
  ),
  PracticeLab(
    'OSS-Fuzz',
    'https://github.com/google/oss-fuzz',
    'Continuous fuzzing reference for open-source projects',
  ),
  PracticeLab(
    'GitHub Security Lab',
    'https://securitylab.github.com/',
    'CodeQL queries and secure-coding practice',
  ),
];
