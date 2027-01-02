import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/execution_context.dart';
import '../../core/llm/llm_provider.dart';
import '../mcp/firecrawl_research.dart' show ResearchSource, formatSources;
import '../tasks/task_runner.dart' show VerificationState;
import '../tasks/task_ui_state.dart' show TaskUiPhase;
import 'claim_check.dart';
import 'failure_memory.dart';

export 'claim_check.dart'
    show
        ClaimAssessment,
        ConfidenceEstimate,
        assessClaims,
        brierScore,
        claimsCompletion,
        detectContradictions,
        estimateConfidence;
export 'failure_memory.dart' show FailureMemory, FailureRecord;

enum TaskSkill { code, review, security, explain, test, general }

enum RobotRole { coordinator, specialist, verifier }

/// Heuristic task classification by keywords (pt/en). Real routing below;
/// the skill profiles are educated defaults, refined by local learning.
TaskSkill classifyTask(String task) {
  final t = task.toLowerCase();
  bool has(List<String> words) => words.any(t.contains);
  if (has([
    'owasp',
    'vulnerab',
    'segurança',
    'security',
    'pentest',
    'xss',
    'injection',
    'invas',
  ])) {
    return TaskSkill.security;
  }
  if (has(['teste', 'test ', 'unit test', 'cobertura', 'coverage'])) {
    return TaskSkill.test;
  }
  if (has([
    'revise',
    'review',
    'revisão',
    'code review',
    'pull request',
    'pr ',
  ])) {
    return TaskSkill.review;
  }
  if (has([
    'explique',
    'explain',
    'o que é',
    'what is',
    'como funciona',
    'how does',
  ])) {
    return TaskSkill.explain;
  }
  if (has([
    'código',
    'code',
    'função',
    'function',
    'bug',
    'implement',
    'program',
    'script',
  ])) {
    return TaskSkill.code;
  }
  return TaskSkill.general;
}

/// How much team a task needs (backlog #28): simple tasks go to one
/// specialist, standard tasks add an independent verifier, complex
/// tasks get the full coordinator → specialist → verifier pipeline
/// with fix rounds. Routing by measured signals keeps cost/latency
/// proportional instead of always waking the whole team.
enum TaskComplexity { simple, standard, complex }

/// Complexity assessment with the signals that produced it, so the
/// routing decision is auditable instead of a black box.
class ComplexityAssessment {
  /// Creates an assessment.
  const ComplexityAssessment(this.level, this.score, this.signals);

  /// Routed level.
  final TaskComplexity level;

  /// Raw signal score.
  final int score;

  /// Human-readable signals that contributed.
  final List<String> signals;

  /// Roles this level activates, in order.
  List<RobotRole> get roles => switch (level) {
    TaskComplexity.simple => const [RobotRole.specialist],
    TaskComplexity.standard => const [RobotRole.specialist, RobotRole.verifier],
    TaskComplexity.complex => const [
      RobotRole.coordinator,
      RobotRole.specialist,
      RobotRole.verifier,
    ],
  };
}

/// Assesses [task] complexity from deterministic signals: length,
/// multi-part structure, code/security/review skill, file/path
/// mentions, and explicit multi-step wording. Code/security/review/
/// test work is never "simple" — it always gets a verifier.
ComplexityAssessment assessComplexity(String task) {
  final t = task.toLowerCase();
  final skill = classifyTask(task);
  var score = 0;
  final signals = <String>[];
  void add(int points, String signal) {
    score += points;
    signals.add(signal);
  }

  if (task.length > 600) {
    add(3, 'long task (${task.length} chars)');
  } else if (task.length > 240) {
    add(2, 'medium task (${task.length} chars)');
  } else if (task.length > 120) {
    add(1, 'task over 120 chars');
  }
  final sentences = task
      .split(RegExp(r'[.!?;\n]'))
      .where((x) => x.trim().length > 3)
      .length;
  if (sentences >= 4) add(2, '$sentences parts');
  if (RegExp(
    r'\b(e depois|then|primeiro|first|em seguida|after that|também|also)\b',
  ).hasMatch(t)) {
    add(1, 'multi-step wording');
  }
  if (RegExp(r'[\w./-]+\.(dart|py|js|ts|java|go|rs|cpp|sql|yaml|json|md)\b')
      .hasMatch(t)) {
    add(1, 'names files');
  }
  switch (skill) {
    case TaskSkill.security:
      add(2, 'security skill');
    case TaskSkill.code:
    case TaskSkill.review:
    case TaskSkill.test:
      add(1, '${skill.name} skill');
    case TaskSkill.explain:
    case TaskSkill.general:
      break;
  }
  if (RegExp(
    r'\b(refator|migrat|arquitet|architect|integra|deploy|produção|production|banco de dados|database)\b',
  ).hasMatch(t)) {
    add(2, 'broad-scope wording');
  }
  final level = score >= 4
      ? TaskComplexity.complex
      : score >= 1
      ? TaskComplexity.standard
      : TaskComplexity.simple;
  return ComplexityAssessment(level, score, signals);
}

