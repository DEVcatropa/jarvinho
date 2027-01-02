/// Operation classes granted separately: enabling a tool or a task never
/// implicitly grants delete/execute/network along with read.
enum Operation { read, write, delete, execute, network }

/// Classifies a tool by name for permission checks. Unknown tools fail
/// closed as [Operation.execute] (explicit grant required).
Operation classifyToolOperation(String toolName) {
  final n = toolName.toLowerCase();
  bool has(List<String> words) => words.any(n.contains);
  if (has(['delete', 'remove', 'drop', 'destroy', 'purge'])) {
    return Operation.delete;
  }
  if (has(['exec', 'run_', 'shell', 'command', 'spawn'])) {
    return Operation.execute;
  }
  if (has([
    'write',
    'create',
    'update',
    'edit',
    'send',
    'post',
    'upload',
    'insert',
    'set_',
    'put_',
    'patch',
    'merge',
    'publish',
  ])) {
    return Operation.write;
  }
  // Fetching/scraping/crawling reaches the network: a read grant must
  // not silently authorize outbound requests (SSRF/exfiltration surface).
  if (has(['fetch', 'scrape', 'crawl'])) {
    return Operation.network;
  }
  if (has([
    'search',
    'get',
    'list',
    'read',
    'find',
    'query',
    'view',
    'check',
    'map',
    'parse',
    'lookup',
    'describe',
  ])) {
    return Operation.read;
  }
  return Operation.execute;
}

final _secretPatterns = <RegExp>[
  RegExp(
    r'\b(sk-[A-Za-z0-9_-]{8,}|ghp_[A-Za-z0-9]{8,}|github_pat_[A-Za-z0-9_]{8,})\b',
  ),
  RegExp(r'\bBearer\s+[A-Za-z0-9._-]{8,}', caseSensitive: false),
  RegExp(
    r'\b(api[_-]?key|access[_-]?token|password|passwd|secret|token)\s*[:=]\s*\S+',
    caseSensitive: false,
  ),
  RegExp(
    r'-----BEGIN [A-Z ]*PRIVATE KEY-----[\s\S]*?-----END [A-Z ]*PRIVATE KEY-----',
  ),
];

/// Secrets must never reach logs, errors, history or diagnostics.
String redactSecrets(String text) {
  var out = text;
  for (final pattern in _secretPatterns) {
    out = out.replaceAllMapped(pattern, (m) {
      final whole = m.group(0)!;
      final sep = whole.indexOf(RegExp(r'[:=]'));
      return sep > 0
          ? '${whole.substring(0, sep + 1)}[redacted]'
          : '[redacted]';
    });
  }
  return out;
}

/// Caps untrusted text before it enters a prompt, log or history.
String capText(String text, int maxChars) => text.length <= maxChars
    ? text
    : '${text.substring(0, maxChars)}\n[truncated ${text.length - maxChars} chars]';

const _sensitiveNames = {
  '.env',
  'id_rsa',
  'id_ed25519',
  'credentials',
  'secrets',
  '.git',
  '.ssh',
  '.aws',
  '.gnupg',
  '.netrc',
};

/// A workspace-relative path is safe only if it cannot escape the root,
/// reach dotfiles/secrets, or smuggle shell/URL tricks.
bool isSafeRelativePath(String path) {
  final p = path.trim();
  if (p.isEmpty || p.length > 512) return false;
  if (p.startsWith('/') || p.startsWith('~') || p.contains('\\')) return false;
  if (RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*:').hasMatch(p)) return false;
  if (p.contains('\n') || p.contains('\r') || p.contains('\x00')) return false;
  for (final part in p.split('/')) {
    if (part.isEmpty || part == '.' || part == '..') return false;
    if (part.startsWith('.') || part.startsWith('-')) return false;
    if (_sensitiveNames.contains(part.toLowerCase())) return false;
  }
  return true;
}

/// Strict allowlist parser: returns argv for an allowed read/test command
/// or null. No shell is ever involved, so metacharacters, extra lines,
/// command substitution, dangerous flags and sensitive paths all fail.
List<String>? parseAllowedCommand(String command) {
  final c = command.trim();
  if (c.isEmpty || c.contains('\n') || c.contains('\r')) return null;
  if (RegExp(
    r'[;&|><`$(){}*?!#"'
    "'"
    ']',
  ).hasMatch(c)) {
    return null;
  }
  final argv = c.split(RegExp(r'\s+'));
  bool safeArgs(List<String> args, {Set<String> flags = const {}}) =>
      args.every((a) => flags.contains(a) || isSafeRelativePath(a));
  switch (argv.join(' ')) {
    case 'flutter analyze':
    case 'dart analyze':
      return argv;
  }
  if (argv.length >= 2 &&
      argv[1] == 'test' &&
      (argv[0] == 'flutter' || argv[0] == 'dart')) {
    return safeArgs(argv.sublist(2)) ? argv : null;
  }
  if (argv[0] == 'git' && argv.length >= 2) {
    if (argv[1] == 'status' &&
        safeArgs(argv.sublist(2), flags: {'--short', '--porcelain'})) {
      return argv;
    }
    if (argv[1] == 'diff' &&
        safeArgs(
          argv.sublist(2),
          flags: {'--stat', '--name-only', '--cached'},
        )) {
      return argv;
    }
    return null;
  }
  // Deliberately no cat/ls: a lexically safe relative path can still be
  // (or traverse) a symlink pointing outside the workspace, and the
  // executor has no root to confine them against. File reads go through
  // TaskWorkspace/FileWorkspace, which refuses symlink components.
  return null;
}

/// True when [command] is inside the strict sandbox allowlist.
bool isAllowedCommand(String command) => parseAllowedCommand(command) != null;
