import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/execution_context.dart';
import '../../core/llm/llm_provider.dart';
import '../tasks/task_runner.dart' show VerificationState;
import 'cost_ledger.dart';
import 'task_state.dart';

export 'cost_ledger.dart';
export 'task_state.dart';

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
    entry['ms'] = (entry['ms'] ?? 0) + latencyMs;
    entry['n'] = (entry['n'] ?? 0) + 1;
    // Availability signal for smart fallback (#42): a provider failing
    // repeatedly right now is deprioritized for a cooldown, not retried
    // first on every call until it happens to recover.
    if (ok) {
      entry['consecutiveFails'] = 0;
    } else {
      entry['consecutiveFails'] = (entry['consecutiveFails'] ?? 0) + 1;
      entry['lastFailMs'] = DateTime.now().millisecondsSinceEpoch;
    }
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

  /// Measured snapshot for one provider+skill, for routing (#42) and
  /// reports. Null quality means "not measured yet", never assumed good.
  LearningSnapshot snapshot(String provider, TaskSkill skill) {
    final e = _load()['$provider:${skill.name}'];
    if (e == null) return const LearningSnapshot();
    final n = (e['n'] ?? 0).toInt();
    final qualityN = (e['qualityN'] ?? 0).toInt();
    return LearningSnapshot(
      samples: n,
      successRate: n == 0 ? null : (e['ok'] ?? 0) / n,
      avgLatencyMs: n == 0 ? null : (e['ms'] ?? 0) / n,
      quality: qualityN == 0 ? null : (e['quality'] ?? 0) / qualityN,
      qualitySamples: qualityN,
      consecutiveFails: (e['consecutiveFails'] ?? 0).toInt(),
      lastFailMs: (e['lastFailMs'] ?? 0).toInt(),
    );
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
    final avgCost = (e['cost'] ?? 0) / e['n']!;
    final costPenalty = avgCost > 10000 ? -0.05 : 0.0;
    final shrink = e['n']! / (e['n']! + 5);
    return (((rate - 0.5) * 0.3 + speed + quality + costPenalty) * shrink)
        .clamp(-0.3, 0.3);
  }
}

/// Measured history of one provider+skill (see [LearningStats.snapshot]).
class LearningSnapshot {
  const LearningSnapshot({
    this.samples = 0,
    this.successRate,
    this.avgLatencyMs,
    this.quality,
    this.qualitySamples = 0,
    this.consecutiveFails = 0,
    this.lastFailMs = 0,
  });
  final int samples;
  final double? successRate;
  final double? avgLatencyMs;

  /// Verifier-measured quality 0..1; null when never measured.
  final double? quality;
  final int qualitySamples;
  final int consecutiveFails;
  final int lastFailMs;
}

/// Why a provider ranks where it does (backlog #42): capability, learned
/// quality/success, price, latency and current availability, broken out
/// so routing is explainable instead of a black box.
class ProviderScore {
  const ProviderScore({
    required this.provider,
    required this.capability,
    required this.learnedBonus,
    required this.costPenalty,
    required this.latencyPenalty,
    required this.availabilityPenalty,
    required this.estimatedUsdPer1k,
    required this.inCooldown,
  });
  final String provider;
  final double capability;
  final double learnedBonus;

  /// Negative or zero.
  final double costPenalty;
  final double latencyPenalty;
  final double availabilityPenalty;
  final double estimatedUsdPer1k;

  /// Recently failing repeatedly; deprioritized, never excluded (it may
  /// be the only provider, and cooldowns expire).
  final bool inCooldown;

  double get total =>
      capability +
      learnedBonus +
      costPenalty +
      latencyPenalty +
      availabilityPenalty;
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
    this.costReport = const CostReport(),
    this.phases = const [],
    this.fallbacks = const [],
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

  /// Per-task cost report (#41): calls, tokens, latency, estimated USD.
  final CostReport costReport;

  /// Honest phase history of this run (#43), ending in
  /// completedVerified only with approved evidence.
  final List<TaskPhase> phases;

  /// Providers fallen back to, with the reason, e.g.
  /// `anthropic->openai (error)` / `(quality)`. Empty = first choice held.
  final List<String> fallbacks;