/// Default skill strength per provider kind name (0..1), heuristic.
const skillProfiles = <String, Map<TaskSkill, double>>{
  'anthropic': {
    TaskSkill.code: .95,
    TaskSkill.review: .95,
    TaskSkill.security: .9,
    TaskSkill.explain: .9,
    TaskSkill.test: .9,
    TaskSkill.general: .9,
  },
  'openai': {
    TaskSkill.code: .9,
    TaskSkill.review: .85,
    TaskSkill.security: .85,
    TaskSkill.explain: .9,
    TaskSkill.test: .85,
    TaskSkill.general: .9,
  },
  'gemini': {
    TaskSkill.code: .85,
    TaskSkill.review: .8,
    TaskSkill.security: .8,
    TaskSkill.explain: .85,
    TaskSkill.test: .8,
    TaskSkill.general: .85,
  },
  'ollama': {
    TaskSkill.code: .6,
    TaskSkill.review: .55,
    TaskSkill.security: .5,
    TaskSkill.explain: .6,
    TaskSkill.test: .55,
    TaskSkill.general: .6,
  },
  // DeepSeek is a first-class hosted provider (guided setup puts it
  // first); without a profile it scored the 0.5 unknown default and was
  // never picked as specialist however cheap/capable (backlog #42).
  'deepseek': {
    TaskSkill.code: .85,
    TaskSkill.review: .8,
    TaskSkill.security: .8,
    TaskSkill.explain: .85,
    TaskSkill.test: .8,
    TaskSkill.general: .85,
  },
  'compatible': {
    TaskSkill.code: .7,
    TaskSkill.review: .7,
    TaskSkill.security: .65,
    TaskSkill.explain: .7,
    TaskSkill.test: .65,
    TaskSkill.general: .7,
  },
  'demo': {TaskSkill.general: .1},
};

/// Rotates keys, failing over on error (rate limit etc.).
class KeyRotator {
  KeyRotator(List<String> keys) : keys = List.unmodifiable(keys);
  final List<String> keys;
  int _index = 0;
  String get current => keys.isEmpty ? '' : keys[_index % keys.length];

  Future<T> run<T>(Future<T> Function(String key) attempt) async {
    if (keys.isEmpty) return attempt('');
    Object? last;
    final start = _index;
    for (var i = 0; i < keys.length; i++) {
      try {
        return await attempt(keys[(start + i) % keys.length]);
      } catch (e) {
        last = e;
        _index = (_index + 1) % keys.length; // next key next time
      }
    }
    throw last!;
  }
}

/// Local learning: success count + average latency per provider+skill.
class LearningStats {
  LearningStats(this._prefs);
  final SharedPreferences _prefs;

  /// Shared local store, so failure memory (#25) lives beside learning
  /// stats instead of opening a second persistence path.
  SharedPreferences get prefs => _prefs;
  static const _key = 'orchestratorStats';

  Map<String, Map<String, num>> _load() {
    try {
      final raw = _prefs.getString(_key);
      if (raw == null) return {};
      final decoded = jsonDecode(raw) as Map;
      return {
        for (final e in decoded.entries)
          e.key as String: {
            for (final f in (e.value as Map).entries)
              f.key as String: f.value as num,
          },
      };
    } catch (_) {
      return {};
    }
  }

  Future<void> record(
    String provider,
    TaskSkill skill, {
    required bool ok,
    required int latencyMs,
    double? quality,
    double cost = 0,
  }) async {
    final stats = _load();
    final k = '$provider:${skill.name}';
    final entry =
        stats[k] ??
        {
          'ok': 0,
          'fail': 0,
          'ms': 0,
          'n': 0,
          'quality': 0,
          'qualityN': 0,
          'cost': 0,
        };
    entry[ok ? 'ok' : 'fail'] = (entry[ok ? 'ok' : 'fail'] ?? 0) + 1;
    // Availability signal for fallback routing (#42): a provider that
    // just failed is deprioritized, never excluded outright.
    entry[ok ? 'lastOkMs' : 'lastFailMs'] =
        DateTime.now().millisecondsSinceEpoch;
    entry['ms'] = (entry['ms'] ?? 0) + latencyMs;
    entry['n'] = (entry['n'] ?? 0) + 1;
    if (quality != null) {
      entry['quality'] = (entry['quality'] ?? 0) + quality.clamp(0, 1);
      entry['qualityN'] = (entry['qualityN'] ?? 0) + 1;
    }
    entry['cost'] = (entry['cost'] ?? 0) + cost;
    stats[k] = entry;
    await _prefs.setString(_key, jsonEncode(stats));
  }

  /// Quality-only signal: must not inflate ok/n/latency counts.
  Future<void> recordQuality(
    String provider,
    TaskSkill skill,
    double quality,
  ) async {
    final stats = _load();
    final k = '$provider:${skill.name}';
    final entry =
        stats[k] ??
        {
          'ok': 0,
          'fail': 0,
          'ms': 0,
          'n': 0,
          'quality': 0,
          'qualityN': 0,
          'cost': 0,
        };
    entry['quality'] = (entry['quality'] ?? 0) + quality.clamp(0, 1);
    entry['qualityN'] = (entry['qualityN'] ?? 0) + 1;
    stats[k] = entry;
    await _prefs.setString(_key, jsonEncode(stats));
  }

  /// Learned bonus from success rate, latency, quality and cost, shrunk
  /// toward zero for small samples so one result cannot swing routing.
  double bonus(String provider, TaskSkill skill) {
    final e = _load()['$provider:${skill.name}'];
    if (e == null || (e['n'] ?? 0) == 0) return 0;
    final rate = (e['ok'] ?? 0) / e['n']!;
    final avgMs = (e['ms'] ?? 0) / e['n']!;
    final speed = avgMs <= 5000 ? 0.05 : (avgMs >= 60000 ? -0.05 : 0.0);
    final qn = e['qualityN'] ?? 0;
    final quality = qn == 0 ? 0.0 : (((e['quality'] ?? 0) / qn) - 0.5) * 0.3;
    // Cost is estimated tokens per call (#41; older records stored
    // chars, roughly 4x, which only makes the penalty conservative).
    final avgCost = (e['cost'] ?? 0) / e['n']!;
    final costPenalty = -((avgCost - 500) / 20000).clamp(0.0, 0.15);
    final shrink = e['n']! / (e['n']! + 5);
    return (((rate - 0.5) * 0.3 + speed + quality + costPenalty) * shrink)
        .clamp(-0.3, 0.3);
  }
}

