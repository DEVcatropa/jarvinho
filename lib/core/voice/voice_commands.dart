/// Voice commands: short imperative phrases in Portuguese or English that
/// the chat screen runs instead of sending as a dictated message.
///
/// Pure Dart, no Flutter imports, so every phrase is unit-testable.
/// A phrase only counts as a command when the whole utterance is the
/// imperative (optionally after "Jarvinho", "por favor" or "please").
/// Anything longer or ambiguous returns null and stays a normal message,
/// so dictating "explica esse erro de compilacao do projeto" still asks
/// the AI instead of triggering a command.
///
/// Intent -> feature mapping (what the chat screen does with each one):
///
/// | Intent                | Feature it drives                              |
/// |-----------------------|------------------------------------------------|
/// | explainError          | Explain the error in the input or last message |
/// | summarizePullRequest  | GitHub tab; number kept for the PR summarizer  |
/// | compareModels         | Model comparison screen                        |
/// | openPromptLibrary     | Prompt library screen                          |
/// | usePrompt             | Prompt library entry named by [promptName]     |
/// | openCamera            | Photograph code with the camera                |
/// | openOrchestrator      | Robot team (orchestrator) screen               |
/// | checkBuilds           | GitHub tab, which shows the latest build run   |
/// | startInterview        | Interview tab                                  |
/// | openDefenseLab        | Defense Lab tab                                |
/// | openGuide             | Beginner guide screen                          |
/// | explainCode           | Plain-language explanation of pasted code      |
/// | openSettings          | Settings tab                                   |
/// | openGithub            | GitHub tab                                     |
/// | openChat              | Chat tab                                       |
/// | clearHistory          | Clear-history confirmation dialog              |
/// | regenerate            | Regenerate the last assistant answer           |
/// | stopSpeaking          | Stop reading the current reply aloud           |
/// The chat screen runs each intent against the real feature; the
/// parser and its arguments stay as they are.
enum VoiceIntent {
  explainError,
  summarizePullRequest,
  compareModels,
  openPromptLibrary,
  usePrompt,
  openCamera,
  openOrchestrator,
  checkBuilds,
  startInterview,
  openDefenseLab,
  openGuide,
  openMenu,
  setupAi,
  openFirecrawl,
  explainCode,
  openSettings,
  openGithub,
  openChat,
  clearHistory,
  regenerate,
  stopSpeaking,
}

/// A recognized voice command and its arguments.
class VoiceCommand {
  const VoiceCommand(this.intent, {this.pullRequestNumber, this.promptName});

  final VoiceIntent intent;

  /// Set by [VoiceIntent.summarizePullRequest] when a number was spoken,
  /// as in "resume o PR 28". Null means "the open pull requests".
  final int? pullRequestNumber;

  /// Set by [VoiceIntent.usePrompt]: the spoken prompt name, normalized
  /// (lowercase, no accents), as in "usa o prompt revisao de codigo".
  /// A prompt library should match its entries the same normalized way.
  final String? promptName;

  @override
  bool operator ==(Object other) =>
      other is VoiceCommand &&
      other.intent == intent &&
      other.pullRequestNumber == pullRequestNumber &&
      other.promptName == promptName;

  @override
  int get hashCode => Object.hash(intent, pullRequestNumber, promptName);

  @override
  String toString() =>
      'VoiceCommand($intent, pullRequestNumber: $pullRequestNumber, promptName: $promptName)';
}

/// Parses [raw] (the final speech result) into a command, or returns null
/// when it is ordinary dictation and must be sent as a message unchanged.
VoiceCommand? parseVoiceCommand(String raw) {
  var text = _normalize(raw);
  // Optional wake word and politeness around the imperative itself.
  for (final prefix in ['jarvinho ', 'por favor ', 'please ', 'pode ', 'could you ', 'can you ']) {
    if (text.startsWith(prefix)) text = text.substring(prefix.length);
  }
  for (final suffix in [' por favor', ' please']) {
    if (text.endsWith(suffix)) text = text.substring(0, text.length - suffix.length);
  }
  if (text.isEmpty) return null;

  for (final (intent, pattern) in _patterns) {
    final match = pattern.firstMatch(text);
    if (match == null) continue;
    switch (intent) {
      case VoiceIntent.summarizePullRequest:
        final digits = match.group(1);
        return VoiceCommand(intent, pullRequestNumber: digits == null ? null : int.parse(digits));
      case VoiceIntent.usePrompt:
        final name = _promptName(match.group(1)!);
        // "usa o prompt para resumir..." is dictation about a prompt,
        // not the name of one, so it stays a message.
        if (name == null) return null;
        return VoiceCommand(intent, promptName: name);
      default:
        return VoiceCommand(intent);
    }
  }
  return null;
}

