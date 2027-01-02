import 'dart:convert';

/// Jarvinho Sentinel: supply-chain defense for a developer's projects.
/// Sentinel is the specialized engine of the backlog's Security agent
/// (docs/BACKLOG_40.md), wired in security_agent.dart — not a separate
/// agent. This core is independent of MCP, chat and UI.
///
/// Phase 1 inventory/SBOM, phase 2 threat-intel signals (see
/// threat_intel.dart), phase 3 exploitability prioritization, phase 4
/// proven-fix proposals that need explicit authorization, phase 5
/// continuous monitoring history/alerts.
///
/// Sentinel never executes, installs or edits anything. Lockfile and
/// advisory content is untrusted data: names/summaries are sanitized and
/// capped, and nothing in them can authorize an action. It complements,
/// not duplicates, the Defense Lab, site check (Observatory), OWASP
/// knowledge base, gitleaks, dependency-review and Scorecard in CI.

const maxManifestChars = 2000000;
const maxComponents = 5000;
const maxFieldChars = 200;

String sanitizeField(Object? raw, {int cap = maxFieldChars}) {
  var s = '${raw ?? ''}'.replaceAll(RegExp(r'[\x00-\x1F\x7F]'), ' ').trim();
  s = s.replaceAll(RegExp(r'\s+'), ' ');
  return s.length > cap ? s.substring(0, cap) : s;
}

bool _validName(String n) =>
    n.isNotEmpty &&
    n.length <= 214 &&
    RegExp(r'^[@a-zA-Z0-9][@a-zA-Z0-9._/-]*$').hasMatch(n) &&
    !n.contains('..') &&
    !n.contains('//');

class Component {
  const Component({
    required this.name,
    required this.version,
    required this.ecosystem,
    this.direct = false,
    this.source = '',
  });
  final String name;
  final String version;
  final String ecosystem; // pub, npm, cargo, pypi, go
  final bool direct;
  final String source;

  String get purl {
    final type = switch (ecosystem) {
      'pub' => 'pub',
      'npm' => 'npm',
      'cargo' => 'cargo',
      'pypi' => 'pypi',
      'go' => 'golang',
      _ => 'generic',
    };
    return 'pkg:$type/${Uri.encodeComponent(name)}@${Uri.encodeComponent(version)}';
  }

  String get key => '$ecosystem:$name@$version';

  Map<String, Object?> toJson() => {
    'name': name,
    'version': version,
    'ecosystem': ecosystem,
    'direct': direct,
    'source': source,
  };

  static Component? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final name = sanitizeField(raw['name']);
    final version = sanitizeField(raw['version'], cap: 64);
    if (!_validName(name) || version.isEmpty) return null;
    return Component(
      name: name,
      version: version,
      ecosystem: sanitizeField(raw['ecosystem'], cap: 32),
      direct: raw['direct'] == true,
      source: sanitizeField(raw['source'], cap: 64),
    );
  }
}

class Inventory {
  const Inventory(this.components, {this.manifest = ''});
  final List<Component> components;
  final String manifest;

  /// CycloneDX 1.5 SBOM.
  Map<String, Object?> toCycloneDx() => {
    'bomFormat': 'CycloneDX',
    'specVersion': '1.5',
    'version': 1,
    'metadata': {
      'tools': [
        {'vendor': 'Jarvinho', 'name': 'Sentinel', 'version': '1'},
      ],
      if (manifest.isNotEmpty)
        'component': {'type': 'application', 'name': sanitizeField(manifest)},
    },
    'components': [
      for (final c in components)
        {
          'type': 'library',
          'name': c.name,
          'version': c.version,
          'purl': c.purl,
          'properties': [
            {'name': 'jarvinho:direct', 'value': '${c.direct}'},
            {'name': 'jarvinho:ecosystem', 'value': c.ecosystem},
          ],
        },
    ],
  };

