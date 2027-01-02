import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/llm/llm_provider.dart';

enum TaskSkill { code, review, security, explain, test, general }

enum RobotRole { coordinator, specialist, verifier }

/// Heuristic task classification by keywords (pt/en). Real routing below;
/// the skill profiles are educated defaults, refined by local learning.
TaskSkill classifyTask(String task) {
  final t = task.toLowerCase();
  bool has(List<String> words) => words.any(t.contains);
  if (has(['owasp', 'vulnerab', 'segurança', 'security', 'pentest', 'xss', 'injection', 'invas'])) {
    return TaskSkill.security;
  }
  if (has(['teste', 'test ', 'unit test', 'cobertura', 'coverage'])) return TaskSkill.test;
  if (has(['revise', 'review', 'revisão', 'code review', 'pull request', 'pr '])) return TaskSkill.review;
  if (has(['explique', 'explain', 'o que é', 'what is', 'como funciona', 'how does'])) {
    return TaskSkill.explain;
  }
  if (has(['código', 'code', 'função', 'function', 'bug', 'implement', 'program', 'script'])) {
    return TaskSkill.code;
  }
  return TaskSkill.general;
}

/// Default skill strength per provider kind name (0..1), heuristic.
const skillProfiles = <String, Map<TaskSkill, double>>{
  'anthropic': {TaskSkill.code: .95, TaskSkill.review: .95, TaskSkill.security: .9, TaskSkill.explain: .9, TaskSkill.test: .9, TaskSkill.general: .9},
  'openai': {TaskSkill.code: .9, TaskSkill.review: .85, TaskSkill.security: .85, TaskSkill.explain: .9, TaskSkill.test: .85, TaskSkill.general: .9},
  'gemini': {TaskSkill.code: .85, TaskSkill.review: .8, TaskSkill.security: .8, TaskSkill.explain: .85, TaskSkill.test: .8, TaskSkill.general: .85},
  'ollama': {TaskSkill.code: .6, TaskSkill.review: .55, TaskSkill.security: .5, TaskSkill.explain: .6, TaskSkill.test: .55, TaskSkill.general: .6},
  'compatible': {TaskSkill.code: .7, TaskSkill.review: .7, TaskSkill.security: .65, TaskSkill.explain: .7, TaskSkill.test: .65, TaskSkill.general: .7},
  'demo': {TaskSkill.general: .1},
};

/// Rotates keys, failing over on error (rate limit etc.).
class KeyRotator {
  KeyRotator(this.keys);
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
          e.key as String: {for (final f in (e.value as Map).entries) f.key as String: f.value as num},
      };
    } catch (_) {
      return {};
    }
  }

  Future<void> record(String provider, TaskSkill skill, {required bool ok, required int latencyMs}) async {
    final stats = _load();
    final k = '$provider:${skill.name}';
    final entry = stats[k] ?? {'ok': 0, 'fail': 0, 'ms': 0, 'n': 0};
    entry[ok ? 'ok' : 'fail'] = (entry[ok ? 'ok' : 'fail'] ?? 0) + 1;
    entry['ms'] = (entry['ms'] ?? 0) + latencyMs;
    entry['n'] = (entry['n'] ?? 0) + 1;
    stats[k] = entry;
    await _prefs.setString(_key, jsonEncode(stats));
  }

  /// Learned bonus in [-0.2, 0.2] from success rate and latency.
  double bonus(String provider, TaskSkill skill) {
    final e = _load()['$provider:${skill.name}'];
    if (e == null || (e['n'] ?? 0) == 0) return 0;
    final rate = (e['ok'] ?? 0) / e['n']!;
    final avgMs = (e['ms'] ?? 0) / e['n']!;
    final speed = avgMs <= 5000 ? 0.05 : (avgMs >= 60000 ? -0.05 : 0.0);
    return ((rate - 0.5) * 0.3 + speed).clamp(-0.2, 0.2);
  }
}

class OrchestratedResult {
  const OrchestratedResult(this.skill, this.plan, this.answer, this.verification, this.providerUsed);
  final TaskSkill skill;
  final String plan;
  final String answer;
  final String verification;
  final String providerUsed;
}

/// Coordinator plans, specialist executes, verifier checks — all through the
/// chosen provider (roles are prompt roles; different providers per role
/// when several are configured: best skill executes, another verifies).
class AgentOrchestrator {
  AgentOrchestrator(this.providers, this.stats);
  final Map<String, LlmProvider> providers; // kind name -> provider
  final LearningStats stats;

  String pickProvider(TaskSkill skill) {
    var best = providers.keys.first;
    var bestScore = -1.0;
    for (final name in providers.keys) {
      final base = skillProfiles[name]?[skill] ?? skillProfiles[name]?[TaskSkill.general] ?? 0.5;
      final score = base + stats.bonus(name, skill);
      if (score > bestScore) {
        bestScore = score;
        best = name;
      }
    }
    return best;
  }

  Future<String> _ask(String providerName, TaskSkill skill, String prompt) async {
    final sw = Stopwatch()..start();
    try {
      final reply = await providers[providerName]!.complete([ChatMessage('user', prompt)]);
      await stats.record(providerName, skill, ok: true, latencyMs: sw.elapsedMilliseconds);
      return reply;
    } catch (_) {
      await stats.record(providerName, skill, ok: false, latencyMs: sw.elapsedMilliseconds);
      rethrow;
    }
  }

  Future<OrchestratedResult> run(String task, {required String language}) async {
    final skill = classifyTask(task);
    final specialist = pickProvider(skill);
    final others = providers.keys.where((k) => k != specialist).toList();
    final coordinator = others.isEmpty ? specialist : others.first;
    final verifier = others.length > 1 ? others[1] : coordinator;
    final plan = await _ask(
      coordinator,
      skill,
      'You are the coordinator robot. In $language, write a short numbered plan (max 5 steps) for this task. Task: $task',
    );
    final answer = await _ask(
      specialist,
      skill,
      'You are the specialist robot for ${skill.name}. In $language, execute this task following the plan.\nPlan:\n$plan\nTask: $task',
    );
    final verification = await _ask(
      verifier,
      skill,
      'You are the verifier robot. In $language, check this answer against the task: say OK or list problems and fixes.\nTask: $task\nAnswer:\n$answer',
    );
    return OrchestratedResult(skill, plan, answer, verification, specialist);
  }
}
