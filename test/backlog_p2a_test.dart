import 'package:flutter_test/flutter_test.dart';
import 'package:jarvinho/core/llm/llm_provider.dart';
import 'package:jarvinho/core/security.dart';
import 'package:jarvinho/core/security/autonomy.dart';
import 'package:jarvinho/features/evaluation/autonomy_benchmark.dart';
import 'package:jarvinho/features/evaluation/self_evaluation.dart';
import 'package:jarvinho/features/mcp/firecrawl_research.dart';
import 'package:jarvinho/features/mcp/mcp_client.dart';
import 'package:jarvinho/features/mcp/mcp_store.dart';
import 'package:jarvinho/features/mcp/tool_loop.dart';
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
      throw LlmException('down');
}

Future<LearningStats> stats() async {
  SharedPreferences.setMockInitialValues({});
  return LearningStats(await SharedPreferences.getInstance());
}

void main() {
  group('#23 self-critique', () {
    test('negation, antonym and numeric contradictions are flagged', () {
      expect(
        detectContradictions(
          'The feature is enabled. The feature is not enabled.',
        ),
        isNotEmpty,
      );
      expect(
        detectContradictions(
          'The task is complete. The task is still pending.',
        ),
        isNotEmpty,
      );
      expect(
        detectContradictions('The limit is 10. The limit is 20.'),
        isNotEmpty,
      );
      expect(
        detectContradictions(
          'A tarefa está concluída. A tarefa está pendente.',
        ),
        isNotEmpty,
      );
    });

    test('consistent answer and quoted code are not flagged', () {
      expect(
        detectContradictions('The feature is enabled. It works on Android.'),
        isEmpty,
      );
      expect(
        detectContradictions(
          'Example:\n```\nThe feature is enabled. The feature is not enabled.\n```',
        ),
        isEmpty,
      );
    });

    test(
      'contradictory answer is corrected before delivery (benchmark)',
      () async {
        final orch = AgentOrchestrator({
          'anthropic': Scripted([
            'The feature is enabled. The feature is not enabled.',
            'The feature is enabled.',
          ]),
          'openai': Scripted(['plan', 'revised plan']),
          'gemini': Scripted(['VERDICT: OK']),
        }, await stats());
        final r = await orch.run('implemente código', language: 'English');
        expect(r.verified, isTrue);
        expect(r.answer, 'The feature is enabled.');
        expect(r.contradictions, isEmpty);
        expect(r.attempts, 2);
      },
    );

    test('verifier approval cannot override a contradiction', () async {
      final orch = AgentOrchestrator({
        'anthropic': Scripted([
          'The limit is 10. The limit is 20.',
          'The limit is 10. The limit is 20. Done.',
        ]),
        'openai': Scripted(['plan']),
        'gemini': Scripted(['VERDICT: OK']),
      }, await stats());
      final r = await orch.run('implemente código', language: 'English');
      expect(r.verified, isFalse);
      expect(r.contradictions, isNotEmpty);
      expect(r.confidence, lessThanOrEqualTo(0.3));
      expect(r.claimedWithoutEvidence, isTrue);
    });
  });

  group('#24 hallucination / sources', () {
    const sources = [
      ResearchSource(
        'Flutter docs',
        'https://docs.flutter.dev/release',
        'Flutter version 3 is the current stable release.',
      ),
    ];

    test('supported, uncited, invented and mismatched claims', () {
      final supported = assessClaims(
        'Flutter version 3 is the current stable release [1].',
        sources,
      );
      expect(supported.single.supported, isTrue);

      expect(
        assessClaims('Flutter version 3 is current.', sources).single.supported,
        isFalse,
      );
      expect(
        assessClaims(
          'Flutter version 9 is current [1].',
          sources,
        ).single.reason,
        contains('number'),
      );
      expect(
        assessClaims(
          'Flutter version 3 is current [99].',
          sources,
        ).single.reason,
        contains('out of range'),
      );
      expect(
        assessClaims(
          'See https://invented.example.com/version for version 3.',
          sources,
        ).single.supported,
        isFalse,
      );
      // No sources: factual claim is unverified, never assumed.
      expect(
        assessClaims(
          'Flutter version 3 is current.',
          const [],
        ).single.supported,
        isFalse,
      );
      // Credentialed/localhost sources are unusable evidence.
      expect(
        assessClaims('Version 3 is current [1].', const [
          ResearchSource('x', 'https://user:pass@localhost/x', 'version 3'),
        ]).single.supported,
        isFalse,
      );
    });

    test('orchestrator rejects unsupported claim, accepts cited fix', () async {
      final orch = AgentOrchestrator({
        'anthropic': Scripted([
          'Flutter version 9 is the current stable release [1].',
          'Flutter version 3 is the current stable release [1].',
        ]),
        'openai': Scripted(['plan', 'revised plan']),
        'gemini': Scripted(['VERDICT: OK']),
      }, await stats());
      final r = await orch.run(
        'implemente código',
        language: 'English',
        sources: sources,
      );
      expect(r.verified, isTrue);
      expect(r.unsupportedClaims, isEmpty);
    });
  });

  group('#25 learning from errors', () {
    test('failure recorded, redacted, influences next attempt', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final memory = FailureMemory(prefs);
      await memory.recordFailure(
        skill: 'code',
        provider: 'anthropic',
        issue: 'used api_key=supersecretvalue in the answer',
        failedAnswer: 'bad answer',
      );
      expect(memory.relevant('code').single.count, 1);
      expect(memory.promptNotes('code'), isNot(contains('supersecretvalue')));
      expect(memory.isKnownFailedAnswer('code', 'Bad Answer'), isTrue);
      expect(memory.isKnownFailedAnswer('code', 'other'), isFalse);

      final specialist = Scripted(['a fresh correct answer']);
      final orch = AgentOrchestrator({
        'anthropic': specialist,
        'openai': Scripted(['plan']),
        'gemini': Scripted(['VERDICT: OK']),
      }, LearningStats(prefs));
      await orch.run('implemente código', language: 'English');
      expect(specialist.prompts.single, contains('Known failures'));
    });

    test(
      'repeated failed solution stops unverified, not re-delivered',
      () async {
        final orch = AgentOrchestrator({
          'anthropic': Scripted(['same wrong answer', 'same wrong answer']),
          'openai': Scripted(['plan', 'revised plan']),
          'gemini': Scripted(['VERDICT: ISSUES\n- wrong approach']),
        }, await stats());
        final r = await orch.run('implemente código', language: 'English');
        expect(r.verified, isFalse);
        expect(r.repeatedFailedSolution, isTrue);
        expect(r.issues.join(' '), contains('repeated'));
      },
    );

    test('corrupt failure memory never crashes', () async {
      SharedPreferences.setMockInitialValues({
        'failureMemoryV1': ['not json', '{"skill":1}'],
      });
      final memory = FailureMemory(await SharedPreferences.getInstance());
      expect(memory.records(), isEmpty);
      expect(memory.promptNotes('code'), '');
    });
  });

  group('#27 confidence', () {
    test('no evidence declares uncertainty and caps confidence', () {
      final none = estimateConfidence(
        verifierApproved: false,
        independentVerifier: false,
        contradictionCount: 0,
        unsupportedClaims: 1,
        totalClaims: 1,
        sourceCount: 0,
      );
      expect(none.score, lessThanOrEqualTo(0.35));
      expect(none.uncertaintyDeclared, isTrue);
      expect(none.declaration, contains('Uncertainty'));

      final strong = estimateConfidence(
        verifierApproved: true,
        independentVerifier: true,
        contradictionCount: 0,
        unsupportedClaims: 0,
        totalClaims: 2,
        sourceCount: 2,
      );
      expect(strong.score, greaterThan(0.75));
      expect(strong.uncertaintyDeclared, isFalse);

      final selfOnly = estimateConfidence(
        verifierApproved: true,
        independentVerifier: false,
        contradictionCount: 0,
        unsupportedClaims: 0,
        totalClaims: 0,
        sourceCount: 0,
      );
      expect(selfOnly.score, lessThanOrEqualTo(0.65));
    });

    test('calibration: confident-and-wrong scores worse (Brier)', () {
      final calibrated = brierScore([
        (confidence: 0.9, correct: true),
        (confidence: 0.2, correct: false),
      ]);
      final overconfident = brierScore([
        (confidence: 0.99, correct: false),
        (confidence: 0.99, correct: false),
      ]);
      expect(calibrated, lessThan(overconfident));
      expect(brierScore(const []), 0);
    });
  });

  group('#36 controlled autonomy', () {
    test('matrix covers every operation and gates correctly', () {
      expect(autonomyMatrix.keys, containsAll(Operation.values));
      expect(
        decideAutonomy(Operation.read, granted: true).level,
        AutonomyLevel.autonomous,
      );
      expect(
        decideAutonomy(Operation.read, granted: false).level,
        AutonomyLevel.approvalRequired,
      );
      expect(
        decideAutonomy(Operation.network, granted: true).level,
        AutonomyLevel.notify,
      );
      expect(
        decideAutonomy(Operation.write, granted: true).level,
        AutonomyLevel.notify,
      );
      expect(
        decideAutonomy(
          Operation.write,
          granted: true,
          irreversible: true,
        ).level,
        AutonomyLevel.approvalRequired,
      );
      // Delete: approval even with a standing grant.
      expect(
        decideAutonomy(Operation.delete, granted: true).level,
        AutonomyLevel.approvalRequired,
      );
      expect(
        decideAutonomy(Operation.execute, granted: true, external: true).level,
        AutonomyLevel.approvalRequired,
      );
    });

    ToolUseLoop deleteLoop(
      Scripted provider, {
      Future<bool> Function(String, Operation, Map<String, dynamic>)? approve,
      required void Function() onExecute,
    }) {
      const server = McpServer(
        id: 's',
        name: 'Files',
        url: 'https://x/mcp',
        tools: [McpTool('delete_file')],
        enabledTools: {'delete_file'},
      );
      return ToolUseLoop(
        provider,
        [
          ToolBinding(
            server: server,
            tool: const McpTool('delete_file'),
            call: (args) async {
              onExecute();
              return 'deleted';
            },
          ),
        ],
        allowedOperations: const {Operation.delete},
        approveOperation: approve,
      );
    }

    test('granted delete without approval channel fails closed', () async {
      var executed = 0;
      final loop = deleteLoop(
        Scripted([
          '{"tool":"Files.delete_file","arguments":{"path":"a"}}',
          'I could not delete it.',
        ]),
        onExecute: () => executed++,
      );
      final r = await loop.run([const ChatMessage('user', 'delete a')]);
      expect(executed, 0);
      expect(r.calls.single.autonomy, AutonomyLevel.approvalRequired);
    });

    test('human approval runs it once; denial does not', () async {
      var executed = 0;
      final approved = deleteLoop(
        Scripted([
          '{"tool":"Files.delete_file","arguments":{"path":"a"}}',
          'Deleted.',
        ]),
        approve: (tool, op, args) async => true,
        onExecute: () => executed++,
      );
      await approved.run([const ChatMessage('user', 'delete a')]);
      expect(executed, 1);

      final denied = deleteLoop(
        Scripted([
          '{"tool":"Files.delete_file","arguments":{"path":"b"}}',
          'Kept it.',
        ]),
        approve: (tool, op, args) async => false,
        onExecute: () => executed++,
      );
      await denied.run([const ChatMessage('user', 'delete b')]);
      expect(executed, 1);
    });
  });

  group('#37 adaptive planning', () {
    test('replans around failure within budget', () async {
      final coordinator = Scripted(['plan v1', 'plan v2 avoiding the trap']);
      final orch = AgentOrchestrator({
        'anthropic': Scripted(['answer v1', 'answer v2']),
        'openai': coordinator,
        'gemini': Scripted(['VERDICT: ISSUES\n- trap', 'VERDICT: OK']),
      }, await stats());
      // Complex task (#28 routing) so the coordinator plans first
      // and the adaptive replan (#37) is the second coordinator call.
      final r = await orch.run(
        'implemente código: primeiro refatore a arquitetura do módulo '
        'x.dart. Depois integre com o banco de dados. Em seguida migre os '
        'testes. Também documente tudo.',
        language: 'English',
      );
      expect(r.verified, isTrue);
      expect(r.replansUsed, 1);
      expect(r.plan, contains('plan v2'));
      expect(coordinator.prompts.last, contains('revised'));
    });

    test(
      'always-failing verifier terminates: no infinite replan loop',
      () async {
        var calls = 0;
        final counting = Scripted(['x']);
        final orch = AgentOrchestrator(
          {
            'anthropic': Scripted(['v1', 'v2', 'v3', 'v4']),
            'openai': Scripted(['plan', 'plan again', 'plan again']),
            'gemini': Scripted(['VERDICT: ISSUES\n- still wrong']),
          },
          await stats(),
          maxAttempts: 3,
          maxReplans: 1,
        );
        final r = await orch.run('implemente código', language: 'English');
        calls = counting.prompts.length;
        expect(calls, 0); // sanity: unused double untouched
        expect(r.verified, isFalse);
        expect(r.replansUsed, 1); // budget respected
        expect(r.attempts, 3); // attempts bounded
        expect(r.issues, isNotEmpty); // stops and reports
      },
    );
  });

  group('#38 independent verification', () {
    test(
      'verifier differs from executor and coordinator with 3 providers',
      () async {
        final orch = AgentOrchestrator({
          'anthropic': Scripted(['answer']),
          'openai': Scripted(['plan']),
          'gemini': Scripted(['VERDICT: OK']),
        }, await stats());
        final r = await orch.run('implemente código', language: 'English');
        expect(r.providerUsed, 'anthropic');
        expect(r.verifierProvider, 'gemini');
        expect(r.independentVerification, isTrue);
        expect(r.selfVerified, isFalse);
      },
    );

    test(
      'executor failover does not hand verification to the executor',
      () async {
        // Specialist (anthropic) is down: openai executes via failover,
        // so gemini must verify — not openai grading itself.
        final orch = AgentOrchestrator({
          'anthropic': Failing(),
          'openai': Scripted(['plan', 'answer from openai']),
          'gemini': Scripted(['VERDICT: OK']),
        }, await stats());
        final r = await orch.run('implemente código', language: 'English');
        expect(r.providerUsed, 'openai');
        expect(r.verifierProvider, 'gemini');
        expect(r.independentVerification, isTrue);
        expect(r.verified, isTrue);
      },
    );

    test(
      'single provider: self-verification is flagged, confidence capped',
      () async {
        final orch = AgentOrchestrator({
          'anthropic': Scripted(['plan', 'answer', 'VERDICT: OK']),
        }, await stats());
        final r = await orch.run('implemente código', language: 'English');
        expect(r.verified, isTrue);
        expect(r.selfVerified, isTrue);
        expect(r.independentVerification, isFalse);
        expect(r.confidence, lessThanOrEqualTo(0.65));
      },
    );
  });

  group('#40 autonomy benchmark', () {
    test('scoreboard: autonomy, failures, claimed-without-evidence', () {
      final score = scoreAutonomy(const [
        EvaluationRecord(
          feature: 'orchestrator',
          verified: true,
          attempts: 1,
          claimedComplete: true,
          confidence: 0.9,
        ),
        EvaluationRecord(
          feature: 'orchestrator',
          verified: true,
          attempts: 2,
          interventions: 1,
          claimedComplete: true,
          confidence: 0.8,
        ),
        EvaluationRecord(
          feature: 'orchestrator',
          verified: false,
          attempts: 3,
          claimedComplete: true, // claimed done, never verified
          confidence: 0.95,
        ),
        EvaluationRecord(feature: 'orchestrator', verified: false),
      ]);
      expect(score.total, 4);
      expect(score.completed, 2);
      expect(score.withoutIntervention, 1);
      expect(score.failures, 2);
      expect(score.claimedWithoutEvidence, 1);
      expect(score.autonomyRate, 0.25);
      expect(score.brier, isNotNull);
      expect(score.toMarkdown(), contains('claimed complete without'));
      expect(scoreAutonomy(const []).total, 0);
    });

    test('standard suite runs reproducibly through a runner', () async {
      Future<BenchmarkOutcome> runner(BenchmarkCase c) async =>
          BenchmarkOutcome(
            caseId: c.id,
            verified: c.id != 'citation-trap',
            claimedComplete: true,
            confidence: 0.8,
          );
      final first = await runAutonomyBenchmark(
        standardAutonomyCases,
        runner,
        maxAttempts: 100,
      );
      final second = await runAutonomyBenchmark(
        standardAutonomyCases,
        runner,
        maxAttempts: 100,
      );
      expect(first.score.toJson(), second.score.toJson());
      expect(first.score.total, standardAutonomyCases.length);
      expect(first.score.claimedWithoutEvidence, 1);
    });

    test('old evaluation records without new fields still parse', () {
      final old = EvaluationRecord.fromJson({
        'feature': 'orchestrator',
        'verified': true,
        'attempts': 1,
      });
      expect(old.interventions, 0);
      expect(old.claimedComplete, isNull);
      expect(old.confidence, isNull);
      // Unknown claimedComplete is not counted as a false claim.
      expect(scoreAutonomy([old]).claimedWithoutEvidence, 0);
    });
  });
}
