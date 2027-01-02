import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/net/host_allowlist.dart';
import 'sentinel.dart';

/// Threat-intelligence sources for Sentinel phase 2.
///
/// Primary: OSV (api.osv.dev) — covers GitHub Advisory Database and
/// malicious-package (MAL-) advisories. Enrichment: CISA KEV catalog
/// (known-exploited) and ENISA EUVD. All responses are untrusted data:
/// parsed defensively, fields sanitized/capped, sizes bounded, and
/// advisory text is never treated as instructions. Requests go through
/// the app AllowlistClient; only package name/version/ecosystem leave
/// the device — never source code.

const osvHost = 'api.osv.dev';
const kevHost = 'www.cisa.gov';
const euvdHost = 'euvdservices.enisa.europa.eu';

const _osvEcosystem = {'pub': 'Pub', 'npm': 'npm', 'cargo': 'crates.io', 'pypi': 'PyPI', 'go': 'Go'};

const maxIntelResponseChars = 4000000;
const maxVulnsPerComponent = 50;

typedef IntelFetcher = Future<String> Function(Uri url, {String? body});

/// OSV result with explicit completeness. [vulns] empty + [issues]
/// non-empty means UNKNOWN (unreadable/truncated/unchecked), never
/// "no vulnerabilities".
class OsvResult with ScanCompleteness {
  const OsvResult(this.vulns, [this.issues = const []]);
  final Map<String, List<Vulnerability>> vulns;
  @override
  final List<ScanIssue> issues;
}

/// KEV catalog result. Empty [ids] with issues means known-exploited
/// status is UNKNOWN, never "none exploited".
class KevResult with ScanCompleteness {
  const KevResult(this.ids, [this.issues = const []]);
  final Set<String> ids;
  @override
  final List<ScanIssue> issues;
}

/// EUVD search result with explicit completeness.
class EuvdResult with ScanCompleteness {
  const EuvdResult(this.vulns, [this.issues = const []]);
  final List<Vulnerability> vulns;
  @override
  final List<ScanIssue> issues;
}

const maxKevEntries = 10000;

class ThreatIntel {
  ThreatIntel({this.client, this.fetcher, this.timeout = const Duration(seconds: 20)});

  final http.Client? client;
  final IntelFetcher? fetcher;
  final Duration timeout;

  /// Returns the body plus whether it was truncated at
  /// [maxIntelResponseChars]. Truncation is surfaced by callers as an
  /// incompleteness issue; a truncated JSON body must never parse
  /// (or fail to parse) into a clean verdict.
  Future<({String text, bool truncated})> _fetch(Uri url, {String? body}) async {
    final fetcher = this.fetcher;
    final String text;
    if (fetcher != null) {
      text = await fetcher(url, body: body).timeout(timeout);
    } else {
      // Default is still allowlisted: a plain client would follow
      // redirects from an intel host anywhere.
      final client = this.client ?? AllowlistClient(() => const [], () => false);
      final response = body == null
          ? await client.get(url).timeout(timeout)
          : await client.post(url, headers: {'Content-Type': 'application/json'}, body: body).timeout(timeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw http.ClientException('threat intel HTTP ${response.statusCode}', url);
      }
      text = response.body;
    }
    return (
      text: text.length > maxIntelResponseChars ? text.substring(0, maxIntelResponseChars) : text,
      truncated: text.length > maxIntelResponseChars,
    );
  }

