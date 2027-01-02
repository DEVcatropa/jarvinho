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

/// Preset templates people can add; URL/token filled by the user.
/// Codex Security runs as a local stdio MCP server (`codex-security --mcp`,
/// npm `@openai/codex-security`); there is no public HTTP endpoint, and stdio
/// cannot run on a phone. The preset is a template: point it at your own
/// HTTP MCP bridge exposing Codex Security, URL + token filled by the user.
/// See docs/CODEX_SECURITY.md.
const codexSecurityPreset = 'Codex Security';
const mcpPresets = ['GitHub', 'Google', 'Gmail', 'WhatsApp', 'Android', codexSecurityPreset];
