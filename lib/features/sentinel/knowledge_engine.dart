import 'dart:convert';

import 'sentinel.dart';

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
  }) : records = {...?records},
       changes = [...?changes];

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
    try {
      final decoded = jsonDecode(
        raw.length > maxManifestChars
            ? raw.substring(0, maxManifestChars)
            : raw,
      );
      if (decoded is! Map) return KnowledgeStore();
      final recs = <String, KnowledgeRecord>{};
      final list = decoded['records'];
      if (list is List) {
        for (final item in list.take(maxRecords)) {
          final r = KnowledgeRecord.fromJson(item);
          if (r != null) recs[r.key] = r;
        }
      }
      final ch = <ThreatChange>[];
      final clist = decoded['changes'];
      if (clist is List) {
        ch.addAll(
          clist
              .map(ThreatChange.fromJson)
              .whereType<ThreatChange>()
              .take(maxChanges),
        );
      }
      return KnowledgeStore(
        records: recs,
        changes: ch,
        lastUpdated: DateTime.tryParse('${decoded['lastUpdated']}'),
        schemaVersion: int.tryParse('${decoded['schemaVersion']}') ?? 1,
      );
    } catch (_) {
      return KnowledgeStore();
    }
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

List<KnowledgeRecord> parseGitHubAdvisories(String text, {DateTime? at}) {
  final out = <KnowledgeRecord>[];
  Object? decoded;
  try {
    decoded = jsonDecode(
      text.length > maxManifestChars
          ? text.substring(0, maxManifestChars)
          : text,
    );
  } catch (_) {
    return out;
  }
  if (decoded is! List) return out;
  for (final raw in decoded.take(1000)) {
    if (raw is! Map) continue;
    final id = sanitizeField(raw['ghsa_id'] ?? raw['cve_id'], cap: 80);
    if (id.isEmpty || !RegExp(r'^[A-Za-z0-9._-]+$').hasMatch(id)) continue;
    final sev = '${raw['severity']}'.toLowerCase();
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
        severity: switch (sev) {
          'critical' => 9,
          'high' => 7,
          'medium' => 5,
          'low' => 2,
          _ => 0,
        },
      ),
    );
  }
  return out;
}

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

Object? _decodeBounded(String text) {
  try {
    return jsonDecode(
      text.length > maxManifestChars
          ? text.substring(0, maxManifestChars)
          : text,
    );
  } catch (_) {
    return null;
  }
}

/// Syft CycloneDX output -> components.
List<Component> parseSyftCycloneDx(String text) {
  final decoded = _decodeBounded(text);
  if (decoded is! Map) return const [];
  final comps = decoded['components'];
  if (comps is! List) return const [];
  final out = <Component>[];
  for (final raw in comps.take(maxComponents)) {
    if (raw is! Map) continue;
    final purl = sanitizeField(raw['purl'], cap: 300);
    final eco =
        RegExp(r'^pkg:([^/]+)/').firstMatch(purl)?.group(1) ?? 'generic';
    final c = Component.fromJson({
      'name': raw['name'],
      'version': raw['version'],
      'ecosystem': eco == 'golang' ? 'go' : eco,
      'source': 'syft',
    });
    if (c != null) out.add(c);
  }
  return out;
}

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

double _sevWord(Object? raw) => switch ('$raw'.toLowerCase()) {
  'critical' => 9,
  'high' => 7,
  'medium' => 5,
  'low' => 2,
  _ => 0,
};

List<ScannerFinding> parseGrype(String text) {
  final decoded = _decodeBounded(text);
  if (decoded is! Map) return const [];
  final matches = decoded['matches'];
  if (matches is! List) return const [];
  final out = <ScannerFinding>[];
  for (final m in matches.take(5000)) {
    if (m is! Map) continue;
    final vuln = m['vulnerability'];
    final artifact = m['artifact'];
    if (vuln is! Map || artifact is! Map) continue;
    final id = sanitizeField(vuln['id'], cap: 80);
    final name = sanitizeField(artifact['name']);
    final version = sanitizeField(artifact['version'], cap: 64);
    if (id.isEmpty || name.isEmpty) continue;
    out.add(
      ScannerFinding(
        'grype',
        'generic:$name@$version',
        id,
        _sevWord(vuln['severity']),
      ),
    );
  }
  return out;
}

List<ScannerFinding> parseTrivy(String text) {
  final decoded = _decodeBounded(text);
  if (decoded is! Map) return const [];
  final results = decoded['Results'];
  if (results is! List) return const [];
  final out = <ScannerFinding>[];
  for (final r in results.take(1000)) {
    if (r is! Map) continue;
    final vulns = r['Vulnerabilities'];
    if (vulns is! List) continue;
    for (final v in vulns.take(5000)) {
      if (v is! Map) continue;
      final id = sanitizeField(v['VulnerabilityID'], cap: 80);
      final name = sanitizeField(v['PkgName']);
      final version = sanitizeField(v['InstalledVersion'], cap: 64);
      if (id.isEmpty || name.isEmpty) continue;
      out.add(
        ScannerFinding(
          'trivy',
          'generic:$name@$version',
          id,
          double.tryParse(
                '${v['CVSS'] is Map ? (v['CVSS'] as Map).values.firstOrNull : ''}',
              ) ??
              _sevWord(v['Severity']),
        ),
      );
    }
  }
  return out;
}

List<ScannerFinding> parseOsvScanner(String text) {
  final decoded = _decodeBounded(text);
  if (decoded is! Map) return const [];
  final results = decoded['results'];
  if (results is! List) return const [];
  final out = <ScannerFinding>[];
  for (final r in results.take(1000)) {
    if (r is! Map) continue;
    final packages = r['packages'];
    if (packages is! List) continue;
    for (final p in packages.take(5000)) {
      if (p is! Map) continue;
      final pkg = p['package'];
      final vulns = p['vulnerabilities'];
      if (pkg is! Map || vulns is! List) continue;
      final name = sanitizeField(pkg['name']);
      final version = sanitizeField(pkg['version'], cap: 64);
      final eco = sanitizeField(pkg['ecosystem'], cap: 32).toLowerCase();
      for (final v in vulns.take(100)) {
        if (v is! Map) continue;
        final id = sanitizeField(v['id'], cap: 80);
        if (id.isEmpty || name.isEmpty) continue;
        out.add(ScannerFinding('osv-scanner', '$eco:$name@$version', id, 0));
      }
    }
  }
  return out;
}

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
