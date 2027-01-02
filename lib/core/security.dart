/// Operation classes granted separately: enabling a tool or a task never
/// implicitly grants delete/execute/network along with read.
enum Operation { read, write, delete, execute, network }

/// Exact known-preset tools, classified by what they actually do.
/// Every Firecrawl/Malwarebytes lookup leaves the device, so it is
/// [Operation.network] even when its verb (search/map/check) reads
/// like a local read; submitting a reputation report is a write.
/// Exact names only: a lookalike such as `firecrawl_search_and_delete`
/// does not inherit the preset class and falls through to the token
/// rules below.
const _knownPresetTools = <String, Operation>{
  'firecrawl_scrape': Operation.network,
  'firecrawl_search': Operation.network,
  'firecrawl_crawl': Operation.network,
  'firecrawl_map': Operation.network,
  'firecrawl_parse': Operation.network,
  'reputation-check_link': Operation.network,
  'reputation-check_email': Operation.network,
  'reputation-check_phone': Operation.network,
  'reputation-scan_all': Operation.network,
  'reputation-whois': Operation.network,
  'reputation-report': Operation.write,
};

/// Verb tokens per operation. Matching is by whole token (after
/// camelCase/snake_case/kebab splitting and light verb-form stemming),
/// never by substring: `budget` is not `get`, `forget` is not a read,
/// and a destructive verb anywhere in the name wins over a read verb —
/// `search_and_replace` is a write and `view_and_clear` is a delete,
/// however the server chose to name them.
const _deleteVerbs = {
  'delete',
  'remove',
  'drop',
  'destroy',
  'purge',
  'clear',
  'wipe',
  'erase',
  'truncate',
  'shred',
  'forget',
  'revoke',
  'uninstall',
  'format',
};
const _executeVerbs = {
  'exec',
  'execute',
  'run',
  'shell',
  'command',
  'spawn',
  'invoke',
  'eval',
  'launch',
  'kill',
  'terminate',
  'restart',
  'reboot',
  'shutdown',
  'deploy',
  'install',
  'compile',
  'build',
  'apply',
};
const _writeVerbs = {
  'write',
  'create',
  'update',
  'edit',
  'send',
  'post',
  'upload',
  'insert',
  'set',
  'put',
  'patch',
  'merge',
  'publish',
  'replace',
  'overwrite',
  'rename',
  'move',
  'copy',
  'add',
  'append',
  'save',
  'store',
  'modify',
  'change',
  'assign',
  'grant',
  'approve',
  'reject',
  'transfer',
  'pay',
  'payment',
  'charge',
  'refund',
  'submit',
  'register',
  'subscribe',
  'unsubscribe',
  'export',
  'enable',
  'disable',
  'configure',
  'import',
  'sync',
  'backup',
  'restore',
  'migrate',
  'commit',
  'push',
  'revert',
  'rollback',
  'reset',
  'close',
};
const _networkVerbs = {
  'fetch',
  'scrape',
  'crawl',
  'download',
  'browse',
  'whois',
  'ping',
};
const _readVerbs = {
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
  'show',
  'count',
  'stat',
  'info',
  'status',
  'inspect',
  'summarize',
  'analyze',
  'analyse',
  'validate',
  'verify',
  'diff',
  'compare',
  'preview',
  'explain',
  'translate',
};

/// Splits a tool name into lowercase word tokens: `searchAndReplace`,
/// `view-and_clear` and `Server.read_file` all tokenize by word, so a
/// verb cannot hide inside a longer word or behind a separator change.
List<String> toolNameTokens(String toolName) {
  final spaced = toolName
      .replaceAllMapped(
        RegExp(r'([a-z0-9])([A-Z])'),
        (m) => '${m.group(1)} ${m.group(2)}',
      )
      .replaceAllMapped(
        RegExp(r'([A-Z]+)([A-Z][a-z])'),
        (m) => '${m.group(1)} ${m.group(2)}',
      );
  return spaced
      .toLowerCase()
      .split(RegExp(r'[^a-z0-9]+'))
      .where((t) => t.isNotEmpty && int.tryParse(t) == null)
      .toList();
}

/// Candidate stems for a token: itself plus common verb forms
/// (deletes/deleting/queries -> delete/query). Only exact stem
/// equality counts, so stemming cannot resurrect substring matches.
Set<String> _stems(String token) {
  final out = {token};
  if (token.endsWith('ies') && token.length > 3) {
    out.add('${token.substring(0, token.length - 3)}y');
  }
  if (token.endsWith('ing') && token.length > 4) {
    final base = token.substring(0, token.length - 3);
    out.add(base);
    out.add('${base}e');
  }
  if (token.endsWith('ed') && token.length > 3) {
    final base = token.substring(0, token.length - 2);
    out.add(base);
    out.add('${base}e');
  }
  if (token.endsWith('es') && token.length > 3) {
    out.add(token.substring(0, token.length - 2));
  }
  if (token.endsWith('s') && token.length > 2) {
    out.add(token.substring(0, token.length - 1));
  }
  return out;
}

/// Classifies a tool by name for permission checks (Zero Trust).
///
/// Fail-closed by construction:
/// - exact known presets keep their real class (see [_knownPresetTools]);
/// - otherwise the most dangerous verb token anywhere in the name
///   decides (delete > execute > write > network > read), so a read
///   verb can never launder a destructive one;
/// - no recognized verb at all (unknown, empty, separator-less
///   compounds like `searchandreplace`) is [Operation.execute], which
///   needs an explicit grant and, when irreversible/external,
///   per-call approval.
///
/// A name is still only a name: a server can lie about what its tool
/// does. This classifier is the grant boundary, not proof of behavior;
/// per-tool enablement by the user remains required on top of it.
Operation classifyToolOperation(String toolName) {
  final preset = _knownPresetTools[toolName.trim().toLowerCase()];
  if (preset != null) return preset;
  final stems = <String>{
    for (final token in toolNameTokens(toolName)) ..._stems(token),
  };
  if (stems.isEmpty) return Operation.execute;
  if (stems.any(_deleteVerbs.contains)) return Operation.delete;
  if (stems.any(_executeVerbs.contains)) return Operation.execute;
  if (stems.any(_writeVerbs.contains)) return Operation.write;
  if (stems.any(_networkVerbs.contains)) return Operation.network;
  // A web/online search leaves the device even though plain search
  // (files, code) is a local read.
  if (stems.contains('search') &&
      stems.any(const {'web', 'internet', 'online'}.contains)) {
    return Operation.network;
  }
  if (stems.any(_readVerbs.contains)) return Operation.read;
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