/// Learned per-provider signal used by cost/quality routing (#42).
class ProviderLearning {
  const ProviderLearning({
    required this.samples,
    required this.okRate,
    required this.avgLatencyMs,
    required this.avgQuality,
    required this.avgCostTokens,
    required this.lastOkMs,
    required this.lastFailMs,
  });
  final int samples;
  final double okRate;
  final double avgLatencyMs;

  /// Null when no verifier quality was ever recorded.
  final double? avgQuality;
  final double avgCostTokens;
  final int lastOkMs;
  final int lastFailMs;
}

extension LearningSnapshot on LearningStats {
  ProviderLearning? snapshot(String provider, TaskSkill skill) {
    final e = _load()['$provider:${skill.name}'];
    if (e == null || (e['n'] ?? 0) == 0) return null;
    final n = e['n']!.toDouble();
    final qn = (e['qualityN'] ?? 0).toDouble();
    return ProviderLearning(
      samples: n.toInt(),
      okRate: (e['ok'] ?? 0) / n,
      avgLatencyMs: (e['ms'] ?? 0) / n,
      avgQuality: qn == 0 ? null : (e['quality'] ?? 0) / qn,
      avgCostTokens: (e['cost'] ?? 0) / n,
      lastOkMs: (e['lastOkMs'] ?? 0).toInt(),
      lastFailMs: (e['lastFailMs'] ?? 0).toInt(),
    );
  }
}

/// Rough token estimate (chars/4). Labelled an estimate wherever shown:
/// providers do not return usage through [LlmProvider], so claiming an
/// exact token count would be dishonest.
int estimateTokens(String text) => (text.length / 4).ceil();

/// Price for one provider, in the user's currency per 1k tokens.
/// Unknown pricing stays unknown — cost is reported as such, never
/// invented. Local/demo providers genuinely cost 0 at the margin.
class ProviderPricing {
  const ProviderPricing(this.pricePer1kTokens, {this.currency = ''});
  final double pricePer1kTokens;
  final String currency;
}

const defaultPricing = <String, ProviderPricing>{
  'ollama': ProviderPricing(0),
  'demo': ProviderPricing(0),
};

class CallRecord {
  const CallRecord({
    required this.provider,
    required this.role,
    required this.ok,
    required this.latencyMs,
    required this.estimatedTokens,
    required this.estimatedCost,
  });
  final String provider;
  final String role; // coordinator|specialist|verifier|fixer
  final bool ok;
  final int latencyMs;
  final int estimatedTokens;

  /// Null when the provider's pricing is unknown.
  final double? estimatedCost;
}

enum BudgetStatus { noBudget, ok, warning, exceeded }

/// Pre-call cost projection (backlog #41): what the NEXT call is
/// estimated to add, computed BEFORE spending. The reply is assumed
/// about as long as the prompt — an assumption, labelled as such
/// wherever shown. [projectedCost] is null when the provider's
/// pricing is not configured: unknown, never invented.
class CostProjection {
  const CostProjection({
    required this.provider,
    required this.role,
    required this.promptTokens,
    required this.projectedTokens,
    required this.projectedCost,
    required this.usedTokens,
    required this.usedCost,
    required this.budgetTokens,
    required this.budgetCost,
    required this.currency,
  });
  final String provider;
  final String role;
  final int promptTokens;

  /// Prompt + assumed reply of similar length.
  final int projectedTokens;
  final double? projectedCost;
  final int usedTokens;

  /// Null when any earlier call's pricing was unknown.
  final double? usedCost;
  final int? budgetTokens;
  final double? budgetCost;
  final String currency;

  bool get costUnknown => projectedCost == null || usedCost == null;

  /// True when starting this call would cross a configured budget —
  /// or when a cost budget is configured but the cost cannot be
  /// known (unknown pricing must not silently pass a money cap).
  bool get wouldExceed {
    if (budgetTokens != null &&
        budgetTokens! > 0 &&
        usedTokens + projectedTokens > budgetTokens!) {
      return true;
    }
    if (budgetCost != null && budgetCost! > 0) {
      if (costUnknown) return true;
      if (usedCost! + projectedCost! > budgetCost!) return true;
    }
    return false;
  }

  String describe() =>
      'Next call ($role via $provider): ~$projectedTokens estimated '
      'tokens (prompt ~$promptTokens + assumed similar reply), '
      'projected cost: ${projectedCost == null ? 'unknown (pricing not configured)' : '${projectedCost!.toStringAsFixed(4)} $currency'}. '
      'Used so far: $usedTokens estimated tokens'
      '${usedCost == null ? ', cost unknown' : ', cost ${usedCost!.toStringAsFixed(4)} $currency'}'
      '${budgetTokens == null ? '' : '; token budget: $budgetTokens'}'
      '${budgetCost == null ? '' : '; cost budget: ${budgetCost!.toStringAsFixed(4)} $currency'}.';
}

/// Backlog #41: per-task cost report — calls, estimated tokens,
/// latency and cost (when pricing is known), plus budget alert state.
class TaskCostReport {
  const TaskCostReport(
    this.calls, {
    this.budgetTokens,
    this.budgetCost,
    this.alertThreshold = 0.8,
    this.currency = '',
  });
  final List<CallRecord> calls;
  final int? budgetTokens;
  final double? budgetCost;
  final double alertThreshold;
  final String currency;

  int get totalCalls => calls.length;
  int get failedCalls => calls.where((c) => !c.ok).length;
  int get totalEstimatedTokens =>
      calls.fold(0, (sum, c) => sum + c.estimatedTokens);
  int get totalLatencyMs => calls.fold(0, (sum, c) => sum + c.latencyMs);

  /// Null if any call's pricing is unknown (partial sums would lie).
  double? get totalEstimatedCost => calls.any((c) => c.estimatedCost == null)
      ? null
      : calls.fold<double>(0, (sum, c) => sum + c.estimatedCost!);

  List<String> get providersTried => [
    for (final c in calls)
      if (calls.indexWhere((x) => x.provider == c.provider) == calls.indexOf(c))
        c.provider,
  ];

