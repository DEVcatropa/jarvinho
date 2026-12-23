import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jarvinho/core/l10n/language_pack.dart';
import 'package:jarvinho/core/l10n/pack_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

final template = parseArbTemplate(File('lib/l10n/app_en.arb').readAsStringSync());

String pack(Map<String, Object?> strings, {Map<String, Object?> extra = const {}, String locale = 'de'}) =>
    jsonEncode({'schema': 1, 'locale': locale, 'name': 'Deutsch', 'strings': strings, ...extra});

void expectRejected(String raw, {String locale = 'de'}) =>
    expect(() => validateLanguagePack(raw, locale, template), throwsA(isA<LanguagePackException>()));

void main() {
  test('accepts a valid partial pack', () {
    final p = validateLanguagePack(
      pack({
        'navSettings': 'Einstellungen',
        'errorMessage': 'Fehler: {message}',
        'githubOpenPrs': 'Offene PRs: {count}',
      }),
      'de',
      template,
    );
    expect(p.name, 'Deutsch');
    expect(p.strings['navSettings'], 'Einstellungen');
  });

  test('localized strings fall back to English', () {
    final l = PackLocalizations(
      LanguagePack('de', 'Deutsch', {'navSettings': 'Einstellungen', 'errorMessage': 'Fehler: {message}'}),
    );
    expect(l.navSettings, 'Einstellungen');
    expect(l.navChat, 'Chat'); // missing -> English
    expect(l.errorMessage('kaputt'), 'Fehler: kaputt');
    expect(l.githubOpenPrs(3), 'Open pull requests: 3');
  });

  test('PackLocalizations overrides every template key', () {
    final src = File('lib/core/l10n/pack_localizations.dart').readAsStringSync();
    for (final key in template.keys) {
      expect(src, contains("'$key'"), reason: 'missing override for $key');
    }
  });

  group('rejects malicious or broken packs', () {
    test('not JSON / wrong root', () {
      expectRejected('not json');
      expectRejected('[]');
      expectRejected('"x"');
    });
    test('unknown top-level fields (no code, no scripts)', () {
      expectRejected(pack({}, extra: {'script': 'alert(1)'}));
      expectRejected(pack({}, extra: {'onLoad': 'x'}));
    });
    test('wrong schema or locale', () {
      expectRejected(pack({}, extra: {'schema': 2}));
      expectRejected(pack({}, locale: 'fr'));
      expectRejected(pack({}, locale: '../../evil'), locale: '../../evil');
    });
    test('unknown keys', () {
      expectRejected(pack({'__proto__': 'x'}));
      expectRejected(pack({'notAKey': 'x'}));
    });
    test('non-string values', () {
      expectRejected(pack({'navChat': 42}));
      expectRejected(
        pack({
          'navChat': {'nested': 'x'},
        }),
      );
      expectRejected(
        pack({
          'navChat': ['x'],
        }),
      );
      expectRejected(pack({'navChat': null}));
    });
    test('too long or empty', () {
      expectRejected(pack({'navChat': 'a' * (maxValueLength + 1)}));
      expectRejected(pack({'navChat': ''}));
      expectRejected(jsonEncode({'schema': 1, 'locale': 'de', 'name': 'x' * 41, 'strings': {}}));
      expectRejected(pack({'navChat': 'a' * 300000}));
    });
    test('markup, links and control characters', () {
      expectRejected(pack({'navChat': '<script>alert(1)</script>'}));
      expectRejected(pack({'navChat': '<img src=x onerror=alert(1)>'}));
      expectRejected(pack({'navChat': 'javascript:alert(1)'}));
      expectRejected(pack({'navChat': 'see data:text/html,hi'}));
      expectRejected(pack({'navChat': 'tab\there'}));
      expectRejected(pack({'navChat': 'bell\u0007'}));
      expectRejected(pack({'navChat': 'abc\u202Edcba'})); // right-to-left override
      expectRejected(pack({'navChat': 'x\u2066y'}));
    });
    test('placeholders must match English exactly', () {
      expectRejected(pack({'errorMessage': 'Fehler'})); // missing
      expectRejected(pack({'errorMessage': 'Fehler: {msg}'})); // renamed
      expectRejected(pack({'errorMessage': 'Fehler: {message} {extra}'})); // extra
      expectRejected(pack({'navChat': 'Chat {message}'})); // none expected
      expectRejected(pack({'githubOpenPrs': '{count, plural, one{1} other{n}}'})); // ICU
      expectRejected(pack({'errorMessage': 'Fehler: {message'})); // stray brace
    });
  });

  group('LanguagePackService', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('downloads from the project repo, validates and caches', () async {
      late Uri asked;
      final client = MockClient((req) async {
        asked = req.url;
        return http.Response.bytes(utf8.encode(pack({'navChat': 'Unterhaltung'})), 200);
      });
      final prefs = await SharedPreferences.getInstance();
      final s = LanguagePackService(prefs, client: client, template: template);
      final p = await s.download('de');
      expect(
        asked.toString(),
        'https://raw.githubusercontent.com/DEVcatropa/jarvinho/main/l10n_packs/de.json',
      );
      expect(p.strings['navChat'], 'Unterhaltung');
      expect((await s.cached('de'))!.strings['navChat'], 'Unterhaltung');
    });

    test('rejects bad locale codes before any request', () async {
      var calls = 0;
      final client = MockClient((_) async {
        calls++;
        return http.Response('', 404);
      });
      final s = LanguagePackService(
        await SharedPreferences.getInstance(),
        client: client,
        template: template,
      );
      for (final bad in ['../secrets', 'de/../../x', 'DE', 'de-DE', '']) {
        await expectLater(s.download(bad), throwsA(isA<LanguagePackException>()));
      }
      expect(calls, 0);
    });

    test('a malicious download is not cached', () async {
      final client = MockClient((_) async => http.Response(pack({'navChat': '<b>x</b>'}), 200));
      final s = LanguagePackService(
        await SharedPreferences.getInstance(),
        client: client,
        template: template,
      );
      await expectLater(s.download('de'), throwsA(isA<LanguagePackException>()));
      expect(await s.cached('de'), isNull);
    });

    test('a tampered cache is discarded', () async {
      SharedPreferences.setMockInitialValues({
        'langpack.de': pack({'navChat': 'javascript:x'}),
      });
      final prefs = await SharedPreferences.getInstance();
      final s = LanguagePackService(prefs, template: template);
      expect(await s.cached('de'), isNull);
      expect(prefs.getString('langpack.de'), isNull);
    });
  });

  group('packs shipped in l10n_packs/', () {
    final files = Directory('l10n_packs')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'))
        .toList();

    test('every shipped pack passes the validator', () {
      expect(files, isNotEmpty);
      for (final f in files) {
        final locale = f.uri.pathSegments.last.replaceAll('.json', '');
        final pack = validateLanguagePack(f.readAsStringSync(), locale, template);
        expect(pack.locale, locale, reason: f.path);
        expect(pack.strings, isNotEmpty, reason: f.path);
      }
    });

    test('the Hindi pack covers every template key', () {
      final pack = validateLanguagePack(
        File('l10n_packs/hi.json').readAsStringSync(),
        'hi',
        template,
      );
      expect(pack.name, 'हिन्दी');
      expect(pack.strings.keys.toSet(), template.keys.toSet());
      expect(pack.strings['navSettings'], 'सेटिंग्स');
      expect(pack.strings['errorMessage'], contains('{message}'));
      expect(pack.strings['githubOpenPrs'], contains('{count}'));
    });

    test('the German pack covers every template key', () {
      final pack = validateLanguagePack(
        File('l10n_packs/de.json').readAsStringSync(),
        'de',
        template,
      );
      expect(pack.name, 'Deutsch');
      expect(pack.strings.keys.toSet(), template.keys.toSet());
      expect(pack.strings['navSettings'], 'Einstellungen');
      expect(pack.strings['errorMessage'], contains('{message}'));
      expect(pack.strings['githubOpenPrs'], contains('{count}'));
    });
  });
}