  /// SPDX 2.3 JSON SBOM.
  Map<String, Object?> toSpdx() => {
    'spdxVersion': 'SPDX-2.3',
    'dataLicense': 'CC0-1.0',
    'SPDXID': 'SPDXRef-DOCUMENT',
    'name': sanitizeField(manifest.isEmpty ? 'jarvinho-sentinel' : manifest),
    'documentNamespace':
        'https://jarvinho.invalid/sentinel/${DateTime.now().millisecondsSinceEpoch}',
    'creationInfo': {
      'created': DateTime.now().toUtc().toIso8601String(),
      'creators': ['Tool: Jarvinho-Sentinel-1'],
    },
    'packages': [
      for (var i = 0; i < components.length; i++)
        {
          'SPDXID': 'SPDXRef-Package-$i',
          'name': components[i].name,
          'versionInfo': components[i].version,
          'downloadLocation': 'NOASSERTION',
          'externalRefs': [
            {
              'referenceCategory': 'PACKAGE-MANAGER',
              'referenceType': 'purl',
              'referenceLocator': components[i].purl,
            },
          ],
        },
    ],
  };
}

List<Component> _dedupe(Iterable<Component> items) {
  final seen = <String>{};
  final out = <Component>[];
  for (final c in items) {
    if (!_validName(c.name) || c.version.isEmpty || c.version.length > 64) {
      continue;
    }
    if (!seen.add(c.key)) continue;
    out.add(c);
    if (out.length >= maxComponents) break;
  }
  out.sort((a, b) => a.key.compareTo(b.key));
  return out;
}

String _bounded(String text) =>
    text.length > maxManifestChars ? text.substring(0, maxManifestChars) : text;

/// Parse a lockfile/manifest by filename. Unknown or malformed input
/// yields an empty inventory, never a crash and never execution.
Inventory parseManifest(String filename, String text) {
  final body = _bounded(text);
  final name = filename.toLowerCase().split('/').last;
  try {
    final comps = switch (name) {
      'pubspec.lock' => _parsePubspecLock(body),
      'package-lock.json' => _parsePackageLock(body),
      'pnpm-lock.yaml' => _parsePnpmLock(body),
      'cargo.lock' => _parseCargoLock(body),
      'requirements.txt' => _parseRequirements(body),
      'go.mod' => _parseGoMod(body),
      _ => const <Component>[],
    };
    return Inventory(_dedupe(comps), manifest: name);
  } catch (_) {
    return Inventory(const [], manifest: name);
  }
}

List<Component> _parsePubspecLock(String body) {
  final out = <Component>[];
  String? current;
  var direct = false;
  for (final line in body.split('\n')) {
    final pkg = RegExp(r'^  ([a-zA-Z0-9_]+):\s*$').firstMatch(line);
    if (pkg != null) {
      current = pkg.group(1);
      direct = false;
      continue;
    }
    if (current == null) continue;
    if (line.contains('dependency: "direct')) direct = true;
    final v = RegExp(r'^\s+version:\s*"?([^"\s]+)"?\s*$').firstMatch(line);
    if (v != null) {
      out.add(
        Component(
          name: current,
          version: v.group(1)!,
          ecosystem: 'pub',
          direct: direct,
          source: 'pubspec.lock',
        ),
      );
      current = null;
    }
  }
  return out;
}

List<Component> _parsePackageLock(String body) {
  final decoded = jsonDecode(body);
  if (decoded is! Map) return const [];
  final out = <Component>[];
  final packages = decoded['packages'];
  if (packages is Map) {
    packages.forEach((path, meta) {
      if (meta is! Map) return;
      final p = '$path';
      final idx = p.lastIndexOf('node_modules/');
      if (idx < 0) return;
      final name = p.substring(idx + 'node_modules/'.length);
      final version = sanitizeField(meta['version'], cap: 64);
      if (version.isNotEmpty) {
        out.add(
          Component(
            name: name,
            version: version,
            ecosystem: 'npm',
            direct: !p.substring(0, idx).contains('node_modules'),
            source: 'package-lock.json',
          ),
        );
      }
    });
  }
  final deps = decoded['dependencies'];
  if (out.isEmpty && deps is Map) {
    deps.forEach((name, meta) {
      if (meta is Map) {
        out.add(
          Component(
            name: '$name',
            version: sanitizeField(meta['version'], cap: 64),
            ecosystem: 'npm',
            direct: true,
            source: 'package-lock.json',
          ),
        );
      }
    });
  }
  return out;
}

