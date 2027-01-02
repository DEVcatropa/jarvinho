import 'dart:convert';
import 'package:http/http.dart' as http;

/// Minimal MCP client over HTTP JSON-RPC (initialize, tools/list, tools/call).
/// stdio MCP servers cannot run on a phone; HTTP MCP only.
class McpClient {
  McpClient(this.url, {this.token = '', http.Client? client}) : _client = client ?? http.Client();
  final String url; final String token; final http.Client _client;
  int _id = 0;
  Future<Map<String, dynamic>> _rpc(String method, [Map<String, dynamic> params = const {}]) async {
    final res = await _client.post(Uri.parse(url),
      headers: {'content-type': 'application/json', 'accept': 'application/json, text/event-stream',
        if (token.isNotEmpty) 'authorization': 'Bearer $token'},
      body: jsonEncode({'jsonrpc': '2.0', 'id': ++_id, 'method': method, 'params': params}));
    if (res.statusCode >= 400) throw Exception('MCP HTTP ${res.statusCode}');
    var body = res.body.trim();
    if (body.startsWith('event:') || body.contains('\ndata:')) {
      body = body.split('\n').where((l) => l.startsWith('data:')).map((l) => l.substring(5).trim()).join();
    }
    final decoded = jsonDecode(body) as Map<String, dynamic>;
    if (decoded['error'] != null) throw Exception('MCP error: ${decoded['error']}');
    return (decoded['result'] as Map?)?.cast<String, dynamic>() ?? {};
  }
  Future<List<String>> testAndListTools() async {
    await _rpc('initialize', {'protocolVersion': '2024-11-05', 'capabilities': {},
      'clientInfo': {'name': 'jarvinho', 'version': '0.4.0'}});
    final result = await _rpc('tools/list');
    return [for (final t in (result['tools'] as List? ?? [])) '${(t as Map)['name']}'];
  }
  Future<String> callTool(String name, Map<String, dynamic> args) async {
    final result = await _rpc('tools/call', {'name': name, 'arguments': args});
    return jsonEncode(result);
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
  bool get isMalwarebytes => name == 'Malwarebytes';
  bool get isPrivacyHawk => name == 'PrivacyHawk';
  bool get isDaybreak => name == 'Daybreak';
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

/// Malwarebytes Scam Guard hosted MCP endpoint: public, no account and
/// no API key. It checks links, emails, phone numbers and domains
/// against Malwarebytes threat intelligence. It is NOT device
/// protection: nothing scans or cleans the phone.
const malwarebytesMcpUrl = 'https://scamguard.malwarebytes.com/claude/mcp';
const malwarebytesTools = [
  'reputation-check_link',
  'reputation-check_email',
  'reputation-check_phone',
  'reputation-scan_all',
  'reputation-whois',
  'reputation-report',
];

/// PrivacyHawk hosted MCP endpoint: public address, but it needs a
/// PrivacyHawk account and OAuth sign-in (Google or Apple, the same
/// method used to create the account). Jarvinho has no OAuth window
/// yet, so the automatic test only lists tools after the user pastes
/// an OAuth access token; without one the server answers 401.
const privacyHawkMcpUrl = 'https://ai.privacyhawk.com/mcp';

/// Daybreak is OpenAI's cyber-defense program/plugin for Codex. Its
/// MCP server runs locally over stdio on a computer and there is no
/// public HTTP endpoint, so this preset is a template: the user fills
/// the address of their own HTTP bridge to it, plus its token.
const daybreakTools = <String>[];

/// Preset templates people can add; URL/token filled by the user, except
/// Firecrawl, Malwarebytes and PrivacyHawk, whose hosted endpoints are
/// prefilled. Daybreak has no public endpoint (local stdio only).
const mcpPresets = [
  McpPreset('Firecrawl', url: firecrawlMcpUrl, tools: firecrawlTools, apiKeyUrl: firecrawlApiKeysUrl),
  McpPreset('Malwarebytes', url: malwarebytesMcpUrl, tools: malwarebytesTools),
  McpPreset('PrivacyHawk', url: privacyHawkMcpUrl),
  McpPreset('Daybreak', tools: daybreakTools),
  McpPreset('GitHub'),
  McpPreset('Google'),
  McpPreset('Gmail'),
  McpPreset('WhatsApp'),
  McpPreset('Android'),
  // Codex Security runs as a local stdio MCP server (`codex-security --mcp`,
  // npm `@openai/codex-security`); no public HTTP endpoint, stdio cannot run
  // on a phone. Template: point it at your own HTTP MCP bridge exposing
  // Codex Security, URL + token filled by the user. See docs/CODEX_SECURITY.md.
  McpPreset(codexSecurityPreset),
];

const codexSecurityPreset = 'Codex Security';
