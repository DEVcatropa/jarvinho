import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/execution_context.dart';
import '../../core/llm/llm_provider.dart';
import '../tasks/task_runner.dart' show VerificationState;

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
    this.keyRotators = const {},
    this.providerForKey,
  }) : providers = Map.unmodifiable(providers);
  final Map<String, LlmProvider> providers; // kind name -> provider
  final LearningStats stats;
  final int maxAttempts;
  final int maxCalls;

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

  Future<String> _ask(
    String providerName,
    TaskSkill skill,
    String prompt,
    CallBudget budget,
  ) async {
    // Provider failover: preferred first, then the rest. Inside a
    // provider, its keys rotate on failure. The call budget is checked
    // before every attempt and never retried past (audit 2027-01-02).
    final order = [
      providerName,
      ...providers.keys.where((k) => k != providerName),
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
        return reply;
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
    // Independent verifier: different from specialist (and coordinator if possible).
    final verifier = others.length > 1
        ? others[1]
        : (others.isNotEmpty ? others.first : specialist);
    final plan = await _ask(
      coordinator,
      skill,
      'You are the coordinator robot. In $language, write a short numbered plan (max 5 steps) for this task. Task: $task',
      budget,
    );
    var answer = await _ask(
      specialist,
      skill,
      'You are the specialist robot for ${skill.name}. In $language, execute this task following the plan.\nPlan:\n$plan\nTask: $task',
      budget,
    );
    var verification = '';
    var verdict = (
      ok: false,
      issues: <String>['not verified yet'],
      state: VerificationState.notExecuted,
    );
    var attempt = 0;
    while (attempt < maxAttempts) {
      attempt++;
      verification = await _ask(
        verifier,
        skill,
        'You are the verifier robot. Check this answer against the task. Reply first line exactly '
        '"VERDICT: OK" if correct and complete, else "VERDICT: ISSUES" then one "- problem" line each. '
        'In $language.\nTask: $task\nAnswer:\n$answer',
        budget,
      );
      verdict = parseVerdict(verification);
      await stats.recordQuality(specialist, skill, verdict.ok ? 1 : 0.3);
      if (verdict.ok || attempt >= maxAttempts) break;
      answer = await _ask(
        specialist,
        skill,
        'In $language, fix these problems and give the corrected full answer.\n'
        'Problems:\n${verdict.issues.map((i) => '- $i').join('\n')}\nTask: $task\nPrevious answer:\n$answer',
        budget,
      );
    }
    return OrchestratedResult(
      skill,
      plan,
      answer,
      verification,
      specialist,
      verified: verdict.ok,
      attempts: attempt,
      issues: verdict.issues,
      selfVerified: verifier == specialist,
      verificationState: verdict.state,
    );
  }
}
