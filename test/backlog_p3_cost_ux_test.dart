import 'package:flutter_test/flutter_test.dart';
import 'package:jarvinho/core/llm/llm_provider.dart';
import 'package:jarvinho/core/storage/chat_history_store.dart';
import 'package:jarvinho/features/evaluation/autonomy_benchmark.dart';
import 'package:jarvinho/features/evaluation/self_evaluation.dart';
import 'package:jarvinho/features/memory/conversation_context.dart';
import 'package:jarvinho/features/orchestrator/orchestrator.dart';
import 'package:jarvinho/features/orchestrator/task_phase_banner.dart';
import 'package:jarvinho/features/tasks/task_runner.dart'
    show VerificationState;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Scripted implements LlmProvider {
  Scripted(this.replies);
  final List<String> replies;
  int i = 0;
  int calls = 0;
  @override
  Future<String> complete(List<ChatMessage> m, {String? system}) async {
    calls++;
    return replies[i < replies.length ? i++ : replies.length - 1];
  }
}

class Failing implements LlmProvider {
  int calls = 0;
  @override
  Future<String> complete(List<ChatMessage> m, {String? system}) async {
    calls++;
    throw LlmException('429 rate limit');
  }
}

Future<LearningStats> freshStats() async {
  SharedPreferences.setMockInitialValues({});
  return LearningStats(await SharedPreferences.getInstance());
}

