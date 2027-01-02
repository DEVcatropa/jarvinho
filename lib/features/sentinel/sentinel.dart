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

/// One reason a scan (manifest parse, threat-intel lookup, report) is
/// not complete: malformed or truncated input, a cap that cut data
/// off, entries that had to be dropped, an unchecked ecosystem, an
/// unreadable catalog. Completeness is explicit state, never inferred
/// from an empty result: an empty component/vulnerability list with
/// issues means UNKNOWN, not clean. Every surface that reports a
/// verdict (summary, dependency report, monitor, SBOM) must carry
/// these issues through instead of dropping them.
class ScanIssue {
  const ScanIssue(this.kind, this.detail);
  final String kind;
  final String detail;

  @override
  String toString() => '$kind: $detail';
}

/// Shared completeness view for parse/intel results.
mixin ScanCompleteness {
  List<ScanIssue> get issues;
  bool get isComplete => issues.isEmpty;

  /// Human-readable incomplete/unknown banner; empty when complete.
  String get incompleteBanner => isComplete
      ? ''
      : 'INCOMPLETE/UNKNOWN — ${issues.map((i) => i.detail).join('; ')}. '
            'Absence of findings here does not mean clean.';
}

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
    this.integrity = '',
    this.sourceKind = '',
    this.sourceUrl = '',
  });
  final String name;
  final String version;
  final String ecosystem; // pub, npm, cargo, pypi, go
  final bool direct;

  /// Manifest the component was inventoried from (e.g. pubspec.lock).
  final String source;

  /// Lockfile integrity pin as written there, normalized to
  /// `sha256:<hex>` / `sha512:<base64>` / `sha1:<hex>` when the
  /// lockfile carries one; empty when it does not. An SBOM must say
  /// which: a component with no pin is not integrity-verified, and
  /// inventing a hash for it would be a false claim.
  final String integrity;

  /// Where the lockfile says this code comes from: `registry` (the
  /// ecosystem's public registry), `git`, `path` (local/linked),
  /// `direct-url` (a tarball URL, not the registry package), or
  /// empty when the manifest does not say. A git/path component is
  /// NOT the registry package of the same name/version, so it must
  /// not be given that package's purl.
  final String sourceKind;

  /// Registry/download URL the lockfile recorded, when it recorded
  /// one (https only; anything else is dropped at parse time).
  final String sourceUrl;

  bool get hasIntegrity => integrity.isNotEmpty;

  /// Package URL, or null when claiming one would be dishonest:
  /// git/path-sourced code and unknown ecosystems get no registry
  /// purl. Scoped npm names and Go module paths keep their slashes
  /// (purl spec); PyPI names are normalized (`-_.` -> `-`, lower).
  String? get purlOrNull {
    if (sourceKind == 'git' || sourceKind == 'path' || sourceKind == 'direct-url') return null;
    final v = Uri.encodeComponent(version);
    return switch (ecosystem) {
      'pub' => 'pkg:pub/${Uri.encodeComponent(name.toLowerCase())}@$v',
      'npm' =>
        name.startsWith('@') && name.contains('/')
            ? 'pkg:npm/%40${Uri.encodeComponent(name.substring(1).split('/').first)}'
                  '/${Uri.encodeComponent(name.split('/').skip(1).join('/'))}@$v'
            : 'pkg:npm/${Uri.encodeComponent(name)}@$v',
      'cargo' => 'pkg:cargo/${Uri.encodeComponent(name)}@$v',
      'pypi' => 'pkg:pypi/${name.toLowerCase().replaceAll(RegExp(r'[-_.]+'), '-')}@$v',
      'go' => 'pkg:golang/${name.split('/').map(Uri.encodeComponent).join('/')}@$v',
      _ => null,
    };
  }

  /// Back-compat view; empty when [purlOrNull] is null. Prefer
  /// [purlOrNull] in new code so "no honest purl" is explicit.
  String get purl => purlOrNull ?? '';

  String get key => '$ecosystem:$name@$version';

  Map<String, Object?> toJson() => {
    'name': name,
    'version': version,
    'ecosystem': ecosystem,
    'direct': direct,
    'source': source,
    'integrity': integrity,
    'sourceKind': sourceKind,
    'sourceUrl': sourceUrl,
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
      integrity: sanitizeField(raw['integrity'], cap: 200),
      sourceKind: sanitizeField(raw['sourceKind'], cap: 32),
      sourceUrl: _httpsUrlOrEmpty(raw['sourceUrl']),
    );
  }
}

/// Only an https URL with no userinfo may be recorded as provenance;
/// a lockfile pointing at http/file/git-with-credentials is data to
/// flag via sourceKind, not a URL to republish in an SBOM.
String _httpsUrlOrEmpty(Object? raw) {
  final s = sanitizeField(raw, cap: 500);
  final uri = Uri.tryParse(s);
  if (uri == null || uri.scheme != 'https' || uri.host.isEmpty || uri.userInfo.isNotEmpty) {
    return '';
  }
  return s;
}

