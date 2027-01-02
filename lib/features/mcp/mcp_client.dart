import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/net/host_allowlist.dart';

class McpTool {
  const McpTool(
    this.name, {
    this.description = '',
    this.inputSchema = const {},
  });
  final String name;
  final String description;
  final Map<String, dynamic> inputSchema;
}

class McpException implements Exception {
  McpException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// MCP client over HTTP JSON-RPC. Security: HTTPS required before a token is
/// sent (plain HTTP only to LAN with user opt-in), goes through the app
/// AllowlistClient when injected, timeouts, capped results, token-free errors.
class McpClient {
  McpClient(
    this.url, {
    this.token = '',
    http.Client? client,
    this.allowLanHttp = false,
    this.timeout = const Duration(seconds: 30),
  }) : _client = client ?? http.Client() {
    if (!isAllowedUserUrl(url, allowLanHttp: allowLanHttp)) {
      throw McpException(
        'MCP address must be HTTPS (plain HTTP only to your own network, if enabled)',
      );
    }
    final uri = Uri.parse(url.trim());
    if (token.isNotEmpty && uri.scheme != 'https' && !isLanHost(uri.host)) {
      throw McpException('Refusing to send a token over plain HTTP');
    }
  }
  final String url;
  final String token;
  final bool allowLanHttp;
  final Duration timeout;
  final http.Client _client;
  int _id = 0;
  static const maxResultChars = 20000;
  Future<Map<String, dynamic>> _rpc(
    String method, [
    Map<String, dynamic> params = const {},
  ]) async {
    final http.Response res;
    try {
      res = await _client
          .post(
            Uri.parse(url.trim()),
            headers: {
              'content-type': 'application/json',
              'accept': 'application/json, text/event-stream',
              if (token.isNotEmpty) 'authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'jsonrpc': '2.0',
              'id': ++_id,
              'method': method,
              'params': params,
            }),
          )
          .timeout(timeout);
    } on TimeoutException {
      throw McpException('MCP server timed out');
    } on http.ClientException catch (e) {
      throw McpException(
        e.message.startsWith('Blocked')
            ? e.message
            : 'Network error reaching MCP server',
      );
    }
    if (res.statusCode >= 400) throw McpException('MCP HTTP ${res.statusCode}');
    var body = res.body.trim();
    if (body.startsWith('event:') || body.contains('\ndata:')) {
      body = body
          .split('\n')
          .where((l) => l.startsWith('data:'))
          .map((l) => l.substring(5).trim())
          .join();
    }
    Object? decoded;
    try {
      decoded = jsonDecode(body);
    } catch (_) {
      throw McpException('MCP server sent an unreadable reply');
    }
    if (decoded is! Map) {
      throw McpException('MCP server sent an unreadable reply');
    }
    if (decoded['error'] != null) throw McpException('MCP error');
    return (decoded['result'] as Map?)?.cast<String, dynamic>() ?? {};
  }

  Future<List<McpTool>> listTools() async {
    await _rpc('initialize', {
      'protocolVersion': '2024-11-05',
      'capabilities': {},
      'clientInfo': {'name': 'jarvinho', 'version': '0.4.0'},
    });
    final result = await _rpc('tools/list');
    final tools = <McpTool>[];
    for (final t in (result['tools'] as List? ?? [])) {
      if (t is! Map) continue;
      final name = '${t['name'] ?? ''}'.trim();
      if (!RegExp(r'^[A-Za-z0-9_.\-]{1,80}$').hasMatch(name)) continue;
      final desc = '${t['description'] ?? ''}';
      tools.add(
        McpTool(
          name,
          description: desc.length > 300 ? desc.substring(0, 300) : desc,
          inputSchema:
              (t['inputSchema'] as Map?)?.cast<String, dynamic>() ?? const {},
        ),
      );
    }
    return tools;
  }

  Future<List<String>> testAndListTools() async => [
    for (final t in await listTools()) t.name,
  ];
  Future<String> callTool(String name, Map<String, dynamic> args) async {
    final result = await _rpc('tools/call', {'name': name, 'arguments': args});
    final text = jsonEncode(result);
    return text.length > maxResultChars
        ? '${text.substring(0, maxResultChars)}…[truncated]'
        : text;
  }
}

/// A preset template people can add with one tap. [url] is prefilled when
/// the service has a public hosted MCP endpoint; the token/API key is
/// always filled by the user and sent only as a Bearer header, never in
/// the URL. [tools] names what the preset is expected to expose, so the
/// screen can show them before the automatic connection test runs.
class McpPreset {
  const McpPreset(this.name, {this.url = '', this.tools = const [], this.apiKeyUrl = ''});
  final String name;
  final String url;
  final List<String> tools;

  /// Where the user creates an API key, when the service needs one.
  final String apiKeyUrl;
  bool get isFirecrawl => name == 'Firecrawl';
}

/// Firecrawl hosted MCP endpoint (documented at firecrawl.dev): the API
/// key goes in the Authorization Bearer header. Without a key, scrape,
/// search and parse work on a rate-limited free tier; crawl and map
/// need a key.
const firecrawlMcpUrl = 'https://mcp.firecrawl.dev/v2/mcp';
const firecrawlApiKeysUrl = 'https://www.firecrawl.dev/app/api-keys';
const firecrawlTools = [
  'firecrawl_scrape',
  'firecrawl_search',
  'firecrawl_crawl',
  'firecrawl_map',
  'firecrawl_parse',
];

/// Arguments for the Firecrawl tools surfaced in the app. Kept pure and
/// small so they are unit-testable without a network or an API key.
Map<String, dynamic> firecrawlScrapeArgs(String url) =>
    {'url': url.trim(), 'formats': ['markdown']};
Map<String, dynamic> firecrawlSearchArgs(String query) =>
    {'query': query.trim(), 'limit': 5};
Map<String, dynamic> firecrawlCrawlArgs(String url) =>
    {'url': url.trim(), 'limit': 10};

/// Preset templates people can add; URL/token filled by the user, except
/// Firecrawl, whose hosted endpoint is prefilled.
const mcpPresets = [
  McpPreset('Firecrawl', url: firecrawlMcpUrl, tools: firecrawlTools, apiKeyUrl: firecrawlApiKeysUrl),
  McpPreset('GitHub'),
  McpPreset('Google'),
  McpPreset('Gmail'),
  McpPreset('WhatsApp'),
  McpPreset('Android'),
];