void main() {
  group('#39 long conversation context', () {
    List<ChatMessage> longConversation() => [
      const ChatMessage('user', 'Prefiro respostas curtas e diretas.'),
      const ChatMessage('assistant', 'Combinado, serei breve.'),
      const ChatMessage('user', 'Decidi usar Dart no projeto novo.'),
      const ChatMessage('assistant', 'Decidi apagar tudo amanha.'),
      for (var i = 0; i < 80; i++) ...[
        ChatMessage(
          'user',
          'Pergunta numero $i sobre o tema $i? '
              'Detalhe adicional para encher o historico da conversa $i.',
        ),
        ChatMessage(
          'assistant',
          'Resposta numero $i com alguma '
              'explicacao razoavelmente longa sobre o tema $i aqui.',
        ),
      ],
      const ChatMessage('user', 'E agora, qual o proximo passo?'),
    ];

    test('decisions/preferences pinned, recent tail verbatim, budget kept', () {
      final messages = longConversation();
      final compacted = const ConversationCompactor().compact(messages);
      expect(compacted.compacted, isTrue);
      expect(compacted.summary, contains('Prefiro respostas curtas'));
      expect(compacted.summary, contains('Decidi usar Dart'));
      // An assistant claim never becomes a pinned "decision" (it may
      // appear in the extractive digest, labelled as assistant text).
      expect(
        compacted.summary
            .split('\n')
            .where((l) => l.startsWith('- '))
            .join(' '),
        isNot(contains('apagar tudo')),
      );
      expect(compacted.pinnedCount, greaterThanOrEqualTo(2));
      expect(compacted.recent.last.text, 'E agora, qual o proximo passo?');
      expect(compacted.summarizedCount, greaterThan(0));
      expect(compacted.summary.length, lessThanOrEqualTo(3000));
      // The whole point: far less is sent than the full history.
      final fullChars = messages.fold(0, (s, m) => s + m.text.length);
      final sentChars =
          compacted.summary.length +
          compacted.recent.fold(0, (s, m) => s + m.text.length);
      expect(sentChars, lessThan(fullChars));
    });

    test('short conversation is untouched; errors never enter context', () {
      final compacted = const ConversationCompactor().compact(const [
        ChatMessage('user', 'oi'),
        ChatMessage('error', 'falhou'),
        ChatMessage('assistant', 'ola'),
      ]);
      expect(compacted.compacted, isFalse);
      expect(compacted.recent.map((m) => m.role), ['user', 'assistant']);
    });

    test(
      'summary survives restart + model switch (re-compaction keeps pins)',
      () async {
        final first = const ConversationCompactor().compact(longConversation());
        SharedPreferences.setMockInitialValues({});
        final store = ChatHistoryStore(await SharedPreferences.getInstance());
        await store.saveSummary(first.summary);
        // Restart: new store instance, only a short recent window in memory,
        // a different provider would receive exactly this context.
        final reloaded = ChatHistoryStore(
          await SharedPreferences.getInstance(),
        );
        final second = const ConversationCompactor().compact(const [
          ChatMessage('user', 'continuando de onde paramos'),
        ], previousSummary: reloaded.loadSummary());
        expect(second.summary, contains('Prefiro respostas curtas'));
        expect(second.summary, contains('Decidi usar Dart'));
        expect(second.systemBlock, contains('Decidi usar Dart'));
        // Clearing the chat clears the summary too.
        await reloaded.clear();
        expect(reloaded.loadSummary(), '');
      },
    );

    test('durable facts only from explicit user preferences', () {
      final facts = extractDurableFacts(const [
        ChatMessage('user', 'Prefiro respostas curtas.'),
        ChatMessage('assistant', 'Prefiro respostas longas.'),
        ChatMessage('user', 'Qual a capital da Franca?'),
      ]);
      expect(facts, ['Prefiro respostas curtas.']);
    });
  });

  group('#41 cost management', () {
    test('token estimate and pricing are deterministic; local is free', () {
      expect(estimateTokens(''), 0);
      expect(estimateTokens('abcd'), 1);
      expect(estimateTokens('a' * 40), 10);
      expect(
        pricingFor('ollama')
            .costUsd(promptTokens: 1000, completionTokens: 1000),
        0,
      );
      expect(
        pricingFor('anthropic')
            .costUsd(promptTokens: 1000, completionTokens: 1000),
        closeTo(0.018, 1e-9),
      );
      // Unknown provider is never silently free.
      expect(pricingFor('mystery').blendedPer1kUsd, greaterThan(0));
    });

    test('ledger report aggregates calls/tokens/latency/usd per provider', () {
      final ledger = CostLedger();
      ledger.record(
        provider: 'deepseek',
        role: 'specialist',
        prompt: 'a' * 400,
        reply: 'b' * 400,
        latencyMs: 120,
        ok: true,
      );
      ledger.record(
        provider: 'anthropic',
        role: 'verifier',
        prompt: 'a' * 400,
        latencyMs: 80,
        ok: false,
      );
      final report = ledger.report;
      expect(report.calls, 2);
      expect(report.failedCalls, 1);
      expect(report.promptTokens, 200);
      expect(report.completionTokens, 100);
      expect(report.latencyMs, 200);
      expect(report.estimatedUsd, greaterThan(0));
      expect(report.byProvider.keys, containsAll(['deepseek', 'anthropic']));
      expect(report.summaryLine, contains('2 calls'));
    });

    test('budget levels: ok, warning at 80%, exceeded past cap', () {
      const budget = CostBudget(maxUsd: 1.0, maxTokens: 1000);
      CostReport report(double usd, int tokens) => CostReport([
        CostEntry(
          provider: 'x',
          role: 'r',
          promptTokens: tokens,
          completionTokens: 0,
          latencyMs: 0,
          ok: true,
          estimatedUsd: usd,
        ),
      ]);
      expect(budget.level(report(0.5, 100)), BudgetLevel.ok);
      expect(budget.level(report(0.85, 100)), BudgetLevel.warning);
      expect(
        budget.level(report(0.5, 100), projectedUsd: 0.6),
        BudgetLevel.exceeded,
      );
      expect(budget.wouldExceed(report(0, 2000)), isTrue);
    });

    test('orchestrator result carries per-task cost report', () async {
      final orch = AgentOrchestrator({
        'anthropic': Scripted(['answer']),
        'openai': Scripted(['plan']),
        'gemini': Scripted(['VERDICT: OK']),
      }, await freshStats());
      final r = await orch.run('implemente código', language: 'Português');
      expect(r.costReport.calls, 3);
      expect(r.costReport.totalTokens, greaterThan(0));
      expect(r.costReport.estimatedUsd, greaterThan(0));
      expect(r.costReport.byProvider, hasLength(3));
    });

    test(
      'budget exceeded blocks BEFORE spending; authorization allows',
      () async {
        final specialist = Scripted(['answer']);
        final orch = AgentOrchestrator({
          'anthropic': specialist,
          'openai': Scripted(['plan']),
          'gemini': Scripted(['VERDICT: OK']),
        }, await freshStats());
        // Cap so small the very first projected call exceeds it.
        await expectLater(
          orch.run(
            'implemente código',
            language: 'Português',
            costBudget: const CostBudget(maxUsd: 0.0000001),
          ),
          throwsA(isA<LlmException>()),
        );
        expect(specialist.calls, 0);

        final phases = <TaskPhase>[];
        final r = await orch.run(
          'implemente código',
          language: 'Português',
          costBudget: const CostBudget(maxUsd: 0.0000001),
          authorizeOverBudget: (_) async => true,
          onPhase: phases.add,
        );
        expect(r.verified, isTrue);
        expect(phases, contains(TaskPhase.awaitingAuthorization));
      },
    );

    test(
      'cheaper fallback that fits the budget is tried before stopping',
      () async {
        final expensive = Scripted(['expensive answer']);
        final orch = AgentOrchestrator({
          'anthropic': expensive,
          'deepseek': Scripted(['plan', 'cheap answer', 'VERDICT: OK']),
        }, await freshStats());
        // Specialist is anthropic (code), but its projected cost busts the
        // cap while deepseek fits: no authorization prompt, no stop.
        var asked = false;
        final r = await orch.run(
          'implemente código',
          language: 'Português',
          costBudget: const CostBudget(maxUsd: 0.0002),
          authorizeOverBudget: (_) async {
            asked = true;
            return false;
          },
        );
        expect(r.answer, 'cheap answer');
        expect(r.verified, isTrue);
        expect(expensive.calls, 0);
        expect(asked, isFalse);
        expect(r.fallbacks.join(','), contains('(budget)'));
      },
    );

    test('budget warning fires once when crossing the warn fraction', () async {
      var warnings = 0;
      final orch = AgentOrchestrator({
        'anthropic': Scripted(['answer']),
        'openai': Scripted(['plan']),
        'gemini': Scripted(['VERDICT: OK']),
      }, await freshStats());
      await orch.run(
        'implemente código',
        language: 'Português',
        // Token cap: projected first call lands in warning, never exceeded.
        costBudget: const CostBudget(maxTokens: 100000),
        onBudgetWarning: (_) => warnings++,
      );
      expect(warnings, 0); // far below 80%: no warning, honestly
      final orch2 = AgentOrchestrator({
        'anthropic': Scripted(['answer']),
        'openai': Scripted(['plan']),
        'gemini': Scripted(['VERDICT: OK']),
      }, await freshStats());
      await orch2.run(
        'implemente código',
        language: 'Português',
        costBudget: const CostBudget(maxTokens: 70),
        authorizeOverBudget: (_) async => true,
        onBudgetWarning: (_) => warnings++,
      );
      expect(warnings, 1);
    });

    test(
      'cost history persists totals and daily alert; corrupt tolerated',
      () async {
        SharedPreferences.setMockInitialValues({
          'costHistory': ['not json', '{"atMs":0,"estimatedUsd":0.5}'],
        });
        final store = CostHistoryStore(await SharedPreferences.getInstance());
        await store.record(
          'orchestrator',
          const CostReport([
            CostEntry(
              provider: 'deepseek',
              role: 'specialist',
              promptTokens: 100,
              completionTokens: 100,
              latencyMs: 10,
              ok: true,
              estimatedUsd: 0.9,
            ),
          ]),
        );
        expect(store.taskCount, 2);
        expect(store.totalUsd, closeTo(1.4, 1e-9));
        expect(store.dailyAlert(1.0), BudgetLevel.warning);
        expect(store.dailyAlert(0.5), BudgetLevel.exceeded);
        expect(store.dailyAlert(100), BudgetLevel.ok);
      },
    );
  });

  group('#42 smart fallback', () {
    test(
      'cheap capable provider wins easy tasks, capability wins hard ones',
      () async {
        final orch = AgentOrchestrator({
          'anthropic': Scripted(['x']),
          'deepseek': Scripted(['x']),
        }, await freshStats());
        // explain/general: price may move routing -> deepseek.
        expect(orch.pickProvider(TaskSkill.general), 'deepseek');
        expect(orch.pickProvider(TaskSkill.explain), 'deepseek');
        // code/security: capability dominates -> anthropic.
        expect(orch.pickProvider(TaskSkill.code), 'anthropic');
        expect(orch.pickProvider(TaskSkill.security), 'anthropic');
        final ranked = orch.rankProviders(TaskSkill.general);
        expect(ranked.first.costPenalty, greaterThan(ranked.last.costPenalty));
      },
    );

    test('deepseek has a real profile and beats demo', () async {
      final orch = AgentOrchestrator({
        'demo': Scripted(['x']),
        'deepseek': Scripted(['x']),
      }, await freshStats());
      expect(orch.pickProvider(TaskSkill.code), 'deepseek');
    });

    test('measured quality moves routing', () async {
      final stats = await freshStats();
      for (var i = 0; i < 10; i++) {
        await stats.record(
          'anthropic',
          TaskSkill.code,
          ok: true,
          latencyMs: 100,
          quality: 0,
        );
        await stats.record(
          'openai',
          TaskSkill.code,
          ok: true,
          latencyMs: 100,
          quality: 1,
        );
      }
      final orch = AgentOrchestrator({
        'anthropic': Scripted(['x']),
        'openai': Scripted(['x']),
      }, stats);
      expect(orch.pickProvider(TaskSkill.code), 'openai');
    });

    test(
      'repeatedly failing provider cools down but is never excluded',
      () async {
        final stats = await freshStats();
        for (var i = 0; i < 3; i++) {
          await stats.record(
            'anthropic',
            TaskSkill.code,
            ok: false,
            latencyMs: 100,
          );
        }
        final orch = AgentOrchestrator({
          'anthropic': Scripted(['x']),
          'gemini': Scripted(['x']),
        }, stats);
        final ranked = orch.rankProviders(TaskSkill.code);
        expect(ranked.first.provider, 'gemini');
        expect(ranked.last.inCooldown, isTrue);
        // Sole provider in cooldown is still picked (last resort).
        final solo = AgentOrchestrator({
          'anthropic': Scripted(['x']),
        }, stats);
        expect(solo.pickProvider(TaskSkill.code), 'anthropic');
        // Cooldown expires.
        final later = orch.rankProviders(
          TaskSkill.code,
          nowMs:
              DateTime.now().millisecondsSinceEpoch +
              const Duration(minutes: 10).inMilliseconds,
        );
        expect(later.first.provider, 'anthropic');
        expect(later.first.inCooldown, isFalse);
      },
    );

    test('fallback order is ranked, and the fallback is reported', () async {
      final orch = AgentOrchestrator({
        // Insertion order puts the weakest first on purpose.
        'gemini': Scripted(['VERDICT: OK']),
        'anthropic': Failing(),
        'openai': Scripted(['plan', 'openai answer']),
      }, await freshStats());
      final r = await orch.run('implemente código', language: 'Português');
      expect(r.answer, 'openai answer');
      expect(r.fallbacks.join(','), contains('anthropic->openai'));
      expect(r.costReport.failedCalls, greaterThanOrEqualTo(1));
    });

    test(
      'measured poor quality switches specialist for the correction',
      () async {
        final stats = await freshStats();
        for (var i = 0; i < 4; i++) {
          await stats.recordQuality('anthropic', TaskSkill.code, 0);
        }
        final orch = AgentOrchestrator({
          'anthropic': Scripted(['weak answer']),
          'openai': Scripted(['plan', 'fixed answer']),
          'gemini': Scripted(['VERDICT: ISSUES\n- wrong', 'VERDICT: OK']),
        }, stats);
        final r = await orch.run('implemente código', language: 'Português');
        expect(r.answer, 'fixed answer');
        expect(r.providerUsed, 'openai');
        expect(r.fallbacks.join(','), contains('anthropic->openai (quality)'));
        expect(r.verified, isTrue);
      },
    );
  });

  group('#43 honest UX states', () {
    test('completedVerified requires approved evidence', () {
      final machine = TaskStateMachine();
      machine.transition(TaskPhase.planning);
      machine.transition(TaskPhase.executing);
      // Cannot jump executing -> completedVerified at all.
      expect(
        () => machine.transition(
          TaskPhase.completedVerified,
          evidence: VerificationState.approved,
        ),
        throwsStateError,
      );
      machine.transition(TaskPhase.verifying);
      // In verifying but without approved evidence: still refused.
      expect(
        () => machine.transition(TaskPhase.completedVerified),
        throwsStateError,
      );
      expect(
        () => machine.transition(
          TaskPhase.completedVerified,
          evidence: VerificationState.inconclusive,
        ),
        throwsStateError,
      );
      machine.transition(
        TaskPhase.completedVerified,
        evidence: VerificationState.approved,
      );
      expect(machine.phase.isSuccess, isTrue);
      // Terminal: no way back except reset.
      expect(() => machine.transition(TaskPhase.executing), throwsStateError);
      machine.reset();
      expect(machine.phase, TaskPhase.idle);
    });

    test('unverified completion is distinct and not success', () {
      final machine = TaskStateMachine()
        ..transition(TaskPhase.planning)
        ..transition(TaskPhase.executing)
        ..transition(TaskPhase.verifying)
        ..transition(TaskPhase.completedUnverified);
      expect(machine.phase.isSuccess, isFalse);
      expect(machine.phase.label(pt: true), contains('SEM verificação'));
      expect(TaskPhase.awaitingAuthorization.isActive, isFalse);
      expect(TaskPhase.executing.isActive, isTrue);
    });

    test('orchestrator emits phases in order, ending verified', () async {
      final phases = <TaskPhase>[];
      final orch = AgentOrchestrator({
        'anthropic': Scripted(['v1', 'v2']),
        'openai': Scripted(['plan']),
        'gemini': Scripted(['VERDICT: ISSUES\n- fix', 'VERDICT: OK']),
      }, await freshStats());
      final r = await orch.run(
        'implemente código',
        language: 'Português',
        onPhase: phases.add,
      );
      expect(phases, [
        TaskPhase.planning,
        TaskPhase.executing,
        TaskPhase.verifying,
        TaskPhase.correcting,
        TaskPhase.verifying,
        TaskPhase.completedVerified,
      ]);
      expect(r.phases, containsAllInOrder(phases));
      expect(r.finalPhase, TaskPhase.completedVerified);
    });

    test(
      'unverified run ends completedUnverified, failure ends failed',
      () async {
        final orch = AgentOrchestrator({
          'anthropic': Scripted(['v1', 'v2']),
          'openai': Scripted(['plan']),
          'gemini': Scripted(['VERDICT: ISSUES\n- still wrong']),
        }, await freshStats());
        final r = await orch.run('implemente código', language: 'Português');
        expect(r.verified, isFalse);
        expect(r.finalPhase, TaskPhase.completedUnverified);

        final phases = <TaskPhase>[];
        final dead = AgentOrchestrator({
          'anthropic': Failing(),
        }, await freshStats());
        await expectLater(
          dead.run(
            'implemente código',
            language: 'Português',
            onPhase: phases.add,
          ),
          throwsA(isA<LlmException>()),
        );
        expect(phases.last, TaskPhase.failed);
      },
    );

    testWidgets('banner: check only when verified, no spinner while waiting', (
      tester,
    ) async {
      Future<void> pump(TaskPhase phase) => tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: TaskPhaseBanner(phase: phase)),
        ),
      );
      await pump(TaskPhase.awaitingAuthorization);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(find.byIcon(Icons.hourglass_top_outlined), findsOneWidget);
      await pump(TaskPhase.executing);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      await pump(TaskPhase.completedUnverified);
      expect(find.byIcon(Icons.warning_amber_outlined), findsOneWidget);
      expect(find.byIcon(Icons.verified_outlined), findsNothing);
      await pump(TaskPhase.completedVerified);
      expect(find.byIcon(Icons.verified_outlined), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
    });
  });

  group('#40 autonomy benchmark', () {
    test('default suite covers the routed skills', () {
      final skills = {
        for (final c in defaultAutonomyCases) classifyTask(c.task),
      };
      expect(
        skills,
        containsAll([
          TaskSkill.explain,
          TaskSkill.code,
          TaskSkill.security,
          TaskSkill.review,
          TaskSkill.test,
          TaskSkill.general,
        ]),
      );
    });

    test(
      'scorecard counts verified / unverified claim / failed honestly',
      () async {
        OrchestratedResult fake({
          required bool verified,
          required String answer,
          int attempts = 1,
        }) => OrchestratedResult(
          TaskSkill.general,
          'plan',
          answer,
          'verdict',
          'fake',
          verified: verified,
          attempts: attempts,
          costReport: const CostReport([
            CostEntry(
              provider: 'fake',
              role: 'specialist',
              promptTokens: 10,
              completionTokens: 10,
              latencyMs: 5,
              ok: true,
              estimatedUsd: 0.001,
            ),
          ]),
        );
        const cases = [
          BenchmarkCase(id: 'a', task: 't', expectedTerms: ['null']),
          BenchmarkCase(id: 'b', task: 't', expectedTerms: ['xss']),
          BenchmarkCase(id: 'c', task: 't', expectedTerms: ['dart']),
          BenchmarkCase(id: 'd', task: 't', expectedTerms: ['return']),
        ];
        final scorecard = await const AutonomyBenchmark(cases: cases).run(
          (c) async => switch (c.id) {
            // Verified + content: autonomous completion.
            'a' => fake(verified: true, answer: 'null is absence'),
            // Verifier approved but required content missing: NOT verified.
            'b' => fake(verified: true, answer: 'all done, trust me'),
            // Content present but verifier did not approve: unverified claim.
            'c' => fake(verified: false, answer: 'dart plan', attempts: 2),
            _ => throw LlmException('provider down'),
          },
        );
        expect(scorecard.total, 4);
        expect(scorecard.verifiedCount, 1);
        expect(scorecard.unverifiedClaims, 2);
        expect(scorecard.failedCount, 1);
        expect(scorecard.autonomousCount, 1);
        expect(scorecard.autonomyRate, 0.25);
        expect(scorecard.score, lessThan(50));
        // Reproducible serialization.
        expect(scorecard.toJsonString(), scorecard.toJsonString());
        expect(scorecard.toJson()['results'], hasLength(4));
      },
    );

    test(
      'benchmark through orchestrator + recorded in self-evaluation',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        // One scripted provider answers everything; verifier approves.
        final provider = Scripted([
          'plan',
          'null means no value',
          'VERDICT: OK',
        ]);
        final orch = AgentOrchestrator({
          'deepseek': provider,
        }, LearningStats(prefs));
        const benchmark = AutonomyBenchmark(
          cases: [
            BenchmarkCase(
              id: 'explain-null',
              task: 'Explique o que é null',
              expectedTerms: ['null'],
            ),
          ],
        );
        final scorecard = await benchmark.runOrchestrator(
          orch,
          language: 'Português',
        );
        expect(scorecard.verifiedCount, 1);
        expect(scorecard.autonomyRate, 1.0);
        expect(scorecard.score, 100);
        expect(scorecard.totalTokens, greaterThan(0));

        final evaluation = SelfEvaluation(prefs);
        await benchmark.recordTo(evaluation, scorecard);
        final metrics = evaluation.metrics('autonomy-benchmark');
        expect(metrics.runs, 1);
        expect(metrics.verifiedRate, 1.0);
      },
    );
  });
}