/// Normalizes a lockfile integrity value to `alg:value`, or '' when
/// it is not a recognizable sha1/sha256/sha512 pin. Accepts the
/// shapes lockfiles actually write: `sha512-<base64>` (npm/pnpm),
/// bare hex (pub sha256, cargo checksum, requirements --hash), and
/// `sha256:<hex>`.
String normalizeIntegrity(Object? raw, {String defaultAlg = 'sha256'}) {
  var s = sanitizeField(raw, cap: 300);
  if (s.isEmpty) return '';
  var alg = defaultAlg;
  final m = RegExp(r'^(sha1|sha256|sha512)[-:](.+)$').firstMatch(s);
  if (m != null) {
    alg = m.group(1)!;
    s = m.group(2)!;
  }
  final hexLen = {'sha1': 40, 'sha256': 64, 'sha512': 128}[alg]!;
  if (RegExp('^[0-9a-fA-F]{$hexLen}\$').hasMatch(s)) {
    return '$alg:${s.toLowerCase()}';
  }
  // Base64 digest (npm integrity). Length must match the algorithm.
  try {
    final bytes = base64Decode(s);
    final want = {'sha1': 20, 'sha256': 32, 'sha512': 64}[alg]!;
    if (bytes.length == want) return '$alg:$s';
  } catch (_) {}
  return '';
}

/// CycloneDX/SPDX hash entry for [integrity], or null. Base64
/// digests are converted to the hex both formats require.
({String cdxAlg, String spdxAlg, String hex})? integrityHash(String integrity) {
  final m = RegExp(r'^(sha1|sha256|sha512):(.+)$').firstMatch(integrity);
  if (m == null) return null;
  final alg = m.group(1)!;
  var value = m.group(2)!;
  if (!RegExp(r'^[0-9a-f]+$').hasMatch(value)) {
    try {
      value = base64Decode(value).map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    } catch (_) {
      return null;
    }
  }
  return (
    cdxAlg: {'sha1': 'SHA-1', 'sha256': 'SHA-256', 'sha512': 'SHA-512'}[alg]!,
    spdxAlg: alg.toUpperCase(),
    hex: value,
  );
}

class Inventory with ScanCompleteness {
  const Inventory(this.components, {this.manifest = '', this.issues = const []});
  final List<Component> components;
  final String manifest;

  /// Why this inventory may be missing components (malformed/truncated
  /// manifest, dropped entries, component cap). Empty = complete.
  /// An incomplete inventory must never be reported as "no
  /// dependencies" or fed into a clean verdict.
  @override
  final List<ScanIssue> issues;

  /// CycloneDX 1.5 SBOM. Honesty rules: a component only gets a
  /// purl when it really is the registry package (git/path code
  /// gets none, with the reason as a property), hashes appear only
  /// when the lockfile pinned one (`jarvinho:integrity` says
  /// pinned/unpinned per component), and an incomplete inventory
  /// says so in the document itself.
  Map<String, Object?> toCycloneDx() => {
    'bomFormat': 'CycloneDX',
    'specVersion': '1.5',
    'version': 1,
    'metadata': {
      'tools': [
        {'vendor': 'Jarvinho', 'name': 'Sentinel', 'version': '1'},
      ],
      if (manifest.isNotEmpty) 'component': {'type': 'application', 'name': sanitizeField(manifest)},
      'properties': [
        {'name': 'jarvinho:complete', 'value': '$isComplete'},
        for (final issue in issues) {'name': 'jarvinho:scan-issue', 'value': sanitizeField('$issue')},
      ],
    },
    'components': [
      for (final c in components)
        {
          'type': 'library',
          'bom-ref': c.purlOrNull ?? c.key,
          'name': c.name,
          'version': c.version,
          if (c.purlOrNull != null) 'purl': c.purlOrNull,
          if (integrityHash(c.integrity) != null)
            'hashes': [
              {'alg': integrityHash(c.integrity)!.cdxAlg, 'content': integrityHash(c.integrity)!.hex},
            ],
          if (c.sourceUrl.isNotEmpty)
            'externalReferences': [
              {'type': 'distribution', 'url': c.sourceUrl},
            ],
          'properties': [
            {'name': 'jarvinho:direct', 'value': '${c.direct}'},
            {'name': 'jarvinho:ecosystem', 'value': c.ecosystem},
            {'name': 'jarvinho:integrity', 'value': c.hasIntegrity ? 'pinned' : 'unpinned'},
            if (c.sourceKind.isNotEmpty) {'name': 'jarvinho:source-kind', 'value': c.sourceKind},
            if (c.purlOrNull == null)
              {
                'name': 'jarvinho:purl-omitted',
                'value':
                    'not a registry package (source: '
                    '${c.sourceKind.isEmpty ? 'unknown ecosystem' : c.sourceKind})',
              },
          ],
        },
    ],
  };

