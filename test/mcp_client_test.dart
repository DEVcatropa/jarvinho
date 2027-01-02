import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jarvinho/features/mcp/mcp_client.dart';
void main() {
  test('initialize + tools/list via mock JSON-RPC', () async {
    final client = MockClient((req) async {
      final body = jsonDecode(req.body) as Map;
      final result = body['method'] == 'tools/list'
          ? {'tools': [{'name': 'search'}, {'name': 'send'}]} : {};
      return http.Response(jsonEncode({'jsonrpc': '2.0', 'id': body['id'], 'result': result}), 200);
    });
    expect(await McpClient('https://example.com/mcp', client: client).testAndListTools(),
        ['search', 'send']);
  });

  test('Firecrawl preset prefills hosted endpoint and tools', () {
    final preset = mcpPresets.firstWhere((p) => p.isFirecrawl);
    expect(preset.url, 'https://mcp.firecrawl.dev/v2/mcp');
    expect(preset.tools, containsAll(
        ['firecrawl_scrape', 'firecrawl_search', 'firecrawl_crawl']));
    expect(preset.apiKeyUrl, contains('firecrawl.dev'));
  });

  test('Firecrawl automatic test sends API key as Bearer, never in URL', () async {
    final seen = <http.Request>[];
    final client = MockClient((req) async {
      seen.add(req);
      final body = jsonDecode(req.body) as Map;
      final result = body['method'] == 'tools/list'
          ? {'tools': [for (final t in firecrawlTools) {'name': t}]} : {};
      return http.Response(
          jsonEncode({'jsonrpc': '2.0', 'id': body['id'], 'result': result}), 200);
    });
    final tools = await McpClient(firecrawlMcpUrl, token: 'fc-test', client: client)
        .testAndListTools();
    expect(tools, firecrawlTools);
    expect(seen.every((r) => r.url.toString() == firecrawlMcpUrl), isTrue);
    expect(seen.every((r) => r.headers['authorization'] == 'Bearer fc-test'), isTrue);
  });

  test('Firecrawl tool arguments for scrape/search/crawl', () {
    expect(firecrawlScrapeArgs(' https://example.com '),
        {'url': 'https://example.com', 'formats': ['markdown']});
    expect(firecrawlSearchArgs(' jarvinho '), {'query': 'jarvinho', 'limit': 5});
    expect(firecrawlCrawlArgs('https://example.com'),
        {'url': 'https://example.com', 'limit': 10});
  });
}
