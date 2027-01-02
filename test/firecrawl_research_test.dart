import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvinho/features/mcp/firecrawl_research.dart';

void main() {
  test('sources parsed, technical first, deduped, capped', () {
    final raw = jsonEncode({'content': [{'type': 'text', 'text': jsonEncode({'data': [
      {'title': 'Blog', 'url': 'https://example.com/post', 'description': 'x'},
      {'title': 'Repo', 'url': 'https://github.com/a/b', 'description': 'y'},
      {'title': 'Docs', 'url': 'https://docs.flutter.dev/x', 'description': 'z'},
      {'title': 'Dup', 'url': 'https://github.com/a/b', 'description': 'y'},
      {'title': 'Local', 'url': 'https://localhost/admin', 'description': 'no'},
      {'title': 'Cred', 'url': 'https://user:pass@example.com/', 'description': 'no'},
    ]})}]});
    final sources = parseResearchSources(raw);
    expect(sources.map((s) => s.url), [
      'https://github.com/a/b',
      'https://docs.flutter.dev/x',
      'https://example.com/post',
    ]);
  });

  test('allowed domains limit citations', () {
    expect(isDomainAllowed('https://docs.github.com/x', ['github.com']), isTrue);
    expect(isDomainAllowed('https://evilgithub.com/x', ['github.com']), isFalse);
    expect(isDomainAllowed('http://github.com/x', []), isFalse);
    expect(parseAllowedDomains('github.com, https://docs.flutter.dev/x'),
        ['github.com', 'docs.flutter.dev']);
  });

  test('daily call limiter caps and resets next day', () {
    final limiter = CallLimiter(maxPerDay: 2);
    final today = DateTime(2027, 1, 2);
    expect(limiter.tryConsume(today), isTrue);
    expect(limiter.tryConsume(today), isTrue);
    expect(limiter.tryConsume(today), isFalse);
    expect(limiter.tryConsume(DateTime(2027, 1, 3)), isTrue);
  });

  test('secrets redacted from prompt and memory note', () {
    const sources = [ResearchSource('Docs', 'https://docs.flutter.dev', 'key fc-1234567890abcdef')];
    expect(buildResearchPrompt('erro na API fc-1234567890abcdef?', sources),
        isNot(contains('fc-1234567890abcdef')));
    final note = researchMemoryNote('q', 'Bearer abcdefgh12345678 answer', sources);
    expect(note, isNot(contains('abcdefgh12345678')));
    expect(note, contains('https://docs.flutter.dev'));
  });

  test('smart query targets docs/GitHub/API for technical questions', () {
    expect(smartResearchQuery('como usar a API do Firecrawl'),
        contains('documentation GitHub API'));
    expect(smartResearchQuery('quem ganhou o jogo'), 'quem ganhou o jogo');
  });

  test('prompt demands citations and no invented links', () {
    const sources = [ResearchSource('Docs', 'https://docs.flutter.dev', 'evidence')];
    final prompt = buildResearchPrompt('how?', sources);
    expect(prompt, contains('[1]'));
    expect(prompt, contains('Never invent links'));
    expect(formatSources(sources), '[1] Docs — https://docs.flutter.dev');
  });
}