  /// SPDX 2.3 JSON SBOM, same honesty rules as [toCycloneDx]:
  /// checksums only from real lockfile pins, downloadLocation is
  /// the recorded https source or NOASSERTION (never invented),
  /// purl externalRef only for real registry packages.
  Map<String, Object?> toSpdx() => {
    'spdxVersion': 'SPDX-2.3',
    'dataLicense': 'CC0-1.0',
    'SPDXID': 'SPDXRef-DOCUMENT',
    'name': sanitizeField(manifest.isEmpty ? 'jarvinho-sentinel' : manifest),
    'documentNamespace': 'https://jarvinho.invalid/sentinel/${DateTime.now().millisecondsSinceEpoch}',
    'creationInfo': {
      'created': DateTime.now().toUtc().toIso8601String(),
      'creators': ['Tool: Jarvinho-Sentinel-1'],
    },
    'comment': sanitizeField(
      [
        if (!isComplete) 'INCOMPLETE inventory: ${issues.join('; ')}',
        'Components without a checksum had no integrity pin in the '
            'lockfile; git/path components carry no registry purl.',
      ].join(' '),
      cap: 500,
    ),
    'packages': [
      for (var i = 0; i < components.length; i++)
        {
          'SPDXID': 'SPDXRef-Package-$i',
          'name': components[i].name,
          'versionInfo': components[i].version,
          'downloadLocation': components[i].sourceUrl.isEmpty ? 'NOASSERTION' : components[i].sourceUrl,
          'filesAnalyzed': false,
          'supplier': 'NOASSERTION',
          if (integrityHash(components[i].integrity) != null)
            'checksums': [
              {
                'algorithm': integrityHash(components[i].integrity)!.spdxAlg,
                'checksumValue': integrityHash(components[i].integrity)!.hex,
              },
            ],
          if (components[i].purlOrNull != null)
            'externalRefs': [
              {
                'referenceCategory': 'PACKAGE-MANAGER',
                'referenceType': 'purl',
                'referenceLocator': components[i].purlOrNull,
              },
            ],
        },
    ],
  };
}

/// Internal parse outcome: components plus every reason the parse may
/// be missing some. Parsers never throw and never silently drop.
class _ParseOutcome {
  _ParseOutcome(this.components, [this.issues = const []]);
  final List<Component> components;
  final List<ScanIssue> issues;
}

ScanIssue _dropped(int count, String what) => ScanIssue(
  'dropped-entries',
  '$count $what could not be parsed and were omitted — '
      'their vulnerabilities are unknown',
);

({List<Component> components, List<ScanIssue> issues}) _dedupe(Iterable<Component> items) {
  final seen = <String>{};
  final out = <Component>[];
  var invalid = 0;
  var capped = 0;
  for (final c in items) {
    if (!_validName(c.name) || c.version.isEmpty || c.version.length > 64) {
      invalid++;
      continue;
    }
    if (!seen.add(c.key)) continue;
    if (out.length >= maxComponents) {
      capped++;
      continue;
    }
    out.add(c);
  }
  out.sort((a, b) => a.key.compareTo(b.key));
  return (
    components: out,
    issues: [
      if (invalid > 0) _dropped(invalid, 'component entries'),
      if (capped > 0)
        ScanIssue(
          'component-cap',
          'component cap of $maxComponents reached; '
              '$capped further component(s) were not inventoried',
        ),
    ],
  );
}

String _bounded(String text) => text.length > maxManifestChars ? text.substring(0, maxManifestChars) : text;

const _supportedManifests = {
  'pubspec.lock',
  'package-lock.json',
  'pnpm-lock.yaml',
  'cargo.lock',
  'requirements.txt',
  'go.mod',
};

