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

class ThreatIntel {
  ThreatIntel({
    this.client,
    this.fetcher,
    this.timeout = const Duration(seconds: 20),
  });

  final http.Client? client;
  final IntelFetcher? fetcher;
  final Duration timeout;

  Future<String> _fetch(Uri url, {String? body}) async {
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
    return text.length > maxIntelResponseChars
        ? text.substring(0, maxIntelResponseChars)
        : text;
  }

  /// OSV querybatch for the whole inventory in one request.
  Future<Map<String, List<Vulnerability>>> queryOsv(Inventory inventory) async {
    final comps = inventory.components
        .where((c) => _osvEcosystem.containsKey(c.ecosystem))
        .toList();
    if (comps.isEmpty) return const {};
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
    final text = await _fetch(
      Uri.https(osvHost, '/v1/querybatch'),
      body: payload,
    );
    return parseOsvBatch(text, comps);
  }

  /// CISA Known Exploited Vulnerabilities: set of CVE ids.
  Future<Set<String>> fetchKevIds() async {
    final text = await _fetch(
      Uri.https(
        kevHost,
        '/sites/default/files/feeds/known_exploited_vulnerabilities.json',
      ),
    );
    return parseKev(text);
  }

  /// ENISA EUVD search for one package name (best-effort enrichment).
  Future<List<Vulnerability>> queryEuvd(String packageName) async {
    final safe = sanitizeField(packageName, cap: 100);
    if (safe.isEmpty) return const [];
    final url = Uri.https(euvdHost, '/api/search', {'text': safe});
    return parseEuvd(await _fetch(url));
  }
}

/// Pure parsers, separated so adversarial payloads are unit-testable.
Map<String, List<Vulnerability>> parseOsvBatch(
  String text,
  List<Component> comps,
) {
  final out = <String, List<Vulnerability>>{};
  Object? decoded;
  try {
    decoded = jsonDecode(
      text.length > maxIntelResponseChars
          ? text.substring(0, maxIntelResponseChars)
          : text,
    );
  } catch (_) {
    return out;
  }
  if (decoded is! Map) return out;
  final results = decoded['results'];
  if (results is! List) return out;
  for (var i = 0; i < results.length && i < comps.length; i++) {
    final entry = results[i];
    if (entry is! Map) continue;
    final vulns = entry['vulns'];
    if (vulns is! List) continue;
    final list = <Vulnerability>[];
    for (final raw in vulns.take(maxVulnsPerComponent)) {
      final v = parseOsvVuln(raw);
      if (v != null) list.add(v);
    }
    if (list.isNotEmpty) out[comps[i].key] = list;
  }
  return out;
}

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

Set<String> parseKev(String text) {
  final out = <String>{};
  Object? decoded;
  try {
    decoded = jsonDecode(
      text.length > maxIntelResponseChars
          ? text.substring(0, maxIntelResponseChars)
          : text,
    );
  } catch (_) {
    return out;
  }
  if (decoded is! Map) return out;
  final vulns = decoded['vulnerabilities'];
  if (vulns is! List) return out;
  for (final v in vulns.take(10000)) {
    if (v is Map) {
      final id = sanitizeField(v['cveID'], cap: 40).toUpperCase();
      if (RegExp(r'^CVE-\d{4}-\d+$').hasMatch(id)) out.add(id);
    }
  }
  return out;
}

List<Vulnerability> parseEuvd(String text) {
  final out = <Vulnerability>[];
  Object? decoded;
  try {
    decoded = jsonDecode(
      text.length > maxIntelResponseChars
          ? text.substring(0, maxIntelResponseChars)
          : text,
    );
  } catch (_) {
    return out;
  }
  final items = decoded is Map
      ? (decoded['items'] ?? decoded['results'])
      : decoded;
  if (items is! List) return out;
  for (final raw in items.take(maxVulnsPerComponent)) {
    if (raw is! Map) continue;
    final id = sanitizeField(
      raw['id'] ?? raw['euvdId'] ?? raw['cveId'],
      cap: 80,
    );
    if (id.isEmpty || !RegExp(r'^[A-Za-z0-9._-]+$').hasMatch(id)) continue;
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
  return out;
}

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