  TaskPhase get finalPhase => phases.isEmpty ? TaskPhase.idle : phases.last;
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

/// Per-run mutable state, owned by exactly one execution (isolation,
/// backlog #18): call budget, cost ledger, phase machine, fallbacks.
class _RunState {
  _RunState(this.budget, this.ledger);
  final CallBudget budget;
  final CostLedger ledger;
  final machine = TaskStateMachine();
  final fallbacks = <String>[];
  bool overBudgetAuthorized = false;
  bool budgetWarned = false;
}

/// Coordinator plans, specialist executes, verifier checks — all through the
/// chosen provider (roles are prompt roles; different providers per role
/// when several are configured: best skill executes, another verifies).
///
/// Routing is smart fallback (backlog #42), not exception-only: providers
/// are ranked by capability + measured quality/success, minus price,
/// latency and current-unavailability penalties, before any call is made.
/// Every call is costed (#41) and every phase is reported honestly (#43).
class AgentOrchestrator {
  AgentOrchestrator(
    Map<String, LlmProvider> providers,
    this.stats, {
    this.maxAttempts = 2,
    this.maxCalls = 12,
    this.keyRotators = const {},
    this.providerForKey,
    this.pricingOverrides = const {},
    this.cooldown = const Duration(minutes: 5),
    this.cooldownAfterFails = 3,
  }) : providers = Map.unmodifiable(providers);
  final Map<String, LlmProvider> providers; // kind name -> provider
  final LearningStats stats;
  final int maxAttempts;
  final int maxCalls;

  /// Optional per-provider key rotation: keys are tried in order, the
  /// provider is rebuilt per key by [providerForKey].
  final Map<String, KeyRotator> keyRotators;
  final LlmProvider Function(String provider, String key)? providerForKey;

  /// Price estimates for cost reports and routing; see cost_ledger.dart.
  final Map<String, ProviderPricing> pricingOverrides;

  /// A provider failing [cooldownAfterFails] times in a row is
  /// deprioritized for this long (availability, backlog #42).
  final Duration cooldown;
  final int cooldownAfterFails;

  double _capability(String name, TaskSkill skill) =>
      skillProfiles[name]?[skill] ??
      skillProfiles[name]?[TaskSkill.general] ??
      0.5;

  /// How much price may move routing for this skill. Easy tasks
  /// (explain/general) go to a cheap capable provider; hard tasks
  /// (code/security) stay with the most capable one.
  static double _costWeight(TaskSkill skill) => switch (skill) {
    TaskSkill.explain || TaskSkill.general => 0.10,
    TaskSkill.review || TaskSkill.test => 0.06,
    TaskSkill.code || TaskSkill.security => 0.03,
  };

  /// All providers ranked best-first for [skill], with the score broken
  /// out. Deterministic: ties break by provider name, so the same
  /// measured history always routes the same way.
  List<ProviderScore> rankProviders(TaskSkill skill, {int? nowMs}) {
    if (providers.isEmpty) return const [];
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final prices = {
      for (final name in providers.keys)
        name: pricingFor(name, pricingOverrides).blendedPer1kUsd,
    };
    final minPrice = prices.values.reduce((a, b) => a < b ? a : b);
    final maxPrice = prices.values.reduce((a, b) => a > b ? a : b);
    final scores = <ProviderScore>[];
    for (final name in providers.keys) {
      final snap = stats.snapshot(name, skill);
      // Relative price penalty: cheapest pays nothing, priciest pays the
      // full skill weight. A single provider (or equal prices) pays 0.
      final costPenalty = maxPrice <= minPrice
          ? 0.0
          : -_costWeight(skill) *
                (prices[name]! - minPrice) /
                (maxPrice - minPrice);
      final shrink = snap.samples / (snap.samples + 5);
      final avgMs = snap.avgLatencyMs ?? 0;
      final latencyPenalty =
          -(avgMs > 30000 ? 0.05 : (avgMs > 10000 ? 0.02 : 0.0)) * shrink;
      final inCooldown =
          snap.consecutiveFails >= cooldownAfterFails &&
          snap.lastFailMs > 0 &&
          now - snap.lastFailMs < cooldown.inMilliseconds;
      scores.add(
        ProviderScore(
          provider: name,
          capability: _capability(name, skill),
          learnedBonus: stats.bonus(name, skill),
          costPenalty: costPenalty,
          latencyPenalty: latencyPenalty,
          availabilityPenalty: inCooldown ? -0.25 : 0.0,
          estimatedUsdPer1k: prices[name]!,
          inCooldown: inCooldown,
        ),
      );
    }
    scores.sort((a, b) {
      final byTotal = b.total.compareTo(a.total);
      return byTotal != 0 ? byTotal : a.provider.compareTo(b.provider);
    });
    return scores;
  }

  String pickProvider(TaskSkill skill) => rankProviders(skill).first.provider;