/// Parse a lockfile/manifest by filename. Never crashes and never
/// executes anything. Malformed, truncated, unsupported or partially
/// parseable input yields an inventory whose [Inventory.issues] say
/// exactly why it is incomplete — an empty component list from such
/// input is UNKNOWN, never "no dependencies / clean".
Inventory parseManifest(String filename, String text) {
  final name = filename.toLowerCase().split('/').last;
  if (!_supportedManifests.contains(name)) {
    return Inventory(
      const [],
      manifest: name,
      issues: [
        ScanIssue(
          'unsupported-manifest',
          '"$name" is not a supported lockfile '
              '(${_supportedManifests.join(', ')}); nothing was inventoried',
        ),
      ],
    );
  }
  if (text.trim().isEmpty) {
    return Inventory(
      const [],
      manifest: name,
      issues: [ScanIssue('empty-manifest', '$name is empty; nothing was inventoried')],
    );
  }
  final issues = <ScanIssue>[
    if (text.length > maxManifestChars)
      ScanIssue(
        'truncated-input',
        '$name is ${text.length} chars; only the first '
            '$maxManifestChars were parsed, the rest is unknown',
      ),
  ];
  final body = _bounded(text);
  try {
    final outcome = switch (name) {
      'pubspec.lock' => _parsePubspecLock(body),
      'package-lock.json' => _parsePackageLock(body),
      'pnpm-lock.yaml' => _parsePnpmLock(body),
      'cargo.lock' => _parseCargoLock(body),
      'requirements.txt' => _parseRequirements(body),
      'go.mod' => _parseGoMod(body),
      _ => _ParseOutcome(const []),
    };
    // 'empty-requirements' is the parser's marker for a legitimately
    // empty requirements file, not an incompleteness issue.
    final legitimatelyEmpty = outcome.issues.any((i) => i.kind == 'empty-requirements');
    issues.addAll(outcome.issues.where((i) => i.kind != 'empty-requirements'));
    final deduped = _dedupe(outcome.components);
    issues.addAll(deduped.issues);
    if (deduped.components.isEmpty && issues.isEmpty && !legitimatelyEmpty) {
      // Non-empty recognized lockfile, zero components, no other
      // explanation: do not call that a clean empty inventory.
      // (requirements.txt with only comments is the one legitimate
      // empty case and returns no issue from its parser.)
      issues.add(
        ScanIssue(
          'no-components-parsed',
          'no components could be parsed from $name; '
              'the inventory is unknown, not empty',
        ),
      );
    }
    return Inventory(deduped.components, manifest: name, issues: issues);
  } catch (_) {
    return Inventory(
      const [],
      manifest: name,
      issues: [
        ...issues,
        ScanIssue(
          'malformed-manifest',
          '$name could not be parsed (malformed or truncated); '
              'nothing was inventoried',
        ),
      ],
    );
  }
}

_ParseOutcome _parsePubspecLock(String body) {
  final out = <Component>[];
  var dropped = 0;
  String? current;
  var direct = false;
  var sourceKind = '';
  var integrity = '';
  var sourceUrl = '';
  void reset() {
    direct = false;
    sourceKind = '';
    integrity = '';
    sourceUrl = '';
  }

  for (final line in body.split('\n')) {
    final pkg = RegExp(r'^  ([a-zA-Z0-9_]+):\s*$').firstMatch(line);
    if (pkg != null) {
      // A new package while the previous one never got a version:
      // truncated/malformed entry, counted instead of forgotten.
      if (current != null && current != 'sdks') dropped++;
      current = pkg.group(1);
      reset();
      continue;
    }
    if (current == null || current == 'sdks') continue;
    if (line.contains('dependency: "direct')) direct = true;
    final src = RegExp(r'^\s+source:\s*(\S+)\s*$').firstMatch(line);
    if (src != null) {
      sourceKind = switch (src.group(1)) {
        'hosted' => 'registry',
        'git' => 'git',
        'path' => 'path',
        'sdk' => 'path',
        _ => '',
      };
    }
    // sha256/url appear inline in `description: {...}` or as nested
    // description fields; either way they are this package's pin.
    final sha = RegExp(r'sha256:\s*"?([0-9a-fA-F]{64})"?').firstMatch(line);
    if (sha != null) integrity = normalizeIntegrity(sha.group(1));
    final url = RegExp(r'url:\s*"?([^"\s,}]+)"?').firstMatch(line);
    if (url != null && sourceKind != 'git') {
      sourceUrl = _httpsUrlOrEmpty(url.group(1));
    }
    final v = RegExp(r'^\s+version:\s*"?([^"\s]+)"?\s*$').firstMatch(line);
    if (v != null) {
      out.add(
        Component(
          name: current,
          version: v.group(1)!,
          ecosystem: 'pub',
          direct: direct,
          source: 'pubspec.lock',
          integrity: integrity,
          sourceKind: sourceKind,
          sourceUrl: sourceUrl,
        ),
      );
      current = null;
      reset();
    }
  }
  if (current != null && current != 'sdks') dropped++;
  return _ParseOutcome(out, [if (dropped > 0) _dropped(dropped, 'pubspec.lock package entries')]);
}

