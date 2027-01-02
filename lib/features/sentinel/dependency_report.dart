import 'dart:convert';

import 'sentinel.dart';

/// Backlog #31: dependency analysis report.
///
/// This does NOT re-implement Sentinel: inventory, vulnerability
/// prioritization, typosquat/abandoned heuristics and fix proposals all
/// come from sentinel.dart / threat_intel.dart. What was missing was the
/// outdated/incompatible dimension (`pub outdated`) and one report that
/// lists, per dependency, the risk and the suggested action.
///
/// Honesty rules: a dependency with no outdated data and no advisory
/// check is reported as `unknown`, never as "up to date" or "safe".
/// Nothing here installs, upgrades or edits anything; actions are
/// suggestions for a human (or the supervised task runner) to approve.

/// One row of `pub outdated --json` (also accepted: a plain JSON list of
/// `{package|name, current, upgradable, resolvable, latest}` objects with
/// string or `{version: ...}` values, so other ecosystems can feed the
/// same report).
class OutdatedInfo {
  const OutdatedInfo({
    required this.name,
    this.current,
    this.upgradable,
    this.resolvable,
    this.latest,
    this.kind = '',
  });
  final String name;
  final String? current;

  /// Newest version allowed by the current constraints.
  final String? upgradable;

  /// Newest version the solver can actually pick (constraints of the
  /// whole graph). Below [latest] means something pins this package.
  final String? resolvable;

  /// Newest published version, constraints ignored.
  final String? latest;
  final String kind; // direct, dev, transitive (pub outdated)
}

/// `pub outdated` rows with explicit completeness: malformed,
/// truncated, capped or dropped input is incomplete/unknown, never
/// "everything up to date".
class OutdatedResult with ScanCompleteness {
  const OutdatedResult(this.rows, [this.issues = const []]);
  final List<OutdatedInfo> rows;
  @override
  final List<ScanIssue> issues;
}

/// Parses `pub outdated --json` output with completeness. Malformed/
/// untrusted input yields no rows plus issues, never a crash and
/// never a silent empty (= up-to-date) result; names/versions are
/// sanitized and capped like every other Sentinel input.
OutdatedResult parsePubOutdatedDetailed(String text) {
  final issues = <ScanIssue>[
    if (text.length > maxManifestChars)
      const ScanIssue(
        'truncated-input',
        'pub outdated output exceeded $maxManifestChars chars and '
            'was truncated; freshness data is incomplete',
      ),
  ];
  final body = text.length > maxManifestChars
      ? text.substring(0, maxManifestChars)
      : text;
  Object? decoded;
  try {
    decoded = jsonDecode(body);
  } catch (_) {
    return OutdatedResult(const [], [
      ...issues,
      const ScanIssue(
        'malformed-outdated',
        'pub outdated output was not valid JSON (malformed or '
            'truncated); freshness is unknown',
      ),
    ]);
  }
  final rows = decoded is Map ? decoded['packages'] : decoded;
  if (rows is! List) {
    return OutdatedResult(const [], [
      ...issues,
      const ScanIssue(
        'malformed-outdated',
        'pub outdated output had no packages list; freshness is unknown',
      ),
    ]);
  }
  if (rows.length > maxComponents) {
    issues.add(
      ScanIssue(
        'component-cap',
        'pub outdated listed ${rows.length} packages; only the first '
            '$maxComponents were read',
      ),
    );
  }
  String? versionOf(Object? v) {
    final raw = v is Map ? v['version'] : v;
    final s = sanitizeField(raw, cap: 64);
    return s.isEmpty ? null : s;
  }

  final out = <OutdatedInfo>[];
  var dropped = 0;
  for (final row in rows.take(maxComponents)) {
    if (row is! Map) {
      dropped++;
      continue;
    }
    final name = sanitizeField(row['package'] ?? row['name']);
    if (name.isEmpty) {
      dropped++;
      continue;
    }
    out.add(
      OutdatedInfo(
        name: name,
        current: versionOf(row['current']),
        upgradable: versionOf(row['upgradable']),
        resolvable: versionOf(row['resolvable']),
        latest: versionOf(row['latest']),
        kind: sanitizeField(row['kind'], cap: 32),
      ),
    );
  }
  if (dropped > 0) {
    issues.add(
      ScanIssue(
        'dropped-entries',
        '$dropped pub outdated row(s) had no package name and were '
            'omitted; freshness data is incomplete',
      ),
    );
  }
  return OutdatedResult(out, issues);
}

/// Data-only view of [parsePubOutdatedDetailed] for callers that do
/// not render a verdict.
List<OutdatedInfo> parsePubOutdated(String text) =>
    text.trim().isEmpty ? const [] : parsePubOutdatedDetailed(text).rows;

