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