_ParseOutcome _parsePackageLock(String body) {
  final decoded = jsonDecode(body); // throws -> malformed-manifest
  if (decoded is! Map) {
    return _ParseOutcome(const [], [
      const ScanIssue('malformed-manifest', 'package-lock.json is not a JSON object; nothing was inventoried'),
    ]);
  }
  final out = <Component>[];
  var dropped = 0;
  final packages = decoded['packages'];
  final deps = decoded['dependencies'];
  if (packages is Map) {
    packages.forEach((path, meta) {
      final p = '$path';
      final idx = p.lastIndexOf('node_modules/');
      if (idx < 0) return; // root project entry, not a dependency
      final name = p.substring(idx + 'node_modules/'.length);
      final version = meta is Map ? sanitizeField(meta['version'], cap: 64) : '';
      if (version.isEmpty) {
        dropped++;
        return;
      }
      final metaMap = meta is Map ? meta : const {};
      final resolved = _httpsUrlOrEmpty(metaMap['resolved']);
      out.add(
        Component(
          name: name,
          version: version,
          ecosystem: 'npm',
          direct: !p.substring(0, idx).contains('node_modules'),
          source: 'package-lock.json',
          integrity: normalizeIntegrity(metaMap['integrity']),
          // A linked workspace package or a file:/git: version is
          // not the registry package of that name.
          sourceKind: metaMap['link'] == true || version.startsWith('file:') || version.startsWith('link:')
              ? 'path'
              : version.startsWith('git') || version.contains('://')
              ? 'git'
              : 'registry',
          sourceUrl: resolved,
        ),
      );
    });
  } else if (deps is Map) {
    deps.forEach((name, meta) {
      final version = meta is Map ? sanitizeField(meta['version'], cap: 64) : '';
      if (version.isEmpty) {
        dropped++;
        return;
      }
      final metaMap = meta is Map ? meta : const {};
      out.add(
        Component(
          name: '$name',
          version: version,
          ecosystem: 'npm',
          direct: true,
          source: 'package-lock.json',
          integrity: normalizeIntegrity(metaMap['integrity']),
          sourceKind: 'registry',
          sourceUrl: _httpsUrlOrEmpty(metaMap['resolved']),
        ),
      );
    });
  } else {
    return _ParseOutcome(const [], [
      const ScanIssue(
        'malformed-manifest',
        'package-lock.json has no "packages" or "dependencies" object; '
            'nothing was inventoried',
      ),
    ]);
  }
  return _ParseOutcome(out, [if (dropped > 0) _dropped(dropped, 'package-lock.json entries')]);
}

_ParseOutcome _parsePnpmLock(String body) {
  final out = <Component>[];
  // Package keys are followed by an indented resolution line that
  // may carry the integrity pin; attach it to the package above.
  Component? pending;
  void flush() {
    if (pending != null) out.add(pending!);
    pending = null;
  }

  for (final line in body.split('\n')) {
    final m = RegExp(r"^\s{2}'?/?(@?[a-zA-Z0-9._-]+(?:/[a-zA-Z0-9._-]+)?)@([^':(\s]+)").firstMatch(line);
    if (m != null) {
      flush();
      pending = Component(
        name: m.group(1)!,
        version: m.group(2)!,
        ecosystem: 'npm',
        source: 'pnpm-lock.yaml',
        sourceKind: 'registry',
      );
      continue;
    }
    if (pending != null) {
      final integ = RegExp(r'integrity:\s*(sha(?:1|256|512)-[A-Za-z0-9+/=]+)').firstMatch(line);
      if (integ != null) {
        final c = pending!;
        pending = Component(
          name: c.name,
          version: c.version,
          ecosystem: c.ecosystem,
          direct: c.direct,
          source: c.source,
          integrity: normalizeIntegrity(integ.group(1)),
          sourceKind: c.sourceKind,
        );
      }
    }
  }
  flush();
  // No reliable per-entry dropped signal in this line format; the
  // zero-components guard in parseManifest covers total failure.
  return _ParseOutcome(out);
}

_ParseOutcome _parseCargoLock(String body) {
  final out = <Component>[];
  var dropped = 0;
  String? name;
  String? version;
  var sourceKind = '';
  var integrity = '';
  void flush() {
    if (name == null && version == null) return;
    if (name == null || version == null) {
      dropped++; // truncated entry: name without version or vice versa
    } else {
      out.add(
        Component(
          name: name!,
          version: version!,
          ecosystem: 'cargo',
          source: 'Cargo.lock',
          integrity: integrity,
          sourceKind: sourceKind,
        ),
      );
    }
    name = null;
    version = null;
    sourceKind = '';
    integrity = '';
  }

  for (final raw in body.split('\n')) {
    final line = raw.trim();
    if (line == '[[package]]') {
      flush();
      continue;
    }
    final n = RegExp(r'^name\s*=\s*"([^"]+)"').firstMatch(line);
    if (n != null) {
      if (name != null) flush();
      name = n.group(1);
      continue;
    }
    final v = RegExp(r'^version\s*=\s*"([^"]+)"').firstMatch(line);
    if (v != null) {
      version = v.group(1);
      continue;
    }
    final src = RegExp(r'^source\s*=\s*"([^"]+)"').firstMatch(line);
    if (src != null) {
      final value = src.group(1)!;
      sourceKind = value.startsWith('registry+')
          ? 'registry'
          : value.startsWith('git+')
          ? 'git'
          : '';
      continue;
    }
    final sum = RegExp(r'^checksum\s*=\s*"([0-9a-fA-F]{64})"').firstMatch(line);
    if (sum != null) integrity = normalizeIntegrity(sum.group(1));
  }
  flush();
  return _ParseOutcome(out, [if (dropped > 0) _dropped(dropped, 'Cargo.lock package entries')]);
}