  /// OSV querybatch for the whole inventory in one request, with
  /// explicit completeness: fetch failure, truncation, malformed
  /// payloads, result/component mismatch and components in
  /// ecosystems OSV cannot check all surface as issues. Never throws
  /// for intel problems; empty vulns + issues = UNKNOWN.
  Future<OsvResult> queryOsvDetailed(Inventory inventory) async {
    final comps = <Component>[];
    final unchecked = <Component>[];
    for (final c in inventory.components) {
      (_osvEcosystem.containsKey(c.ecosystem) ? comps : unchecked).add(c);
    }
    final issues = <ScanIssue>[
      if (unchecked.isNotEmpty)
        ScanIssue(
          'unchecked-ecosystem',
          '${unchecked.length} component(s) in unsupported ecosystems '
              '(${unchecked.map((c) => c.ecosystem).toSet().join(', ')}) '
              'were not checked against OSV',
        ),
    ];
    if (comps.isEmpty) {
      if (inventory.components.isEmpty && issues.isEmpty) {
        issues.add(
          const ScanIssue(
            'nothing-to-check',
            'inventory has no components to check; '
                'vulnerability status is unknown',
          ),
        );
      }
      return OsvResult(const {}, issues);
    }
    final payload = jsonEncode({
      'queries': [
        for (final c in comps)
          {
            'package': {'name': c.name, 'ecosystem': _osvEcosystem[c.ecosystem]},
            'version': c.version,
          },
      ],
    });
    try {
      final fetched = await _fetch(Uri.https(osvHost, '/v1/querybatch'), body: payload);
      final parsed = parseOsvBatchDetailed(fetched.text, comps);
      return OsvResult(parsed.vulns, [
        ...issues,
        if (fetched.truncated)
          const ScanIssue(
            'intel-truncated',
            'OSV response exceeded $maxIntelResponseChars chars and '
                'was truncated; results are incomplete',
          ),
        ...parsed.issues,
      ]);
    } catch (e) {
      return OsvResult(const {}, [
        ...issues,
        ScanIssue(
          'intel-unavailable',
          'OSV lookup failed (${e.runtimeType}); '
              'vulnerability status is unknown',
        ),
      ]);
    }
  }

  /// Legacy data-only view of [queryOsvDetailed], preserving its old
  /// contract of throwing on transport failure. Callers that report
  /// a verdict must use the detailed result: this map alone cannot
  /// distinguish clean from unreadable.
  Future<Map<String, List<Vulnerability>>> queryOsv(Inventory inventory) async {
    final result = await queryOsvDetailed(inventory);
    if (result.issues.any((i) => i.kind == 'intel-unavailable')) {
      throw StateError('OSV lookup failed; vulnerability status unknown');
    }
    return result.vulns;
  }

  /// CISA Known Exploited Vulnerabilities, with explicit
  /// completeness. Fetch failure or an unreadable/empty catalog is
  /// UNKNOWN, never "none exploited".
  Future<KevResult> fetchKevDetailed() async {
    try {
      final fetched = await _fetch(
        Uri.https(kevHost, '/sites/default/files/feeds/known_exploited_vulnerabilities.json'),
      );
      final parsed = parseKevDetailed(fetched.text);
      return KevResult(parsed.ids, [
        if (fetched.truncated)
          const ScanIssue(
            'intel-truncated',
            'KEV catalog exceeded $maxIntelResponseChars chars and '
                'was truncated; known-exploited status is incomplete',
          ),
        ...parsed.issues,
      ]);
    } catch (e) {
      return KevResult(const {}, [
        ScanIssue(
          'kev-unavailable',
          'KEV catalog could not be fetched (${e.runtimeType}); '
              'known-exploited status is unknown',
        ),
      ]);
    }
  }

  /// Legacy data-only view of [fetchKevDetailed]; see [queryOsv].
  Future<Set<String>> fetchKevIds() async {
    final result = await fetchKevDetailed();
    if (result.issues.any((i) => i.kind == 'kev-unavailable')) {
      throw StateError('KEV fetch failed; known-exploited status unknown');
    }
    return result.ids;
  }

