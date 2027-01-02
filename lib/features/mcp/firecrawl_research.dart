import 'dart:convert';

/// Smart internet research on top of the Firecrawl MCP connector:
/// search documentation, GitHub, APIs and technical articles, answer
/// with sources, remember useful results locally, and keep calls,
/// domains and credentials bounded. Pure Dart so it is unit-testable.

class ResearchSource {
  const ResearchSource(this.title, this.url, this.snippet);
  final String title;
  final String url;
  final String snippet;
}

/// Daily cap on Firecrawl calls from this device, so a stuck loop or a
/// curious kid cannot burn the user's credits.
const firecrawlMaxCallsPerDay = 20;

class CallLimiter {
  CallLimiter({this.maxPerDay = firecrawlMaxCallsPerDay, this.day = '', this.count = 0});
  final int maxPerDay;
  String day;
  int count;

  /// Consumes one call for [now]; false when today's cap is reached.
  bool tryConsume(DateTime now) {
    final today = '${now.year}-${now.month}-${now.day}';
    if (day != today) {
      day = today;
      count = 0;
    }
    if (count >= maxPerDay) return false;
    count++;
    return true;
  }
}

/// Domains the user allows research to cite, comma/space separated.
/// Empty means any public HTTPS page.
List<String> parseAllowedDomains(String raw) => [
      for (final d in raw.toLowerCase().split(RegExp(r'[,\s]+')))
        if (d.trim().isNotEmpty) d.trim().replaceFirst(RegExp(r'^https?://'), '').split('/').first,
    ];

bool isDomainAllowed(String url, List<String> allowed) {
  final uri = Uri.tryParse(url);
  if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return false;
  if (uri.userInfo.isNotEmpty) return false; // never cite credentialed URLs
  final host = uri.host.toLowerCase();
  if (host == 'localhost' || RegExp(r'^\d+\.\d+\.\d+\.\d+$').hasMatch(host)) return false;
  if (allowed.isEmpty) return true;
  return allowed.any((d) => host == d || host.endsWith('.$d'));
}

/// Removes anything that looks like a credential before text is shown,
/// stored in memory, or sent to the AI.
String redactSecrets(String text) => text
    .replaceAll(RegExp(r'fc-[A-Za-z0-9_-]{8,}'), 'fc-•••')
    .replaceAll(RegExp(r'bearer\s+[A-Za-z0-9._-]{8,}', caseSensitive: false), 'Bearer •••')
    .replaceAll(RegExp(r'(api[_-]?key|token|password)=[^\s&]+', caseSensitive: false), r'$1=•••');

/// Turns a question into a search aimed at documentation, GitHub, APIs
/// and technical articles when it smells like a technical question.
String smartResearchQuery(String question) {
  final q = question.trim();
  final technical = RegExp(
          r'\b(api|sdk|docs?|documenta|github|código|codigo|code|erro|error|flutter|dart|python|java|javascript|cobol|biblioteca|library|framework)\b',
          caseSensitive: false)
      .hasMatch(q);
  return technical ? '$q documentation GitHub API' : q;
}

int _sourceScore(String url) {
  final host = Uri.tryParse(url)?.host.toLowerCase() ?? '';
  if (host == 'github.com' || host.endsWith('.github.io')) return 5;
  if (host.startsWith('docs.') || host.startsWith('developer.')) return 4;
  if (host.endsWith('.dev') || host == 'pub.dev' || host == 'stackoverflow.com') return 3;
  if (host.contains('docs') || host.contains('api')) return 2;
  return 1;
}

/// Extracts citable sources from a Firecrawl search/scrape tool result
/// (JSON text), best technical sources first, at most [limit].
List<ResearchSource> parseResearchSources(String toolResult,
    {List<String> allowedDomains = const [], int limit = 5}) {
  final found = <String, ResearchSource>{};
  void consider(String? title, String? url, String? snippet) {
    if (url == null || !isDomainAllowed(url, allowedDomains)) return;
    found.putIfAbsent(
        url,
        () => ResearchSource(
              redactSecrets((title ?? '').trim().isEmpty ? Uri.parse(url).host : title!.trim()),
              url,
              redactSecrets((snippet ?? '').trim()),
            ));
  }

  void walk(Object? node) {
    if (node is Map) {
      final url = node['url'] ?? node['link'] ?? node['sourceURL'];
      if (url is String) {
        consider('${node['title'] ?? ''}', url,
            '${node['description'] ?? node['snippet'] ?? node['markdown'] ?? ''}');
      }
      node.values.forEach(walk);
    } else if (node is List) {
      node.forEach(walk);
    } else if (node is String) {
      // Tool results often embed JSON or markdown inside a text field.
      final trimmed = node.trim();
      if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
        try {
          walk(jsonDecode(trimmed));
          return;
        } catch (_) {}
      }
      for (final m in RegExp(r'https://[^\s\)\]"<>]+').allMatches(node)) {
        consider(null, m.group(0), null);
      }
    }
  }

  try {
    walk(jsonDecode(toolResult));
  } catch (_) {
    walk(toolResult);
  }
  final sources = found.values.toList()
    ..sort((a, b) => _sourceScore(b.url).compareTo(_sourceScore(a.url)));
  return sources.take(limit).toList();
}

String formatSources(List<ResearchSource> sources) => [
      for (var i = 0; i < sources.length; i++)
        '[${i + 1}] ${sources[i].title} — ${sources[i].url}',
    ].join('\n');

/// Prompt that forces an answer grounded in the found sources, with
/// numbered citations and no invented links.
String buildResearchPrompt(String question, List<ResearchSource> sources) {
  final evidence = [
    for (var i = 0; i < sources.length; i++)
      '[${i + 1}] ${sources[i].title} (${sources[i].url})\n'
          '${redactSecrets(sources[i].snippet.length > 600 ? sources[i].snippet.substring(0, 600) : sources[i].snippet)}',
  ].join('\n\n');
  return 'Answer the question using only the sources below. Cite every '
      'fact with its source number like [1]. If the sources do not '
      'answer it, say so plainly. Never invent links or facts.\n\n'
      'Question: ${redactSecrets(question.trim())}\n\nSources:\n$evidence';
}

/// Short local-memory note for a useful research result: question,
/// first lines of the answer, and the source links. Secrets redacted,
/// length capped, stored only on this device.
String researchMemoryNote(String question, String answer, List<ResearchSource> sources) {
  final summary = redactSecrets(answer.trim()).split('\n').take(3).join(' ');
  final note = 'Research: ${redactSecrets(question.trim())} — '
      '${summary.length > 300 ? summary.substring(0, 300) : summary} '
      'Sources: ${sources.map((s) => s.url).join(' ')}';
  return note.length > 600 ? note.substring(0, 600) : note;
}
