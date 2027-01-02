import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'mcp_client.dart';

/// A saved MCP server. The token never lives here: it is in secure storage,
/// keyed by [id]. [enabledTools] is the per-tool permission list; a tool the
/// user did not enable can never be called by the model.
class McpServer {
  const McpServer({
    required this.id,
    required this.name,
    required this.url,
    this.tools = const [],
    this.enabledTools = const {},
  });
  final String id;
  final String name;
  final String url;
  final List<McpTool> tools;
  final Set<String> enabledTools;
  McpServer copyWith({Set<String>? enabledTools, List<McpTool>? tools}) =>
      McpServer(
        id: id,
        name: name,
        url: url,
        tools: tools ?? this.tools,
        enabledTools: enabledTools ?? this.enabledTools,
      );
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'url': url,
    'tools': [
      for (final t in tools) {'name': t.name, 'description': t.description},
    ],
    'enabledTools': enabledTools.toList(),
  };
  static McpServer fromJson(Map<String, dynamic> j) {
    // Tolerates the old format: {'name','url','tools': 'a, b'}.
    final rawTools = j['tools'];
    final tools = rawTools is List
        ? [
            for (final t in rawTools)
              if (t is Map)
                McpTool(
                  '${t['name']}',
                  description: '${t['description'] ?? ''}',
                ),
          ]
        : [
            for (final n in '${rawTools ?? ''}'.split(','))
              if (n.trim().isNotEmpty) McpTool(n.trim()),
          ];
    return McpServer(
      id: '${j['id'] ?? j['url']}',
      name: '${j['name'] ?? 'MCP'}',
      url: '${j['url'] ?? ''}',
      tools: tools,
      enabledTools: {for (final e in (j['enabledTools'] as List? ?? [])) '$e'},
    );
  }
}

class McpStore {
  McpStore(this._prefs, [FlutterSecureStorage? secure])
    : _secure = secure ?? const FlutterSecureStorage();
  final SharedPreferences _prefs;
  final FlutterSecureStorage _secure;
  static const _key = 'mcpServers';
  List<McpServer> servers() => [
    for (final r in _prefs.getStringList(_key) ?? [])
      McpServer.fromJson((jsonDecode(r) as Map).cast<String, dynamic>()),
  ];
  Future<void> save(List<McpServer> servers) => _prefs.setStringList(_key, [
    for (final s in servers) jsonEncode(s.toJson()),
  ]);
  Future<String> tokenFor(String serverId) async =>
      await _secure.read(key: 'mcp:$serverId') ?? '';
  Future<void> saveToken(String serverId, String token) => token.isEmpty
      ? _secure.delete(key: 'mcp:$serverId')
      : _secure.write(key: 'mcp:$serverId', value: token);
  Future<void> remove(McpServer server) async {
    await save(servers().where((s) => s.id != server.id).toList());
    await saveToken(server.id, '');
  }
}
