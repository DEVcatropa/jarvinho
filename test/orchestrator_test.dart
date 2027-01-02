import 'package:flutter_test/flutter_test.dart';
import 'package:jarvinho/core/llm/llm_provider.dart';
import 'package:jarvinho/features/orchestrator/orchestrator.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Fake implements LlmProvider {
  Fake(this.reply);
  final String reply;
  @override
  Future<String> complete(List<ChatMessage> m, {String? system}) async => reply;
}

void main() {
  test('classifies tasks', () {
    expect(classifyTask('revise este código'), TaskSkill.review);
    expect(classifyTask('explain OWASP xss'), TaskSkill.security);
    expect(classifyTask('escreva teste unitário'), TaskSkill.test);
    expect(classifyTask('oi'), TaskSkill.general);
  });

  test('key rotation fails over', () async {
    final r = KeyRotator(['a', 'b']);
    final used = await r.run((k) async {
      if (k == 'a') throw Exception('429');
      return k;
    });
    expect(used, 'b');
  });

  test('learning bonus and pipeline', () async {
    SharedPreferences.setMockInitialValues({});
    final stats = LearningStats(await SharedPreferences.getInstance());
    await stats.record('anthropic', TaskSkill.code, ok: true, latencyMs: 1000);
    expect(stats.bonus('anthropic', TaskSkill.code), greaterThan(0));
    final orch = AgentOrchestrator({'anthropic': Fake('ok'), 'openai': Fake('plan')}, stats);
    expect(orch.pickProvider(TaskSkill.code), 'anthropic');
    final result = await orch.run('implemente uma função', language: 'Português');
    expect(result.answer, isNotEmpty);
    expect(result.verification, isNotEmpty);
  });
}