  double? get budgetFraction {
    final fractions = <double>[
      if (budgetTokens != null && budgetTokens! > 0)
        totalEstimatedTokens / budgetTokens!,
      if (budgetCost != null && budgetCost! > 0 && totalEstimatedCost != null)
        totalEstimatedCost! / budgetCost!,
    ];
    if (fractions.isEmpty) return null;
    return fractions.reduce((a, b) => a > b ? a : b);
  }

  BudgetStatus get budgetStatus {
    final f = budgetFraction;
    if (f == null) return BudgetStatus.noBudget;
    if (f >= 1) return BudgetStatus.exceeded;
    if (f >= alertThreshold) return BudgetStatus.warning;
    return BudgetStatus.ok;
  }

  String? get budgetAlert => switch (budgetStatus) {
    BudgetStatus.exceeded =>
      'Budget exceeded: $totalEstimatedTokens estimated tokens'
          '${totalEstimatedCost == null ? '' : ', cost ${totalEstimatedCost!.toStringAsFixed(4)} $currency'}'
          ' for this task.',
    BudgetStatus.warning =>
      'Budget warning: ${(budgetFraction! * 100).toStringAsFixed(0)}% of the task budget used '
          '($totalEstimatedTokens estimated tokens so far).',
    _ => null,
  };

  String describe() {
    final cost = totalEstimatedCost;
    final byProvider = <String, List<CallRecord>>{};
    for (final c in calls) {
      byProvider.putIfAbsent(c.provider, () => []).add(c);
    }
    final lines = [
      'Calls: $totalCalls ($failedCalls failed) · '
          'estimated tokens: $totalEstimatedTokens · '
          'latency: ${totalLatencyMs}ms · '
          'estimated cost: ${cost == null ? 'unknown (pricing not configured)' : '${cost.toStringAsFixed(4)} $currency'}',
      for (final e in byProvider.entries)
        '- ${e.key}: ${e.value.length} call(s), '
            '${e.value.fold<int>(0, (s, c) => s + c.estimatedTokens)} est. tokens, '
            '${e.value.fold<int>(0, (s, c) => s + c.latencyMs)}ms',
      ?budgetAlert,
    ];
    return lines.join('\n');
  }
}

class OrchestratedResult {
  const OrchestratedResult(
    this.skill,
    this.plan,
    this.answer,
    this.verification,
    this.providerUsed, {
    this.verified = false,
    this.attempts = 1,
    this.issues = const [],
    this.selfVerified = false,
    this.verificationState = VerificationState.notExecuted,
    this.costReport = const TaskCostReport([]),
    this.contradictions = const [],
    this.unsupportedClaims = const [],
    this.confidence = 0,
    this.uncertaintyDeclared = true,
    this.verifierProvider = '',
    this.replansUsed = 0,
    this.claimedComplete = false,
    this.repeatedFailedSolution = false,
    this.complexity = TaskComplexity.complex,
    this.rolesUsed = const [
      RobotRole.coordinator,
      RobotRole.specialist,
      RobotRole.verifier,
    ],
  });
  final TaskSkill skill;
  final String plan;
  final String answer;
  final String verification;
  final String providerUsed;

  /// True only when an explicit verifier verdict said OK — never assumed.
  final bool verified;
  final int attempts;
  final List<String> issues;

  /// Verifier was the same provider as the specialist (only one configured).
  final bool selfVerified;

  /// Explicit outcome; [verified] is true only for approved.
  final VerificationState verificationState;

  /// Per-task calls/tokens/latency/cost + budget state (#41).
  final TaskCostReport costReport;

  /// Self-critique findings in the final answer (backlog #23).
  final List<String> contradictions;

  /// Factual claims with no supporting source (backlog #24), marked
  /// unverified even when no sources were provided to check against.
  final List<String> unsupportedClaims;

  /// Evidence-based confidence 0..1 (backlog #27).
  final double confidence;

  /// True when confidence is low enough that uncertainty must be
  /// declared to the user instead of presenting the answer as fact.
  final bool uncertaintyDeclared;

  /// Provider that actually verified (after any failover), so
  /// independence from the executor is auditable (backlog #38).
  final String verifierProvider;

  /// Adaptive replans spent (backlog #37), bounded by maxReplans.
  final int replansUsed;

  /// The answer claimed completion in words (backlog #40 signal when
  /// combined with verified == false).
  final bool claimedComplete;

  /// The specialist re-delivered an answer already known to fail (#25).
  final bool repeatedFailedSolution;

  bool get independentVerification =>
      verifierProvider.isNotEmpty && verifierProvider != providerUsed;
  bool get claimedWithoutEvidence => claimedComplete && !verified;

  /// Complexity level the task was routed at (#28).
  final TaskComplexity complexity;

  /// Roles actually activated; simple tasks use only the specialist
  /// (plus the coordinator if an adaptive replan was needed, #37).
  final List<RobotRole> rolesUsed;
}

/// Structured verifier verdict parsed from `VERDICT: OK` or
/// `VERDICT: ISSUES` followed by `- problem` lines.
({bool ok, List<String> issues, VerificationState state}) parseVerdict(
  String text,
) {
  // Only the first non-empty line counts: a verdict quoted inside the
  // answer or the issues must never approve itself (audit 2027-01-02).
  final first = text
      .split('\n')
      .map((l) => l.trim().toUpperCase())
      .firstWhere((l) => l.isNotEmpty, orElse: () => '');
  if (first == 'VERDICT: OK' || first == 'OK') {
    return (ok: true, issues: const [], state: VerificationState.approved);
  }
  final issues = [
    for (final line in text.split('\n'))
      if (line.trim().startsWith('-') || line.trim().startsWith('•'))
        line.trim().substring(1).trim(),
  ].where((l) => l.isNotEmpty).toList();
  if (first == 'VERDICT: ISSUES') {
    return (
      ok: false,
      issues: issues.isEmpty ? ['verifier rejected without details'] : issues,
      state: VerificationState.rejected,
    );
  }
  return (
    ok: false,
    issues: ['verifier gave no explicit verdict'],
    state: VerificationState.inconclusive,
  );
}