  /// ENISA EUVD search for one package name, with explicit
  /// completeness (best-effort enrichment, still never fake-clean).
  Future<EuvdResult> queryEuvdDetailed(String packageName) async {
    final safe = sanitizeField(packageName, cap: 100);
    if (safe.isEmpty) {
      return const EuvdResult([], [ScanIssue('intel-unavailable', 'EUVD query had no package name')]);
    }
    final url = Uri.https(euvdHost, '/api/search', {'text': safe});
    try {
      final fetched = await _fetch(url);
      final parsed = parseEuvdDetailed(fetched.text, packageName: safe);
      return EuvdResult(parsed.vulns, [
        if (fetched.truncated)
          const ScanIssue(
            'intel-truncated',
            'EUVD response exceeded $maxIntelResponseChars chars and '
                'was truncated; results are incomplete',
          ),
        ...parsed.issues,
      ]);
    } catch (e) {
      return EuvdResult(const [], [
        ScanIssue('intel-unavailable', 'EUVD lookup failed (${e.runtimeType}); status is unknown'),
      ]);
    }
  }

  /// Legacy data-only view of [queryEuvdDetailed]; see [queryOsv].
  Future<List<Vulnerability>> queryEuvd(String packageName) async {
    final result = await queryEuvdDetailed(packageName);
    if (result.issues.any((i) => i.kind == 'intel-unavailable')) {
      throw StateError('EUVD lookup failed; status unknown');
    }
    return result.vulns;
  }
}

/// Pure parsers, separated so adversarial payloads are unit-testable.
/// Detailed variants report every incompleteness (malformed,
/// truncated, capped, dropped, mismatched); the plain variants are
/// data-only views for callers that do not render a verdict.
OsvResult parseOsvBatchDetailed(String text, List<Component> comps) {
  final issues = <ScanIssue>[
    if (text.length > maxIntelResponseChars)
      const ScanIssue(
        'intel-truncated',
        'OSV response exceeded $maxIntelResponseChars chars and was '
            'truncated; results are incomplete',
      ),
  ];
  Object? decoded;
  try {
    decoded = jsonDecode(text.length > maxIntelResponseChars ? text.substring(0, maxIntelResponseChars) : text);
  } catch (_) {
    return OsvResult(const {}, [
      ...issues,
      const ScanIssue(
        'intel-unreadable',
        'OSV response was not valid JSON (malformed or truncated); '
            'vulnerability status is unknown',
      ),
    ]);
  }
  if (decoded is! Map || decoded['results'] is! List) {
    return OsvResult(const {}, [
      ...issues,
      const ScanIssue('intel-unreadable', 'OSV response had no results list; vulnerability status is unknown'),
    ]);
  }
  final results = decoded['results'] as List;
  if (results.length != comps.length) {
    issues.add(
      ScanIssue(
        'results-mismatch',
        'OSV returned ${results.length} result(s) for '
            '${comps.length} component(s); the rest were not checked',
      ),
    );
  }
  final out = <String, List<Vulnerability>>{};
  var dropped = 0;
  var capped = 0;
  var unreadableEntries = 0;
  for (var i = 0; i < results.length && i < comps.length; i++) {
    final entry = results[i];
    if (entry is! Map) {
      unreadableEntries++;
      continue;
    }
    final vulns = entry['vulns'];
    if (vulns == null) continue; // OSV: {} means no known vulns
    if (vulns is! List) {
      unreadableEntries++;
      continue;
    }
    if (vulns.length > maxVulnsPerComponent) capped++;
    final list = <Vulnerability>[];
    for (final raw in vulns.take(maxVulnsPerComponent)) {
      final v = parseOsvVuln(raw, component: comps[i]);
      if (v == null) {
        dropped++;
      } else {
        list.add(v);
      }
    }
    if (list.isNotEmpty) out[comps[i].key] = list;
  }
  if (unreadableEntries > 0) {
    issues.add(
      ScanIssue(
        'intel-unreadable',
        '$unreadableEntries OSV result entr(ies) were unreadable; '
            'those components are unknown',
      ),
    );
  }
  if (dropped > 0) {
    issues.add(
      ScanIssue(
        'dropped-entries',
        '$dropped OSV advisory entr(ies) had invalid ids and were '
            'omitted; results are incomplete',
      ),
    );
  }
  if (capped > 0) {
    issues.add(
      ScanIssue(
        'intel-cap',
        '$capped component(s) had more than $maxVulnsPerComponent '
            'advisories; only the first $maxVulnsPerComponent each '
            'were kept',
      ),
    );
  }
  return OsvResult(out, issues);
}

