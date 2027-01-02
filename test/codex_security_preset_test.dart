import 'package:flutter_test/flutter_test.dart';
import 'package:jarvinho/features/mcp/mcp_client.dart';
import 'package:jarvinho/features/prompts/prompt_library.dart';
void main() {
  test('Codex Security preset present', () {
    expect(mcpPresets.map((p) => p.name), contains(codexSecurityPreset));
  });
  test('Codex Security-style prompt seed exists pt/en', () {
    expect(seedPrompts(true).any((p) => p.name.contains('Codex Security')), isTrue);
    expect(seedPrompts(false).any((p) => p.name.contains('Codex Security')), isTrue);
  });
}