/// Coordinator plans, specialist executes, verifier checks — all through the
/// chosen provider (roles are prompt roles; different providers per role
/// when several are configured: best skill executes, another verifies).
class AgentOrchestrator {
  AgentOrchestrator(
    Map<String, LlmProvider> providers,
    this.stats, {
    this.maxAttempts = 2,
    this.maxCalls = 12,
    this.maxReplans = 2,
    this.keyRotators = const {},
    this.providerForKey,
    Map<String, ProviderPricing> pricing = const {},
    this.budgetTokens,
    this.budgetCost,
    this.budgetAlertThreshold = 0.8,
    this.onBudgetAlert,
    this.authorizeOverBudget,
    this.costWeight = 1.0,
    FailureMemory? failureMemory,
  }) : providers = Map.unmodifiable(providers),
       pricing = {...defaultPricing, ...pricing},
       failureMemory = failureMemory ?? FailureMemory(stats.prefs);
  final Map<String, LlmProvider> providers; // kind name -> provider
  final LearningStats stats;
  final int maxAttempts;
  final int maxCalls;

  /// Adaptive-planning budget (backlog #37): replans after a failed
  /// step are bounded; exhausted, the run stops and reports instead of
  /// looping forever.
  final int maxReplans;

  /// Technical memory of past failures (backlog #25).
  final FailureMemory failureMemory;

  /// Optional per-provider key rotation: keys are tried in order, the
  /// provider is rebuilt per key by [providerForKey].
  final Map<String, KeyRotator> keyRotators;
  final LlmProvider Function(String provider, String key)? providerForKey;

  /// Per-provider pricing for real cost reporting (#41). Providers not
  /// listed (and not local/demo) report cost as unknown.
  final Map<String, ProviderPricing> pricing;

  /// Optional per-task budgets. Crossing [budgetAlertThreshold] fires
  /// [onBudgetAlert] (warning, then exceeded); once exceeded, no further
  /// provider call is started for this task.
  final int? budgetTokens;
  final double? budgetCost;
  final double budgetAlertThreshold;
  final void Function(String alert)? onBudgetAlert;

  /// Asked BEFORE a call whose projection would cross the configured
  /// budget (#41). Return true to spend anyway. Null = never spend
  /// past the budget: the call is refused before it starts. Each
  /// over-budget call asks separately; one approval is not a blanket.
  final Future<bool> Function(CostProjection projection)? authorizeOverBudget;

  /// How strongly measured cost counts against skill/quality in routing
  /// and fallback order (#42). 0 = quality only.
  final double costWeight;

  double _baseSkill(String name, TaskSkill skill) =>
      skillProfiles[name]?[skill] ??
      skillProfiles[name]?[TaskSkill.general] ??
      0.5;

  /// Expected cost of one call in comparable units: measured average
  /// tokens x price when both known, measured tokens when price is
  /// unknown, price alone when nothing measured yet. Null = no signal
  /// (treated as average, neither rewarded nor punished).
  double? _expectedCost(String name, TaskSkill skill) {
    final avgTokens = stats.snapshot(name, skill)?.avgCostTokens;
    final price = pricing[name]?.pricePer1kTokens;
    if (avgTokens != null && avgTokens > 0) {
      return price == null ? avgTokens : avgTokens * price / 1000;
    }
    return price;
  }

  /// Routing score (#42): base skill + learned quality/success
  /// (shrunk for small samples) - relative measured cost - latency -
  /// recent-failure availability penalty. [relativeCost] is this
  /// provider's expected cost divided by the priciest candidate's.
  double scoreProvider(
    String name,
    TaskSkill skill, {
    double relativeCost = 0,
    DateTime? now,
  }) {
    var score = _baseSkill(name, skill);
    final learned = stats.snapshot(name, skill);
    if (learned != null) {
      final shrink = learned.samples / (learned.samples + 5);
      score += (learned.okRate - 0.5) * 0.2 * shrink;
      if (learned.avgQuality != null) {
        score += (learned.avgQuality! - 0.5) * 0.3 * shrink;
      }
      score += learned.avgLatencyMs <= 5000
          ? 0.03 * shrink
          : (learned.avgLatencyMs >= 60000 ? -0.05 * shrink : 0);
      final nowMs = (now ?? DateTime.now()).millisecondsSinceEpoch;
      if (learned.lastFailMs > learned.lastOkMs && learned.lastFailMs > 0) {
        final ageMs = nowMs - learned.lastFailMs;
        if (ageMs < 5 * 60 * 1000) {
          score -= 0.2; // just failed: try others first, still a fallback
        } else if (ageMs < 60 * 60 * 1000) {
          score -= 0.05;
        }
      }
    }
    score -= relativeCost.clamp(0, 1) * 0.15 * costWeight;
    return score;
  }

  /// All providers ranked best-first for [skill] by measured
  /// cost + quality (#42) — the fallback order, not insertion order.
  List<String> rankedProviders(TaskSkill skill, {DateTime? now}) {
    final costs = {
      for (final name in providers.keys) name: _expectedCost(name, skill),
    };
    final known = costs.values.whereType<double>().toList();
    final maxCost = known.isEmpty ? 0.0 : known.reduce((a, b) => a > b ? a : b);
    double relative(String name) {
      final c = costs[name];
      if (c == null || maxCost <= 0) return 0;
      return c / maxCost;
    }

    return providers.keys.toList()..sort((a, b) {
      final byScore = scoreProvider(
        b,
        skill,
        relativeCost: relative(b),
        now: now,
      ).compareTo(scoreProvider(a, skill, relativeCost: relative(a), now: now));
      return byScore != 0 ? byScore : a.compareTo(b);
    });
  }