List<Component> _parsePnpmLock(String body) {
  final out = <Component>[];
  for (final line in body.split('\n')) {
    final m = RegExp(
      r"^\s{2}'?/?(@?[a-zA-Z0-9._-]+(?:/[a-zA-Z0-9._-]+)?)@([^':(\s]+)",
    ).firstMatch(line);
    if (m != null) {
      out.add(
        Component(
          name: m.group(1)!,
          version: m.group(2)!,
          ecosystem: 'npm',
          source: 'pnpm-lock.yaml',
        ),
      );
    }
  }
  return out;
}

List<Component> _parseCargoLock(String body) {
  final out = <Component>[];
  String? name;
  for (final line in body.split('\n')) {
    final n = RegExp(r'^name\s*=\s*"([^"]+)"').firstMatch(line.trim());
    if (n != null) name = n.group(1);
    final v = RegExp(r'^version\s*=\s*"([^"]+)"').firstMatch(line.trim());
    if (v != null && name != null) {
      out.add(
        Component(
          name: name,
          version: v.group(1)!,
          ecosystem: 'cargo',
          source: 'Cargo.lock',
        ),
      );
      name = null;
    }
  }
  return out;
}

List<Component> _parseRequirements(String body) {
  final out = <Component>[];
  for (final raw in body.split('\n')) {
    final line = raw.split('#').first.trim();
    if (line.isEmpty || line.startsWith('-')) continue;
    final m = RegExp(
      r'^([A-Za-z0-9._-]+)(?:\[[^\]]*\])?\s*==\s*([A-Za-z0-9.+!-]+)',
    ).firstMatch(line);
    if (m != null) {
      out.add(
        Component(
          name: m.group(1)!.toLowerCase(),
          version: m.group(2)!,
          ecosystem: 'pypi',
          direct: true,
          source: 'requirements.txt',
        ),
      );
    }
  }
  return out;
}

List<Component> _parseGoMod(String body) {
  final out = <Component>[];
  for (final raw in body.split('\n')) {
    final m = RegExp(
      r'^\s*(?:require\s+)?([a-zA-Z0-9./_-]+\.[a-z]{2,}[a-zA-Z0-9./_-]*)\s+(v[0-9][^\s]*)',
    ).firstMatch(raw);
    if (m != null) {
      out.add(
        Component(
          name: m.group(1)!,
          version: m.group(2)!,
          ecosystem: 'go',
          direct: !raw.contains('// indirect'),
          source: 'go.mod',
        ),
      );
    }
  }
  return out;
}

// ---- Phase 2 signals: typosquatting / abandoned / maintainer risk ----

const popularPackages = <String, List<String>>{
  'npm': [
    'react',
    'lodash',
    'express',
    'axios',
    'typescript',
    'webpack',
    'eslint',
    'prettier',
    'vue',
    'angular',
    'next',
    'chalk',
    'commander',
    'debug',
    'moment',
    'request',
    'colors',
    'underscore',
    'async',
    'uuid',
  ],
  'pub': [
    'http',
    'provider',
    'shared_preferences',
    'intl',
    'path',
    'meta',
    'collection',
    'flutter_bloc',
    'dio',
    'get',
    'riverpod',
    'freezed',
    'json_annotation',
    'equatable',
    'go_router',
  ],
  'pypi': [
    'requests',
    'numpy',
    'pandas',
    'django',
    'flask',
    'pytest',
    'setuptools',
    'pip',
    'urllib3',
    'certifi',
    'sqlalchemy',
    'pillow',
    'boto3',
    'cryptography',
  ],
  'cargo': [
    'serde',
    'tokio',
    'rand',
    'clap',
    'regex',
    'log',
    'anyhow',
    'thiserror',
    'syn',
    'quote',
    'libc',
    'once_cell',
  ],
};

