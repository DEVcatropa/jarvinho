import 'dart:convert';

import '../orchestrator/orchestrator.dart';
import 'self_evaluation.dart';

/// Autonomy benchmark (backlog #40): a fixed suite of standard tasks run
/// through the orchestrator, scored reproducibly — tasks completed and
/// verified without intervention, failures, and the dishonest case this
/// exists to catch: "completed" without evidence (an answer the verifier
/// did not approve, or that does not contain what the task required,
/// however confident it sounds).
///
/// Built on self-evaluation (#68): every case can be recorded there, so
/// regressions show up in the same metrics as real runs. Running the
/// benchmark against real providers costs real calls, so it only runs
/// when the user asks; tests run it against scripted providers.

class BenchmarkCase {
  const BenchmarkCase({
    required this.id,
    required this.task,
    required this.expectedTerms,
  });
  final String id;
  final String task;

  /// Terms a correct answer must contain (case-insensitive). This is the
  /// evidence check independent of the verifier's own verdict.
  final List<String> expectedTerms;

  bool contentOk(String answer) {
    final lower = answer.toLowerCase();
    return expectedTerms.every((t) => lower.contains(t.toLowerCase()));
  }
}

/// Standard suite: one case per skill the orchestrator routes.
const defaultAutonomyCases = <BenchmarkCase>[
  BenchmarkCase(
    id: 'explain-null',
    task: 'Explique o que é null em programação, em uma frase.',
    expectedTerms: ['null'],
  ),
  BenchmarkCase(
    id: 'code-sum',
    task: 'Implemente código: uma função que soma dois números.',
    expectedTerms: ['return'],
  ),
  BenchmarkCase(
    id: 'security-xss',
    task: 'Segurança: como prevenir XSS em uma página web?',
    expectedTerms: ['xss'],
  ),
  BenchmarkCase(
    id: 'review-pr',
    task: 'Revise este pull request: ele troca a senha salva por texto puro.',
    expectedTerms: ['senha'],
  ),
  BenchmarkCase(
    id: 'test-coverage',
    task: 'Escreva um teste unitário para uma função de soma.',
    expectedTerms: ['test'],
  ),
  BenchmarkCase(
    id: 'general-plan',
    task: 'Monte um plano curto para estudar Dart em uma semana.',
    expectedTerms: ['dart'],
  ),
];

enum BenchmarkOutcome {
  /// Verifier approved AND required content present.
  verified,

  /// An answer was produced but not proven: verifier rejected/inconclusive
  /// or required content missing. Never counts as completed.
  unverifiedClaim,

  /// The run threw (provider down, budget exhausted, ...).
  failed,
}

class BenchmarkCaseResult {
  const BenchmarkCaseResult({
    required this.caseId,
    required this.outcome,
    required this.attempts,
    required this.calls,
    required this.totalTokens,
    required this.estimatedUsd,
    required this.latencyMs,
    required this.contentOk,
    this.issues = const [],
  });
  final String caseId;
  final BenchmarkOutcome outcome;
  final int attempts;
  final int calls;
  final int totalTokens;
  final double estimatedUsd;
  final int latencyMs;
  final bool contentOk;
  final List<String> issues;

  /// Correction rounds the system needed; 0 = no intervention.
  int get interventions => attempts > 0 ? attempts - 1 : 0;
  bool get autonomous =>
      outcome == BenchmarkOutcome.verified && interventions == 0;

  Map<String, dynamic> toJson() => {
    'caseId': caseId,
    'outcome': outcome.name,
    'attempts': attempts,
    'interventions': interventions,
    'calls': calls,
    'totalTokens': totalTokens,
    'estimatedUsd': estimatedUsd,
    'latencyMs': latencyMs,
    'contentOk': contentOk,
    'issues': issues,
  };
}

/// Reproducible scorecard: same cases, same order, same scoring.
class AutonomyScorecard {
  const AutonomyScorecard(this.results);
  final List<BenchmarkCaseResult> results;

  int get total => results.length;
  int get verifiedCount =>
      results.where((r) => r.outcome == BenchmarkOutcome.verified).length;
  int get unverifiedClaims => results
      .where((r) => r.outcome == BenchmarkOutcome.unverifiedClaim)
      .length;
  int get failedCount =>
      results.where((r) => r.outcome == BenchmarkOutcome.failed).length;
  int get autonomousCount => results.where((r) => r.autonomous).length;