  String pickProvider(TaskSkill skill) => rankedProviders(skill).first;

  TaskCostReport _report(List<CallRecord> calls) => TaskCostReport(
    List.unmodifiable(calls),
    budgetTokens: budgetTokens,
    budgetCost: budgetCost,
    alertThreshold: budgetAlertThreshold,
    currency: pricing.values
        .map((p) => p.currency)
        .firstWhere((c) => c.isNotEmpty, orElse: () => ''),
  );

  /// Asks [providerName], failing over to the rest ranked by measured
  /// cost + quality + availability (#42). Returns the reply and the
  /// provider that *actually* answered, so role independence (#38) is
  /// judged on reality, not on the intended assignment. [exclude]
  /// providers are only used when nothing else exists (verifier must
  /// not silently become the executor via failover). Every attempt is
  /// recorded in [ledger] for the cost report (#41).
  Future<({String text, String provider})> _ask(
    String providerName,
    TaskSkill skill,
    String prompt,
    CallBudget budget, {
    required String role,
    required List<CallRecord> ledger,
    required Set<BudgetStatus> alerted,
    Set<String> exclude = const {},
    void Function(TaskUiPhase phase)? onPhase,
    TaskUiPhase phase = TaskUiPhase.executing,
  }) async {
    // Provider failover (#42): preferred first, then the rest ranked by
    // measured cost + quality + availability — not insertion order and
    // not only on exception: ranking already priced the alternatives.
    // Excluded providers (the executor, for verification #38) go last.
    // Inside a provider, its keys rotate on failure. The call budget is
    // checked before every attempt and never retried past
    // (audit 2027-01-02).
    // Honest phase (#43): entering a call shows its phase; a
    // coordinator call is planning whatever the caller defaulted to.
    final effectivePhase = role == 'coordinator' ? TaskUiPhase.planning : phase;
    onPhase?.call(effectivePhase);
    final ranked = rankedProviders(skill).where((k) => k != providerName);
    final order = [
      providerName,
      ...ranked.where((k) => !exclude.contains(k)),
      ...ranked.where(exclude.contains),
    ];
    Object? last;
    for (final name in order) {
      // Pre-call projection (#41): check the budget BEFORE spending,
      // not after. A call that would cross it needs explicit
      // authorization; without one it never starts.
      final before = _report(ledger);
      final promptTokens = estimateTokens(prompt);
      final projectedTokens = promptTokens * 2;
      final projection = CostProjection(
        provider: name,
        role: role,
        promptTokens: promptTokens,
        projectedTokens: projectedTokens,
        projectedCost: pricing[name] == null
            ? null
            : projectedTokens * pricing[name]!.pricePer1kTokens / 1000,
        usedTokens: before.totalEstimatedTokens,
        usedCost: before.totalEstimatedCost,
        budgetTokens: budgetTokens,
        budgetCost: budgetCost,
        currency: before.currency,
      );
      if (projection.wouldExceed) {
        final alert = 'Budget would be exceeded: ${projection.describe()}';
        if (alerted.add(BudgetStatus.exceeded)) {
          onBudgetAlert?.call(alert);
        }
        final authorize = authorizeOverBudget;
        if (authorize == null) throw LlmException(alert);
        onPhase?.call(TaskUiPhase.awaitingAuthorization);
        final approved = await authorize(projection);
        onPhase?.call(effectivePhase);
        if (!approved) {
          throw LlmException(
            'Over-budget call not authorized. ${projection.describe()}',
          );
        }
        // Approved for THIS call only; the next over-budget call
        // asks again (alerted stays set so the alert fires once).
      }
      // Budget belongs to this execution only (isolation, backlog #18):
      // concurrent runs never consume each other's calls.
      if (!budget.tryConsume()) {
        throw LlmException('Orchestrator call budget exhausted');
      }
      final sw = Stopwatch()..start();
      try {
        final rotator = keyRotators[name];
        final reply = rotator != null && providerForKey != null
            ? await rotator.run(
                (key) => providerForKey!(
                  name,
                  key,
                ).complete([ChatMessage('user', prompt)]),
              )
            : await providers[name]!.complete([ChatMessage('user', prompt)]);
        final tokens = estimateTokens(prompt) + estimateTokens(reply);
        ledger.add(
          CallRecord(
            provider: name,
            role: role,
            ok: true,
            latencyMs: sw.elapsedMilliseconds,
            estimatedTokens: tokens,
            estimatedCost: pricing[name] == null
                ? null
                : tokens * pricing[name]!.pricePer1kTokens / 1000,
          ),
        );
        await stats.record(
          name,
          skill,
          ok: true,
          latencyMs: sw.elapsedMilliseconds,
          cost: tokens.toDouble(),
        );
        final after = _report(ledger);
        if (after.budgetAlert != null && alerted.add(after.budgetStatus)) {
          onBudgetAlert?.call(after.budgetAlert!);
        }
        return (text: reply, provider: name);
      } catch (e) {
        last = e;
        final tokens = estimateTokens(prompt);
        ledger.add(
          CallRecord(
            provider: name,
            role: role,
            ok: false,
            latencyMs: sw.elapsedMilliseconds,
            estimatedTokens: tokens,
            estimatedCost: pricing[name] == null
                ? null
                : tokens * pricing[name]!.pricePer1kTokens / 1000,
          ),
        );
        await stats.record(
          name,
          skill,
          ok: false,
          latencyMs: sw.elapsedMilliseconds,
          cost: tokens.toDouble(),
        );
      }
    }
    throw last!;
  }