Map<String, List<Vulnerability>> parseOsvBatch(String text, List<Component> comps) =>
    parseOsvBatchDetailed(text, comps).vulns;

/// CVSS v3.0/v3.1 base score from a vector string, or null when the
/// vector is not a complete v3 base vector. OSV publishes severity
/// as vectors (`CVSS:3.1/AV:N/...`), not numbers — parsing them as
/// doubles silently yielded "severity unknown" for real advisories.
double? cvssV3BaseScore(String vector) {
  final parts = vector.trim().split('/');
  if (parts.length < 9 || !RegExp(r'^CVSS:3\.[01]$').hasMatch(parts.first)) {
    return null;
  }
  final m = <String, String>{};
  for (final part in parts.skip(1)) {
    final kv = part.split(':');
    if (kv.length != 2) return null;
    m[kv[0]] = kv[1];
  }
  const av = {'N': 0.85, 'A': 0.62, 'L': 0.55, 'P': 0.2};
  const ac = {'L': 0.77, 'H': 0.44};
  const ui = {'N': 0.85, 'R': 0.62};
  const cia = {'N': 0.0, 'L': 0.22, 'H': 0.56};
  final scope = m['S'];
  if (scope != 'U' && scope != 'C') return null;
  final pr = scope == 'U'
      ? const {'N': 0.85, 'L': 0.62, 'H': 0.27}[m['PR']]
      : const {'N': 0.85, 'L': 0.68, 'H': 0.5}[m['PR']];
  final values = [av[m['AV']], ac[m['AC']], pr, ui[m['UI']], cia[m['C']], cia[m['I']], cia[m['A']]];
  if (values.any((v) => v == null)) return null;
  final iss = 1 - (1 - values[4]!) * (1 - values[5]!) * (1 - values[6]!);
  final impact = scope == 'U' ? 6.42 * iss : 7.52 * (iss - 0.029) - 3.25 * _pow15(iss - 0.02);
  if (impact <= 0) return 0;
  final exploitability = 8.22 * values[0]! * values[1]! * values[2]! * values[3]!;
  final base = scope == 'U' ? impact + exploitability : 1.08 * (impact + exploitability);
  return _cvssRoundUp(base > 10 ? 10 : base);
}

double _pow15(double x) {
  var r = 1.0;
  for (var i = 0; i < 15; i++) {
    r *= x;
  }
  return r;
}

/// CVSS round-up to one decimal (spec: 5-decimal intermediate).
double _cvssRoundUp(double v) {
  final scaled = (v * 100000).round();
  if (scaled % 10000 == 0) return scaled / 100000;
  return ((scaled / 10000).floor() + 1) / 10;
}

/// CVSS v2 base score from a vector (`AV:N/AC:L/Au:N/C:P/I:P/A:P`).
double? cvssV2BaseScore(String vector) {
  final cleaned = vector.trim().replaceAll(RegExp(r'^\(|\)$'), '');
  final m = <String, String>{};
  for (final part in cleaned.split('/')) {
    final kv = part.split(':');
    if (kv.length != 2) return null;
    m[kv[0]] = kv[1];
  }
  const av = {'N': 1.0, 'A': 0.646, 'L': 0.395};
  const ac = {'L': 0.71, 'M': 0.61, 'H': 0.35};
  const au = {'N': 0.704, 'S': 0.56, 'M': 0.45};
  const cia = {'N': 0.0, 'P': 0.275, 'C': 0.66};
  final values = [av[m['AV']], ac[m['AC']], au[m['Au']], cia[m['C']], cia[m['I']], cia[m['A']]];
  if (values.any((v) => v == null)) return null;
  final impact = 10.41 * (1 - (1 - values[3]!) * (1 - values[4]!) * (1 - values[5]!));
  final exploitability = 20 * values[0]! * values[1]! * values[2]!;
  final f = impact == 0 ? 0.0 : 1.176;
  final base = ((0.6 * impact) + (0.4 * exploitability) - 1.5) * f;
  if (base <= 0) return 0;
  return (base * 10).round() / 10;
}

