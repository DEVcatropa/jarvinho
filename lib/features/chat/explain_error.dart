// Detecting a pasted error or stack trace, and wrapping it in a prompt
// that asks the chosen AI for the cause and the fix. Pure Dart, no UI,
// so the detection can be unit tested on its own. The chat screen shows
// the offer; sending goes through the normal chat flow, so the reply is
// spoken when voice replies are on, like any other answer.

/// Patterns that on their own mean "this is an error or a stack trace",
/// across the languages and tools a developer is likely to paste from.
final _strongPatterns = <RegExp>[
  // Python
  RegExp(r'Traceback \(most recent call last\)'),
  RegExp(r'^\s*File "[^"]+", line \d+', multiLine: true),
  // Dart / Flutter
  RegExp(r'^\s*#\d+\s+\S+.*\(.*:\d+(:\d+)?\)', multiLine: true),
  RegExp(r'EXCEPTION CAUGHT BY|The following \w+ was thrown'),
  RegExp(r'Null check operator used on a null value'),
  // JavaScript / TypeScript / Java / Kotlin / C#
  RegExp(r'^\s*at\s+[\w.$<>]+\s*\(.*:\d+(:\d+)?\)', multiLine: true),
  // Named exceptions and errors, e.g. "StateError: Bad state" or
  // "RangeError (index): Invalid value".
  RegExp(r'\b\w+(Exception|Error)\s*(\(|:)'),
  RegExp(r'\bUnhandled exception\b', caseSensitive: false),
  RegExp(r'\bstack trace\s*:', caseSensitive: false),
  // Compiler and build output, e.g. "error: cannot find symbol",
  // "error TS2304:".
  RegExp(
    r'^\s*(fatal\s+)?error\s*(TS\d+)?\s*:',
    multiLine: true,
    caseSensitive: false,
  ),
  RegExp(r'\bBUILD FAILED\b'),
  RegExp(r'\bexit(ed)? with code\s*-?\d+', caseSensitive: false),
  // Go / Rust / native crashes
  RegExp(r'\bpanic\s*:|goroutine \d+ \[|panicked at'),
  RegExp(r'\bSegmentation fault\b|\bcore dumped\b'),
  // Canonical one-line error messages.
  RegExp(
    r"Cannot find module|Module not found|command not found|"
    r'No such file or directory|Permission denied|Connection refused|'
    r'\bECONNREFUSED\b|\bENOENT\b|\bEACCES\b',
  ),
];

/// Words that suggest an error without proving one. A single one in a
/// short message is usually just a question about an error, so these
/// only count together, or in a long or multi-line paste.
final _errorWords = RegExp(
  r'\b(error|erro|exception|exceção|excecao|failed|failure|falha|falhou|'
  r'traceback|stack trace|unhandled|crash(ed)?|fatal|panic|segfault|errno|'
  r'cannot find|not found|undefined)\b',
  caseSensitive: false,
);

final _fileLine = RegExp(
  r'[\w./\\-]+\.(dart|js|ts|tsx|jsx|py|java|kt|go|rs|c|cpp|cs|rb|php):\d+(:\d+)?',
);

/// Whether [text] looks like a pasted error or stack trace, as opposed
/// to an ordinary message. Deliberately conservative: a missed paste
/// can still be sent as a normal message, while offering to "explain"
/// every question that mentions an error would be noise.
bool looksLikeError(String text) {
  final trimmed = text.trim();
  if (trimmed.length < 12) return false;
  if (_strongPatterns.any((p) => p.hasMatch(trimmed))) return true;
  // Two or more file:line references are a trace even without frames
  // this file knows how to read.
  if (_fileLine.allMatches(trimmed).length >= 2) return true;
  final signals = _errorWords
      .allMatches(trimmed.toLowerCase())
      .map((m) => m.group(0))
      .toSet()
      .length;
  if (signals >= 2) return true;
  final lines = trimmed.split('\n').where((l) => l.trim().isNotEmpty).length;
  // A long or multi-line paste that mentions an error once is a log.
  return signals >= 1 && (lines >= 3 || trimmed.length >= 200);
}

/// Builds the message sent to the AI: the localized [ask] instruction
/// (cause, where to look, fix) around the pasted [errorText], fenced so
/// the trace stays one quoted block. The fence is longer than any run
/// of backticks inside the paste, so the paste cannot close it early.
String explainErrorPrompt(String Function(String error) ask, String errorText) {
  final trimmed = errorText.trim();
  var longest = 0;
  for (final run in RegExp(r'`+').allMatches(trimmed)) {
    if (run.group(0)!.length > longest) longest = run.group(0)!.length;
  }
  final fence = '`' * (longest >= 3 ? longest + 1 : 3);
  return ask('$fence\n$trimmed\n$fence');
}
