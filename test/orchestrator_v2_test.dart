import 'package:flutter_test/flutter_test.dart';
import 'package:jarvinho/core/llm/llm_provider.dart';
import 'package:jarvinho/features/orchestrator/orchestrator.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Scripted implements LlmProvider {
  Scripted(this.replies);
  final List<String> replies;
  int i = 0;
  @override
  Future<String> complete(List<ChatMessage> m, {String? system}) async =>
      replies[i < replies.length ? i++ : replies.length - 1];
}

class Failing implements LlmProvider {
  @override
  Future<String> complete(List<ChatMessage> m, {String? system}) async =>
      throw LlmException('429 rate limit');
}

void main() {
  test('parseVerdict structured', () {
    expect(parseVerdict('VERDICT: OK\nfine').ok, isTrue);
    final v = parseVerdict('VERDICT: ISSUES\n- wrong\n- incomplete');
    expect(v.ok, isFalse);
    expect(v.issues, ['wrong', 'incomplete']);
    expect(parseVerdict('looks good').ok, isFalse); // no evidence, no success
  });
  test('verifier requests correction, specialist fixes, re-verified', () async {
    SharedPreferences.setMockInitialValues({});
    final stats = LearningStats(await SharedPreferences.getInstance());
    final orch = AgentOrchestrator({
      'anthropic': Scripted(['answer v1', 'answer v2 fixed']),
      'openai': Scripted(['plan']),
      'gemini': Scripted(['VERDICT: ISSUES\n- missing step', 'VERDICT: OK']),
    }, stats);
    final r = await orch.run('implemente código', language: 'Português');
    expect(r.verified, isTrue);
    expect(r.attempts, 2);
    expect(r.answer, 'answer v2 fixed');
    expect(r.selfVerified, isFalse);
  });
  test('attempt limit: unverified result is not claimed as success', () async {
    SharedPreferences.setMockInitialValues({});
    final stats = LearningStats(await SharedPreferences.getInstance());
    final orch = AgentOrchestrator(
      {
        'anthropic': Scripted(['v1', 'v2']),
        'openai': Scripted(['plan']),
        'gemini': Scripted(['VERDICT: ISSUES\n- still wrong']),
      },
      stats,
      maxAttempts: 2,
    );
    final r = await orch.run('implemente código', language: 'Português');
    expect(r.verified, isFalse);
    expect(r.issues, isNotEmpty);
  });
  test('provider failover via rotation when preferred fails', () async {
    SharedPreferences.setMockInitialValues({});
    final stats = LearningStats(await SharedPreferences.getInstance());
    final orch = AgentOrchestrator({
      'anthropic': Failing(),
      'openai': Scripted(['plan', 'answer', 'VERDICT: OK']),
    }, stats);
    final r = await orch.run('implemente código', language: 'Português');
    expect(r.answer, 'answer');
    expect(r.verified, isTrue);
  });
  test('key rotator is wired: second key succeeds', () async {
    SharedPreferences.setMockInitialValues({});
    final stats = LearningStats(await SharedPreferences.getInstance());
    final good = Scripted(['plan', 'answer', 'VERDICT: OK']);
    final orch = AgentOrchestrator(
      {'anthropic': Failing()},
      stats,
      keyRotators: {
        'anthropic': KeyRotator(['bad', 'good']),
      },
      providerForKey: (name, key) => key == 'good' ? good : Failing(),
    );
    final r = await orch.run('implemente código', language: 'Português');
    expect(r.verified, isTrue);
    expect(r.selfVerified, isTrue);
  });
  test('learning uses quality, not only speed', () async {
    SharedPreferences.setMockInitialValues({});
    final stats = LearningStats(await SharedPreferences.getInstance());
    await stats.record(
      'anthropic',
      TaskSkill.code,
      ok: true,
      latencyMs: 100,
      quality: 1,
    );
    await stats.record(
      'openai',
      TaskSkill.code,
      ok: true,
      latencyMs: 100,
      quality: 0,
    );
    expect(
      stats.bonus('anthropic', TaskSkill.code),
      greaterThan(stats.bonus('openai', TaskSkill.code)),
    );
  });
}