  Future<String> _ask(
    String providerName,
    TaskSkill skill,
    String prompt,
    _RunState state, {
    required String role,
    CostBudget? costBudget,
    void Function(TaskPhase)? onPhase,
    Future<bool> Function(CostReport report)? authorizeOverBudget,
    void Function(CostReport report)? onBudgetWarning,
  }) async {
    // Smart fallback order (#42): preferred first, then the rest in
    // ranked order (capability/quality/cost/availability), never mere
    // insertion order. Inside a provider, its keys rotate on failure.
    // The call budget is checked before every attempt and never retried
    // past (audit 2027-01-02).
    final ranked = [for (final s in rankProviders(skill)) s.provider];
    final order = [providerName, ...ranked.where((k) => k != providerName)];
    Object? last;
    for (var i = 0; i < order.length; i++) {
      final name = order[i];
      // Cost budget (#41): checked BEFORE spending. If this provider
      // would exceed it but a cheaper fallback fits, fall back first
      // (smart fallback, #42); only when nothing fits does it ask the
      // user (honest awaitingAuthorization phase, #43) or stop.
      if (costBudget != null && !state.overBudgetAuthorized) {
        bool fits(String candidate) => !costBudget.wouldExceed(
          state.ledger.report,
          projectedUsd: state.ledger.projectedUsd(candidate, prompt),
          projectedTokens: state.ledger.projectedTokens(prompt),
        );
        final level = costBudget.level(
          state.ledger.report,
          projectedUsd: state.ledger.projectedUsd(name, prompt),
          projectedTokens: state.ledger.projectedTokens(prompt),
        );
        if (level == BudgetLevel.exceeded && order.skip(i + 1).any(fits)) {
          state.fallbacks.add(
            '$name->${order.skip(i + 1).firstWhere(fits)} (budget)',
          );
          continue;
        }
        if (level == BudgetLevel.exceeded) {
          if (authorizeOverBudget == null) {
            throw LlmException(
              'Cost budget exceeded for this task '
              '(${state.ledger.report.summaryLine}); not calling $name.',
            );
          }
          final returnPhase = state.machine.phase;
          state.machine.transition(TaskPhase.awaitingAuthorization);
          onPhase?.call(TaskPhase.awaitingAuthorization);
          final approved = await authorizeOverBudget(state.ledger.report);
          if (!approved) {
            state.machine.transition(TaskPhase.failed);
            onPhase?.call(TaskPhase.failed);
            throw LlmException(
              'Cost budget exceeded and not authorized; task stopped '
              'before calling $name.',
            );
          }
          state.overBudgetAuthorized = true;
          state.machine.transition(returnPhase);
          onPhase?.call(returnPhase);
        } else if (level == BudgetLevel.warning && !state.budgetWarned) {
          state.budgetWarned = true;
          onBudgetWarning?.call(state.ledger.report);
        }
      }
      // Budget belongs to this execution only (isolation, backlog #18):
      // concurrent runs never consume each other's calls.
      if (!state.budget.tryConsume()) {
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
        state.ledger.record(
          provider: name,
          role: role,
          prompt: prompt,
          reply: reply,
          latencyMs: sw.elapsedMilliseconds,
          ok: true,
        );
        await stats.record(
          name,
          skill,
          ok: true,
          latencyMs: sw.elapsedMilliseconds,
          cost: prompt.length + reply.length.toDouble(),
        );
        if (name != providerName) {
          state.fallbacks.add('$providerName->$name (error)');
        }
        return reply;
      } catch (e) {
        // A budget/authorization stop is not a provider failure: never
        // fall through to the next provider and spend anyway.
        if (e is LlmException &&
            (e.message.startsWith('Cost budget') ||
                e.message.startsWith('Orchestrator call budget'))) {
          rethrow;
        }
        last = e;
        state.ledger.record(
          provider: name,
          role: role,
          prompt: prompt,
          latencyMs: sw.elapsedMilliseconds,
          ok: false,
        );
        await stats.record(
          name,
          skill,
          ok: false,
          latencyMs: sw.elapsedMilliseconds,
        );
      }
    }
    throw last!;
  }