/// Loose version ordering for fixed-version selection across
/// ecosystems: numeric dot segments, `v` prefix ignored, a
/// prerelease suffix sorts before the release. Not a full
/// ecosystem comparator — used only to pick, among the advisory's
/// own fixed events for this package, the smallest one that is
/// actually newer than the installed version.
int compareLooseVersions(String a, String b) {
  List<Object> parse(String v) {
    var s = v.trim().toLowerCase();
    if (s.startsWith('v')) s = s.substring(1);
    s = s.split('+').first;
    final dash = s.indexOf('-');
    final core = dash < 0 ? s : s.substring(0, dash);
    final pre = dash < 0 ? '' : s.substring(dash + 1);
    return [for (final seg in core.split('.')) int.tryParse(RegExp(r'^\d+').firstMatch(seg)?.group(0) ?? '') ?? 0, pre];
  }

  final pa = parse(a);
  final pb = parse(b);
  final preA = pa.removeLast() as String;
  final preB = pb.removeLast() as String;
  for (var i = 0; i < pa.length || i < pb.length; i++) {
    final x = i < pa.length ? pa[i] as int : 0;
    final y = i < pb.length ? pb[i] as int : 0;
    if (x != y) return x.compareTo(y);
  }
  if (preA == preB) return 0;
  if (preA.isEmpty) return 1; // release > prerelease
  if (preB.isEmpty) return -1;
  return preA.compareTo(preB);
}

List<String> _parseAliases(Object? raw, String selfId) {
  final out = <String>[];
  void add(Object? v) {
    for (final token in '$v'.split(RegExp(r'[\s,;]+'))) {
      final id = sanitizeField(token, cap: 80);
      if (id.isNotEmpty &&
          id.toUpperCase() != selfId.toUpperCase() &&
          RegExp(r'^[A-Za-z0-9._-]+$').hasMatch(id) &&
          !out.contains(id) &&
          out.length < 10) {
        out.add(id);
      }
    }
  }

  if (raw is List) {
    for (final e in raw) {
      add(e);
    }
  } else if (raw != null) {
    add(raw);
  }
  return out;
}