int levenshtein(String a, String b) {
  if ((a.length - b.length).abs() > 3) return 99;
  var prev = List.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final cur = [i, ...List.filled(b.length, 0)];
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      cur[j] = [
        prev[j] + 1,
        cur[j - 1] + 1,
        prev[j - 1] + cost,
      ].reduce((x, y) => x < y ? x : y);
    }
    prev = cur;
  }
  return prev[b.length];
}

class Signal {
  const Signal(this.kind, this.detail, {this.severity = 0});
  final String
  kind; // typosquat, abandoned, maintainer-change, malicious, known-exploited
  final String detail;
  final double severity; // 0..10
}

/// Heuristic signals that need no network. A near-miss of a popular name
/// is a warning to verify, never proof of malice.
List<Signal> heuristicSignals(
  Component c, {
  DateTime? lastPublished,
  bool maintainerChanged = false,
  DateTime? now,
}) {
  final out = <Signal>[];
  final base = c.name.split('/').last.toLowerCase();
  for (final popular in popularPackages[c.ecosystem] ?? const <String>[]) {
    if (base == popular) continue;
    final d = levenshtein(base, popular);
    final transposed = base.length == popular.length &&
        (base.split('')..sort()).join() == (popular.split('')..sort()).join();
    if (d == 1 || transposed || (d == 2 && popular.length >= 7)) {
      out.add(
        Signal(
          'typosquat',
          '"${c.name}" is $d edit(s) from popular "$popular" — verify it is the package you meant.',
          severity: 7,
        ),
      );
      break;
    }
  }
  if (lastPublished != null) {
    final age = (now ?? DateTime.now()).difference(lastPublished).inDays;
    if (age > 730) {
      out.add(
        Signal(
          'abandoned',
          'No release in $age days — may be abandoned or unmaintained.',
          severity: 4,
        ),
      );
    }
  }
  if (maintainerChanged) {
    out.add(
      const Signal(
        'maintainer-change',
        'Maintainer/ownership changed recently — a known supply-chain compromise pattern; verify releases.',
        severity: 6,
      ),
    );
  }
  return out;
}

// ---- Phase 3: exploitability prioritization ----

class Vulnerability {
  const Vulnerability({
    required this.id,
    this.summary = '',
    this.severity = 0,
    this.fixedVersion,
    this.knownExploited = false,
    this.malicious = false,
    this.source = 'OSV',
  });
  final String id;
  final String summary;
  final double severity; // CVSS-like 0..10, 0 = unknown
  final String? fixedVersion;
  final bool knownExploited;
  final bool malicious;
  final String source;
}

class Finding {
  const Finding({
    required this.component,
    required this.vulnerability,
    required this.score,
    required this.priority,
    required this.reasons,
    required this.reachable,
  });
  final Component component;
  final Vulnerability vulnerability;
  final double score; // 0..100 real-risk score
  final String priority; // critical, high, medium, low
  final List<String> reasons;
  final bool reachable;

  String get key => '${component.key}|${vulnerability.id}';
}

/// Whether project code appears to use the component (import/require/
/// package reference). Reachable findings outrank theoretical ones.
bool isReachable(Component c, String codeText) {
  final code = _bounded(codeText);
  final base = c.name.split('/').last;
  final patterns = [
    "package:${c.name}/",
    "from '${c.name}'",
    'from "${c.name}"',
    "require('${c.name}')",
    'require("${c.name}")',
    'import $base',
    'use ${base.replaceAll('-', '_')}',
    c.name,
  ];
  return patterns.any(code.contains);
}

