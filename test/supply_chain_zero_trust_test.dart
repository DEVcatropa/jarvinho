import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jarvinho/app_controller.dart';
import 'package:jarvinho/core/net/host_allowlist.dart';
import 'package:jarvinho/core/storage/settings_store.dart';
import 'package:jarvinho/features/mcp/mcp_client.dart';
import 'package:jarvinho/features/mcp/mcp_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:jarvinho/core/security/sha256.dart';
import 'package:jarvinho/features/sentinel/sentinel.dart';
import 'package:jarvinho/features/sentinel/threat_intel.dart';
import 'package:jarvinho/features/update/update_check.dart';

void main() {
  group('host allowlist zero-trust', () {
    bool ok(String url, [List<String> user = const []]) =>
        isAllowedRequest(Uri.parse(url), user, allowLanHttp: true);

    test('fixed hosts: default port only, no userinfo', () {
      expect(ok('https://api.openai.com/v1/models'), isTrue);
      expect(ok('https://api.openai.com:443/v1/models'), isTrue);
      // A non-443 port is a different service, not the provider.
      expect(ok('https://api.openai.com:8443/v1/models'), isFalse);
      expect(ok('https://api.openai.com:22/'), isFalse);
      // Embedded credentials are refused even on an allowed host.
      expect(ok('https://user:pass@api.openai.com/v1'), isFalse);
      expect(
        ok('https://user@192.168.0.10:11434/api', ['http://192.168.0.10:11434']),
        isFalse,
      );
      // github.com in general is not on the shared allowlist.
      expect(ok('https://github.com/DEVcatropa/jarvinho'), isFalse);
    });

    test('redirect to a non-allowlisted host is blocked, never sent', () async {
      final seen = <String>[];
      final inner = MockClient((req) async {
        seen.add(req.url.toString());
        expect(req.followRedirects, isFalse);
        return http.Response('', 302, headers: {'location': 'https://evil.example/steal'});
      });
      final client = AllowlistClient(() => const [], () => false, inner);
      await expectLater(
        client.get(Uri.parse('https://api.github.com/repos/a/b')),
        throwsA(isA<http.ClientException>()),
      );
      expect(seen, ['https://api.github.com/repos/a/b']);
    });

    test('redirect downgrade to http and to userinfo URL blocked', () async {
      for (final location in [
        'http://api.github.com/repos/a/b',
        'https://user:pass@api.github.com/repos/a/b',
        'https://api.github.com:8443/repos/a/b',
      ]) {
        final inner = MockClient(
          (_) async => http.Response('', 301, headers: {'location': location}),
        );
        final client = AllowlistClient(() => const [], () => false, inner);
        await expectLater(
          client.get(Uri.parse('https://api.github.com/repos/a/b')),
          throwsA(isA<http.ClientException>()),
          reason: location,
        );
      }
    });

    test('allowed redirect followed, credentials stripped cross-host', () async {
      final requests = <http.BaseRequest>[];
      final inner = MockClient((req) async {
        requests.add(req);
        if (req.url.host == 'api.github.com') {
          return http.Response('', 302, headers: {
            'location': 'https://raw.githubusercontent.com/DEVcatropa/jarvinho/main/x.json',
          });
        }
        return http.Response('ok', 200);
      });
      final client = AllowlistClient(() => const [], () => false, inner);
      final res = await client.get(
        Uri.parse('https://api.github.com/repos/a/b'),
        headers: {'authorization': 'Bearer secret', 'accept': 'application/json'},
      );
      expect(res.body, 'ok');
      expect(requests.length, 2);
      expect(requests[1].headers.containsKey('authorization'), isFalse);
      expect(requests[1].headers['accept'], 'application/json');
    });

    test('redirect loop capped; caller opt-out returns raw 3xx', () async {
      var calls = 0;
      final inner = MockClient((_) async {
        calls++;
        return http.Response('', 302, headers: {'location': '/loop'});
      });
      final client = AllowlistClient(() => const [], () => false, inner);
      await expectLater(
        client.get(Uri.parse('https://api.github.com/loop')),
        throwsA(isA<http.ClientException>()),
      );
      expect(calls, AllowlistClient.maxRedirects + 1);

      final req = http.Request('GET', Uri.parse('https://api.github.com/x'))
        ..followRedirects = false;
      final res = await client.send(req);
      expect(res.statusCode, 302);
    });

    test('307 preserves POST body to same allowed host', () async {
      final bodies = <String>[];
      final inner = MockClient((req) async {
        bodies.add(req.body);
        if (req.url.path == '/a') {
          return http.Response('', 307, headers: {'location': '/b'});
        }
        return http.Response('done', 200);
      });
      final client = AllowlistClient(() => const [], () => false, inner);
      final res = await client.post(Uri.parse('https://api.osv.dev/a'), body: '{"q":1}');
      expect(res.body, 'done');
      expect(bodies, ['{"q":1}', '{"q":1}']);
    });
  });

  test('disabled MCP server URL is not allowlisted; enabled is', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    final sent = <String>[];
    final inner = MockClient((req) async {
      sent.add(req.url.toString());
      return http.Response('{}', 200);
    });
    final app = AppController(
      SettingsStore(await SharedPreferences.getInstance()),
      inner: inner,
    );
    const url = 'https://mcp.example.com/mcp';
    await app.mcp.save([
      const McpServer(
        id: url,
        name: 'Example',
        url: url,
        tools: [McpTool('search')],
        // No enabled tools: disabled server, no network reach.
      ),
    ]);
    await expectLater(
      app.client.get(Uri.parse(url)),
      throwsA(isA<http.ClientException>()),
    );
    expect(sent, isEmpty);

    await app.mcp.save([
      const McpServer(
        id: url,
        name: 'Example',
        url: url,
        tools: [McpTool('search')],
        enabledTools: {'search'},
      ),
    ]);
    final res = await app.client.get(Uri.parse(url));
    expect(res.statusCode, 200);
    expect(sent, [url]);
  });

  group('Sentinel OSV honesty', () {
    const http120 = Component(name: 'http', version: '1.2.0', ecosystem: 'pub');

    test('CVSS v3 vector computed, not unknown', () {
      // Known vector: network, low complexity, no privs/UI, scope
      // unchanged, high C/I/A => 9.8.
      expect(
        cvssV3BaseScore('CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H'),
        9.8,
      );
      expect(
        cvssV3BaseScore('CVSS:3.1/AV:L/AC:H/PR:H/UI:R/S:U/C:L/I:N/A:N'),
        1.8,
      );
      expect(cvssV3BaseScore('CVSS:4.0/AV:N/AC:L/AT:N/PR:N/UI:N/VC:H/VI:H/VA:H/SC:N/SI:N/SA:N'), isNull);
      expect(cvssV3BaseScore('not a vector'), isNull);
      final v = parseOsvVuln({
        'id': 'GHSA-aaaa-bbbb-cccc',
        'aliases': ['CVE-2026-0001'],
        'severity': [
          {'type': 'CVSS_V3', 'score': 'CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H'},
        ],
        'database_specific': {'severity': 'MODERATE'},
      }, component: http120)!;
      expect(v.severity, 9.8);
      expect(v.severityBasis, 'cvss-v3');
      expect(v.aliases, ['CVE-2026-0001']);
    });

    test('CVSS v2 vector computed; bucket is a labelled floor', () {
      expect(cvssV2BaseScore('AV:N/AC:L/Au:N/C:P/I:P/A:P'), 7.5);
      final bucketOnly = parseOsvVuln({
        'id': 'GHSA-dddd-eeee-ffff',
        'database_specific': {'severity': 'HIGH'},
      }, component: http120)!;
      expect(bucketOnly.severity, 7);
      expect(bucketOnly.severityBasis, contains('floor, not a CVSS score'));
      final finding = prioritize(http120, bucketOnly, reachable: true);
      expect(finding.reasons.join(' '), contains('at least 7.0/10'));
    });

    test('fixedVersion: only this package, this interval, smallest fix', () {
      final v = parseOsvVuln({
        'id': 'GHSA-1111-2222-3333',
        'affected': [
          {
            'package': {'name': 'other', 'ecosystem': 'Pub'},
            'ranges': [
              {
                'type': 'ECOSYSTEM',
                'events': [
                  {'introduced': '0'},
                  {'fixed': '9.9.9'},
                ],
              },
            ],
          },
          {
            'package': {'name': 'http', 'ecosystem': 'Pub'},
            'ranges': [
              {
                'type': 'GIT',
                'events': [
                  {'introduced': '0'},
                  {'fixed': 'a' * 40},
                ],
              },
              {
                'type': 'ECOSYSTEM',
                'events': [
                  {'introduced': '0'},
                  {'fixed': '1.2.1'},
                  {'introduced': '2.0.0'},
                  {'fixed': '2.0.1'},
                ],
              },
            ],
          },
        ],
      }, component: http120)!;
      expect(v.fixedVersion, '1.2.1');

      // Installed version outside every fixed interval: no fix claim.
      final outside = parseOsvVuln({
        'id': 'GHSA-4444-5555-6666',
        'affected': [
          {
            'package': {'name': 'http', 'ecosystem': 'Pub'},
            'ranges': [
              {
                'type': 'ECOSYSTEM',
                'events': [
                  {'introduced': '0'},
                  {'fixed': '1.0.0'},
                ],
              },
            ],
          },
        ],
      }, component: http120)!;
      expect(outside.fixedVersion, isNull);
    });

    test('KEV matches through GHSA alias to CVE', () {
      final applied = applyKev({
        http120.key: [
          const Vulnerability(
            id: 'GHSA-aaaa-bbbb-cccc',
            severity: 9.8,
            severityBasis: 'cvss-v3',
            aliases: ['CVE-2026-0001'],
            fixedVersion: '1.2.1',
          ),
        ],
      }, {'cve-2026-0001'});
      final v = applied[http120.key]!.single;
      expect(v.knownExploited, isTrue);
      expect(v.fixedVersion, '1.2.1');
      expect(v.aliases, ['CVE-2026-0001']);
      expect(v.source, contains('KEV'));
    });

    test('EUVD: pagination, fuzzy matches and aliases are honest', () {
      final result = parseEuvdDetailed(
        jsonEncode({
          'total': 57,
          'items': [
            {
              'id': 'EUVD-2026-1',
              'description': 'http package request smuggling',
              'baseScore': 8.1,
              'aliases': 'CVE-2026-0002',
            },
            {
              'id': 'EUVD-2026-2',
              'description': 'totally unrelated product flaw',
              'baseScore': 9.9,
            },
          ],
        }),
        packageName: 'http',
      );
      expect(result.vulns.single.id, 'EUVD-2026-1');
      expect(result.vulns.single.aliases, contains('CVE-2026-0002'));
      expect(result.isComplete, isFalse);
      expect(result.issues.map((i) => i.kind), containsAll(['intel-cap', 'unverified-match']));
    });
  });

  group('SBOM source integrity + purl', () {
    test('pubspec.lock sha256 pin and hosted source in both SBOMs', () {
      final sha = 'a' * 64;
      final inv = parseManifest('pubspec.lock', '''
packages:
  http:
    dependency: "direct main"
    description:
      name: http
      sha256: "$sha"
      url: "https://pub.dev"
    source: hosted
    version: "1.2.0"
  local_pkg:
    dependency: "direct main"
    description:
      path: "../local_pkg"
      relative: true
    source: path
    version: "0.1.0"
sdks:
  dart: ">=3.0.0 <4.0.0"
''');
      final httpC = inv.components.firstWhere((c) => c.name == 'http');
      expect(httpC.integrity, 'sha256:$sha');
      expect(httpC.sourceKind, 'registry');
      expect(httpC.purlOrNull, 'pkg:pub/http@1.2.0');
      final local = inv.components.firstWhere((c) => c.name == 'local_pkg');
      expect(local.sourceKind, 'path');
      expect(local.purlOrNull, isNull);

      final cdx = jsonEncode(inv.toCycloneDx());
      expect(cdx, contains('"alg":"SHA-256"'));
      expect(cdx, contains(sha));
      expect(cdx, contains('jarvinho:purl-omitted'));
      expect(cdx, isNot(contains('pkg:pub/local_pkg')));
      final spdx = jsonEncode(inv.toSpdx());
      expect(spdx, contains('"algorithm":"SHA256"'));
      expect(spdx, contains('https://pub.dev'));
    });

    test('npm scoped purl, integrity base64 -> hex, linked package no purl', () {
      final digest = base64Encode(List.filled(64, 0xab));
      final inv = parseManifest(
        'package-lock.json',
        jsonEncode({
          'packages': {
            '': {'name': 'app'},
            'node_modules/@scope/pkg': {
              'version': '1.0.0',
              'resolved': 'https://registry.npmjs.org/@scope/pkg/-/pkg-1.0.0.tgz',
              'integrity': 'sha512-$digest',
            },
            'node_modules/linked': {'version': '0.0.1', 'link': true},
          },
        }),
      );
      final scoped = inv.components.firstWhere((c) => c.name == '@scope/pkg');
      expect(scoped.purlOrNull, 'pkg:npm/%40scope/pkg@1.0.0');
      expect(scoped.hasIntegrity, isTrue);
      final cdx = jsonEncode(inv.toCycloneDx());
      expect(cdx, contains('"alg":"SHA-512"'));
      expect(cdx, contains('ab' * 64));
      final linked = inv.components.firstWhere((c) => c.name == 'linked');
      expect(linked.purlOrNull, isNull);
    });

    test('cargo checksum/git source, requirements hash, go/pypi purls', () {
      final cargo = parseManifest('Cargo.lock', '''
[[package]]
name = "serde"
version = "1.0.200"
source = "registry+https://github.com/rust-lang/crates.io-index"
checksum = "${'b' * 64}"

[[package]]
name = "forked"
version = "0.1.0"
source = "git+https://github.com/example/forked#${'c' * 40}"
''');
      expect(cargo.components.firstWhere((c) => c.name == 'serde').integrity, 'sha256:${'b' * 64}');
      expect(cargo.components.firstWhere((c) => c.name == 'forked').sourceKind, 'git');
      expect(cargo.components.firstWhere((c) => c.name == 'forked').purlOrNull, isNull);

      final pypi = parseManifest(
        'requirements.txt',
        'Django==5.0 --hash=sha256:${'d' * 64}\n',
      );
      expect(pypi.components.single.integrity, 'sha256:${'d' * 64}');
      expect(pypi.components.single.purlOrNull, 'pkg:pypi/django@5.0');

      const go = Component(
        name: 'github.com/pkg/errors',
        version: 'v0.9.1',
        ecosystem: 'go',
        sourceKind: 'registry',
      );
      expect(go.purlOrNull, 'pkg:golang/github.com/pkg/errors@v0.9.1');
      // Unpinned components say so in the SBOM instead of implying a pin.
      final cdx = jsonEncode(const Inventory([go]).toCycloneDx());
      expect(cdx, contains('"jarvinho:integrity","value":"unpinned"'));
    });
  });

  group('verified update provenance', () {
    test('pinned repo/tag/asset paths only', () {
      expect(
        isPinnedReleaseAssetUrl(
          Uri.parse(
            'https://github.com/DEVcatropa/jarvinho/releases/download/v0.7.0/jarvinho-v0.7.0.apk',
          ),
          'v0.7.0',
          'jarvinho-v0.7.0.apk',
        ),
        isTrue,
      );
      for (final bad in [
        'https://github.com/evil/jarvinho/releases/download/v0.7.0/jarvinho-v0.7.0.apk',
        'https://github.com/DEVcatropa/jarvinho/releases/download/v0.6.0/jarvinho-v0.7.0.apk',
        'https://objects.githubusercontent.com/x/jarvinho-v0.7.0.apk',
        'https://user@github.com/DEVcatropa/jarvinho/releases/download/v0.7.0/jarvinho-v0.7.0.apk',
      ]) {
        expect(
          isPinnedReleaseAssetUrl(Uri.parse(bad), 'v0.7.0', 'jarvinho-v0.7.0.apk'),
          isFalse,
          reason: bad,
        );
      }
      expect(
        isAllowedUpdateRequestUrl(
          Uri.parse('https://api.github.com/repos/DEVcatropa/jarvinho/releases/latest'),
        ),
        isTrue,
      );
      expect(
        isAllowedUpdateRequestUrl(Uri.parse('https://github.com/DEVcatropa/jarvinho')),
        isFalse,
      );
    });

    test('draft/prerelease/loose tags and wrong APK name refused', () {
      Map<String, Object?> payload(Map<String, Object?> extra) => {
        'tag_name': 'v0.7.0',
        'assets': [
          {
            'name': 'jarvinho-v0.7.0.apk',
            'browser_download_url':
                'https://github.com/DEVcatropa/jarvinho/releases/download/v0.7.0/jarvinho-v0.7.0.apk',
            'size': 3,
          },
        ],
        ...extra,
      };
      expect(parseReleaseInfo(payload({}))?.apkAsset, isNotNull);
      expect(parseReleaseInfo(payload({'draft': true})), isNull);
      expect(parseReleaseInfo(payload({'prerelease': true})), isNull);
      expect(parseReleaseInfo(payload({'tag_name': 'v0.7.0-evil'})), isNull);
      final wrongName = payload({});
      (wrongName['assets'] as List).first['name'] = 'other-v0.7.0.apk';
      expect(parseReleaseInfo(wrongName)?.apkAsset, isNull);
    });

    test('update client follows github redirect to CDN, blocks elsewhere', () async {
      final apk = utf8.encode('apk-bytes');
      final inner = MockClient((req) async {
        final url = req.url.toString();
        if (url.contains('api.github.com')) {
          return http.Response(
            jsonEncode({
              'tag_name': 'v0.7.0',
              'assets': [
                {
                  'name': 'jarvinho-v0.7.0.apk',
                  'browser_download_url':
                      'https://github.com/DEVcatropa/jarvinho/releases/download/v0.7.0/jarvinho-v0.7.0.apk',
                  'size': apk.length,
                },
                {
                  'name': 'jarvinho-v0.7.0.apk.sha256',
                  'browser_download_url':
                      'https://github.com/DEVcatropa/jarvinho/releases/download/v0.7.0/jarvinho-v0.7.0.apk.sha256',
                  'size': 90,
                },
              ],
            }),
            200,
          );
        }
        if (req.url.host == 'github.com') {
          return http.Response('', 302, headers: {
            'location':
                'https://release-assets.githubusercontent.com/asset${req.url.path}',
          });
        }
        if (url.endsWith('.sha256')) {
          return http.Response('${sha256Hex(apk)}  jarvinho-v0.7.0.apk\n', 200);
        }
        return http.Response.bytes(apk, 200);
      });
      final update = await fetchVerifiedUpdate(
        updateClient(inner),
        currentVersion: jarvinhoVersion,
      );
      expect(update?.tag, 'v0.7.0');
      expect(update?.bytes, apk);
    });
  });
}
