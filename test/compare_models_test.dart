import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jarvinho/app_controller.dart';
import 'package:jarvinho/core/llm/gemini_provider.dart';
import 'package:jarvinho/core/llm/llm_provider.dart';
import 'package:jarvinho/core/storage/settings_store.dart';
import 'package:jarvinho/features/chat/chat_screen.dart';
import 'package:jarvinho/features/compare/compare_screen.dart';
import 'package:jarvinho/features/compare/compare_service.dart';
import 'package:jarvinho/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeProvider implements LlmProvider {
  FakeProvider(this.reply, {this.error, this.gate});

  final String reply;
  final Object? error;
  final Completer<void>? gate;
  List<ChatMessage>? seen;
  String? seenSystem;

  @override
  Future<String> complete(List<ChatMessage> messages, {String? system}) async {
    seen = messages;
    seenSystem = system;
    if (gate != null) await gate!.future;
    if (error != null) throw error!;
    return reply;
  }
}

CompareEntry entry(String name, LlmProvider provider) =>
    CompareEntry(name: name, model: '$name-model', provider: provider);

Future<AppController> makeApp({
  Map<String, Object> prefs = const {},
  Map<String, String> secrets = const {},
  http.Client? inner,
}) async {
  SharedPreferences.setMockInitialValues(prefs);
  FlutterSecureStorage.setMockInitialValues(secrets);
  return AppController(SettingsStore(await SharedPreferences.getInstance()), inner: inner);
}

Widget wrap(Widget home) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: const Locale('en'),
  home: home,
);