/// Numeric version comparison (semver-ish): compares dot-separated
/// numeric parts, ignores pre-release/build suffixes for ordering but
/// treats a pre-release as older than the same release. Returns
/// negative/zero/positive like [Comparable.compareTo]. Unparseable
/// versions compare by string so the result is always deterministic.
int compareVersions(String a, String b) {
  List<int>? parts(String v) {
    final core = v.trim().replaceFirst(RegExp(r'^[v=^~<> ]+'), '');
    final nums = <int>[];
    for (final p in core.split(RegExp(r'[.+-]'))) {
      final n = int.tryParse(p);
      if (n == null) break; // pre-release/build suffix: stop, handled below
      nums.add(n);
      if (nums.length >= 4) break;
    }
    return nums.isEmpty ? null : nums;
  }

  final pa = parts(a), pb = parts(b);
  if (pa == null || pb == null) return a.compareTo(b);
  for (var i = 0; i < 4; i++) {
    final x = i < pa.length ? pa[i] : 0;
    final y = i < pb.length ? pb[i] : 0;
    if (x != y) return x.compareTo(y);
  }
  final preA = a.contains('-'), preB = b.contains('-');
  if (preA != preB) return preA ? -1 : 1;
  return 0;
}

int _major(String v) {
  final m = RegExp(r'(\d+)').firstMatch(v);
  return m == null ? 0 : int.parse(m.group(1)!);
}

enum DependencyRisk {
  malicious,
  vulnerable,
  incompatible,
  outdatedMajor,
  abandoned,
  typosquat,
  outdated,
  upToDate,
  unknown,
}

class DependencyReportEntry {
  const DependencyReportEntry({
    required this.component,
    required this.risk,
    required this.action,
    required this.reasons,
    this.outdated,
    this.findings = const [],
  });
  final Component component;
  final DependencyRisk risk;

  /// Suggested action for a human to approve; never applied here.
  final String action;
  final List<String> reasons;
  final OutdatedInfo? outdated;
  final List<Finding> findings;

  String get line =>
      '${component.name} ${component.version} — ${risk.name}: $action';
}

class DependencyReport with ScanCompleteness {
  const DependencyReport(
    this.entries, {
    required this.checkedOnline,
    this.issues = const [],
  });
  final List<DependencyReportEntry> entries;

  /// Every incompleteness behind this report (manifest parse,
  /// threat intel, outdated data). Non-empty = INCOMPLETE/UNKNOWN:
  /// no entry may claim upToDate and the summary says so.
  @override
  final List<ScanIssue> issues;

  /// False when no advisory/outdated source was consulted: entries then
  /// rest on local heuristics only and must not read as "all safe".
  final bool checkedOnline;

  int countOf(DependencyRisk r) => entries.where((e) => e.risk == r).length;

  String get summary {
    if (entries.isEmpty) {
      return isComplete
          ? 'No dependencies inventoried.'
          : '$incompleteBanner No dependencies could be inventoried, '
                'which is unknown — not a clean result.';
    }
    final parts = [
      for (final r in DependencyRisk.values)
        if (countOf(r) > 0) '${r.name}=${countOf(r)}',
    ];
    final basis = checkedOnline
        ? 'advisory/outdated data consulted'
        : 'local heuristics only — vulnerabilities and freshness NOT checked';
    final banner = isComplete ? '' : '$incompleteBanner ';
    return '$banner${entries.length} dependencies '
        '(${parts.join(', ')}); $basis.';
  }
}