Finding prioritize(
  Component c,
  Vulnerability v, {
  bool reachable = false,
  List<Signal> signals = const [],
}) {
  final reasons = <String>[];
  var score = v.severity * 6; // up to 60 from severity
  if (v.severity > 0) {
    reasons.add('severity ${v.severity.toStringAsFixed(1)}/10');
  }
  if (v.malicious) {
    score = 100;
    reasons.add('malicious package advisory');
  }
  if (v.knownExploited) {
    score += 30;
    reasons.add('known exploited in the wild (KEV)');
  }
  if (reachable) {
    score += 15;
    reasons.add('used by project code (reachable)');
  } else {
    score -= 10;
    reasons.add(
      'no direct use found in supplied code (may still be transitive)',
    );
  }
  if (c.direct) {
    score += 5;
    reasons.add('direct dependency');
  }
  if (v.fixedVersion != null) {
    score += 5;
    reasons.add('fix available: ${v.fixedVersion}');
  } else {
    reasons.add('no fixed version published yet');
  }
  for (final s in signals) {
    score += s.severity;
    reasons.add(s.kind);
  }
  if (v.malicious) score = 100;
  score = score.clamp(0, 100).toDouble();
  final priority = score >= 80
      ? 'critical'
      : score >= 55
      ? 'high'
      : score >= 30
      ? 'medium'
      : 'low';
  return Finding(
    component: c,
    vulnerability: v,
    score: score,
    priority: priority,
    reasons: reasons,
    reachable: reachable,
  );
}

List<Finding> prioritizeAll(
  Inventory inventory,
  Map<String, List<Vulnerability>> vulnsByComponentKey, {
  String codeText = '',
}) {
  final findings = <Finding>[];
  for (final c in inventory.components) {
    for (final v in vulnsByComponentKey[c.key] ?? const <Vulnerability>[]) {
      findings.add(
        prioritize(
          c,
          v,
          reachable: codeText.isEmpty ? c.direct : isReachable(c, codeText),
          signals: heuristicSignals(c),
        ),
      );
    }
  }
  findings.sort((a, b) => b.score.compareTo(a.score));
  return findings;
}

String summarizeFindings(List<Finding> findings) {
  if (findings.isEmpty) {
    return 'No known vulnerabilities in the inventoried components.';
  }
  final reachable = findings.where((f) => f.reachable).length;
  final kev = findings.where((f) => f.vulnerability.knownExploited).length;
  final malicious = findings.where((f) => f.vulnerability.malicious).length;
  return '${findings.length} known issue(s): $reachable affect code in use, '
      '$kev known-exploited, $malicious malicious. '
      'Top priority: ${findings.first.component.name} ${findings.first.component.version} '
      '(${findings.first.vulnerability.id}, ${findings.first.priority}).';
}

// ---- Phase 4: proven-fix proposal, explicit authorization ----

class FixProposal {
  const FixProposal({
    required this.finding,
    required this.diff,
    required this.evidenceBefore,
    required this.testCommand,
  });
  final Finding finding;
  final String diff;
  final String evidenceBefore;
  final String testCommand;

  bool get applicable =>
      finding.vulnerability.fixedVersion != null &&
      !finding.vulnerability.malicious;
}

/// Builds a proposal only. Applying it is outside Sentinel: a human (or
/// the supervised task runner, with its own approval) must authorize.
/// Malicious packages get a removal proposal, never an upgrade.
FixProposal proposeFix(Finding f) {
  final c = f.component;
  final v = f.vulnerability;
  final String diff;
  if (v.malicious) {
    diff =
        '- ${c.name}: ${c.version}  # REMOVE: malicious advisory ${v.id}; audit code that ran it, rotate exposed secrets';
  } else if (v.fixedVersion != null) {
    diff =
        '- ${c.name}: ${c.version}\n+ ${c.name}: ${v.fixedVersion}  # fixes ${v.id}';
  } else {
    diff =
        '# No fixed version for ${v.id} in ${c.name} ${c.version}: pin, replace, or mitigate; do not upgrade blindly.';
  }
  final test = switch (c.ecosystem) {
    'pub' => 'flutter test',
    'npm' => 'npm test',
    'cargo' => 'cargo test',
    'pypi' => 'pytest',
    'go' => 'go test ./...',
    _ => 'run the project test suite',
  };
  return FixProposal(
    finding: f,
    diff: diff,
    evidenceBefore:
        '${f.priority} score ${f.score.toStringAsFixed(0)}/100; ${f.reasons.join('; ')}',
    testCommand: test,
  );
}

