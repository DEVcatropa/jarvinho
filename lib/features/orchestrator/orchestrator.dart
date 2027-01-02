import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/execution_context.dart';
import '../../core/llm/llm_provider.dart';
import '../mcp/firecrawl_research.dart' show ResearchSource, formatSources;
import '../tasks/task_runner.dart' show VerificationState;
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
    final avgCost = (e['cost'] ?? 0) / e['n']!;
    final costPenalty = avgCost > 10000 ? -0.05 : 0.0;
    final shrink = e['n']! / (e['n']! + 5);
    return (((rate - 0.5) * 0.3 + speed + quality + costPenalty) * shrink)
        .clamp(-0.3, 0.3);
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
    this.contradictions = const [],
    this.unsupportedClaims = const [],
    this.confidence = 0,
    this.uncertaintyDeclared = true,
    this.verifierProvider = '',
    this.replansUsed = 0,
    this.claimedComplete = false,
    this.repeatedFailedSolution = false,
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
    FailureMemory? failureMemory,
  }) : providers = Map.unmodifiable(providers),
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

  double _score(String name, TaskSkill skill) =>
      (skillProfiles[name]?[skill] ??
          skillProfiles[name]?[TaskSkill.general] ??
          0.5) +
      stats.bonus(name, skill);

  String pickProvider(TaskSkill skill) {
    var best = providers.keys.first;
    var bestScore = -1.0;
    for (final name in providers.keys) {
      final base =
          skillProfiles[name]?[skill] ??
          skillProfiles[name]?[TaskSkill.general] ??
          0.5;
      final score = base + stats.bonus(name, skill);
      if (score > bestScore) {
        bestScore = score;
        best = name;
      }
    }
    return best;
  }

  /// Asks [providerName], failing over to the rest. Returns the reply
  /// and the provider that *actually* answered, so role independence
  /// (#38) is judged on reality, not on the intended assignment.
  /// [exclude] providers are only used when nothing else exists
  /// (verifier must not silently become the executor via failover).
  Future<({String text, String provider})> _ask(
    String providerName,
    TaskSkill skill,
    String prompt,
    CallBudget budget, {
    Set<String> exclude = const {},
  }) async {
    // Provider failover: preferred first, then the rest. Inside a
    // provider, its keys rotate on failure. The call budget is checked
    // before every attempt and never retried past (audit 2027-01-02).
    final ranked = providers.keys.where((k) => k != providerName).toList()
      ..sort((a, b) => _score(b, skill).compareTo(_score(a, skill)));
    final order = [
      providerName,
      ...ranked.where((k) => !exclude.contains(k)),
      ...ranked.where(exclude.contains),
    ];
    Object? last;
    for (final name in order) {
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
        await stats.record(
          name,
          skill,
          ok: true,
          latencyMs: sw.elapsedMilliseconds,
          cost: prompt.length + reply.length.toDouble(),
        );
        return (text: reply, provider: name);
      } catch (e) {
        last = e;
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

  Future<OrchestratedResult> run(
    String task, {
    required String language,
    ExecutionContext? context,
    List<ResearchSource> sources = const [],
  }) async {
    final budget = CallBudget(
      context == null
          ? maxCalls
          : (context.maxCalls < maxCalls ? context.maxCalls : maxCalls),
    );
    if (providers.isEmpty) throw LlmException('No AI provider configured');
    final skill = classifyTask(task);
    final specialist = pickProvider(skill);
    // Roles go to the next-best providers, never a weak stand-in when a
    // stronger one is configured.
    final others = providers.keys.where((k) => k != specialist).toList()
      ..sort((a, b) => _score(b, skill).compareTo(_score(a, skill)));
    final coordinator = others.isEmpty ? specialist : others.first;
    final failureNotes = failureMemory.promptNotes(skill.name);
    final sourceBlock = sources.isEmpty
        ? ''
        : '\nSources (cite factual claims as [n], invent nothing):\n'
              '${formatSources(sources)}';
    var plan = (await _ask(
      coordinator,
      skill,
      'You are the coordinator robot. In $language, write a short numbered plan (max 5 steps) for this task. Task: $task$failureNotes',
      budget,
    )).text;
    var specialistReply = await _ask(
      specialist,
      skill,
      'You are the specialist robot for ${skill.name}. In $language, execute this task following the plan.\nPlan:\n$plan\nTask: $task$sourceBlock$failureNotes',
      budget,
    );
    var answer = specialistReply.text;
    // Provider that actually executed last (failover-aware, #38).
    var executor = specialistReply.provider;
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
              return _score(b, skill).compareTo(_score(a, skill));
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
          exclude: {executor},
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
        plan = (await _ask(
          coordinator,
          skill,
          'You are the coordinator robot. The previous plan failed verification. '
          'In $language, write a revised short numbered plan (max 5 steps) that avoids these problems.\n'
          'Problems:\n${verdict.issues.map((i) => '- $i').join('\n')}\n'
          'Previous plan:\n$plan\nTask: $task',
          budget,
        )).text;
      }
      final failedAnswer = answer;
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
      contradictions: contradictions,
      unsupportedClaims: unsupported,
      confidence: confidence.score,
      uncertaintyDeclared: confidence.uncertaintyDeclared,
      verifierProvider: verifierUsed,
      replansUsed: replansUsed,
      claimedComplete: claimsCompletion(answer),
      repeatedFailedSolution: repeatedFailedSolution,
    );
  }
}
