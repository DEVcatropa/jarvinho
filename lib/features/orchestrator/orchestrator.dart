import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/execution_context.dart';
import '../../core/llm/llm_provider.dart';
import '../../core/security.dart' show Operation;
import '../tasks/task_runner.dart' show VerificationState;
import 'cognition.dart';

export 'cognition.dart';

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
    this.confidence = 0,
    this.confidenceReasons = const [],
    this.unverifiedClaims = const [],
    this.contradictions = const [],
    this.complexity = TaskComplexity.moderate,
    this.replans = 0,
    this.planOrder = const [],
    this.operation = Operation.read,
    this.requiresApproval = false,
    this.verifierProvider = '',
    this.costReport = const TaskCostReport([]),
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

  /// Evidence-based confidence 0..1 (#27), with its reasons. Low means the
  /// answer must be presented as uncertain, not as settled fact.
  final double confidence;
  final List<String> confidenceReasons;
  bool get uncertain => confidence < 0.45;

  /// Factual claims with no source (#24): marked, never silently trusted.
  final List<String> unverifiedClaims;

  /// Internal contradictions found by self-critique (#23).
  final List<String> contradictions;

  /// Complexity routing actually used (#28) and replans spent (#37).
  final TaskComplexity complexity;
  final int replans;

  /// Topological execution order of the hierarchical plan (#26).
  final List<int> planOrder;

  /// What the task would do, and whether a human must approve it (#36).
  final Operation operation;
  final bool requiresApproval;

  /// Provider that actually verified (after failover); compare with
  /// [providerUsed] for independent verification (#38).
  final String verifierProvider;

  /// Per-task calls/tokens/latency/cost + budget state (#41).
  final TaskCostReport costReport;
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
///
/// P2 cognition (#23-#28, #36-#38) layers on this pipeline via
/// `cognition.dart`: complexity routing, self-critique, claim checking,
/// evidence-based confidence, hierarchical plans, bounded replanning,
/// failure memory and the autonomy gate. No second agent system.
class AgentOrchestrator {
  AgentOrchestrator(
    Map<String, LlmProvider> providers,
    this.stats, {
    this.maxAttempts = 2,
    this.maxCalls = 12,
    this.keyRotators = const {},
    this.providerForKey,
    this.dynamicTeam = false,
    this.maxReplans = 2,
    this.failureMemory,
    Map<String, ProviderPricing> pricing = const {},
    this.budgetTokens,
    this.budgetCost,
    this.budgetAlertThreshold = 0.8,
    this.onBudgetAlert,
    this.costWeight = 1.0,
  }) : providers = Map.unmodifiable(providers),
       pricing = {...defaultPricing, ...pricing};
  final Map<String, LlmProvider> providers; // kind name -> provider
  final LearningStats stats;
  final int maxAttempts;
  final int maxCalls;

  /// Optional per-provider key rotation: keys are tried in order, the
  /// provider is rebuilt per key by [providerForKey].
  final Map<String, KeyRotator> keyRotators;
  final LlmProvider Function(String provider, String key)? providerForKey;

  /// #28: route by complexity — simple tasks run the specialist alone
  /// instead of paying for the whole team. Off by default so existing
  /// callers keep the full pipeline; the robot-team screen enables it.
  final bool dynamicTeam;

  /// #37: cap on coordinator plan revisions after a failed verification.
  final int maxReplans;

  /// #25: when set, failures are recorded and past lessons are injected
  /// into the specialist prompt of similar tasks.
  final FailureMemory? failureMemory;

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