  Future<OrchestratedResult> run(
    String task, {
    required String language,
    ExecutionContext? context,
    List<ResearchSource> sources = const [],
    void Function(TaskUiPhase phase)? onPhase,
  }) async {
    try {
      final result = await _run(
        task,
        language: language,
        context: context,
        sources: sources,
        onPhase: onPhase,
      );
      // Specialist-only routing returns without a verifier phase;
      // the banner must still land on its honest terminal state.
      if (!result.verified) {
        onPhase?.call(TaskUiPhase.completedUnverified);
      }
      return result;
    } catch (_) {
      onPhase?.call(TaskUiPhase.failed);
      rethrow;
    }
  }

  Future<OrchestratedResult> _run(
    String task, {
    required String language,
    ExecutionContext? context,
    List<ResearchSource> sources = const [],
    void Function(TaskUiPhase phase)? onPhase,
  }) async {
    final budget = CallBudget(
      context == null
          ? maxCalls
          : (context.maxCalls < maxCalls ? context.maxCalls : maxCalls),
    );
    if (providers.isEmpty) throw LlmException('No AI provider configured');
    final skill = classifyTask(task);
    // Planning phase (#43) starts with routing/classification, before
    // any provider call is spent.
    onPhase?.call(TaskUiPhase.planning);
    final specialist = pickProvider(skill);
    // Roles go to the next-best providers by cost+quality ranking (#42),
    // never a weak stand-in when a stronger one is configured.
    final others = rankedProviders(skill)
        .where((k) => k != specialist)
        .toList();
    final ledger = <CallRecord>[];
    final alerted = <BudgetStatus>{};
    final coordinator = others.isEmpty ? specialist : others.first;
    final failureNotes = failureMemory.promptNotes(skill.name);
    final sourceBlock = sources.isEmpty
        ? ''
        : '\nSources (cite factual claims as [n], invent nothing):\n'
              '${formatSources(sources)}';
    // Dynamic specialists (#28): route by complexity so a simple
    // task costs one call, not the whole team. Simple = specialist
    // only (honestly unverified); standard adds the verifier;
    // complex adds the coordinator plan and fix rounds.
    final assessment = assessComplexity(task);
    final roles = assessment.roles;
    var plan = roles.contains(RobotRole.coordinator)
        ? (await _ask(
            coordinator,
            skill,
            'You are the coordinator robot. In $language, write a short numbered plan (max 5 steps) for this task. Task: $task$failureNotes',
            budget,
            role: 'coordinator',
            ledger: ledger,
            alerted: alerted,
          )).text
        : '';
    var specialistReply = await _ask(
      specialist,
      skill,
      plan.isEmpty
          ? 'You are the specialist robot for ${skill.name}. In $language, execute this task.\nTask: $task$sourceBlock$failureNotes'
          : 'You are the specialist robot for ${skill.name}. In $language, execute this task following the plan.\nPlan:\n$plan\nTask: $task$sourceBlock$failureNotes',
      budget,
      role: 'specialist',
      ledger: ledger,
      alerted: alerted,
      onPhase: onPhase,
    );
    var answer = specialistReply.text;
    // Provider that actually executed last (failover-aware, #38).
    var executor = specialistReply.provider;
    if (!roles.contains(RobotRole.verifier)) {
      // Simple routing (#28): one call, honestly unverified — but the
      // local self-critique/claim marking (#23/#24), confidence cap
      // (#27) and cost report (#41) still apply.
      final contradictions = detectContradictions(answer);
      final claims = assessClaims(answer, sources);
      final unsupported = [
        for (final c in claims.where((c) => !c.supported)) c.claim,
      ];
      final confidence = estimateConfidence(
        verifierApproved: false,
        independentVerifier: false,
        contradictionCount: contradictions.length,
        unsupportedClaims: unsupported.length,
        totalClaims: claims.length,
        sourceCount: sources.length,
        attempts: 1,
      );
      return OrchestratedResult(
        skill,
        plan,
        answer,
        'not verified: simple task routed to specialist only '
        '(${assessment.signals.join('; ')})',
        executor,
        verified: false,
        attempts: 1,
        issues: const ['not independently verified (simple routing)'],
        selfVerified: false,
        verificationState: VerificationState.notExecuted,
        costReport: _report(ledger),
        contradictions: contradictions,
        unsupportedClaims: unsupported,
        confidence: confidence.score,
        uncertaintyDeclared: confidence.uncertaintyDeclared,
        claimedComplete: claimsCompletion(answer),
        complexity: assessment.level,
        rolesUsed: roles,
      );
    }
    var verification = '';
    var verifierUsed = '';
    var verdict = (
      ok: false,
      issues: <String>['not verified yet'],
      state: VerificationState.notExecuted,
    );
    var attempt = 0;
    var replansUsed = 0;
    var repeatedFailedSolution = false;
    var contradictions = <String>[];
    var claims = <ClaimAssessment>[];

    Future<void> recordIssues(List<String> issues) async {
      for (final issue in issues) {
        await failureMemory.recordFailure(
          skill: skill.name,
          provider: executor,
          issue: issue,
          failedAnswer: answer,
        );
      }
    }

    while (attempt < maxAttempts) {
      attempt++;
      onPhase?.call(TaskUiPhase.verifying);
      // Self-critique (#23) and claim/source check (#24) run locally
      // first: a contradictory or (when sources exist) unsupported
      // answer is rejected even if a verifier model would wave it
      // through, and no verifier call is spent on it.
      contradictions = detectContradictions(answer);
      claims = assessClaims(answer, sources);
      final localIssues = <String>[
        ...contradictions,
        if (sources.isNotEmpty)
          for (final c in claims.where((c) => !c.supported))
            'unsupported claim (${c.reason}): ${c.claim}',
      ];
      if (localIssues.isNotEmpty) {
        verification =
            'VERDICT: ISSUES\n${localIssues.map((i) => '- $i').join('\n')}';
        verdict = (
          ok: false,
          issues: localIssues,
          state: VerificationState.rejected,
        );
        await stats.recordQuality(executor, skill, 0.3);
      } else {
        // Independent verification (#38): verifier is chosen against
        // the provider that actually executed, and failover may not
        // silently hand verification back to the executor while any
        // other provider exists.
        // Prefer a verifier that is neither executor nor coordinator.
        final verifierCandidates =
            providers.keys.where((k) => k != executor).toList()..sort((a, b) {
              final aCoord = a == coordinator ? 1 : 0;
              final bCoord = b == coordinator ? 1 : 0;
              if (aCoord != bCoord) return aCoord.compareTo(bCoord);
              return scoreProvider(b, skill).compareTo(scoreProvider(a, skill));
            });
        final verifier = verifierCandidates.isEmpty
            ? executor
            : verifierCandidates.first;
        final reply = await _ask(
          verifier,
          skill,
          'You are the verifier robot. Check this answer against the task. Reply first line exactly '
          '"VERDICT: OK" if correct and complete, else "VERDICT: ISSUES" then one "- problem" line each. '
          'In $language.\nTask: $task\nAnswer:\n$answer$sourceBlock',
          budget,
          role: 'verifier',
          ledger: ledger,
          alerted: alerted,
          exclude: {executor},
          onPhase: onPhase,
          phase: TaskUiPhase.verifying,
        );
        verification = reply.text;
        verifierUsed = reply.provider;
        verdict = parseVerdict(verification);
        await stats.recordQuality(executor, skill, verdict.ok ? 1 : 0.3);
      }
      if (verdict.ok || attempt >= maxAttempts) break;
      await recordIssues(verdict.issues);
      // Adaptive planning (#37): replan around the failure, bounded.
      // Exhausted replans still allow the correction attempt itself,
      // but total attempts + call budget bound the whole loop, so it
      // always terminates and reports instead of cycling.
      if (replansUsed < maxReplans) {
        replansUsed++;
        onPhase?.call(TaskUiPhase.planning);
        plan = (await _ask(
          coordinator,
          skill,
          'You are the coordinator robot. The previous plan failed verification. '
          'In $language, write a revised short numbered plan (max 5 steps) that avoids these problems.\n'
          'Problems:\n${verdict.issues.map((i) => '- $i').join('\n')}\n'
          'Previous plan:\n$plan\nTask: $task',
          budget,
          role: 'coordinator',
          ledger: ledger,
          alerted: alerted,
          onPhase: onPhase,
          phase: TaskUiPhase.planning,
        )).text;
      }
      final failedAnswer = answer;
      onPhase?.call(TaskUiPhase.correcting);
      specialistReply = await _ask(
        specialist,
        skill,
        'In $language, fix these problems and give the corrected full answer. '
        'Do not repeat the previous answer.\n'
        'Problems:\n${verdict.issues.map((i) => '- $i').join('\n')}\n'
        'Revised plan:\n$plan\nTask: $task$sourceBlock'
        '${failureMemory.promptNotes(skill.name)}\n'
        'Previous answer:\n$failedAnswer',
        budget,
        role: 'fixer',
        ledger: ledger,
        alerted: alerted,
        onPhase: onPhase,
        phase: TaskUiPhase.correcting,
      );
      answer = specialistReply.text;
      executor = specialistReply.provider;
      // Learning from errors (#25): re-delivering a known failed
      // solution is not a fix — stop, unverified, and say so.
      if (FailureMemory.answerHash(answer) ==
              FailureMemory.answerHash(failedAnswer) ||
          failureMemory.isKnownFailedAnswer(skill.name, answer)) {
        repeatedFailedSolution = true;
        verdict = (
          ok: false,
          issues: [...verdict.issues, 'repeated a known failed solution'],
          state: VerificationState.rejected,
        );
        contradictions = detectContradictions(answer);
        claims = assessClaims(answer, sources);
        break;
      }
    }
    if (verdict.ok) {
      // Final local re-check: approval never overrides a contradiction
      // or unsupported claim found in the delivered text.
      contradictions = detectContradictions(answer);
      claims = assessClaims(answer, sources);
      final localIssues = <String>[
        ...contradictions,
        if (sources.isNotEmpty)
          for (final c in claims.where((c) => !c.supported))
            'unsupported claim (${c.reason}): ${c.claim}',
      ];
      if (localIssues.isNotEmpty) {
        verdict = (
          ok: false,
          issues: localIssues,
          state: VerificationState.rejected,
        );
      }
    }
    final unsupported = [
      for (final c in claims.where((c) => !c.supported)) c.claim,
    ];
    final confidence = estimateConfidence(
      verifierApproved: verdict.ok,
      independentVerifier: verifierUsed.isNotEmpty && verifierUsed != executor,
      contradictionCount: contradictions.length,
      unsupportedClaims: unsupported.length,
      totalClaims: claims.length,
      sourceCount: sources.length,
      attempts: attempt,
    );
    onPhase?.call(
      verdict.ok ? TaskUiPhase.completed : TaskUiPhase.completedUnverified,
    );
    return OrchestratedResult(
      skill,
      plan,
      answer,
      verification,
      executor,
      verified: verdict.ok,
      attempts: attempt,
      issues: verdict.issues,
      selfVerified: verifierUsed.isNotEmpty && verifierUsed == executor,
      verificationState: verdict.state,
      costReport: _report(ledger),
      contradictions: contradictions,
      unsupportedClaims: unsupported,
      confidence: confidence.score,
      uncertaintyDeclared: confidence.uncertaintyDeclared,
      verifierProvider: verifierUsed,
      replansUsed: replansUsed,
      claimedComplete: claimsCompletion(answer),
      repeatedFailedSolution: repeatedFailedSolution,
      complexity: assessment.level,
      rolesUsed: replansUsed > 0 && !roles.contains(RobotRole.coordinator)
          ? [RobotRole.coordinator, ...roles]
          : roles,
    );
  }
}