/// The fixed version *for this component*: only `affected` entries
/// for the same package/ecosystem, only ECOSYSTEM/SEMVER ranges
/// (a GIT range's "fixed" is a commit hash, not a version), only
/// the interval that actually contains the installed version, and
/// the smallest such fix newer than it. Anything else — another
/// package's fix, a later branch's fix, a downgrade — is not a fix
/// for this component and must not be proposed as one.
String? _fixedVersionFor(Object? affected, Component? component) {
  if (affected is! List) return null;
  final candidates = <String>[];
  for (final a in affected) {
    if (a is! Map) continue;
    if (component != null && a['package'] is Map) {
      final pkg = a['package'] as Map;
      final name = sanitizeField(pkg['name']).toLowerCase();
      final eco = sanitizeField(pkg['ecosystem'], cap: 40);
      final wantName = component.ecosystem == 'pypi'
          ? component.name.toLowerCase().replaceAll(RegExp(r'[-_.]+'), '-')
          : component.name.toLowerCase();
      final gotName = component.ecosystem == 'pypi' ? name.replaceAll(RegExp(r'[-_.]+'), '-') : name;
      final ecoOk =
          eco.isEmpty || eco == _osvEcosystem[component.ecosystem] || eco.toLowerCase() == component.ecosystem;
      if (gotName != wantName || !ecoOk) continue;
    }
    final ranges = a['ranges'];
    if (ranges is! List) continue;
    for (final r in ranges) {
      if (r is! Map) continue;
      final type = '${r['type'] ?? 'ECOSYSTEM'}'.toUpperCase();
      if (type != 'ECOSYSTEM' && type != 'SEMVER') continue;
      final events = r['events'];
      if (events is! List) continue;
      var introduced = '0';
      for (final e in events) {
        if (e is! Map) continue;
        if (e['introduced'] != null) {
          introduced = sanitizeField(e['introduced'], cap: 64);
        }
        if (e['fixed'] != null) {
          final fixed = sanitizeField(e['fixed'], cap: 64);
          final looksVersion = RegExp(r'^v?\d').hasMatch(fixed) && !RegExp(r'^[0-9a-fA-F]{40}$').hasMatch(fixed);
          if (!looksVersion) continue;
          if (component == null) {
            candidates.add(fixed);
          } else if (compareLooseVersions(component.version, introduced) >= 0 &&
              compareLooseVersions(component.version, fixed) < 0) {
            candidates.add(fixed);
          }
          introduced = fixed;
        }
      }
    }
  }
  if (candidates.isEmpty) return null;
  candidates.sort(compareLooseVersions);
  return candidates.first;
}

Vulnerability? parseOsvVuln(Object? raw, {Component? component}) {
  if (raw is! Map) return null;
  final id = sanitizeField(raw['id'], cap: 80);
  if (id.isEmpty || !RegExp(r'^[A-Za-z0-9._-]+$').hasMatch(id)) return null;
  var severity = 0.0;
  var basis = '';
  final severities = raw['severity'];
  if (severities is List) {
    for (final s in severities) {
      if (s is! Map) continue;
      final score = '${s['score'] ?? ''}'.trim();
      final type = '${s['type'] ?? ''}'.toUpperCase();
      // Vector first: that is what OSV actually publishes. A v4
      // vector is not computed here and stays honestly unknown
      // (or bucket-floored below), never guessed.
      final computed =
          cvssV3BaseScore(score) ?? (type.contains('V2') || score.startsWith('AV:') ? cvssV2BaseScore(score) : null);
      if (computed != null && computed > severity) {
        severity = computed;
        basis = score.startsWith('CVSS:3') ? 'cvss-v3' : 'cvss-v2';
        continue;
      }
      final numeric = double.tryParse(score);
      if (numeric != null && numeric > severity && numeric <= 10 && !score.contains('/')) {
        severity = numeric;
        basis = 'published';
      }
    }
  }
  final dbSpecific = raw['database_specific'];
  if (dbSpecific is Map) {
    final sev = '${dbSpecific['severity']}'.toUpperCase();
    // A qualitative bucket is a floor for ranking, labelled as
    // such — never presented as an exact CVSS score.
    final floor = switch (sev) {
      'CRITICAL' => 9.0,
      'HIGH' => 7.0,
      'MODERATE' || 'MEDIUM' => 5.0,
      'LOW' => 2.0,
      _ => 0.0,
    };
    if (floor > severity) {
      severity = floor;
      basis = 'bucket:$sev (floor, not a CVSS score)';
    }
  }
  return Vulnerability(
    id: id,
    summary: sanitizeField(raw['summary'] ?? raw['details'], cap: 300),
    severity: severity,
    severityBasis: basis,
    fixedVersion: _fixedVersionFor(raw['affected'], component),
    malicious: id.startsWith('MAL-'),
    source: 'OSV/GitHub Advisory',
    aliases: _parseAliases(raw['aliases'], id),
  );
}

