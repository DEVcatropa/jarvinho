import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jarvinho/core/net/host_allowlist.dart';
import 'package:jarvinho/core/security/site_check.dart';

void main() {
  test('accepts only public website addresses', () {
    expect(publicHost(' https://Exemplo.com.br/login?x=1 '), 'exemplo.com.br');
    expect(publicHost('example.com'), 'example.com');
    for (final bad in ['', 'localhost', '192.168.0.1', 'http://10.0.0.2', 'router.local', 'ftp://a.com', 'a@b.com', 'oi']) {
      expect(publicHost(bad), isNull, reason: bad);
    }
  });

  test('sends only the host and keeps the failed checks', () async {
    final urls = <String>[];
    final client = AllowlistClient(() => const [], () => false, MockClient((r) async {
      urls.add('${r.method} ${r.url}');
      return http.Response(jsonEncode({
        'scan': {'grade': 'D', 'tests_passed': 1, 'tests_quantity': 2},
        'tests': {
          'a': {'title': 'CSP', 'pass': false, 'score_description': '<p>Not <code>set</code></p>', 'recommendation': '<p>Set it</p>'},
          'b': {'title': 'HSTS', 'pass': true, 'score_description': 'ok', 'recommendation': ''},
          'c': {'title': 'Cookies', 'pass': null, 'score_description': 'none', 'recommendation': ''},
        },
      }), 200);
    }));
    final check = await checkSite('example.com', client);
    expect(urls, [
      'POST https://observatory-api.mdn.mozilla.net/api/v2/scan?host=example.com',
      'GET https://observatory-api.mdn.mozilla.net/api/v2/analyze?host=example.com',
    ]);
    expect(check.weakPoints, {'CSP': 'Not set Set it'});
    expect(siteCheckPrompt('example.com', check), contains('grade D, 1 of 2'));
  });

  test('a site that cannot be checked is an error, not a good grade', () {
    final client = MockClient((_) async => http.Response('{"error":"scan-failed"}', 422));
    expect(checkSite('example.com', client), throwsA(isA<http.ClientException>()));
  });
}