_ParseOutcome _parseRequirements(String body) {
  final out = <Component>[];
  var dropped = 0;
  var sawRequirement = false;
  // Join backslash continuations first: --hash pins live there.
  final logical = body.replaceAll(RegExp(r'\\\n\s*'), ' ');
  for (final raw in logical.split('\n')) {
    final line = raw.split('#').first.trim();
    if (line.isEmpty) continue;
    sawRequirement = true;
    if (line.startsWith('-')) {
      // -r/-c includes and index options pull in requirements this
      // parse cannot see: incomplete, never silently skipped.
      dropped++;
      continue;
    }
    final hash = RegExp(r'--hash=sha256:([0-9a-fA-F]{64})').firstMatch(line);
    final integrity = hash == null ? '' : normalizeIntegrity(hash.group(1));
    final m = RegExp(r'^([A-Za-z0-9._-]+)(?:\[[^\]]*\])?\s*==\s*([A-Za-z0-9.+!-]+)').firstMatch(line);
    if (m != null) {
      out.add(
        Component(
          name: m.group(1)!.toLowerCase(),
          version: m.group(2)!,
          ecosystem: 'pypi',
          direct: true,
          source: 'requirements.txt',
          integrity: integrity,
          sourceKind: 'registry',
        ),
      );
      continue;
    }
    // Direct reference `name @ https://.../pkg-1.0.tar.gz#sha256=...`:
    // real code, but not the PyPI package of that name — no purl.
    final direct = RegExp(r'^([A-Za-z0-9._-]+)(?:\[[^\]]*\])?\s*@\s*(https://\S+)').firstMatch(raw.trim());
    if (direct != null) {
      final url = direct.group(2)!;
      final frag = RegExp(r'#sha256=([0-9a-fA-F]{64})').firstMatch(url);
      final versionGuess = RegExp(r'[-_]([0-9][A-Za-z0-9.+!]*)\.(?:tar\.gz|whl|zip)').firstMatch(url);
      if (versionGuess == null) {
        dropped++;
        continue;
      }
      out.add(
        Component(
          name: direct.group(1)!.toLowerCase(),
          version: versionGuess.group(1)!,
          ecosystem: 'pypi',
          direct: true,
          source: 'requirements.txt',
          integrity: frag == null ? integrity : normalizeIntegrity(frag.group(1)),
          sourceKind: 'direct-url',
          sourceUrl: _httpsUrlOrEmpty(url.split('#').first),
        ),
      );
      continue;
    }
    // Unpinned/ranged/URL requirement: the installed version is
    // unknown, so it cannot be checked and must not vanish.
    dropped++;
  }
  return _ParseOutcome(out, [
    if (dropped > 0) _dropped(dropped, 'requirements.txt lines (unpinned, ranged or included)'),
    // Comments/blank only is a legitimately empty requirements file;
    // signal that to parseManifest's zero-components guard.
    if (!sawRequirement) const ScanIssue('empty-requirements', 'no requirements listed'),
  ]);
}

_ParseOutcome _parseGoMod(String body) {
  final out = <Component>[];
  var dropped = 0;
  var inRequireBlock = false;
  for (final raw in body.split('\n')) {
    final line = raw.trim();
    if (line.startsWith('require (')) {
      inRequireBlock = true;
      continue;
    }
    if (inRequireBlock && line == ')') {
      inRequireBlock = false;
      continue;
    }
    if (line.startsWith('replace ') || line.startsWith('replace (')) {
      // A replace redirects a module to other code than the version
      // named here; advisory results for it would be misleading.
      dropped++;
      continue;
    }
    final m = RegExp(r'^\s*(?:require\s+)?([a-zA-Z0-9./_-]+\.[a-z]{2,}[a-zA-Z0-9./_-]*)\s+(v[0-9][^\s]*)')
        .firstMatch(raw);
    if (m != null) {
      out.add(
        Component(
          name: m.group(1)!,
          version: m.group(2)!,
          ecosystem: 'go',
          direct: !raw.contains('// indirect'),
          source: 'go.mod',
          // Module proxy code; hashes live in go.sum, which this
          // parser does not read — integrity stays honestly empty.
          sourceKind: 'registry',
        ),
      );
    } else if (line.startsWith('require ') || inRequireBlock) {
      if (line.isNotEmpty && !line.startsWith('//')) dropped++;
    }
  }
  return _ParseOutcome(out, [
    if (dropped > 0)
      ScanIssue(
        'dropped-entries',
        '$dropped go.mod require/replace entries could not be '
            'inventoried as written — their vulnerabilities are unknown',
      ),
  ]);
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
      cur[j] = [prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost].reduce((x, y) => x < y ? x : y);
    }
    prev = cur;
  }
  return prev[b.length];
}

