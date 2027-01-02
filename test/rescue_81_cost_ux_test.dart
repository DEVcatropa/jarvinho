import 'package:flutter_test/flutter_test.dart';
import 'package:jarvinho/core/llm/llm_provider.dart';
import 'package:jarvinho/features/evaluation/autonomy_benchmark.dart';
import 'package:jarvinho/features/memory/conversation_context.dart';
import 'package:jarvinho/features/orchestrator/orchestrator.dart';
import 'package:jarvinho/features/tasks/task_phase_banner.dart';
import 'package:jarvinho/features/tasks/task_ui_state.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CountingProvider implements LlmProvider {
  CountingProvider(this.reply);
  final String reply;
  int calls = 0;
  @override
  Future<String> complete(List<ChatMessage> m, {String? system}) async {
    calls++;
    if (m.last.text.contains('VERDICT')) return 'VERDICT: OK';
    return reply;
  }
}

Future<LearningStats> stats() async {
  SharedPreferences.setMockInitialValues({});
  return LearningStats(await SharedPreferences.getInstance());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('rescue #81: DeepSeek skill profile', () {
    test('deepseek is routable, not the 0.5 unknown default', () async {
      expect(skillProfiles['deepseek'], isNotNull);
      for (final skill in TaskSkill.values) {
        expect(skillProfiles['deepseek']![skill], greaterThan(0.5));
      }
      final orch = AgentOrchestrator({
        'deepseek': CountingProvider('ok'),
        'ollama': CountingProvider('ok'),
      }, await stats());
      // Cheap-capable default must beat the local weak profile.
      expect(orch.pickProvider(TaskSkill.code), 'deepseek');
      expect(
        orch.scoreProvider('deepseek', TaskSkill.code),
        greaterThan(orch.scoreProvider('ollama', TaskSkill.code)),
      );
    });
  });

  group('rescue #81: pre-call projection + authorization', () {
    test('over-budget call never starts without authorization', () async {
      final provider = CountingProvider('resposta');
      final orch = AgentOrchestrator(
        {'anthropic': provider},
        await stats(),
        budgetTokens: 1,
      );
      await expectLater(
        orch.run('implemente uma funcao', language: 'Portugues'),
        throwsA(isA<LlmException>()),
      );
      expect(provider.calls, 0, reason: 'projection blocks BEFORE spending');
    });

    test(
      'denied authorization stops; approval is per-call, not blanket',
      () async {
        final provider = CountingProvider('resposta');
        var asks = 0;
        final orch = AgentOrchestrator(
          {'anthropic': provider},
          await stats(),
          budgetTokens: 1,
          authorizeOverBudget: (p) async {
            asks++;
            expect(p.wouldExceed, isTrue);
            expect(
              p.projectedCost,
              isNull,
              reason: 'unknown pricing stays unknown, never invented',
            );
            expect(p.describe(), contains('unknown'));
            return asks == 1; // approve first, deny the next
          },
        );
        await expectLater(
          orch.run('implemente uma funcao', language: 'Portugues'),
          throwsA(isA<LlmException>()),
        );
        expect(asks, 2, reason: 'second over-budget call asks again');
        expect(provider.calls, 1, reason: 'only the approved call ran');
      },
    );

    test('cost budget with unknown pricing fails closed', () async {
      final provider = CountingProvider('resposta');
      CostProjection? seen;
      final orch = AgentOrchestrator(
        {'anthropic': provider},
        await stats(),
        budgetCost: 100, // generous, but pricing unknown => cannot verify
        authorizeOverBudget: (p) async {
          seen = p;
          return false;
        },
      );
      await expectLater(
        orch.run('implemente uma funcao', language: 'Portugues'),
        throwsA(isA<LlmException>()),
      );
      expect(provider.calls, 0);
      expect(seen!.costUnknown, isTrue);
      expect(seen!.wouldExceed, isTrue);
    });

    test('within-budget run never asks', () async {
      final provider = CountingProvider('resposta');
      var asks = 0;
      final orch = AgentOrchestrator(
        {'anthropic': provider},
        await stats(),
        budgetTokens: 100000,
        authorizeOverBudget: (p) async {
          asks++;
          return true;
        },
      );
      final r = await orch.run('implemente uma funcao', language: 'Portugues');
      expect(r.verified, isTrue);
      expect(asks, 0);
    });
  });

  group('rescue #81: benchmark mandatory budget cap', () {
    test(
      'cap stops the suite; rest are notExecuted, never completed',
      () async {
        var ran = 0;
        final result = await runAutonomyBenchmark(standardAutonomyCases, (
          c,
        ) async {
          ran++;
          return BenchmarkOutcome(caseId: c.id, verified: true, attempts: 2);
        }, maxAttempts: 3);
        expect(ran, 2, reason: '2 cases x 2 attempts spend the cap of 3');
        expect(result.score.total, standardAutonomyCases.length);
        expect(result.score.notExecuted, standardAutonomyCases.length - 2);
        expect(result.score.completed, 2);
        expect(
          result.outcomes.where((o) => o.notExecuted).every((o) => !o.verified),
          isTrue,
        );
      },
    );

    test('non-positive cap is rejected, not treated as unlimited', () async {
      await expectLater(
        runAutonomyBenchmark(
          standardAutonomyCases,
          (c) async => BenchmarkOutcome(caseId: c.id, verified: true),
          maxAttempts: 0,
        ),
        throwsArgumentError,
      );
    });
  });

  group('rescue #81: unified honest phase machine + banner', () {
    test('awaiting authorization is not active; unverified is not success', () {
      expect(TaskUiPhase.awaitingAuthorization.isActive, isFalse);
      expect(TaskUiPhase.correcting.isActive, isTrue);
      expect(TaskUiPhase.completedUnverified.isSuccess, isFalse);
      expect(TaskUiPhase.completedUnverified.isTerminal, isTrue);
      expect(TaskUiPhase.completed.isSuccess, isTrue);
    });

    test('completed still needs evidence; unverified reachable honestly', () {
      final m = TaskUiStateMachine();
      expect(
        m.transition(TaskUiPhase.completedUnverified),
        isFalse,
        reason: 'nothing ran yet: cannot finish unverified from idle',
      );
      m.transition(TaskUiPhase.planning);
      m.transition(TaskUiPhase.executing);
      m.transition(TaskUiPhase.verifying);
      expect(
        m.transition(TaskUiPhase.completed),
        isFalse,
        reason: 'no evidence, no completed claim',
      );
      expect(m.transition(TaskUiPhase.correcting), isTrue);
      m.transition(TaskUiPhase.verifying);
      expect(m.transition(TaskUiPhase.completedUnverified), isTrue);
      expect(
        m.transition(TaskUiPhase.executing),
        isFalse,
        reason: 'terminal states do not resurrect',
      );
    });

    test('orchestrator emits the unified phases', () async {
      final phases = <TaskUiPhase>[];
      final orch = AgentOrchestrator({
        'anthropic': CountingProvider('resposta'),
      }, await stats());
      final r = await orch.run(
        'implemente uma funcao',
        language: 'Portugues',
        onPhase: phases.add,
      );
      expect(r.verified, isTrue);
      expect(
        phases,
        containsAllInOrder([
          TaskUiPhase.planning,
          TaskUiPhase.executing,
          TaskUiPhase.verifying,
          TaskUiPhase.completed,
        ]),
      );
    });

    testWidgets('banner: spinner only when active, no check unverified', (
      tester,
    ) async {
      Future<void> pump(TaskUiPhase phase) => tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: TaskPhaseBanner(phase: phase)),
        ),
      );
      await pump(TaskUiPhase.awaitingAuthorization);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      await pump(TaskUiPhase.executing);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      await pump(TaskUiPhase.completedUnverified);
      expect(find.byIcon(Icons.verified_outlined), findsNothing);
      expect(find.byIcon(Icons.warning_amber_outlined), findsOneWidget);
      expect(find.textContaining('WITHOUT verification'), findsOneWidget);
    });
  });

  group('rescue #81: secret redaction in context summary', () {
    test('persisted pinned secret is redacted on merge, not re-leaked', () {
      // Build the fixture at runtime so secret scanners stay clean.
      final fakeKey = 'sk-${'a' * 24}';
      final merged = mergePinned([
        'decisão: usar a chave $fakeKey sempre',
      ], const []);
      expect(merged.join(' '), isNot(contains(fakeKey)));
      expect(merged.join(' '), contains('[redacted]'));
    });

    test('summary never carries a secret from older turns', () {
      final fakeKey = 'sk-${'b' * 24}';
      final messages = [
        ChatMessage('user', 'minha chave é $fakeKey, guarda isso por favor'),
        for (var i = 0; i < 30; i++)
          ChatMessage(
            i.isEven ? 'user' : 'assistant',
            'mensagem longa numero $i ${'x' * 200}',
          ),
      ];
      final compaction = compactConversation(messages, maxChars: 2000);
      expect(compaction.summary, isNot(contains(fakeKey)));
      expect(compaction.pinned.join(' '), isNot(contains(fakeKey)));
    });
  });
}
