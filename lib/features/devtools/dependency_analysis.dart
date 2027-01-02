import 'dart:convert';

import '../sentinel/sentinel.dart';

/// Dependency analysis (backlog item 31): vulnerable, incompatible
/// or abandoned libraries, reported as dependency + risk + suggested
/// action.
///
/// This reuses Sentinel instead of duplicating it: inventory/SBOM
/// parsing ([parseManifest]), exploitability ranking ([prioritizeAll]),
/// typosquat/abandoned heuristics ([heuristicSignals]) and proven-fix
/// proposals ([proposeFix]) all come from `lib/features/sentinel/`.
/// What this module adds is the version-currency view Sentinel does
/// not have: pubspec constraints, `pub outdated` data (supplied as
/// text — running it is not in the sandbox allowlist, so nothing
/// here executes it), and whether a fixed version is even reachable
/// under the current constraint. Report only: upgrades are proposals
/// for the supervised patch flow, never applied here.

/// One package row from `pub outdated --json` output.
class OutdatedPackage {
  /// Creates an outdated-package row.
  const OutdatedPackage({
    required this.name,
    this.current,
    this.upgradable,
    this.resolvable,
    this.latest,
    this.kind = '',
  });

  /// Package name (sanitized).
  final String name;

  /// Currently locked version, when reported.
  final String? current;

  /// Newest version allowed by the current constraint.
  final String? upgradable;

  /// Newest version the solver can actually resolve.
  final String? resolvable;

  /// Newest published version, ignoring constraints.
  final String? latest;

  /// `direct`, `dev` or `transitive` as reported by pub.
  final String kind;
}

/// Parses `pub outdated --json` text. The text is untrusted data
/// (pasted or fetched): fields are sanitized/capped via Sentinel's
/// [sanitizeField], malformed input yields an empty list.
List<OutdatedPackage> parsePubOutdatedJson(String text) {
  try {
    final decoded = jsonDecode(
      text.length > maxManifestChars
          ? text.substring(0, maxManifestChars)
          : text,
    );
    if (decoded is! Map) return const [];
    final packages = decoded['packages'];
    if (packages is! List) return const [];
    final out = <OutdatedPackage>[];
    for (final raw in packages) {
      if (raw is! Map) continue;
      final name = sanitizeField(raw['package'], cap: 128);
      if (name.isEmpty) continue;
      String? versionOf(Object? v) {
        if (v is Map) {
          final s = sanitizeField(v['version'], cap: 64);
          return s.isEmpty ? null : s;
        }
        final s = sanitizeField(v, cap: 64);
        return s.isEmpty ? null : s;
      }

      out.add(
        OutdatedPackage(
          name: name,
          current: versionOf(raw['current']),
          upgradable: versionOf(raw['upgradable']),
          resolvable: versionOf(raw['resolvable']),
          latest: versionOf(raw['latest']),
          kind: sanitizeField(raw['kind'], cap: 32),
        ),
      );
      if (out.length >= maxComponents) break;
    }
    return out;
  } catch (_) {
    return const [];
  }
}

/// Direct dependency constraints from a `pubspec.yaml`, e.g.
/// `http: ^1.2.0`. Only simple one-line constraints are read; SDK/path
/// dependencies are recorded with an empty constraint.
Map<String, String> parsePubspecConstraints(String pubspecYaml) {
  final out = <String, String>{};
  var inDeps = false;
  for (final raw in pubspecYaml.split('\n')) {
    if (RegExp(r'^(dependencies|dev_dependencies):\s*$').hasMatch(raw)) {
      inDeps = true;
      continue;
    }
    if (inDeps && RegExp(r'^\S').hasMatch(raw)) inDeps = false;
    if (!inDeps) continue;
    final m = RegExp(r'^  ([a-zA-Z0-9_]+):\s*(.*)$').firstMatch(raw);
    if (m == null) continue;
    var constraint = m.group(2)!.trim();
    if (constraint.startsWith('"') && constraint.endsWith('"') ||
        constraint.startsWith("'") && constraint.endsWith("'")) {
      constraint = constraint.substring(1, constraint.length - 1);
    }
    out[m.group(1)!] = sanitizeField(constraint, cap: 64);
    if (out.length >= maxComponents) break;
  }
  return out;
}