class Signal {
  const Signal(this.kind, this.detail, {this.severity = 0});
  final String kind; // typosquat, abandoned, maintainer-change, malicious, known-exploited
  final String detail;
  final double severity; // 0..10
}

/// Heuristic signals that need no network. A near-miss of a popular name
/// is a warning to verify, never proof of malice.
List<Signal> heuristicSignals(Component c, {DateTime? lastPublished, bool maintainerChanged = false, DateTime? now}) {
  final out = <Signal>[];
  final base = c.name.split('/').last.toLowerCase();
  for (final popular in popularPackages[c.ecosystem] ?? const <String>[]) {
    if (base == popular) continue;
    final d = levenshtein(base, popular);
    final transposed =
        base.length == popular.length && (base.split('')..sort()).join() == (popular.split('')..sort()).join();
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
      out.add(Signal('abandoned', 'No release in $age days — may be abandoned or unmaintained.', severity: 4));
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
    this.severityBasis = '',
    this.fixedVersion,
    this.knownExploited = false,
    this.malicious = false,
    this.source = 'OSV',
    this.aliases = const [],
  });
  final String id;
  final String summary;

  /// CVSS base score 0..10 when one was actually computed from a
  /// vector or published as a number; 0 = unknown. A qualitative
  /// bucket (HIGH/MODERATE/...) is never dressed up as an exact
  /// score: it lands here only as a floor with [severityBasis]
  /// saying `bucket:HIGH (floor, not a CVSS score)`.
  final double severity;

  /// How [severity] was derived: `cvss-v3`, `cvss-v2`, `published`,
  /// `bucket:<LEVEL> (floor, not a CVSS score)`, or empty = unknown.
  final String severityBasis;
  final String? fixedVersion;
  final bool knownExploited;
  final bool malicious;
  final String source;

  /// Other ids for the same advisory (OSV `aliases`, e.g. a GHSA id
  /// whose alias is the CVE). KEV is keyed by CVE, so matching only
  /// [id] would miss every GHSA-primary finding.
  final List<String> aliases;

  /// Every id this advisory is known by, upper-cased for matching.
  Set<String> get allIds => {id.toUpperCase(), for (final a in aliases) a.toUpperCase()};

  Vulnerability copyWith({bool? knownExploited, String? source}) => Vulnerability(
    id: id,
    summary: summary,
    severity: severity,
    severityBasis: severityBasis,
    fixedVersion: fixedVersion,
    knownExploited: knownExploited ?? this.knownExploited,
    malicious: malicious,
    source: source ?? this.source,
    aliases: aliases,
  );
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

