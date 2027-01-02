// Plain-language code explanation: detecting pasted code and wrapping
// it in a structured, beginner-friendly prompt. Pure Dart, no UI.
// The chat screen sends it through the normal flow, so the answer is
// spoken aloud when voice replies are on, like any other reply. The
// same structure is used for code from a photo (camera) and for code
// dictated by voice ("explica esse código").

final _codeSignals = <RegExp>[
  RegExp(r'^\s*(import|from|package|using|#include)\s+\S+', multiLine: true),
  RegExp(r'\b(function|def|class|public|private|static|void|int|string|bool|var|let|const|final)\s+\w+\s*[(=;{]'),
  RegExp(r'\b(if|for|while|return|switch)\s*\('),
  RegExp(r'=>|\{\s*$|;\s*$', multiLine: true),
  RegExp(r'</?\w+[^>]*>'), // markup
  RegExp(r'^\s*\w+\s*=\s*[^=].*$', multiLine: true), // assignment lines
];

/// Whether [text] looks like pasted code rather than a question.
/// Deliberately conservative, like the error detector: ordinary
/// sentences stay ordinary messages.
bool looksLikeCode(String text) {
  final trimmed = text.trim();
  if (trimmed.length < 20) return false;
  final signals = _codeSignals.where((p) => p.hasMatch(trimmed)).length;
  final lines = trimmed.split('\n').where((l) => l.trim().isNotEmpty).length;
  return signals >= 2 || (signals >= 1 && lines >= 3);
}

/// Builds the message sent to the AI: the localized [ask] instruction
/// (what it does in everyday words, what it asks/needs, what you can
/// do next, and a small glossary) around the pasted [code], fenced so
/// the code stays one quoted block.
String plainCodePrompt(String Function(String code) ask, String code) {
  final trimmed = code.trim();
  var longest = 0;
  for (final run in RegExp(r'`+').allMatches(trimmed)) {
    if (run.group(0)!.length > longest) longest = run.group(0)!.length;
  }
  final fence = '`' * (longest >= 3 ? longest + 1 : 3);
  return ask('$fence\n$trimmed\n$fence');
}