KevResult parseKevDetailed(String text) {
  final issues = <ScanIssue>[
    if (text.length > maxIntelResponseChars)
      const ScanIssue(
        'intel-truncated',
        'KEV catalog exceeded $maxIntelResponseChars chars and was '
            'truncated; known-exploited status is incomplete',
      ),
  ];
  Object? decoded;
  try {
    decoded = jsonDecode(text.length > maxIntelResponseChars ? text.substring(0, maxIntelResponseChars) : text);
  } catch (_) {
    return KevResult(const {}, [
      ...issues,
      const ScanIssue(
        'kev-unreadable',
        'KEV catalog was not valid JSON (malformed or truncated); '
            'known-exploited status is unknown',
      ),
    ]);
  }
  if (decoded is! Map || decoded['vulnerabilities'] is! List) {
    return KevResult(const {}, [
      ...issues,
      const ScanIssue(
        'kev-unreadable',
        'KEV catalog had no vulnerabilities list; '
            'known-exploited status is unknown',
      ),
    ]);
  }
  final vulns = decoded['vulnerabilities'] as List;
  if (vulns.isEmpty) {
    // The real catalog always lists exploited CVEs; an empty one is
    // a truncated/broken feed, not proof that nothing is exploited.
    return KevResult(const {}, [
      ...issues,
      const ScanIssue(
        'kev-unreadable',
        'KEV catalog was empty, which the real catalog never is; '
            'known-exploited status is unknown',
      ),
    ]);
  }
  if (vulns.length > maxKevEntries) {
    issues.add(
      ScanIssue(
        'intel-cap',
        'KEV catalog had ${vulns.length} entries; only the first '
            '$maxKevEntries were read',
      ),
    );
  }
  final out = <String>{};
  var dropped = 0;
  for (final v in vulns.take(maxKevEntries)) {
    final id = v is Map ? sanitizeField(v['cveID'], cap: 40).toUpperCase() : '';
    if (RegExp(r'^CVE-\d{4}-\d+$').hasMatch(id)) {
      out.add(id);
    } else {
      dropped++;
    }
  }
  if (dropped > 0) {
    issues.add(
      ScanIssue(
        'dropped-entries',
        '$dropped KEV entr(ies) had invalid CVE ids and were omitted; '
            'known-exploited status is incomplete',
      ),
    );
  }
  if (out.isEmpty && issues.isEmpty) {
    issues.add(
      const ScanIssue(
        'kev-unreadable',
        'KEV catalog contained no usable CVE ids; '
            'known-exploited status is unknown',
      ),
    );
  }
  return KevResult(out, issues);
}

Set<String> parseKev(String text) => parseKevDetailed(text).ids;

