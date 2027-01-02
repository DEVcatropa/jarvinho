import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jarvinho/core/llm/llm_provider.dart';
import 'package:jarvinho/core/security.dart';
import 'package:jarvinho/features/mcp/mcp_client.dart';
import 'package:jarvinho/features/mcp/mcp_store.dart';
import 'package:jarvinho/features/mcp/tool_loop.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeProvider implements LlmProvider {
  FakeProvider(this.replies);
  final List<String> replies;
  int i = 0;
  @override
  Future<String> complete(List<ChatMessage> m, {String? system}) async =>
      replies[i < replies.length ? i++ : replies.length - 1];
}

void main() {
  test('plain HTTP MCP address is refused, token never in error', () {
    expect(
      () => McpClient('http://example.com/mcp', token: 'secret'),
      throwsA(predicate((e) => !'$e'.contains('secret'))),
    );
  });
  test('network failure and timeout surface as McpException', () async {
    final failing = MockClient((_) async => throw http.ClientException('boom'));
    expect(
      McpClient('https://example.com/mcp', client: failing).listTools(),
      throwsA(isA<McpException>()),
    );
    final slow = MockClient((_) async {
      await Future<void>.delayed(const Duration(seconds: 2));
      return http.Response('{}', 200);
    });
    expect(
      McpClient(
        'https://example.com/mcp',
        client: slow,
        timeout: const Duration(milliseconds: 50),
      ).listTools(),
      throwsA(isA<McpException>()),
    );
  });
  test('malicious tool names are dropped from tools/list', () async {
    final client = MockClient((req) async {
      final body = jsonDecode(req.body) as Map;
      final result = body['method'] == 'tools/list'
          ? {
              'tools': [
                {'name': 'ok_tool'},
                {'name': 'x"; DROP'},
                {'name': 'a b'},
              ],
            }
          : {};
      return http.Response(
        jsonEncode({'jsonrpc': '2.0', 'id': body['id'], 'result': result}),
        200,
      );
    });
    expect(
      await McpClient(
        'https://example.com/mcp',
        client: client,
      ).testAndListTools(),
      ['ok_tool'],
    );
  });
  test('tool loop: model picks permitted tool, result feeds back', () async {
    const server = McpServer(
      id: 's',
      name: 'GitHub',
      url: 'https://x/mcp',
      tools: [McpTool('search')],
      enabledTools: {'search'},
    );
    final provider = FakeProvider([
      '{"tool":"GitHub.search","arguments":{"q":"jarvinho"}}',
      'Found it.',
    ]);
    final loop = ToolUseLoop(provider, [
      ToolBinding(
        server: server,
        tool: const McpTool('search'),
        call: (args) async => 'result for ${args['q']}',
      ),
    ]);
    final r = await loop.run([const ChatMessage('user', 'search jarvinho')]);
    expect(r.answer, 'Found it.');
    expect(r.calls.single.ok, isTrue);
  });
  test('tool loop: non-permitted tool is never executed', () async {
    const server = McpServer(
      id: 's',
      name: 'GitHub',
      url: 'https://x/mcp',
      tools: [McpTool('delete')],
      enabledTools: {'search'},
    );
    var executed = false;
    final provider = FakeProvider([
      '{"tool":"GitHub.delete","arguments":{}}',
      'Cannot.',
    ]);
    // delete not enabled -> no permitted bindings -> plain answer path
    final loop = ToolUseLoop(provider, [
      ToolBinding(
        server: server,
        tool: const McpTool('delete'),
        call: (args) async {
          executed = true;
          return 'gone';
        },
      ),
    ]);
    await loop.run([const ChatMessage('user', 'delete it')]);
    expect(executed, isFalse);
  });
  test('tool loop: failing tool and iteration budget recover', () async {
    const server = McpServer(
      id: 's',
      name: 'S',
      url: 'https://x/mcp',
      tools: [McpTool('boom')],
      enabledTools: {'boom'},
    );
    final provider = FakeProvider([
      '{"tool":"S.boom","arguments":{}}',
      '{"tool":"S.boom","arguments":{}}',
      'Giving up gracefully.',
    ]);
    final loop = ToolUseLoop(
      provider,
      [
        ToolBinding(
          server: server,
          tool: const McpTool('boom'),
          call: (args) async => throw McpException('down'),
        ),
      ],
      maxIterations: 2,
      allowedOperations: const {Operation.execute},
    );
    final r = await loop.run([const ChatMessage('user', 'try')]);
    expect(r.answer, 'Giving up gracefully.');
    expect(r.calls.every((c) => !c.ok), isTrue);
  });
  test('mcp store round-trips permissions, old format tolerated', () async {
    SharedPreferences.setMockInitialValues({
      'mcpServers': [
        jsonEncode({'name': 'Old', 'url': 'https://x/mcp', 'tools': 'a, b'}),
      ],
    });
    final prefs = await SharedPreferences.getInstance();
    final store = McpStore(prefs);
    expect(store.servers().single.tools.map((t) => t.name), ['a', 'b']);
    await store.save([
      store.servers().single.copyWith(enabledTools: {'a'}),
    ]);
    expect(store.servers().single.enabledTools, {'a'});
    expect(
      jsonEncode(store.servers().single.toJson()).contains('token'),
      isFalse,
    );
  });
}
