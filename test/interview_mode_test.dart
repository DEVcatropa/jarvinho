import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jarvinho/app_controller.dart';
import 'package:jarvinho/core/llm/llm_provider.dart';
import 'package:jarvinho/core/storage/settings_store.dart';
import 'package:jarvinho/features/interview/interview_engine.dart';
import 'package:jarvinho/features/interview/interview_screen.dart';
import 'package:jarvinho/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Scripted provider: each entry is one reply, null makes that call fail.
class FakeProvider implements LlmProvider {
  FakeProvider(this.replies);

  final List<String?> replies;
  final calls = <(List<ChatMessage>, String?)>[];
  var _next = 0;

  @override
  Future<String> complete(List<ChatMessage> messages, {String? system}) async {
    calls.add((messages, system));
    final reply = replies[_next++];
    if (reply == null) throw LlmException('HTTP 503');
    return reply;
  }
}

InterviewEngine engineWith(FakeProvider provider) => InterviewEngine(
  provider: provider,
  topic: 'Algorithms',
  level: InterviewLevel.intermediate,
  languageName: 'English',
);

void main() {
  group('InterviewEngine', () {
    test('asks, corrects with a score, asks the next and summarizes', () async {
      final provider = FakeProvider([
        'What does a list keep in order?',
        'Right: the items stay in order. Mention indexing too.\nSCORE: 8/10',
        'When would you pick a map over a list?',
        'Good, but name the lookup cost.\nSCORE: 6/10',
        'Solid basics. Study lookup costs next.',
      ]);
      final engine = engineWith(provider);

      expect(await engine.start(), 'What does a list keep in order?');
      // The interviewer prompt carries the topic, level and language.
      expect(provider.calls.first.$2, contains('Algorithms'));
      expect(provider.calls.first.$2, contains('intermediate'));
      expect(provider.calls.first.$2, contains('English'));

      final first = await engine.answer(
        'The items, in the order they were added.',
      );
      expect(
        first.feedback,
        'Right: the items stay in order. Mention indexing too.',
      );
      expect(first.score, 8);
      expect(engine.answeredCount, 1);
      expect(engine.averageScore, 8);

      expect(
        await engine.nextQuestion(),
        'When would you pick a map over a list?',
      );
      // The next question is asked with the earlier exchange as context.
      final context = provider.calls[2].$1.map((m) => m.text).join('\n');
      expect(context, contains('What does a list keep in order?'));
      expect(context, contains('in the order they were added'));

      final second = await engine.answer('When I look values up by a name.');
      expect(second.score, 6);
      expect(engine.averageScore, 7);

      expect(await engine.summary(), 'Solid basics. Study lookup costs next.');
      // The summary request tells the model the scores.
      expect(provider.calls.last.$1.last.text, contains('8, 6'));
    });

    test(
      'a correction without a score line still counts as answered',
      () async {
        final engine = engineWith(
          FakeProvider(['Name a sorting method.', 'That works.']),
        );
        await engine.start();
        final turn = await engine.answer('Bubble sort.');
        expect(turn.feedback, 'That works.');
        expect(turn.score, isNull);
        expect(engine.answeredCount, 1);
        expect(engine.averageScore, isNull);
      },
    );

    test('a failed correction leaves the question open for a retry', () async {
      final engine = engineWith(
        FakeProvider(['Name a sorting method.', null, 'Fine.\nSCORE: 5/10']),
      );
      await engine.start();
      await expectLater(
        engine.answer('Bubble sort.'),
        throwsA(isA<LlmException>()),
      );
      expect(engine.turns.single.answer, isNull);
      expect(engine.answeredCount, 0);
      final turn = await engine.answer('Bubble sort.');
      expect(turn.score, 5);
    });

    test('steps out of order are refused', () async {
      final engine = engineWith(FakeProvider(['First question?']));
      await expectLater(engine.answer('Too soon.'), throwsStateError);
      await engine.start();
      await expectLater(engine.start(), throwsStateError);
      await expectLater(engine.nextQuestion(), throwsStateError);
    });

    test('parseScore clamps and strips only the score line', () {
      expect(parseScore('Great answer.\nSCORE: 12/10'), ('Great answer.', 10));
      expect(parseScore('No mark here.'), ('No mark here.', null));
    });
  });

  group('InterviewScreen', () {
    Future<void> open(WidgetTester tester, List<String?> replies) async {
      SharedPreferences.setMockInitialValues({'provider': 'compatible'});
      FlutterSecureStorage.setMockInitialValues({});
      final queue = replies.iterator;
      final app = AppController(
        SettingsStore(await SharedPreferences.getInstance()),
        inner: MockClient((request) async {
          expect(queue.moveNext(), isTrue);
          if (queue.current == null) return http.Response('{}', 503);
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'choices': [
                  {
                    'message': {'content': queue.current},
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
          home: InterviewScreen(app: app),
        ),
      );
    }

    testWidgets('topic and level choice, answer, score, next, summary', (
      tester,
    ) async {
      await open(tester, [
        'What does a list keep in order?',
        'Right: the items stay in order.\nSCORE: 8/10',
        'When would you pick a map over a list?',
        'Good, but name the lookup cost.\nSCORE: 6/10',
        'Solid basics. Study lookup costs next.',
      ]);
      await tester.tap(find.text('Algorithms'));
      await tester.tap(find.text('Intermediate'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start'));
      await tester.pumpAndSettle();
      expect(find.text('Question 1'), findsOneWidget);
      expect(find.text('What does a list keep in order?'), findsOneWidget);

      await tester.enterText(
        find.byType(TextField),
        'The items, in the order they were added.',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Send answer'));
      await tester.pumpAndSettle();
      expect(find.text('Feedback'), findsOneWidget);
      expect(find.text('Right: the items stay in order.'), findsOneWidget);
      expect(find.text('Score: 8/10'), findsOneWidget);

      await tester.tap(find.text('Next question'));
      await tester.pumpAndSettle();
      expect(find.text('Question 2'), findsOneWidget);
      expect(
        find.text('When would you pick a map over a list?'),
        findsOneWidget,
      );

      await tester.enterText(
        find.byType(TextField),
        'When I look values up by a name.',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Send answer'));
      await tester.pumpAndSettle();
      expect(find.text('Score: 6/10'), findsOneWidget);

      await tester.tap(find.text('End and summarize'));
      await tester.pumpAndSettle();
      expect(find.text('Summary'), findsOneWidget);
      expect(
        find.text('Solid basics. Study lookup costs next.'),
        findsOneWidget,
      );
      expect(find.text('Questions answered: 2'), findsOneWidget);
      expect(find.text('Average score: 7.0/10'), findsOneWidget);

      await tester.tap(find.text('New practice'));
      await tester.pumpAndSettle();
      expect(find.text('Start'), findsOneWidget);
    });

    testWidgets('without a configured provider it says so and stays on setup', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({'provider': 'anthropic'});
      FlutterSecureStorage.setMockInitialValues({});
      final app = AppController(
        SettingsStore(await SharedPreferences.getInstance()),
      );
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          home: InterviewScreen(app: app),
        ),
      );
      await tester.tap(find.text('Start'));
      await tester.pumpAndSettle();
      expect(
        find.text('Set up an AI provider in Settings first.'),
        findsOneWidget,
      );
      expect(find.text('Start'), findsOneWidget);
    });
  });
}
