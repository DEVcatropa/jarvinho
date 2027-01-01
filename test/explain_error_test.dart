import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jarvinho/app_controller.dart';
import 'package:jarvinho/core/storage/settings_store.dart';
import 'package:jarvinho/features/chat/chat_screen.dart';
import 'package:jarvinho/features/chat/explain_error.dart';
import 'package:jarvinho/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const dartTrace = '''
Unhandled exception:
StateError: Bad state: No element
#0      List.first (dart:core-patch/growable_array.dart:123:5)
#1      main (package:app/main.dart:10:15)
''';

void main() {
  group('looksLikeError', () {
    test('detects stack traces from common languages', () {
      expect(looksLikeError(dartTrace), isTrue);
      expect(
        looksLikeError(
          'Traceback (most recent call last):\n'
          '  File "app.py", line 3, in <module>\n'
          'ValueError: invalid literal',
        ),
        isTrue,
      );
      expect(
        looksLikeError(
          "TypeError: Cannot read properties of undefined (reading 'id')\n"
          '    at getUser (/srv/app/user.js:42:11)',
        ),
        isTrue,
      );
      expect(
        looksLikeError(
          'Exception in thread "main" java.lang.NullPointerException\n'
          '\tat com.example.Main.main(Main.java:12)',
        ),
        isTrue,
      );
    });

    test('detects compiler output and canonical one-line errors', () {
      expect(looksLikeError('error TS2304: Cannot find name Foo.'), isTrue);
      expect(looksLikeError("Error: Cannot find module 'left-pad'"), isTrue);
      expect(looksLikeError('BUILD FAILED in 3s'), isTrue);
      expect(
        looksLikeError('Null check operator used on a null value'),
        isTrue,
      );
    });

    test('detects a long or multi-line log that mentions an error', () {
      expect(
        looksLikeError(
          'starting server\nloading config\nrequest failed, giving up',
        ),
        isTrue,
      );
      expect(looksLikeError('lib/main.dart:10:5\nlib/home.dart:22:9'), isTrue);
    });

    test('does not offer to explain ordinary messages', () {
      expect(looksLikeError(''), isFalse);
      expect(looksLikeError('Hello, how are you?'), isFalse);
      expect(looksLikeError('Why does this error happen in my code?'), isFalse);
      expect(looksLikeError('Can you review my pull request?'), isFalse);
      expect(looksLikeError('void main() {\n  print("hi");\n}'), isFalse);
    });
  });

  group('explainErrorPrompt', () {
    test('wraps the paste in the ask, fenced and verbatim', () {
      final prompt = explainErrorPrompt(
        (error) => 'Explain the cause and the fix:\n\n$error',
        '  $dartTrace  ',
      );
      expect(prompt, startsWith('Explain the cause and the fix:\n\n```\n'));
      expect(prompt, contains('StateError: Bad state: No element'));
      expect(prompt, endsWith('\n```'));
    });

    test('the fence is longer than any backticks in the paste', () {
      final prompt = explainErrorPrompt(
        (error) => error,
        'error: see ```code``` here',
      );
      expect(prompt, startsWith('````\n'));
      expect(prompt, endsWith('\n````'));
      expect(prompt, contains('```code```'));
    });
  });

  testWidgets(
    'pasting a stack trace offers Explain error and sends the wrapped prompt',
    (tester) async {
      SharedPreferences.setMockInitialValues({'provider': 'compatible'});
      FlutterSecureStorage.setMockInitialValues({});
      final requests = <List<Map<String, dynamic>>>[];
      final app = AppController(
        SettingsStore(await SharedPreferences.getInstance()),
        inner: MockClient((request) async {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          requests.add((body['messages'] as List).cast<Map<String, dynamic>>());
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'choices': [
                  {
                    'message': {
                      'content':
                          'The list was empty. Check isEmpty before first.',
                    },
                  },
                ],
              }),
            ),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          home: ChatScreen(app: app),
        ),
      );

      // An ordinary message gets no offer.
      await tester.enterText(
        find.byType(TextField),
        'Why does this error happen?',
      );
      await tester.pump();
      expect(find.text('Explain error'), findsNothing);

      // A pasted trace does, and the input can hold it over several lines.
      expect(
        tester.widget<TextField>(find.byType(TextField)).maxLines,
        greaterThan(1),
      );
      await tester.enterText(find.byType(TextField), dartTrace);
      await tester.pump();
      expect(find.text('That looks like an error.'), findsOneWidget);
      await tester.tap(find.text('Explain error'));
      await tester.pumpAndSettle();

      // The chosen provider got the cause-and-fix prompt with the fenced
      // trace, through the normal chat flow, and the answer is shown.
      expect(requests, hasLength(1));
      final sent =
          requests.single.lastWhere((m) => m['role'] == 'user')['content']
              as String;
      expect(sent, contains('what caused it'));
      expect(sent, contains('how to fix it'));
      expect(sent, contains('```\nUnhandled exception:'));
      expect(sent, contains('#1      main (package:app/main.dart:10:15)'));
      expect(find.textContaining('The list was empty.'), findsOneWidget);
      // Input cleared, offer gone.
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      expect(find.text('Explain error'), findsNothing);
    },
  );
}
