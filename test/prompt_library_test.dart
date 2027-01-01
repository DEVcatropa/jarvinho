import 'package:flutter_test/flutter_test.dart';
import 'package:jarvinho/features/prompts/prompt_library.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('seeds include development and security prompts', () {
    final seeds = seedPrompts(true);
    expect(seeds.where((p) => p.category == PromptCategory.development).length, 3);
    expect(seeds.where((p) => p.category == PromptCategory.security).length, 4);
  });

  test('user prompts round-trip and match by normalized name', () async {
    SharedPreferences.setMockInitialValues({});
    final store = PromptLibraryStore(await SharedPreferences.getInstance());
    await store.saveMine([const SavedPrompt('Meu Prompt', 'Faça X', PromptCategory.mine)]);
    expect(store.loadMine().single.text, 'Faça X');
    expect(store.findByName('meu prompt', pt: true)?.text, 'Faça X');
    expect(store.findByName('revisao owasp', pt: true), isNotNull);
    expect(store.findByName('inexistente', pt: true), isNull);
  });
}
