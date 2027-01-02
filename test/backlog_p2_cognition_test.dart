import 'package:flutter_test/flutter_test.dart';
import 'package:jarvinho/core/llm/llm_provider.dart';
import 'package:jarvinho/core/security.dart';
import 'package:jarvinho/features/evaluation/self_evaluation.dart';
import 'package:jarvinho/features/memory/memory_store.dart';
import 'package:jarvinho/features/orchestrator/orchestrator.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Scripted implements LlmProvider {
  Scripted(this.replies);
  final List<String> replies;
  final List<String> prompts = [];
  int i = 0;
  @override
  Future<String> complete(List<ChatMessage> m, {String? system}) async {
    prompts.add(m.last.text);
    return replies[i < replies.length ? i++ : replies.length - 1];
  }
}

class Failing implements LlmProvider {
  @override
  Future<String> complete(List<ChatMessage> m, {String? system}) async =>
      throw LlmException('429 rate limit');
}

Future<LearningStats> stats() async {
  SharedPreferences.setMockInitialValues({});
  return LearningStats(await SharedPreferences.getInstance());
}

void main() {
  group('#23 self-critique', () {
    test('contradictory benchmark answers are flagged', () {
      expect(
        critiqueAnswer(
          'The cache is always enabled for users. '
          'The cache is never enabled for users.',
        ),
        isNotEmpty,
      );
      expect(
        critiqueAnswer('O limite é 10 itens. O limite é 20 itens.'),
        isNotEmpty,
      );
      expect(
        critiqueAnswer('The limit is 10 items. The limit is 20 items.'),
        isNotEmpty,
      );
      expect(critiqueAnswer('Use a fila. Depois processe os itens.'), isEmpty);
    });

    test(
      'contradiction vetoes a verifier OK and triggers correction',
      () async {
        final orch = AgentOrchestrator({
          'anthropic': Scripted([
            'The cache is always enabled for users. '
                'The cache is never enabled for users.',
            'The cache is enabled for users.',
          ]),
          'openai': Scripted(['1. answer']),
          'gemini': Scripted(['VERDICT: OK', 'VERDICT: OK']),
        }, await stats());
        final r = await orch.run('implemente cache', language: 'English');
        expect(r.attempts, 2);
        expect(r.verified, isTrue);
        expect(r.contradictions, isEmpty);
      },
    );
  });

  group('#24 hallucination detection', () {
    test('unsourced claims are marked unverified, sourced ones are not', () {
      final claims = checkClaims(
        'A taxa é 42% ao ano. O prazo é 30 dias [1]. '
        'Veja https://example.com/doc para 7 itens.',
        sources: ['o prazo oficial é 30 dias'],
      );
      expect(claims.length, 3);
      expect(claims[0].verified, isFalse);
      expect(claims[1].verified, isTrue);
      expect(claims[2].verified, isTrue);
      // Citation to a source that was never provided does not count.
      expect(checkClaims('São 99 itens [3].').single.verified, isFalse);
    });

    test('orchestrator surfaces unverified claims', () async {
      final orch = AgentOrchestrator({
        'anthropic': Scripted(['A taxa é 42% ao ano.']),
        'openai': Scripted(['1. answer']),
        'gemini': Scripted(['VERDICT: OK']),
      }, await stats());
      final r = await orch.run('implemente cálculo', language: 'Português');
      expect(r.unverifiedClaims, isNotEmpty);
      final sourced = await orch.run(
        'implemente cálculo',
        language: 'Português',
        sources: ['a taxa oficial é 42% ao ano'],
      );
      expect(sourced.unverifiedClaims, isEmpty);
    });
  });

  group('#25 learn from errors', () {
    test('recorded failure influences the next similar attempt', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final memory = FailureMemory(MemoryStore(prefs));
      final failing = AgentOrchestrator(
        {
          'anthropic': Scripted(['resposta errada']),
          'openai': Scripted(['1. answer']),
          'gemini': Scripted(['VERDICT: ISSUES\n- usou recursão infinita']),
        },
        LearningStats(prefs),
        maxAttempts: 1,
        failureMemory: memory,
      );
      final first = await failing.run(
        'implemente busca em árvore',
        language: 'Português',
      );
      expect(first.verified, isFalse);

      final specialist = Scripted(['resposta certa']);
      final retry = AgentOrchestrator(
        {
          'anthropic': specialist,
          'openai': Scripted(['1. answer']),
          'gemini': Scripted(['VERDICT: OK']),
        },
        LearningStats(prefs),
        failureMemory: memory,
      );
      await retry.run('implemente busca em árvore', language: 'Português');
      expect(specialist.prompts.single, contains('recursão infinita'));
    });
  });

  group('#26 hierarchical planning', () {
    test('dependencies execute in valid order, failure blocks dependents', () {
      final graph = PlanGraph.parse(
        '1. coletar dados\n'
        '2. limpar dados (depends: 1)\n'
        '3. treinar modelo (depends: 2)\n'
        '4. escrever relatório (depends: 1)',
      );
      expect(graph.problems, isEmpty);
      final order = graph.executionOrder!;
      expect(order.indexOf(1), lessThan(order.indexOf(2)));
      expect(order.indexOf(2), lessThan(order.indexOf(3)));
      expect(graph.blockedBy({2}), {3});
      expect(graph.ready(completed: {1}, failed: {2}), [4]);
    });

    test('cycles and unknown dependencies are reported, never ordered', () {
      final cyclic = PlanGraph.parse('1. a (depends: 2)\n2. b (depends: 1)');
      expect(cyclic.executionOrder, isNull);
      expect(cyclic.problems, isNotEmpty);
      final unknown = PlanGraph.parse('1. a (depends: 9)');
      expect(unknown.executionOrder, isNull);
      expect(unknown.problems.single, contains('unknown step 9'));
    });
  });

  group('#27 confidence', () {
    test('no evidence declares uncertainty, evidence raises confidence', () {
      final bare = estimateConfidence(verified: false, selfVerified: false);
      expect(bare.uncertain, isTrue);
      expect(bare.reasons, contains('no evidence'));
      final strong = estimateConfidence(
        verified: true,
        selfVerified: false,
        totalClaims: 2,
        sources: 2,
      );
      expect(strong.level, ConfidenceLevel.high);
      expect(strong.score, greaterThan(bare.score));
    });

    test(
      'calibration is measured in self-evaluation, null without data',
      () async {
        SharedPreferences.setMockInitialValues({});
        final eval = SelfEvaluation(await SharedPreferences.getInstance());
        expect(eval.calibrationError('orchestrator'), isNull);
        for (var i = 0; i < 5; i++) {
          await eval.record(
            EvaluationRecord(
              feature: 'orchestrator',
              verified: true,
              confidence: 0.9,
            ),
          );
        }
        expect(eval.calibrationError('orchestrator'), closeTo(0.01, 1e-9));
      },
    );
  });

  group('#28 dynamic specialists', () {
    test('simple task does not wake the whole team', () async {
      final specialist = Scripted(['É uma fila.']);
      final coordinator = Scripted(['plan']);
      final orch = AgentOrchestrator(
        {'anthropic': specialist, 'openai': coordinator},
        await stats(),
        dynamicTeam: true,
      );
      final r = await orch.run('o que é uma fila?', language: 'Português');
      expect(r.complexity, TaskComplexity.simple);
      expect(specialist.prompts.length, 1);
      expect(coordinator.prompts, isEmpty);
      // Honest state: no verifier ran, so nothing claims verification.
      expect(r.verified, isFalse);
    });

    test('security task always gets the full team', () async {
      expect(assessComplexity('explique xss'), TaskComplexity.complex);
      expect(teamFor(TaskComplexity.complex), contains(RobotRole.verifier));
    });
  });

  group('#36 controlled autonomy', () {
    test('matrix is applied and confidence never upgrades delete/execute', () {
      expect(autonomyFor(Operation.read), AutonomyLevel.autonomous);
      expect(requiresApproval(Operation.write), isTrue);
      expect(
        autonomyFor(Operation.delete, confidence: 1),
        AutonomyLevel.neverAutonomous,
      );
      expect(
        autonomyFor(Operation.execute, confidence: 1),
        AutonomyLevel.neverAutonomous,
      );
      // Weak evidence escalates even a read-only conclusion.
      expect(requiresApproval(Operation.read, confidence: 0.2), isTrue);
    });

    test('destructive phrasing cannot hide behind weaker verbs', () {
      expect(
        classifyTaskOperation('crie e apague o arquivo'),
        Operation.delete,
      );
      expect(classifyTaskOperation('explique o conceito'), Operation.read);
      expect(classifyTaskOperation('publique a release'), Operation.execute);
    });
  });

  group('#37 adaptive planning', () {
    test('failed verification replans within budget, then stops', () async {
      final coordinator = Scripted(['1. plano inicial', '1. plano revisado']);
      final orch = AgentOrchestrator(
        {
          'anthropic': Scripted(['v1', 'v2', 'v3']),
          'openai': coordinator,
          'gemini': Scripted(['VERDICT: ISSUES\n- errado']),
        },
        await stats(),
        maxAttempts: 3,
        maxReplans: 1,
      );
      final r = await orch.run('implemente código', language: 'Português');
      expect(r.verified, isFalse);
      expect(r.replans, 1);
      expect(r.plan, '1. plano revisado');
      expect(coordinator.prompts.length, 2); // initial + one replan, no loop
      expect(r.issues, isNotEmpty);
    });
  });

  group('#38 independent verification', () {
    test('verifier differs from executor with 2+ providers', () async {
      final orch = AgentOrchestrator({
        'anthropic': Scripted(['answer']),
        'openai': Scripted(['1. plan', 'VERDICT: OK']),
      }, await stats());
      final r = await orch.run('implemente código', language: 'Português');
      expect(r.verified, isTrue);
      expect(r.selfVerified, isFalse);
      expect(r.verifierProvider, isNot(r.providerUsed));
    });

    test('failover onto the executor is reported as self-verified', () async {
      final orch = AgentOrchestrator({
        'anthropic': Scripted(['answer', 'VERDICT: OK']),
        'openai': _PlanThenFail(),
        'gemini': Failing(),
      }, await stats());
      final r = await orch.run('implemente código', language: 'Português');
      expect(r.verifierProvider, 'anthropic');
      expect(r.selfVerified, isTrue);
    });
  });
}

class _PlanThenFail implements LlmProvider {
  int _calls = 0;
  @override
  Future<String> complete(List<ChatMessage> m, {String? system}) async {
    if (_calls++ == 0) return '1. plan';
    throw LlmException('down');
  }
}
