import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

enum PromptCategory { development, security, mine }

class SavedPrompt {
  const SavedPrompt(this.name, this.text, this.category, {this.seed = false});
  final String name;
  final String text;
  final PromptCategory category;
  final bool seed;
}

/// Normalizes a prompt name for voice matching: lowercase, no accents.
String normalizePromptName(String s) {
  const from = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
  const to = 'aaaaaeeeeiiiiooooouuuucn';
  var out = s.toLowerCase().trim();
  for (var i = 0; i < from.length; i++) {
    out = out.replaceAll(from[i], to[i]);
  }
  return out.replaceAll(RegExp(r'\s+'), ' ');
}

List<SavedPrompt> seedPrompts(bool pt) => [
  SavedPrompt(
    pt ? 'Revisar código' : 'Review code',
    pt
        ? 'Revise este código: aponte bugs, riscos e melhorias, com exemplos corrigidos:\n\n'
        : 'Review this code: point out bugs, risks and improvements, with corrected examples:\n\n',
    PromptCategory.development,
    seed: true,
  ),
  SavedPrompt(
    pt ? 'Gerar teste' : 'Generate test',
    pt
        ? 'Escreva testes unitários para este código, cobrindo casos normais e de borda:\n\n'
        : 'Write unit tests for this code, covering normal and edge cases:\n\n',
    PromptCategory.development,
    seed: true,
  ),
  SavedPrompt(
    pt ? 'Explicar conceito' : 'Explain concept',
    pt
        ? 'Explique este conceito de forma simples, com um exemplo prático: '
        : 'Explain this concept simply, with a practical example: ',
    PromptCategory.development,
    seed: true,
  ),
  SavedPrompt(
    pt ? 'Explicar vulnerabilidade' : 'Explain vulnerability',
    pt
        ? 'Explique esta vulnerabilidade: como funciona, impacto e como corrigir:\n\n'
        : 'Explain this vulnerability: how it works, impact and how to fix it:\n\n',
    PromptCategory.security,
    seed: true,
  ),
  SavedPrompt(
    pt ? 'Revisão OWASP' : 'OWASP review',
    pt
        ? 'Revise este código procurando problemas do OWASP Top 10 e mostre a correção:\n\n'
        : 'Review this code for OWASP Top 10 issues and show the fix:\n\n',
    PromptCategory.security,
    seed: true,
  ),
  SavedPrompt(
    pt ? 'Endurecer servidor' : 'Harden server',
    pt
        ? 'Monte um checklist para endurecer este servidor, em ordem de prioridade: '
        : 'Build a checklist to harden this server, in priority order: ',
    PromptCategory.security,
    seed: true,
  ),
  SavedPrompt(
    pt ? 'Analisar e-mail suspeito' : 'Analyze suspicious email',
    pt
        ? 'Analise este e-mail/log suspeito: sinais de golpe, risco e o que fazer:\n\n'
        : 'Analyze this suspicious email/log: scam signs, risk and what to do:\n\n',
    PromptCategory.security,
    seed: true,
  ),
];

class PromptLibraryStore {
  PromptLibraryStore(this._prefs);
  final SharedPreferences _prefs;
  static const _key = 'promptLibrary';

  List<SavedPrompt> loadMine() {
    final raw = _prefs.getString(_key);
    if (raw == null) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return [
        for (final m in decoded)
          if (m is Map && m['name'] is String && m['text'] is String)
            SavedPrompt(m['name'] as String, m['text'] as String, PromptCategory.mine),
      ];
    } catch (_) {
      return [];
    }
  }

  Future<void> saveMine(List<SavedPrompt> prompts) async {
    await _prefs.setString(
      _key,
      jsonEncode([
        for (final p in prompts) {'name': p.name, 'text': p.text},
      ]),
    );
  }

  SavedPrompt? findByName(String spoken, {required bool pt}) {
    final want = normalizePromptName(spoken);
    for (final p in [...seedPrompts(pt), ...loadMine()]) {
      if (normalizePromptName(p.name) == want) return p;
    }
    return null;
  }
}