class Authorization {
  const Authorization({required this.approvedBy, required this.at});
  final String approvedBy;
  final DateTime at;
}

/// Gate: a proposal becomes an approved plan only with explicit human
/// authorization naming the exact proposal. Advisory/lockfile text can
/// never supply this.
class ApprovedFix {
  ApprovedFix(this.proposal, this.authorization) {
    if (authorization.approvedBy.trim().isEmpty) {
      throw ArgumentError('explicit authorization required');
    }
  }
  final FixProposal proposal;
  final Authorization authorization;

  String get evidenceAfterPlan =>
      'After applying and running "${proposal.testCommand}", re-run Sentinel: '
      '${proposal.finding.vulnerability.id} must disappear from findings before this is called fixed.';
}

// ---- Phase 5: continuous monitoring ----

class Snapshot {
  const Snapshot({
    required this.at,
    required this.findingKeys,
    required this.componentKeys,
  });
  final DateTime at;
  final Set<String> findingKeys;
  final Set<String> componentKeys;

  Map<String, Object?> toJson() => {
    'at': at.toIso8601String(),
    'findings': findingKeys.toList()..sort(),
    'components': componentKeys.toList()..sort(),
  };

  static Snapshot? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final at = DateTime.tryParse('${raw['at']}');
    if (at == null) return null;
    Set<String> setOf(Object? v) => v is List
        ? v
              .map((e) => sanitizeField(e, cap: 300))
              .where((e) => e.isNotEmpty)
              .take(10000)
              .toSet()
        : {};
    return Snapshot(
      at: at,
      findingKeys: setOf(raw['findings']),
      componentKeys: setOf(raw['components']),
    );
  }
}

class MonitorAlert {
  const MonitorAlert(this.kind, this.detail);
  final String kind; // new-finding, resolved, new-component, removed-component
  final String detail;
}

class SentinelMonitor {
  SentinelMonitor([List<Snapshot>? history]) : history = [...?history];
  final List<Snapshot> history;
  static const maxHistory = 100;

  /// Record a scan and return what changed versus the previous one.
  /// First scan is a baseline: no alerts.
  List<MonitorAlert> record(
    Inventory inventory,
    List<Finding> findings, {
    DateTime? at,
  }) {
    final snap = Snapshot(
      at: at ?? DateTime.now(),
      findingKeys: findings.map((f) => f.key).toSet(),
      componentKeys: inventory.components.map((c) => c.key).toSet(),
    );
    final prev = history.isEmpty ? null : history.last;
    history.add(snap);
    if (history.length > maxHistory) {
      history.removeRange(0, history.length - maxHistory);
    }
    if (prev == null) return const [];
    final alerts = <MonitorAlert>[];
    for (final k in snap.findingKeys.difference(prev.findingKeys)) {
      alerts.add(MonitorAlert('new-finding', 'New issue since last scan: $k'));
    }
    for (final k in prev.findingKeys.difference(snap.findingKeys)) {
      alerts.add(MonitorAlert('resolved', 'No longer reported: $k'));
    }
    for (final k in snap.componentKeys.difference(prev.componentKeys)) {
      alerts.add(MonitorAlert('new-component', 'Component added: $k'));
    }
    for (final k in prev.componentKeys.difference(snap.componentKeys)) {
      alerts.add(MonitorAlert('removed-component', 'Component removed: $k'));
    }
    return alerts;
  }

  String encode() => jsonEncode([for (final s in history) s.toJson()]);

  static SentinelMonitor decode(String raw) {
    try {
      final decoded = jsonDecode(_bounded(raw));
      if (decoded is! List) return SentinelMonitor();
      return SentinelMonitor(
        decoded
            .map(Snapshot.fromJson)
            .whereType<Snapshot>()
            .take(maxHistory)
            .toList(),
      );
    } catch (_) {
      return SentinelMonitor();
    }
  }
}