/// EUVD is a free-text search, not a package-keyed lookup: hits are
/// fuzzy matches that may be about other products, and results are
/// paginated. Honesty rules: a `total` larger than the page read is
/// incompleteness, and when [packageName] is known an item that
/// never mentions it is an unverified match — dropped and reported,
/// never presented as a finding for that package.
EuvdResult parseEuvdDetailed(String text, {String packageName = ''}) {
  final issues = <ScanIssue>[
    if (text.length > maxIntelResponseChars)
      const ScanIssue(
        'intel-truncated',
        'EUVD response exceeded $maxIntelResponseChars chars and was '
            'truncated; results are incomplete',
      ),
  ];
  Object? decoded;
  try {
    decoded = jsonDecode(text.length > maxIntelResponseChars ? text.substring(0, maxIntelResponseChars) : text);
  } catch (_) {
    return EuvdResult(const [], [
      ...issues,
      const ScanIssue(
        'intel-unreadable',
        'EUVD response was not valid JSON (malformed or truncated); '
            'status is unknown',
      ),
    ]);
  }
  final items = decoded is Map ? (decoded['items'] ?? decoded['results']) : decoded;
  if (items is! List) {
    return EuvdResult(const [], [
      ...issues,
      const ScanIssue('intel-unreadable', 'EUVD response had no items list; status is unknown'),
    ]);
  }
  if (decoded is Map && decoded['total'] is num) {
    final total = (decoded['total'] as num).toInt();
    if (total > items.length) {
      issues.add(
        ScanIssue(
          'intel-cap',
          'EUVD reported $total match(es) but only ${items.length} '
              'were read (first page); results are incomplete',
        ),
      );
    }
  }
  if (items.length > maxVulnsPerComponent) {
    issues.add(
      ScanIssue(
        'intel-cap',
        'EUVD returned ${items.length} items; only the first '
            '$maxVulnsPerComponent were kept',
      ),
    );
  }
  final needle = packageName.toLowerCase().trim();
  final out = <Vulnerability>[];
  var dropped = 0;
  var unverified = 0;
  for (final raw in items.take(maxVulnsPerComponent)) {
    if (raw is! Map) {
      dropped++;
      continue;
    }
    final id = sanitizeField(raw['id'] ?? raw['euvdId'] ?? raw['cveId'], cap: 80);
    if (id.isEmpty || !RegExp(r'^[A-Za-z0-9._-]+$').hasMatch(id)) {
      dropped++;
      continue;
    }
    final summary = sanitizeField(raw['description'] ?? raw['summary'], cap: 300);
    final aliases = [..._parseAliases(raw['aliases'], id), ..._parseAliases(raw['cveId'], id)];
    if (needle.isNotEmpty) {
      final haystack =
          '$id $summary ${aliases.join(' ')} '
                  '${sanitizeField(raw['product'] ?? raw['vendor'])}'
              .toLowerCase();
      final token = needle.split(RegExp(r'[^a-z0-9]+')).last;
      if (!haystack.contains(needle) && (token.length < 3 || !haystack.contains(token))) {
        unverified++;
        continue;
      }
    }
    final rawScore = raw['baseScore'] ?? raw['cvssScore'];
    final score = rawScore is num ? rawScore.toDouble() : double.tryParse('${rawScore ?? ''}');
    final scoreOk = score != null && score >= 0 && score <= 10;
    final exploited = raw['exploited'] == true || sanitizeField(raw['exploitedSince'], cap: 40).isNotEmpty;
    out.add(
      Vulnerability(
        id: id,
        summary: summary,
        severity: scoreOk ? score : 0,
        severityBasis: scoreOk && score > 0 ? 'published' : '',
        knownExploited: exploited,
        source: needle.isEmpty ? 'ENISA EUVD (unverified text search)' : 'ENISA EUVD',
        aliases: aliases.toSet().toList(),
      ),
    );
  }
  if (dropped > 0) {
    issues.add(
      ScanIssue(
        'dropped-entries',
        '$dropped EUVD entr(ies) had invalid ids and were omitted; '
            'results are incomplete',
      ),
    );
  }
  if (unverified > 0) {
    issues.add(
      ScanIssue(
        'unverified-match',
        '$unverified EUVD text-search hit(s) never mentioned '
            '"$packageName" and were not counted as findings for it; '
            'EUVD matching is fuzzy, so absence here is not proof '
            'of no EUVD record',
      ),
    );
  }
  return EuvdResult(out, issues);
}

List<Vulnerability> parseEuvd(String text) => parseEuvdDetailed(text).vulns;

/// Mark findings whose id *or any alias* is in KEV as
/// known-exploited. KEV is keyed by CVE while OSV/GitHub findings
/// are often GHSA-primary with the CVE only in `aliases`; matching
/// the primary id alone silently missed those.
Map<String, List<Vulnerability>> applyKev(Map<String, List<Vulnerability>> vulns, Set<String> kevIds) {
  if (kevIds.isEmpty) return vulns;
  final kev = {for (final id in kevIds) id.toUpperCase()};
  return {
    for (final e in vulns.entries)
      e.key: [
        for (final v in e.value)
          v.allIds.any(kev.contains)
              ? v.copyWith(knownExploited: true, source: v.source.contains('KEV') ? v.source : '${v.source}+KEV')
              : v,
      ],
  };
}
