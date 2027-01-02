import 'dart:convert';

import 'package:http/http.dart' as http;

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

const _osvEcosystem = {
  'pub': 'Pub',
  'npm': 'npm',
  'cargo': 'crates.io',
  'pypi': 'PyPI',
  'go': 'Go',
};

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
  ThreatIntel({
    this.client,
    this.fetcher,
    this.timeout = const Duration(seconds: 20),
  });

  final http.Client? client;
  final IntelFetcher? fetcher;
  final Duration timeout;

  /// Returns the body plus whether it was truncated at
  /// [maxIntelResponseChars]. Truncation is surfaced by callers as an
  /// incompleteness issue; a truncated JSON body must never parse
  /// (or fail to parse) into a clean verdict.
  Future<({String text, bool truncated})> _fetch(
    Uri url, {
    String? body,
  }) async {
    final fetcher = this.fetcher;
    final String text;
    if (fetcher != null) {
      text = await fetcher(url, body: body).timeout(timeout);
    } else {
      final client = this.client ?? http.Client();
      final response = body == null
          ? await client.get(url).timeout(timeout)
          : await client
                .post(
                  url,
                  headers: {'Content-Type': 'application/json'},
                  body: body,
                )
                .timeout(timeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw http.ClientException(
          'threat intel HTTP ${response.statusCode}',
          url,
        );
      }
      text = response.body;
    }
    return (
      text: text.length > maxIntelResponseChars
          ? text.substring(0, maxIntelResponseChars)
          : text,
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
            'package': {
              'name': c.name,
              'ecosystem': _osvEcosystem[c.ecosystem],
            },
            'version': c.version,
          },
      ],
    });
    try {
      final fetched = await _fetch(
        Uri.https(osvHost, '/v1/querybatch'),
        body: payload,
      );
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
        Uri.https(
          kevHost,
          '/sites/default/files/feeds/known_exploited_vulnerabilities.json',
        ),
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
      return const EuvdResult([], [
        ScanIssue('intel-unavailable', 'EUVD query had no package name'),
      ]);
    }
    final url = Uri.https(euvdHost, '/api/search', {'text': safe});
    try {
      final fetched = await _fetch(url);
      final parsed = parseEuvdDetailed(fetched.text);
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
        ScanIssue(
          'intel-unavailable',
          'EUVD lookup failed (${e.runtimeType}); status is unknown',
        ),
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
    decoded = jsonDecode(
      text.length > maxIntelResponseChars
          ? text.substring(0, maxIntelResponseChars)
          : text,
    );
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
      const ScanIssue(
        'intel-unreadable',
        'OSV response had no results list; vulnerability status is unknown',
      ),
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
      final v = parseOsvVuln(raw);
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

Map<String, List<Vulnerability>> parseOsvBatch(
  String text,
  List<Component> comps,
) => parseOsvBatchDetailed(text, comps).vulns;

Vulnerability? parseOsvVuln(Object? raw) {
  if (raw is! Map) return null;
  final id = sanitizeField(raw['id'], cap: 80);
  if (id.isEmpty || !RegExp(r'^[A-Za-z0-9._-]+$').hasMatch(id)) return null;
  var severity = 0.0;
  final severities = raw['severity'];
  if (severities is List) {
    for (final s in severities) {
      if (s is Map) {
        final score = double.tryParse('${s['score']}');
        if (score != null && score > severity && score <= 10) severity = score;
      }
    }
  }
  final dbSpecific = raw['database_specific'];
  if (dbSpecific is Map) {
    final sev = '${dbSpecific['severity']}'.toUpperCase();
    severity = switch (sev) {
      'CRITICAL' => severity < 9 ? 9 : severity,
      'HIGH' => severity < 7 ? 7 : severity,
      'MODERATE' || 'MEDIUM' => severity < 5 ? 5 : severity,
      'LOW' => severity < 2 ? 2 : severity,
      _ => severity,
    };
  }
  String? fixed;
  final affected = raw['affected'];
  if (affected is List) {
    for (final a in affected) {
      if (a is! Map) continue;
      final ranges = a['ranges'];
      if (ranges is! List) continue;
      for (final r in ranges) {
        if (r is! Map) continue;
        final events = r['events'];
        if (events is! List) continue;
        for (final e in events) {
          if (e is Map && e['fixed'] != null) {
            fixed = sanitizeField(e['fixed'], cap: 64);
          }
        }
      }
    }
  }
  return Vulnerability(
    id: id,
    summary: sanitizeField(raw['summary'] ?? raw['details'], cap: 300),
    severity: severity,
    fixedVersion: (fixed == null || fixed.isEmpty) ? null : fixed,
    malicious: id.startsWith('MAL-'),
    source: 'OSV/GitHub Advisory',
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
    decoded = jsonDecode(
      text.length > maxIntelResponseChars
          ? text.substring(0, maxIntelResponseChars)
          : text,
    );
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

EuvdResult parseEuvdDetailed(String text) {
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
    decoded = jsonDecode(
      text.length > maxIntelResponseChars
          ? text.substring(0, maxIntelResponseChars)
          : text,
    );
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
  final items = decoded is Map
      ? (decoded['items'] ?? decoded['results'])
      : decoded;
  if (items is! List) {
    return EuvdResult(const [], [
      ...issues,
      const ScanIssue(
        'intel-unreadable',
        'EUVD response had no items list; status is unknown',
      ),
    ]);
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
  final out = <Vulnerability>[];
  var dropped = 0;
  for (final raw in items.take(maxVulnsPerComponent)) {
    if (raw is! Map) {
      dropped++;
      continue;
    }
    final id = sanitizeField(
      raw['id'] ?? raw['euvdId'] ?? raw['cveId'],
      cap: 80,
    );
    if (id.isEmpty || !RegExp(r'^[A-Za-z0-9._-]+$').hasMatch(id)) {
      dropped++;
      continue;
    }
    final score =
        double.tryParse('${raw['baseScore'] ?? raw['cvssScore'] ?? ''}') ?? 0;
    out.add(
      Vulnerability(
        id: id,
        summary: sanitizeField(raw['description'] ?? raw['summary'], cap: 300),
        severity: score.clamp(0, 10).toDouble(),
        source: 'ENISA EUVD',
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
  return EuvdResult(out, issues);
}

List<Vulnerability> parseEuvd(String text) => parseEuvdDetailed(text).vulns;

/// Mark findings whose id/alias is in KEV as known-exploited.
Map<String, List<Vulnerability>> applyKev(
  Map<String, List<Vulnerability>> vulns,
  Set<String> kevIds,
) {
  if (kevIds.isEmpty) return vulns;
  return {
    for (final e in vulns.entries)
      e.key: [
        for (final v in e.value)
          kevIds.contains(v.id.toUpperCase())
              ? Vulnerability(
                  id: v.id,
                  summary: v.summary,
                  severity: v.severity,
                  fixedVersion: v.fixedVersion,
                  knownExploited: true,
                  malicious: v.malicious,
                  source: '${v.source}+KEV',
                )
              : v,
      ],
  };
}