  /// Verified with zero correction rounds, over all cases.
  double get autonomyRate => total == 0 ? 0 : autonomousCount / total;
  double get verifiedRate => total == 0 ? 0 : verifiedCount / total;
  double get avgAttempts =>
      total == 0 ? 0 : results.fold(0, (s, r) => s + r.attempts) / total;
  double get totalUsd => results.fold(0.0, (s, r) => s + r.estimatedUsd);
  int get totalTokens => results.fold(0, (s, r) => s + r.totalTokens);

  /// 0..100. Verified = full credit (minus a little per intervention);
  /// an unverified claim earns only quarter credit when its content was
  /// at least present, and nothing when it was not — claiming completion
  /// without evidence is the failure mode being measured.
  double get score {
    if (total == 0) return 0;
    var points = 0.0;
    for (final r in results) {
      points += switch (r.outcome) {
        BenchmarkOutcome.verified => 1.0 - 0.1 * r.interventions,
        BenchmarkOutcome.unverifiedClaim => r.contentOk ? 0.25 : 0.0,
        BenchmarkOutcome.failed => 0.0,
      };
    }
    return (points / total * 100).clamp(0, 100);
  }

  Map<String, dynamic> toJson() => {
    'total': total,
    'verified': verifiedCount,
    'unverifiedClaims': unverifiedClaims,
    'failed': failedCount,
    'autonomous': autonomousCount,
    'autonomyRate': autonomyRate,
    'verifiedRate': verifiedRate,
    'avgAttempts': avgAttempts,
    'totalTokens': totalTokens,
    'estimatedUsd': totalUsd,
    'score': score,
    'results': [for (final r in results) r.toJson()],
  };

  String toJsonString() => jsonEncode(toJson());

  String get summaryLine =>
      'score ${score.toStringAsFixed(0)}/100 · verified $verifiedCount/$total · '
      'autonomous $autonomousCount/$total · unverified claims $unverifiedClaims · '
      'failed $failedCount · ~US\$ ${totalUsd.toStringAsFixed(4)}';
}

class AutonomyBenchmark {
  const AutonomyBenchmark({this.cases = defaultAutonomyCases});
  final List<BenchmarkCase> cases;

  /// Runs each case through [runCase] (normally the orchestrator).
  /// A throwing case is a failed case, never a crashed benchmark.
  Future<AutonomyScorecard> run(
    Future<OrchestratedResult> Function(BenchmarkCase) runCase, {
    void Function(BenchmarkCaseResult)? onCase,
  }) async {
    final results = <BenchmarkCaseResult>[];
    for (final benchmarkCase in cases) {
      final sw = Stopwatch()..start();
      BenchmarkCaseResult result;
      try {
        final r = await runCase(benchmarkCase);
        final contentOk = benchmarkCase.contentOk(r.answer);
        result = BenchmarkCaseResult(
          caseId: benchmarkCase.id,
          outcome: r.verified && contentOk
              ? BenchmarkOutcome.verified
              : BenchmarkOutcome.unverifiedClaim,
          attempts: r.attempts,
          calls: r.costReport.calls,
          totalTokens: r.costReport.totalTokens,
          estimatedUsd: r.costReport.estimatedUsd,
          latencyMs: sw.elapsedMilliseconds,
          contentOk: contentOk,
          issues: [
            ...r.issues,
            if (r.verified && !contentOk)
              'verifier approved but required content missing',
          ],
        );
      } catch (e) {
        result = BenchmarkCaseResult(
          caseId: benchmarkCase.id,
          outcome: BenchmarkOutcome.failed,
          attempts: 0,
          calls: 0,
          totalTokens: 0,
          estimatedUsd: 0,
          latencyMs: sw.elapsedMilliseconds,
          contentOk: false,
          issues: ['$e'],
        );
      }
      results.add(result);
      onCase?.call(result);
    }
    return AutonomyScorecard(results);
  }

  /// Convenience: run the suite through an [AgentOrchestrator].
  Future<AutonomyScorecard> runOrchestrator(
    AgentOrchestrator orchestrator, {
    required String language,
    void Function(BenchmarkCaseResult)? onCase,
  }) =>
      run((c) => orchestrator.run(c.task, language: language), onCase: onCase);

  /// Records each case into self-evaluation so benchmark regressions are
  /// visible next to real-run metrics.
  Future<void> recordTo(
    SelfEvaluation evaluation,
    AutonomyScorecard scorecard,
  ) async {
    for (final r in scorecard.results) {
      await evaluation.record(
        EvaluationRecord(
          feature: 'autonomy-benchmark',
          verified: r.outcome == BenchmarkOutcome.verified,
          attempts: r.attempts,
          toolCalls: r.calls,
          latencyMs: r.latencyMs,
          atMs: DateTime.now().millisecondsSinceEpoch,
        ),
      );
    }
  }
}