  /// Returns the reply and the provider that actually produced it, so
  /// failover can never disguise self-verification as independent (#38).
  Future<({String reply, String provider})> _ask(
    String providerName,
    TaskSkill skill,
    String prompt,
    CallBudget budget, {
    required String role,
    required List<CallRecord> ledger,
    required Set<BudgetStatus> alerted,
  }) async {
    // Provider failover (#42): preferred first, then the rest ranked by
    // measured cost + quality + availability — not insertion order and
    // not only on exception: ranking already priced the alternatives.
    // Inside a provider, its keys rotate on failure. The call budget is
    // checked before every attempt and never retried past
    // (audit 2027-01-02).
    final order = [
      providerName,
      ...rankedProviders(skill).where((k) => k != providerName),
    ];
    Object? last;
    for (final name in order) {
      // Cost budget (#41): once exceeded, start no further paid call.
      final before = _report(ledger);
      if (before.budgetStatus == BudgetStatus.exceeded) {
        if (alerted.add(BudgetStatus.exceeded)) {
          onBudgetAlert?.call(before.budgetAlert!);
        }
        throw LlmException(before.budgetAlert!);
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
        return (reply: reply, provider: name);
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
    List<String> sources = const [],
  }) async {
    final budget = CallBudget(
      context == null
          ? maxCalls
          : (context.maxCalls < maxCalls ? context.maxCalls : maxCalls),
    );
    if (providers.isEmpty) throw LlmException('No AI provider configured');
    final skill = classifyTask(task);
    final complexity = assessComplexity(task, skill);
    final operation = classifyTaskOperation(task);
    final specialist = pickProvider(skill);
    final ledger = <CallRecord>[];
    final alerted = <BudgetStatus>{};
    final lessons = failureMemory?.lessonsFor(task) ?? const <String>[];
    final lessonBlock = lessons.isEmpty
        ? ''
        : '\nPast failures on similar tasks — do not repeat them:\n'
              '${lessons.map((l) => '- $l').join('\n')}';

    OrchestratedResult finish({
      required String plan,
      required String answer,
      required String verification,
      required String providerUsed,
      required bool verified,
      required int attempts,
      required List<String> issues,
      required bool selfVerified,
      required VerificationState state,
      required int replans,
      required String verifierProvider,
    }) {
      final contradictions = critiqueAnswer(answer);
      final claims = checkClaims(answer, sources: sources);
      final unverified = [
        for (final c in claims)
          if (!c.verified) c.claim,
      ];
      final confidence = estimateConfidence(
        verified: verified,
        selfVerified: selfVerified,
        totalClaims: claims.length,
        unverifiedClaims: unverified.length,
        contradictions: contradictions.length,
        attempts: attempts,
        sources: sources.length,
      );
      return OrchestratedResult(
        skill,
        plan,
        answer,
        verification,
        providerUsed,
        verified: verified,
        attempts: attempts,
        issues: issues,
        selfVerified: selfVerified,
        verificationState: state,
        confidence: confidence.score,
        confidenceReasons: confidence.reasons,
        unverifiedClaims: unverified,
        contradictions: contradictions,
        complexity: complexity,
        replans: replans,
        planOrder: PlanGraph.parse(plan).executionOrder ?? const [],
        operation: operation,
        requiresApproval: requiresApproval(
          operation,
          confidence: confidence.score,
        ),
        verifierProvider: verifierProvider,
        costReport: _report(ledger),
      );
    }

    // #28: a simple task does not wake the whole team — one specialist
    // call, still self-critiqued and claim-checked locally. It is honestly
    // reported as not verified (no verifier ran).
    if (dynamicTeam && !teamFor(complexity).contains(RobotRole.verifier)) {
      final reply = await _ask(
        specialist,
        skill,
        'In $language, answer this task directly and concisely.$lessonBlock\nTask: $task',
        budget,
        role: 'specialist',
        ledger: ledger,
        alerted: alerted,
      );
      final contradictions = critiqueAnswer(reply.reply);
      if (contradictions.isNotEmpty) {
        await failureMemory?.recordFailure(
          task: task,
          skill: skill,
          issues: contradictions,
        );
      }
      return finish(
        plan: '',
        answer: reply.reply,
        verification: '',
        providerUsed: reply.provider,
        verified: false,
        attempts: 1,
        issues: contradictions,
        selfVerified: false,
        state: VerificationState.notExecuted,
        replans: 0,
        verifierProvider: '',
      );
    }

    // Roles go to the next-best providers by cost+quality ranking (#42),
    // never a weak stand-in when a stronger one is configured.
    final others = rankedProviders(skill)
        .where((k) => k != specialist)
        .toList();
    final coordinator = others.isEmpty ? specialist : others.first;
    // Independent verifier: different from specialist (and coordinator if possible).
    final verifier = others.length > 1
        ? others[1]
        : (others.isNotEmpty ? others.first : specialist);
    var plan = (await _ask(
      coordinator,
      skill,
      'You are the coordinator robot. In $language, write a short numbered plan (max 5 steps) for this task. '
      'When a step needs an earlier one, end it with "(depends: N)". Task: $task',
      budget,
      role: 'coordinator',
      ledger: ledger,
      alerted: alerted,
    )).reply;
    final first = await _ask(
      specialist,
      skill,
      'You are the specialist robot for ${skill.name}. In $language, execute this task following the plan.$lessonBlock\nPlan:\n$plan\nTask: $task',
      budget,
      role: 'specialist',
      ledger: ledger,
      alerted: alerted,
    );
    var answer = first.reply;
    var providerUsed = first.provider;
    var verification = '';
    var verdict = (
      ok: false,
      issues: <String>['not verified yet'],
      state: VerificationState.notExecuted,
    );
    var verifierProvider = '';
    final replans = ReplanBudget(maxReplans);
    var attempt = 0;
    while (attempt < maxAttempts) {
      attempt++;
      final checked = await _ask(
        verifier,
        skill,
        'You are the verifier robot. Check this answer against the task, including internal contradictions. Reply first line exactly '
        '"VERDICT: OK" if correct and complete, else "VERDICT: ISSUES" then one "- problem" line each. '
        'In $language.\nTask: $task\nAnswer:\n$answer',
        budget,
        role: 'verifier',
        ledger: ledger,
        alerted: alerted,
      );
      verification = checked.reply;
      verifierProvider = checked.provider;
      verdict = parseVerdict(verification);
      // #23: local self-critique can veto a verifier OK — a contradictory
      // answer is never delivered as verified.
      final contradictions = critiqueAnswer(answer);
      if (verdict.ok && contradictions.isNotEmpty) {
        verdict = (
          ok: false,
          issues: contradictions,
          state: VerificationState.rejected,
        );
      }
      await stats.recordQuality(specialist, skill, verdict.ok ? 1 : 0.3);
      if (verdict.ok || attempt >= maxAttempts) break;
      // #37: adapt the plan before retrying, within a hard replan budget
      // and only when the call budget still covers correction + recheck.
      if (budget.remaining >= 3 && replans.tryReplan()) {
        plan = (await _ask(
          coordinator,
          skill,
          'You are the coordinator robot. In $language, the previous plan failed verification. '
          'Write a revised short numbered plan (max 5 steps, "(depends: N)" when a step needs an earlier one) that avoids these problems.\n'
          'Problems:\n${verdict.issues.map((i) => '- $i').join('\n')}\nPrevious plan:\n$plan\nTask: $task',
          budget,
          role: 'coordinator',
          ledger: ledger,
          alerted: alerted,
        )).reply;
      }
      final fixed = await _ask(
        specialist,
        skill,
        'In $language, fix these problems and give the corrected full answer following the revised plan.$lessonBlock\n'
        'Problems:\n${verdict.issues.map((i) => '- $i').join('\n')}\nPlan:\n$plan\nTask: $task\nPrevious answer:\n$answer',
        budget,
        role: 'fixer',
        ledger: ledger,
        alerted: alerted,
      );
      answer = fixed.reply;
      providerUsed = fixed.provider;
    }
    // #25: an unverified outcome becomes a lesson for the next similar task.
    if (!verdict.ok) {
      await failureMemory?.recordFailure(
        task: task,
        skill: skill,
        issues: verdict.issues,
      );
    }
    return finish(
      plan: plan,
      answer: answer,
      verification: verification,
      providerUsed: providerUsed,
      verified: verdict.ok,
      attempts: attempt,
      issues: verdict.issues,
      // Actual providers after failover, not the intended assignment.
      selfVerified: verifierProvider == providerUsed,
      state: verdict.state,
      replans: replans.used,
      verifierProvider: verifierProvider,
    );
  }
}