void main() {
  group('compareAnswers', () {
    test('asks everyone the same question and yields each as it lands', () async {
      final gate = Completer<void>();
      final fast = FakeProvider('fast answer');
      final slow = FakeProvider('slow answer', gate: gate);
      final failing = FakeProvider('', error: LlmException('HTTP 503'));
      final odd = FakeProvider('', error: StateError('do not show this'));
      final outcomes = <CompareOutcome>[];
      final done = compareAnswers(
        [entry('Fast', fast), entry('Slow', slow), entry('Down', failing), entry('Odd', odd)],
        'Why?',
        system: 'be brief',
      ).listen(outcomes.add).asFuture<void>();

      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      // The slow one is still out; the rest already landed, failures included.
      expect(outcomes.map((o) => o.entry.name), containsAll(['Fast', 'Down', 'Odd']));
      expect(outcomes, hasLength(3));
      final byName = {for (final o in outcomes) o.entry.name: o};
      expect(byName['Fast']!.answer, 'fast answer');
      expect(byName['Down']!.error, 'HTTP 503');
      expect(byName['Odd']!.error, ''); // not safe to show: the screen words it
      for (final fake in [fast, slow, failing, odd]) {
        expect(fake.seen!.map((m) => (m.role, m.text)), [('user', 'Why?')]);
        expect(fake.seenSystem, 'be brief');
      }

      gate.complete();
      await done;
      expect(outcomes, hasLength(4));
      expect(outcomes.last.answer, 'slow answer');
    });

    test('an empty answer counts as no answer', () async {
      final outcomes = await compareAnswers([entry('Quiet', FakeProvider('  '))], 'Why?').toList();
      expect(outcomes.single.answer, isNull);
      expect(outcomes.single.error, '');
    });

    test('no entries, no outcomes', () async {
      expect(await compareAnswers(const [], 'Why?').toList(), isEmpty);
    });
  });

  group('configuredProviders', () {
    test('only the hosted AIs with a saved key, chosen model kept, defaults for the rest', () async {
      final app = await makeApp(
        prefs: {'provider': 'anthropic', 'model': 'claude-opus-5-5'},
        secrets: {'anthropicKey': 'a', 'geminiKey': 'g', 'openaiKey': ''},
      );
      final configured = await app.configuredProviders(demoReply: 'demo');
      // Demo, the compatible server and Ollama are not chosen, so their
      // built-in addresses are never used; OpenAI has no key saved.
      expect(configured.map((c) => c.kind), [ProviderKind.anthropic, ProviderKind.gemini]);
      expect(configured.map((c) => c.model), ['claude-opus-5-5', GeminiProvider.defaultModel]);
    });

    test('a chosen Ollama joins the keyed AIs', () async {
      final app = await makeApp(
        prefs: {
          'provider': 'ollama',
          'model': 'qwen2.5-coder',
          'ollamaUrl': 'http://192.168.0.10:11434',
          'allowLanHttp': true,
        },
        secrets: {'openaiKey': 'o'},
      );
      final configured = await app.configuredProviders(demoReply: 'demo');
      expect(configured.map((c) => c.kind), [ProviderKind.openai, ProviderKind.ollama]);
      expect(configured.last.model, 'qwen2.5-coder');
    });

    test('a bad chosen address drops only that AI', () async {
      final app = await makeApp(
        prefs: {'provider': 'compatible', 'model': 'some-model', 'compatibleUrl': 'http://example.com/v1'},
        secrets: {'anthropicKey': 'a'},
      );
      final configured = await app.configuredProviders(demoReply: 'demo');
      expect(configured.map((c) => c.kind), [ProviderKind.anthropic]);
      expect(await app.provider(demoReply: 'demo'), isNull);
    });

    test('demo alone when chosen and nothing else is set up', () async {
      final app = await makeApp();
      final configured = await app.configuredProviders(demoReply: 'canned');
      expect(configured.map((c) => c.kind), [ProviderKind.demo]);
      expect(await configured.single.provider.complete(const [ChatMessage('user', 'hi')]), 'canned');
    });

    test('providersByKind is the hosted AIs by name, demo only as a fallback', () async {
      final keyed = await makeApp(secrets: {'anthropicKey': 'a', 'geminiKey': 'g'});
      // Demo is chosen by default, but the robot team never plans or
      // verifies with the canned answer when a real AI is set up.
      expect((await keyed.providersByKind(demoReply: 'canned')).keys, ['anthropic', 'gemini']);
      final bare = await makeApp();
      expect((await bare.providersByKind(demoReply: 'canned')).keys, ['demo']);
    });
  });

  group('CompareScreen', () {
    testWidgets('cards load, fail and answer on their own; copy and pick work', (tester) async {
      final writes = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') writes.add(call.arguments['text'] as String);
        return null;
      });
      final gate = Completer<void>();
      final entries = [
        entry('Fast AI', FakeProvider('fast answer')),
        entry('Slow AI', FakeProvider('slow answer', gate: gate)),
        entry('Down AI', FakeProvider('', error: LlmException('HTTP 503'))),
      ];
      final app = await makeApp();
      ({String question, String answer})? picked;
      await tester.pumpWidget(
        wrap(
          Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () async {
                    picked = await Navigator.push<({String question, String answer})>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => CompareScreen(
                          app: app,
                          initialQuestion: 'Why?',
                          loadEntries: (_) async => entries,
                        ),
                      ),
                    );
                  },
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Fast AI'), findsOneWidget);
      expect(find.text('Fast AI-model'), findsOneWidget);
      await tester.tap(find.text('Ask all'));
      await tester.pump();
      await tester.pump();
      expect(find.text('fast answer'), findsOneWidget);
      expect(find.text('Error: HTTP 503'), findsOneWidget);
      expect(find.text('Thinking…'), findsWidgets); // the slow card is still waiting
      expect(find.byTooltip('Copy answer'), findsOneWidget);
      await tester.tap(find.byTooltip('Copy answer'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(writes, ['fast answer']);
      expect(find.text('Copied'), findsOneWidget);

      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('slow answer'), findsOneWidget);
      expect(find.text('Use this answer'), findsNWidgets(2));
      await tester.tap(find.text('Use this answer').first);
      await tester.pumpAndSettle();
      expect(picked, (question: 'Why?', answer: 'fast answer'));
    });

    testWidgets('loading, one AI and no AI states say what is happening', (tester) async {
      final app = await makeApp();
      final gate = Completer<List<CompareEntry>>();
      await tester.pumpWidget(
        wrap(CompareScreen(app: app, loadEntries: (_) => gate.future)),
      );
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      gate.complete([entry('Only AI', FakeProvider('answer'))]);
      await tester.pumpAndSettle();
      expect(find.textContaining('Only one AI is set up'), findsOneWidget);

      await tester.pumpWidget(
        wrap(CompareScreen(key: const ValueKey('empty'), app: app, loadEntries: (_) async => const [])),
      );
      await tester.pumpAndSettle();
      expect(find.text('Set up an AI provider in Settings first.'), findsOneWidget);
      final ask = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Ask all'));
      expect(ask.onPressed, isNull);
    });
  });

  testWidgets('from chat: side by side on a wide screen, picked answer joins the chat', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final asked = <String>[];
    final app = await makeApp(
      prefs: {'provider': 'anthropic', 'model': 'claude-opus-5-5'},
      secrets: {'anthropicKey': 'a', 'openaiKey': 'o'},
      inner: MockClient((req) async {
        asked.add('${req.url.host} ${jsonDecode(req.body)}');
        final body = req.url.host.contains('anthropic')
            ? {
                'content': [
                  {'type': 'text', 'text': 'Claude says hi'},
                ],
              }
            : {
                'choices': [
                  {
                    'message': {'content': 'OpenAI says hi'},
                  },
                ],
              };
        return http.Response(jsonEncode(body), 200);
      }),
    );
    await tester.pumpWidget(wrap(ChatScreen(app: app)));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Compare models'));
    await tester.pumpAndSettle();
    expect(find.text('Anthropic (Claude)'), findsOneWidget);
    expect(find.text('OpenAI'), findsOneWidget);
    expect(find.text('Google Gemini'), findsNothing); // no key saved for it
    // Side by side: the two cards start at the same height.
    expect(
      tester.getTopLeft(find.text('Anthropic (Claude)')).dy,
      tester.getTopLeft(find.text('OpenAI')).dy,
    );
    await tester.enterText(find.byType(TextField), 'Say hi');
    await tester.tap(find.text('Ask all'));
    await tester.pumpAndSettle();
    expect(find.text('Claude says hi'), findsOneWidget);
    expect(find.text('OpenAI says hi'), findsOneWidget);
    expect(asked, hasLength(2));
    expect(asked.join(), contains('claude-opus-5-5')); // chosen model
    expect(asked.join(), contains('gpt-5-mini')); // default for the other
    await tester.tap(find.text('Use this answer').last);
    await tester.pumpAndSettle();
    expect(find.text('Say hi'), findsOneWidget);
    expect(find.text('OpenAI says hi'), findsOneWidget);
    expect(app.history.load().map((m) => (m.role, m.text)), [
      ('user', 'Say hi'),
      ('assistant', 'OpenAI says hi'),
    ]);
  });
}
