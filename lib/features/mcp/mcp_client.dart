import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/net/host_allowlist.dart';
import '../update/update_check.dart' show jarvinhoVersion;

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
  }) : _client = client ??
            AllowlistClient(() => [url], () => allowLanHttp) {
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
    final requestId = ++_id;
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
              'id': requestId,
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
    // Plain JSON or SSE: pick the message answering this request id;
    // notifications and other responses are ignored (audit 2027-01-02).
    final candidates = <String>[res.body.trim()];
    if (res.body.contains('data:')) {
      candidates.addAll(
        res.body
            .split('\n')
            .where((l) => l.startsWith('data:'))
            .map((l) => l.substring(5).trim()),
      );
    }
    Map? decoded;
    for (final candidate in candidates) {
      try {
        final j = jsonDecode(candidate);
        if (j is Map && (j['id'] == requestId || j['id'] == null)) {
          decoded = j;
          if (j['id'] == requestId) break;
        }
      } catch (_) {}
    }
    if (decoded == null) {
      throw McpException('MCP server sent an unreadable reply');
    }
    if (decoded['error'] != null) throw McpException('MCP error');
    final result = decoded['result'];
    if (result == null) return {};
    if (result is! Map) {
      throw McpException('MCP server sent an unreadable reply');
    }
    return result.cast<String, dynamic>();
  }

  Future<List<McpTool>> listTools() async {
    await _rpc('initialize', {
      'protocolVersion': '2024-11-05',
      'capabilities': {},
      'clientInfo': {'name': 'jarvinho', 'version': jarvinhoVersion},
    });
    final result = await _rpc('tools/list');
    final tools = <McpTool>[];
    for (final t in (result['tools'] as List? ?? []).take(100)) {
      if (t is! Map) continue;
      final name = '${t['name'] ?? ''}'.trim();
      if (!RegExp(r'^[A-Za-z0-9_.\-]{1,80}$').hasMatch(name)) continue;
      final desc = '${t['description'] ?? ''}'.replaceAll(
        RegExp(r'[\x00-\x1f\x7f]+'),
        ' ',
      );
      final schema =
          (t['inputSchema'] as Map?)?.cast<String, dynamic>() ?? const {};
      tools.add(
        McpTool(
          name,
          description: desc.length > 300 ? desc.substring(0, 300) : desc,
          inputSchema: jsonEncode(schema).length > 4000 ? const {} : schema,
        ),
      );
    }
    return tools;
  }

  Future<List<String>> testAndListTools() async => [
    for (final t in await listTools()) t.name,
  ];
  void close() => _client.close();

  Future<String> callTool(String name, Map<String, dynamic> args) async {
    final result = await _rpc('tools/call', {'name': name, 'arguments': args});
    if (result['isError'] == true) {
      throw McpException('Tool reported an error');
    }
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
  const McpPreset(
    this.name, {
    this.url = '',
    this.tools = const [],
    this.apiKeyUrl = '',
  });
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
Map<String, dynamic> firecrawlScrapeArgs(String url) => {
  'url': url.trim(),
  'formats': ['markdown'],
};
Map<String, dynamic> firecrawlSearchArgs(String query) => {
  'query': query.trim(),
  'limit': 5,
};
Map<String, dynamic> firecrawlCrawlArgs(String url) => {
  'url': url.trim(),
  'limit': 10,
};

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
