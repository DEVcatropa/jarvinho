import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../app_controller.dart';
import '../../l10n/app_localizations.dart';
import 'mcp_client.dart';

class McpScreen extends StatefulWidget {
  const McpScreen({super.key, required this.app});
  final AppController app;
  @override State<McpScreen> createState() => _State();
}
class _State extends State<McpScreen> {
  final _name = TextEditingController(), _url = TextEditingController(), _token = TextEditingController();
  List<Map<String, String>> _servers = [];
  String? _status; bool _busy = false;
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList('mcpServers') ?? [];
    setState(() => _servers = [for (final r in raw) (jsonDecode(r) as Map).cast<String, String>()]);
  }
  Future<void> _addAndTest() async {
    final t = AppLocalizations.of(context);
    setState(() { _busy = true; _status = null; });
    try {
      final tools = await McpClient(_url.text.trim(), token: _token.text.trim()).testAndListTools();
      final server = {'name': _name.text.trim().isEmpty ? 'MCP' : _name.text.trim(),
        'url': _url.text.trim(), 'tools': tools.join(', ')};
      _servers = [..._servers, server];
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('mcpServers', [for (final s in _servers) jsonEncode(s)]);
      if (!mounted) return;
      setState(() => _status = '${t.mcpOk} ${tools.join(', ')}');
      widget.app.voice.speak(t.mcpOk, widget.app.languageTag(context),
          rate: widget.app.settings.speechSpeed.rate);
    } catch (e) {
      if (mounted) setState(() => _status = '${t.mcpFailed} $e');
    } finally { if (mounted) setState(() => _busy = false); }
  }
  @override Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(appBar: AppBar(title: Text(t.mcpTitle)), body: ListView(
      padding: const EdgeInsets.all(16), children: [
        Text(t.mcpIntro), const SizedBox(height: 8),
        Wrap(spacing: 8, children: [for (final p in mcpPresets)
          ActionChip(label: Text(p), onPressed: () => setState(() => _name.text = p))]),
        TextField(controller: _name, decoration: InputDecoration(labelText: t.mcpName)),
        TextField(controller: _url, decoration: const InputDecoration(labelText: 'URL https://…/mcp')),
        TextField(controller: _token, obscureText: true, decoration: const InputDecoration(labelText: 'Token')),
        const SizedBox(height: 8),
        FilledButton(onPressed: _busy ? null : _addAndTest, child: Text(t.mcpAddTest)),
        if (_status != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_status!)),
        const Divider(height: 32),
        for (final s in _servers) ListTile(
          leading: const Icon(Icons.extension_outlined), title: Text(s['name'] ?? ''),
          subtitle: Text('${s['url']}\n${s['tools'] ?? ''}')),
      ]));
  }
}