/// The spoken prompt name, or null when what followed "prompt" reads as
/// a purpose clause instead of a name.
String? _promptName(String spoken) {
  var name = spoken.trim();
  for (final article in ['de ', 'do ', 'da ', 'the ']) {
    if (name.startsWith(article)) name = name.substring(article.length);
  }
  final words = name.split(' ');
  if (name.isEmpty || words.length > 6) return null;
  if (['para', 'pra', 'to', 'for'].contains(words.first)) return null;
  return name;
}

const _accents = {
  'á': 'a',
  'à': 'a',
  'â': 'a',
  'ã': 'a',
  'ä': 'a',
  'é': 'e',
  'è': 'e',
  'ê': 'e',
  'ë': 'e',
  'í': 'i',
  'ì': 'i',
  'î': 'i',
  'ï': 'i',
  'ó': 'o',
  'ò': 'o',
  'ô': 'o',
  'õ': 'o',
  'ö': 'o',
  'ú': 'u',
  'ù': 'u',
  'û': 'u',
  'ü': 'u',
  'ç': 'c',
  'ñ': 'n',
};

/// Lowercase, accents removed, punctuation dropped (keeping "#" for PR
/// numbers), spaces collapsed: "Resume o PR nº 28!" -> "resume o pr 28".
String _normalize(String raw) {
  final buffer = StringBuffer();
  for (final char in raw.toLowerCase().split('')) {
    final plain = _accents[char] ?? char;
    buffer.write(RegExp(r'[a-z0-9#]').hasMatch(plain) ? plain : ' ');
  }
  return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

// Whole-utterance imperative patterns, Portuguese and English. The one
// capture group, when present, is the PR number or the prompt name;
// every other group is non-capturing so group 1 stays that argument.
final _patterns = <(VoiceIntent, RegExp)>[
  // Explain this error.
  (
    VoiceIntent.explainError,
    RegExp(r'^(?:me )?(?:explica|explique)(?: (?:esse|este|o))? erro(?: para mim| pra mim)?$'),
  ),
  (VoiceIntent.explainError, RegExp(r'^explain(?: to me)? (?:this|the) error(?: to me)?$')),
  // Summarize a pull request, with an optional number.
  (
    VoiceIntent.summarizePullRequest,
    RegExp(r'^(?:resume|resuma|resumir)(?: (?:o|os|a|as))? (?:prs?|pull requests?)(?: numero)? ?#? ?(\d+)?$'),
  ),
  (
    VoiceIntent.summarizePullRequest,
    RegExp(r'^(?:faz|faca) um resumo d(?:o|os) (?:prs?|pull requests?)(?: numero)? ?#? ?(\d+)?$'),
  ),
  (
    VoiceIntent.summarizePullRequest,
    RegExp(r'^(?:summarize|summarise)(?: the)? (?:prs?|pull requests?)(?: number)? ?#? ?(\d+)?$'),
  ),
  // Compare models.
  (VoiceIntent.compareModels, RegExp(r'^(?:compara|comparar|compare)(?: (?:os|the))? (?:modelos|models)$')),
  // Prompt library: open it, or use one named prompt.
  (
    VoiceIntent.openPromptLibrary,
    RegExp(
      r'^(?:abre|abrir|abra|mostra|mostrar|mostre|open|show)(?: (?:a|the))? (?:biblioteca de prompts|prompt library)$',
    ),
  ),
  (VoiceIntent.usePrompt, RegExp(r'^(?:usa|usar|use|utiliza|utilizar)(?: (?:o|the))? prompt (.+)$')),
  // Photograph code with the camera.
  (
    VoiceIntent.openCamera,
    RegExp(
      r'^(?:abre|abrir|abra|open)(?: (?:a|the))? (?:camera|photo camera)$',
    ),
  ),
  (
    VoiceIntent.openCamera,
    RegExp(
      r'^(?:fotografa|fotografar|fotografe|tira uma foto|tirar uma foto|photograph|scan|escaneia|escanear)(?: (?:o|a|do|da|the))? (?:codigo|code)$',
    ),
  ),
  (VoiceIntent.openCamera, RegExp(r'^(?:scan|photograph) (?:the )?code$')),
  // Robot team / orchestrator.
  (
    VoiceIntent.openOrchestrator,
    RegExp(
      r'^(?:abre|abrir|abra|mostra|mostrar|open|show)(?: (?:a|o|the))? (?:equipe de robos|orquestrador|robot team|orchestrator)$',
    ),
  ),
  // Check the builds.
  (
    VoiceIntent.checkBuilds,
    RegExp(r'^(?:verifica|verificar|verifique|confere|conferir|check)(?: (?:o|os|the))? builds?$'),
  ),
  (VoiceIntent.checkBuilds, RegExp(r'^(?:como estao|how are)(?: (?:os|the))? builds$')),
  (
    VoiceIntent.checkBuilds,
    RegExp(r'^(?:mostra|mostrar|show)(?: (?:o|the))? status (?:dos builds|do build|of the builds)$'),
  ),
  (VoiceIntent.checkBuilds, RegExp(r'^show build status$')),
  // Start an interview.
  (
    VoiceIntent.startInterview,
    RegExp(
      r'^(?:inicia|iniciar|inicie|comeca|comecar|comece|start|begin)(?: (?:a|uma|the|an))? (?:entrevista|interview)$',
    ),
  ),
  // Defense Lab.
  (
    VoiceIntent.openDefenseLab,
    RegExp(
      r'^(?:abre|abrir|abra|mostra|mostrar|open|show)(?: (?:o|a|the))? (?:laboratorio(?: de defesa)?|lab|defense lab)$',
    ),
  ),
  // Beginner guide.
  (
    VoiceIntent.openGuide,
    RegExp(
      r'^(?:abre|abrir|abra|mostra|mostrar|open|show)(?: (?:o|a|the))? (?:guia|ajuda|guide|help)$',
    ),
  ),
  // Home menu.
  (
    VoiceIntent.openMenu,
    RegExp(r'^(?:abre|abrir|abra|mostra|mostrar|open|show)(?: (?:o|a|the))? (?:menu|home)$'),
  ),
  (VoiceIntent.setupAi, RegExp(r'^(?:quero configurar|configura|configurar|setup|set up)(?: uma| a| an)? (?:ia|ai)$')),
  // Firecrawl MCP connector: open it ready to connect/test.
  (
    VoiceIntent.openFirecrawl,
    RegExp(r'^(?:abre|abrir|abra|conecta|conectar|configura|configurar|open|connect|setup|set up)(?: o| a| the)? firecrawl$'),
  ),
  // Explain this code in plain words.
  (
    VoiceIntent.explainCode,
    RegExp(r'^(?:me )?(?:explica|explique)(?: (?:esse|este|o))? codigo(?: para mim| pra mim)?$'),
  ),
  (
    VoiceIntent.explainCode,
    RegExp(r'^explain(?: to me)? (?:this|the) code(?: to me)?(?: in plain words)?$'),
  ),
  // Navigation between the home tabs.
  (
    VoiceIntent.openSettings,
    RegExp(
      r'^(?:abre|abrir|abra|open|vai para|va para|go to)(?: (?:a|as|o|os|the))? (?:configuracoes|configuracao|ajustes|settings)$',
    ),
  ),
  (
    VoiceIntent.openGithub,
    RegExp(r'^(?:abre|abrir|abra|open|vai para|va para|go to)(?: (?:o|the))? github$'),
  ),
  (
    VoiceIntent.openChat,
    RegExp(
      r'^(?:abre|abrir|abra|open|volta para|volte para|vai para|go to|go back to)(?: (?:o|a|the))? (?:chat|conversa)$',
    ),
  ),
  // Chat actions that already exist.
  (
    VoiceIntent.clearHistory,
    RegExp(
      r'^(?:apaga|apagar|apague|limpa|limpar|limpe|clear)(?: (?:o|the))? (?:historico|history)(?: da conversa)?$',
    ),
  ),
  (
    VoiceIntent.regenerate,
    RegExp(r'^(?:regenera|regenerar|regenerate)(?: (?:a|the))?(?: (?:resposta|answer|response))?$'),
  ),
  (
    VoiceIntent.regenerate,
    RegExp(r'^(?:gera|gerar|generate)(?: (?:a|the))? (?:resposta|answer)(?: de novo| again)?$'),
  ),
  (VoiceIntent.regenerate, RegExp(r'^(?:gera|generate)(?: outra| another) (?:resposta|answer)$')),
  (VoiceIntent.regenerate, RegExp(r'^responde de novo$')),
  (VoiceIntent.stopSpeaking, RegExp(r'^(?:para|pare|stop)(?: de)? (?:falar|speaking|talking|ler|reading)$')),
  (VoiceIntent.stopSpeaking, RegExp(r'^(?:para|pare|stop)(?: (?:a|the))? (?:voz|leitura|voice)$')),
  (VoiceIntent.stopSpeaking, RegExp(r'^cala a boca$')),
];