/// Builds the #31 report from Sentinel's own outputs: [inventory] from
/// parseManifest, [findings] from prioritizeAll, plus optional
/// [outdated] rows and last-published dates for the abandoned heuristic.
DependencyReport buildDependencyReport(
  Inventory inventory, {
  List<Finding> findings = const [],
  List<OutdatedInfo> outdated = const [],
  Map<String, DateTime> lastPublished = const {},
  bool advisoryChecked = false,
  DateTime? now,

  /// Incompleteness from threat-intel/outdated lookups. Merged with
  /// [Inventory.issues]; when non-empty the report is
  /// INCOMPLETE/UNKNOWN and no entry is upToDate.
  List<ScanIssue> scanIssues = const [],
}) {
  final issues = [...inventory.issues, ...scanIssues];
  final outdatedByName = {for (final o in outdated) o.name: o};
  final findingsByKey = <String, List<Finding>>{};
  for (final f in findings) {
    findingsByKey.putIfAbsent(f.component.key, () => []).add(f);
  }
  final entries = <DependencyReportEntry>[];
  for (final c in inventory.components) {
    final o = outdatedByName[c.name];
    final own = findingsByKey[c.key] ?? const <Finding>[];
    final signals = heuristicSignals(
      c,
      lastPublished: lastPublished[c.name],
      now: now,
    );
    final reasons = <String>[
      for (final f in own)
        '${f.vulnerability.id} (${f.priority}, ${f.score.toStringAsFixed(0)}/100)',
      for (final s in signals) s.detail,
    ];
    final current = o?.current ?? c.version;

    DependencyRisk risk;
    String action;
    if (own.any((f) => f.vulnerability.malicious)) {
      risk = DependencyRisk.malicious;
      action =
          'REMOVE ${c.name} now, audit code that ran it and rotate exposed secrets; do not upgrade a malicious package.';
    } else if (own.isNotEmpty) {
      final top = own.first;
      risk = DependencyRisk.vulnerable;
      action = top.vulnerability.fixedVersion != null
          ? 'Upgrade ${c.name} ${c.version} -> ${top.vulnerability.fixedVersion} (fixes ${top.vulnerability.id}), then re-scan and run tests.'
          : 'No fixed version for ${top.vulnerability.id} in ${c.name} ${c.version}: pin, replace or mitigate; do not upgrade blindly.';
    } else if (o != null &&
        o.resolvable != null &&
        o.latest != null &&
        compareVersions(o.resolvable!, o.latest!) < 0 &&
        compareVersions(current, o.latest!) < 0) {
      // The solver cannot reach latest: another constraint in the graph
      // pins this package — the incompatible case.
      risk = DependencyRisk.incompatible;
      action =
          'Incompatible constraints: latest is ${o.latest} but only ${o.resolvable} is resolvable; find and relax the pinning constraint before upgrading ${c.name}.';
      reasons.add(
        'current=$current resolvable=${o.resolvable} latest=${o.latest}',
      );
    } else if (o?.latest != null &&
        compareVersions(current, o!.latest!) < 0 &&
        _major(o.latest!) > _major(current)) {
      risk = DependencyRisk.outdatedMajor;
      action =
          'Major upgrade available: ${c.name} $current -> ${o.latest}; review the changelog for breaking changes and upgrade deliberately, with tests.';
      reasons.add('current=$current latest=${o.latest}');
    } else if (signals.any((s) => s.kind == 'abandoned')) {
      risk = DependencyRisk.abandoned;
      action =
          'Possibly abandoned: evaluate a maintained replacement for ${c.name} before it becomes a security liability.';
    } else if (signals.any((s) => s.kind == 'typosquat')) {
      risk = DependencyRisk.typosquat;
      action =
          'Verify ${c.name} is really the package you meant (near-miss of a popular name) before trusting it.';
    } else if (o != null &&
        ((o.upgradable != null &&
                compareVersions(current, o.upgradable!) < 0) ||
            (o.latest != null && compareVersions(current, o.latest!) < 0))) {
      final target = o.upgradable ?? o.latest!;
      risk = DependencyRisk.outdated;
      action =
          'Upgrade ${c.name} $current -> $target within current constraints, then run tests.';
      reasons.add('current=$current upgradable=$target latest=${o.latest}');
    } else if ((o != null || advisoryChecked) && issues.isEmpty) {
      risk = DependencyRisk.upToDate;
      action = advisoryChecked
          ? 'No action: no advisory and no newer version reported for ${c.name} $current.'
          : 'No newer version reported for ${c.name} $current (advisories not checked).';
    } else if (o != null || advisoryChecked) {
      // Data was consulted but the scan is incomplete: claiming
      // upToDate would launder unknown into clean.
      risk = DependencyRisk.unknown;
      action =
          'Unknown: the scan was incomplete, so ${c.name} $current '
          'cannot be called up to date or advisory-free. Re-run with '
          'a complete manifest and reachable threat intel.';
    } else {
      risk = DependencyRisk.unknown;
      action =
          'Not checked: run the vulnerability check and paste `pub outdated --json` to assess ${c.name} $current.';
    }
    entries.add(
      DependencyReportEntry(
        component: c,
        risk: risk,
        action: action,
        reasons: reasons,
        outdated: o,
        findings: own,
      ),
    );
  }
  entries.sort((a, b) {
    final byRisk = a.risk.index.compareTo(b.risk.index);
    return byRisk != 0 ? byRisk : a.component.name.compareTo(b.component.name);
  });
  return DependencyReport(
    entries,
    checkedOnline: advisoryChecked || outdated.isNotEmpty,
    issues: issues,
  );
}