  /// Runs plan -> execute -> verify (-> correct -> re-verify).
  ///
  /// [onPhase] receives every honest phase transition (#43);
  /// [costBudget] caps estimated spend (#41), asking
  /// [authorizeOverBudget] before exceeding it when provided.
  Future<OrchestratedResult> run(
    String task, {
    required String language,
    ExecutionContext? context,
    void Function(TaskPhase)? onPhase,
    CostBudget? costBudget,
    Future<bool> Function(CostReport report)? authorizeOverBudget,
    void Function(CostReport report)? onBudgetWarning,
  }) async {
    if (providers.isEmpty) throw LlmException('No AI provider configured');
    final state = _RunState(
      CallBudget(
        context == null
            ? maxCalls
            : (context.maxCalls < maxCalls ? context.maxCalls : maxCalls),
      ),
      CostLedger(pricingOverrides: pricingOverrides),
    );
    void phase(TaskPhase next, {VerificationState? evidence}) {
      state.machine.transition(next, evidence: evidence);
      onPhase?.call(next);
    }

    Future<String> ask(
      String provider,
      TaskSkill skill,
      String prompt,
      String role,
    ) => _ask(
      provider,
      skill,
      prompt,
      state,
      role: role,
      costBudget: costBudget,
      onPhase: onPhase,
      authorizeOverBudget: authorizeOverBudget,
      onBudgetWarning: onBudgetWarning,
    );

    try {
      final skill = classifyTask(task);
      final ranked = rankProviders(skill);
      var specialist = ranked.first.provider;
      // Roles go to the next-best providers, never a weak stand-in when a
      // stronger one is configured.
      final others = [
        for (final s in ranked)
          if (s.provider != specialist) s.provider,
      ];
      final coordinator = others.isEmpty ? specialist : others.first;
      // Independent verifier: different from specialist (and coordinator if possible).
      final verifier = others.length > 1
          ? others[1]
          : (others.isNotEmpty ? others.first : specialist);
      phase(TaskPhase.planning);
      final plan = await ask(
        coordinator,
        skill,
        'You are the coordinator robot. In $language, write a short numbered plan (max 5 steps) for this task. Task: $task',
        'coordinator',
      );
      phase(TaskPhase.executing);
      var answer = await ask(
        specialist,
        skill,
        'You are the specialist robot for ${skill.name}. In $language, execute this task following the plan.\nPlan:\n$plan\nTask: $task',
        'specialist',
      );
      var answerProvider = specialist;
      var verification = '';
      var verdict = (
        ok: false,
        issues: <String>['not verified yet'],
        state: VerificationState.notExecuted,
      );
      var attempt = 0;
      while (attempt < maxAttempts) {
        attempt++;
        phase(TaskPhase.verifying);
        verification = await ask(
          verifier,
          skill,
          'You are the verifier robot. Check this answer against the task. Reply first line exactly '
              '"VERDICT: OK" if correct and complete, else "VERDICT: ISSUES" then one "- problem" line each. '
              'In $language.\nTask: $task\nAnswer:\n$answer',
          'verifier',
        );
        verdict = parseVerdict(verification);
        await stats.recordQuality(answerProvider, skill, verdict.ok ? 1 : 0.3);
        if (verdict.ok || attempt >= maxAttempts) break;
        phase(TaskPhase.correcting);
        // Quality fallback (#42): a specialist with measured poor quality
        // for this skill does not get to keep failing the same task; the
        // correction goes to the next-ranked provider. Unmeasured
        // providers keep their turn (no evidence against them yet).
        final snap = stats.snapshot(specialist, skill);
        if (others.isNotEmpty &&
            snap.qualitySamples >= 3 &&
            (snap.quality ?? 1) < 0.4) {
          final next = others.firstWhere(
            (p) => p != specialist,
            orElse: () => specialist,
          );
          if (next != specialist) {
            state.fallbacks.add('$specialist->$next (quality)');
            specialist = next;
          }
        }
        answer = await ask(
          specialist,
          skill,
          'In $language, fix these problems and give the corrected full answer.\n'
              'Problems:\n${verdict.issues.map((i) => '- $i').join('\n')}\nTask: $task\nPrevious answer:\n$answer',
          'correction',
        );
        answerProvider = specialist;
      }
      // Honest completion (#43): verified only with approved evidence.
      if (verdict.ok) {
        phase(TaskPhase.completedVerified, evidence: verdict.state);
      } else {
        phase(TaskPhase.completedUnverified);
      }
      return OrchestratedResult(
        skill,
        plan,
        answer,
        verification,
        answerProvider,
        verified: verdict.ok,
        attempts: attempt,
        issues: verdict.issues,
        selfVerified: verifier == answerProvider,
        verificationState: verdict.state,
        costReport: state.ledger.report,
        phases: state.machine.history,
        fallbacks: List.unmodifiable(state.fallbacks),
      );
    } catch (e) {
      if (!state.machine.phase.isTerminal) {
        state.machine.transition(TaskPhase.failed);
        onPhase?.call(TaskPhase.failed);
      }
      rethrow;
    }
  }
}