Finding prioritize(Component c, Vulnerability v, {bool reachable = false, List<Signal> signals = const []}) {
  final reasons = <String>[];
  var score = v.severity * 6; // up to 60 from severity
  if (v.severity > 0) {
    reasons.add(
      v.severityBasis.startsWith('bucket:')
          ? 'severity at least ${v.severity.toStringAsFixed(1)}/10 '
                '(${v.severityBasis})'
          : 'severity ${v.severity.toStringAsFixed(1)}/10'
                '${v.severityBasis.isEmpty ? '' : ' (${v.severityBasis})'}',
    );
  } else if (!v.malicious) {
    reasons.add('severity unknown (no CVSS score published)');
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
    reasons.add('no direct use found in supplied code (may still be transitive)');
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

/// One-line verdict. [issues] carries every incompleteness from the
/// manifest parse and threat-intel lookups; [kevChecked] is false when
/// the KEV catalog could not be read. With either set, the summary is
/// explicitly INCOMPLETE/UNKNOWN — an empty findings list then means
/// "not (fully) checked", never "no vulnerabilities", and a zero
/// known-exploited count is never stated as fact.
String summarizeFindings(List<Finding> findings, {List<ScanIssue> issues = const [], bool kevChecked = true}) {
  final incomplete = issues.isNotEmpty || !kevChecked;
  final banner = !incomplete
      ? ''
      : 'INCOMPLETE/UNKNOWN scan'
            '${issues.isEmpty ? '' : ': ${issues.map((i) => i.detail).join('; ')}'}'
            '${kevChecked ? '' : '; known-exploited (KEV) status UNKNOWN — catalog not checked'}. ';
  if (findings.isEmpty) {
    return incomplete
        ? '${banner}No findings were produced, but the scan did not '
              'complete, so this is not a clean result.'
        : 'No known vulnerabilities in the inventoried components.';
  }
  final reachable = findings.where((f) => f.reachable).length;
  final kev = findings.where((f) => f.vulnerability.knownExploited).length;
  final malicious = findings.where((f) => f.vulnerability.malicious).length;
  return '$banner${findings.length} known issue(s): $reachable affect code in use, '
      '${kevChecked ? '$kev known-exploited' : 'known-exploited UNKNOWN'}, '
      '$malicious malicious. '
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

  bool get applicable => finding.vulnerability.fixedVersion != null && !finding.vulnerability.malicious;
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
    diff = '- ${c.name}: ${c.version}\n+ ${c.name}: ${v.fixedVersion}  # fixes ${v.id}';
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
    evidenceBefore: '${f.priority} score ${f.score.toStringAsFixed(0)}/100; ${f.reasons.join('; ')}',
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
  const Snapshot({required this.at, required this.findingKeys, required this.componentKeys});
  final DateTime at;
  final Set<String> findingKeys;
  final Set<String> componentKeys;

  Map<String, Object?> toJson() => {
    'at': at.toIso8601String(),
    'findings': findingKeys.toList()..sort(),
    'components': componentKeys.toList()..sort(),
  };

  /// Strict: a snapshot whose key lists are missing, not lists, or
  /// over the cap is rejected whole (null) rather than silently
  /// truncated — a truncated snapshot would fabricate "resolved"
  /// alerts on the next diff. Callers surface the rejection via
  /// [SentinelMonitor.historyUnreadable].
  static Snapshot? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final at = DateTime.tryParse('${raw['at']}');
    if (at == null) return null;
    Set<String>? setOf(Object? v) {
      if (v is! List || v.length > 10000) return null;
      final out = <String>{};
      for (final e in v) {
        final s = sanitizeField(e, cap: 300);
        if (s.isEmpty) return null;
        out.add(s);
      }
      return out;
    }

    final findings = setOf(raw['findings']);
    final components = setOf(raw['components']);
    if (findings == null || components == null) return null;
    return Snapshot(at: at, findingKeys: findings, componentKeys: components);
  }
}

class MonitorAlert {
  const MonitorAlert(this.kind, this.detail);
  // new-finding, resolved, new-component, removed-component,
  // incomplete-scan
  final String kind;
  final String detail;
}

class SentinelMonitor {
  SentinelMonitor({List<Snapshot>? history, this.historyUnreadable = false}) : history = [...?history];
  final List<Snapshot> history;
  static const maxHistory = 100;

  /// True when persisted history existed but could not be read back
  /// whole (malformed, truncated, entries dropped). The next scan is
  /// then a new baseline of unknown provenance, not proof that
  /// previously known findings resolved.
  final bool historyUnreadable;

  /// Record a scan and return what changed versus the previous
  /// complete one. First complete scan is a baseline: no alerts.
  ///
  /// An incomplete scan ([issues] non-empty, or an incomplete
  /// [inventory]) is never recorded and never diffed: it cannot
  /// resolve findings, remove components, or become the baseline a
  /// later clean scan is compared against. It produces exactly one
  /// `incomplete-scan` alert saying why.
  List<MonitorAlert> record(
    Inventory inventory,
    List<Finding> findings, {
    DateTime? at,
    List<ScanIssue> issues = const [],
  }) {
    final allIssues = [...inventory.issues, ...issues];
    if (allIssues.isNotEmpty) {
      return [
        MonitorAlert(
          'incomplete-scan',
          'INCOMPLETE/UNKNOWN scan not recorded: '
              '${allIssues.map((i) => i.detail).join('; ')}. '
              'Previous findings are neither confirmed nor resolved.',
        ),
      ];
    }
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
    if (raw.trim().isEmpty) return SentinelMonitor();
    try {
      final truncated = raw.length > maxManifestChars;
      final decoded = jsonDecode(_bounded(raw));
      if (decoded is! List) {
        return SentinelMonitor(historyUnreadable: true);
      }
      final snapshots = <Snapshot>[];
      var unreadable = truncated || decoded.length > maxHistory;
      for (final entry in decoded.take(maxHistory)) {
        final snap = Snapshot.fromJson(entry);
        if (snap == null) {
          unreadable = true;
        } else {
          snapshots.add(snap);
        }
      }
      return SentinelMonitor(history: snapshots, historyUnreadable: unreadable);
    } catch (_) {
      return SentinelMonitor(historyUnreadable: true);
    }
  }
}
