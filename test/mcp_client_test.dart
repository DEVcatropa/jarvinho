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
}