/// Compares two dotted versions numerically; returns negative when
/// [a] is older. Pre-release/build suffixes are ignored for ordering
/// (good enough for currency reporting, not for solving).
int compareVersions(String a, String b) {
  List<int> parts(String v) => v
      .split(RegExp(r'[-+]'))
      .first
      .split('.')
      .map((p) => int.tryParse(p.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
      .toList();
  final pa = parts(a);
  final pb = parts(b);
  for (var i = 0; i < 3; i++) {
    final x = i < pa.length ? pa[i] : 0;
    final y = i < pb.length ? pb[i] : 0;
    if (x != y) return x.compareTo(y);
  }
  return 0;
}

/// Whether [version] satisfies a simple pub constraint: caret
/// (`^1.2.3`), exact, or a `>=a <b` range. Unknown constraint shapes
/// return null (unknown) instead of guessing.
bool? constraintAllows(String constraint, String version) {
  final c = constraint.trim();
  if (c.isEmpty || c == 'any') return c == 'any' ? true : null;
  if (c.startsWith('^')) {
    final base = c.substring(1).trim();
    if (compareVersions(version, base) < 0) return false;
    final major = int.tryParse(base.split('.').first) ?? 0;
    final vMajor = int.tryParse(version.split('.').first) ?? 0;
    if (major > 0) return vMajor == major;
    // Caret on 0.x pins the minor.
    final minor = base.split('.').length > 1
        ? int.tryParse(base.split('.')[1]) ?? 0
        : 0;
    final vMinor = version.split('.').length > 1
        ? int.tryParse(version.split('.')[1]) ?? 0
        : 0;
    return vMajor == 0 && vMinor == minor;
  }
  final range = RegExp(r'^>=\s*(\S+)\s+<\s*(\S+)$').firstMatch(c);
  if (range != null) {
    return compareVersions(version, range.group(1)!) >= 0 &&
        compareVersions(version, range.group(2)!) < 0;
  }
  if (RegExp(r'^[0-9]').hasMatch(c)) return compareVersions(version, c) == 0;
  return null;
}

/// Risk category for one dependency row.
enum DependencyRisk {
  /// Known vulnerability (Sentinel finding) — act first.
  vulnerable,

  /// A fix/upgrade exists but the current constraint or solver
  /// cannot reach it: incompatible until constraints change.
  incompatible,

  /// Behind the latest release (major versions weigh more).
  outdated,

  /// Heuristic signal: possibly abandoned or a typosquat.
  suspicious,

  /// No risk found with the data supplied.
  ok,
}

/// One row of the dependency report: dependency, risk, action.
class DependencyReportEntry {
  /// Creates a report entry.
  const DependencyReportEntry({
    required this.name,
    required this.currentVersion,
    required this.risk,
    required this.detail,
    required this.suggestedAction,
    this.direct = false,
  });

  /// Package name.
  final String name;

  /// Locked/current version.
  final String currentVersion;

  /// Highest risk category found for this dependency.
  final DependencyRisk risk;

  /// Evidence: finding, versions, constraint, signal.
  final String detail;

  /// Suggested action. A proposal for human/supervised application,
  /// never executed by this module.
  final String suggestedAction;

  /// True for direct dependencies (the ones the user controls).
  final bool direct;
}

/// Full dependency report over an inventory.
class DependencyReport {
  /// Creates a dependency report.
  const DependencyReport(this.entries, this.summary);

  /// Entries, riskiest first.
  final List<DependencyReportEntry> entries;

  /// One-paragraph summary naming the top action.
  final String summary;
}

/// Builds the dependency report from a Sentinel [Inventory], optional
/// Sentinel vulnerability data, optional `pub outdated` rows and
/// optional pubspec constraints. All inputs are data; nothing is
/// executed, fetched or modified.
DependencyReport analyzeDependencies({
  required Inventory inventory,
  Map<String, List<Vulnerability>> vulnerabilities = const {},
  List<OutdatedPackage> outdated = const [],
  Map<String, String> constraints = const {},
  String codeText = '',
  Map<String, DateTime> lastPublished = const {},
  DateTime? now,
}) {
  final findings = prioritizeAll(
    inventory,
    vulnerabilities,
    codeText: codeText,
  );
  final findingByName = <String, Finding>{};
  for (final f in findings) {
    findingByName.putIfAbsent(f.component.name, () => f);
  }
  final outdatedByName = {for (final o in outdated) o.name: o};

  final entries = <DependencyReportEntry>[];
  final seen = <String>{};
  for (final component in inventory.components) {
    if (!seen.add(component.name)) continue;
    final finding = findingByName[component.name];
    final out = outdatedByName[component.name];
    final constraint = constraints[component.name];
    final signals = heuristicSignals(
      component,
      lastPublished: lastPublished[component.name],
      now: now,
    );

    if (finding != null) {
      final fix = proposeFix(finding);
      final fixed = finding.vulnerability.fixedVersion;
      final reachable = fixed == null || constraint == null
          ? null
          : constraintAllows(constraint, fixed);
      entries.add(
        DependencyReportEntry(
          name: component.name,
          currentVersion: component.version,
          risk: DependencyRisk.vulnerable,
          direct: component.direct,
          detail:
              '${finding.vulnerability.id} (${finding.priority}, '
              'score ${finding.score.toStringAsFixed(0)}/100): '
              '${finding.reasons.join('; ')}'
              '${reachable == false ? '; fixed version $fixed is outside constraint "$constraint"' : ''}',
          suggestedAction: reachable == false
              ? 'Widen the constraint for ${component.name} to allow '
                    '$fixed, then apply the proven-fix proposal under '
                    'supervision:\n${fix.diff}\nVerify with: '
                    '${fix.testCommand}'
              : 'Apply the proven-fix proposal under supervision '
                    '(diff approval + tests):\n${fix.diff}\nVerify '
                    'with: ${fix.testCommand}',
        ),
      );
      continue;
    }

    if (out != null &&
        out.latest != null &&
        compareVersions(component.version, out.latest!) < 0) {
      final resolvable = out.resolvable;
      final blocked =
          resolvable != null && compareVersions(resolvable, out.latest!) < 0;
      final majorBehind =
          (int.tryParse(out.latest!.split('.').first) ?? 0) >
          (int.tryParse(component.version.split('.').first) ?? 0);
      entries.add(
        DependencyReportEntry(
          name: component.name,
          currentVersion: component.version,
          risk: blocked ? DependencyRisk.incompatible : DependencyRisk.outdated,
          direct: component.direct,
          detail:
              'current ${component.version}, latest ${out.latest}'
              '${resolvable == null ? '' : ', resolvable $resolvable'}'
              '${constraint == null ? '' : ', constraint "$constraint"'}'
              '${majorBehind ? '; major version behind' : ''}',
          suggestedAction: blocked
              ? 'Incompatible: the solver cannot reach ${out.latest} '
                    'under current constraints. Review which constraint '
                    'blocks it before forcing an upgrade.'
              : 'Upgrade to ${resolvable ?? out.latest} in a supervised '
                    'patch and run the full test suite'
                    '${majorBehind ? '; read the changelog first (major)' : ''}.',
        ),
      );
      continue;
    }

    if (signals.isNotEmpty) {
      entries.add(
        DependencyReportEntry(
          name: component.name,
          currentVersion: component.version,
          risk: DependencyRisk.suspicious,
          direct: component.direct,
          detail: signals.map((s) => '${s.kind}: ${s.detail}').join('; '),
          suggestedAction:
              'Verify this package is the intended, maintained one; '
              'consider replacing it if the signal confirms.',
        ),
      );
      continue;
    }

    entries.add(
      DependencyReportEntry(
        name: component.name,
        currentVersion: component.version,
        risk: DependencyRisk.ok,
        direct: component.direct,
        detail:
            'no vulnerability, currency or heuristic risk in the '
            'data supplied',
        suggestedAction: 'none',
      ),
    );
  }

  const order = {
    DependencyRisk.vulnerable: 0,
    DependencyRisk.incompatible: 1,
    DependencyRisk.suspicious: 2,
    DependencyRisk.outdated: 3,
    DependencyRisk.ok: 4,
  };
  entries.sort((a, b) {
    final byRisk = order[a.risk]!.compareTo(order[b.risk]!);
    if (byRisk != 0) return byRisk;
    if (a.direct != b.direct) return a.direct ? -1 : 1;
    return a.name.compareTo(b.name);
  });

  final risky = entries.where((e) => e.risk != DependencyRisk.ok).toList();
  final summary = entries.isEmpty
      ? 'No dependencies inventoried (empty or unrecognized manifest).'
      : risky.isEmpty
      ? '${entries.length} dependencies checked; no risk found in the '
            'data supplied.'
      : '${entries.length} dependencies checked; ${risky.length} need '
            'attention. First: ${risky.first.name} '
            '${risky.first.currentVersion} (${risky.first.risk.name}).';
  return DependencyReport(entries, summary);
}
