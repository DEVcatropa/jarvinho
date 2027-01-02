import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../app_controller.dart';
import '../../l10n/app_localizations.dart';
import 'mcp_client.dart';
import 'firecrawl_research.dart';
import '../memory/memory_store.dart';
import '../../core/llm/llm_provider.dart';

class McpScreen extends StatefulWidget {
  const McpScreen({super.key, required this.app, this.initialPreset});
  final AppController app;

  /// Preset preselected on open, e.g. 'Firecrawl' from the voice command
  /// "conecta o Firecrawl".
  final String? initialPreset;
  @override State<McpScreen> createState() => _State();
}
class _State extends State<McpScreen> {
  final _name = TextEditingController(), _url = TextEditingController(), _token = TextEditingController();
  final _tryInput = TextEditingController();
  final _domains = TextEditingController();
  List<Map<String, String>> _servers = [];
  McpPreset? _preset;
  String? _status; bool _busy = false;
  @override void initState() {
    super.initState();
    for (final p in mcpPresets) {
      if (p.name == widget.initialPreset) _applyPreset(p);
    }
    _load();
  }
  void _applyPreset(McpPreset p) {
    _preset = p;
    _name.text = p.name;
    if (p.url.isNotEmpty) _url.text = p.url;
  }
  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList('mcpServers') ?? [];
    setState(() => _servers = [for (final r in raw) (jsonDecode(r) as Map).cast<String, String>()]);
  }
  Future<void> _addAndTest() async {
    final t = AppLocalizations.of(context);
    setState(() { _busy = true; _status = null; });
    if (_token.text.trim().isNotEmpty && !_url.text.trim().startsWith('https://')) {
      // Never send a token/API key over plain HTTP.
      setState(() { _busy = false; _status = t.mcpFailed; });
      return;
    }
    try {
      final tools = await McpClient(_url.text.trim(), token: _token.text.trim(),
          client: const [firecrawlMcpUrl, malwarebytesMcpUrl, privacyHawkMcpUrl].contains(_url.text.trim()) ? widget.app.client : null)
          .testAndListTools();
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
  /// Runs one Firecrawl tool (scrape/search/crawl) with the address or
  /// question typed in the try box, using the API key above if given.
  Future<void> _tryFirecrawl(String tool, Map<String, dynamic> args) async {
    final t = AppLocalizations.of(context);
    setState(() { _busy = true; _status = null; });
    try {
      final result = await McpClient(firecrawlMcpUrl, token: _token.text.trim(), client: widget.app.client)
          .callTool(tool, args);
      if (!mounted) return;
      setState(() => _status = result.length > 2000 ? '${result.substring(0, 2000)}…' : result);
    } catch (e) {
      if (mounted) setState(() => _status = '${t.mcpFailed} $e');
    } finally { if (mounted) setState(() => _busy = false); }
  }
  /// Smart research: Firecrawl search (docs/GitHub/API aware), answer
  /// from the configured AI citing sources, useful result saved to
  /// local memory. Bounded by a daily call cap and optional allowed
  /// domains; the API key is only ever a Bearer header to Firecrawl.
  Future<void> _research() async {
    final t = AppLocalizations.of(context);
    final question = _tryInput.text.trim();
    if (question.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final limiter = CallLimiter(
        day: prefs.getString('firecrawlCallsDay') ?? '',
        count: prefs.getInt('firecrawlCallsCount') ?? 0);
    if (!limiter.tryConsume(DateTime.now())) {
      setState(() => _status = t.firecrawlLimitReached);
      return;
    }
    await prefs.setString('firecrawlCallsDay', limiter.day);
    await prefs.setInt('firecrawlCallsCount', limiter.count);
    setState(() { _busy = true; _status = null; });
    try {
      final raw = await McpClient(firecrawlMcpUrl, token: _token.text.trim(),
              client: widget.app.client)
          .callTool('firecrawl_search', firecrawlSearchArgs(smartResearchQuery(question)));
      final sources = parseResearchSources(raw,
          allowedDomains: parseAllowedDomains(_domains.text));
      if (sources.isEmpty) {
        if (mounted) setState(() => _status = redactSecrets(raw));
        return;
      }
      final provider = await widget.app.provider(demoReply: t.demoReply);
      final answer = provider == null
          ? ''
          : await provider.complete(
              [ChatMessage('user', buildResearchPrompt(question, sources))]);
      await MemoryStore(prefs).add(researchMemoryNote(question, answer, sources));
      if (!mounted) return;
      setState(() => _status =
          '${redactSecrets(answer)}\n\n${t.firecrawlSources}\n${formatSources(sources)}\n\n${t.firecrawlSavedMemory}');
    } catch (e) {
      if (mounted) setState(() => _status = '${t.mcpFailed} $e');
    } finally { if (mounted) setState(() => _busy = false); }
  }
  @override Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final firecrawl = _preset?.isFirecrawl ?? false;
    return Scaffold(appBar: AppBar(title: Text(t.mcpTitle)), body: ListView(
      padding: const EdgeInsets.all(16), children: [
        Text(t.mcpIntro), const SizedBox(height: 8),
        Wrap(spacing: 8, children: [for (final p in mcpPresets)
          ActionChip(label: Text(p.name),
              onPressed: () => setState(() => _applyPreset(p)))]),
        if (_preset != null && !firecrawl) ...[
          const SizedBox(height: 8),
          Text(_preset!.isMalwarebytes ? t.malwarebytesHelp
              : _preset!.isPrivacyHawk ? t.privacyHawkHelp
              : _preset!.isDaybreak ? t.daybreakHelp : ''),
          if (_preset!.tools.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 4, children: [for (final tool in _preset!.tools)
              Chip(label: Text(tool))]),
          ],
        ],
        if (firecrawl) ...[
          const SizedBox(height: 8),
          Text(t.firecrawlHelp),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 4, children: [for (final tool in firecrawlTools)
            Chip(label: Text(tool.replaceFirst('firecrawl_', '')))]),
        ],
        TextField(controller: _name, decoration: InputDecoration(labelText: t.mcpName)),
        TextField(controller: _url, decoration: const InputDecoration(labelText: 'URL https://…/mcp')),
        TextField(controller: _token, obscureText: true,
            decoration: InputDecoration(labelText: firecrawl ? t.firecrawlApiKey : 'Token')),
        const SizedBox(height: 8),
        FilledButton(onPressed: _busy ? null : _addAndTest, child: Text(t.mcpAddTest)),
        if (firecrawl) ...[
          const SizedBox(height: 16),
          TextField(controller: _tryInput,
              decoration: InputDecoration(labelText: t.firecrawlTryInput)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            OutlinedButton(onPressed: _busy ? null
                : () => _tryFirecrawl('firecrawl_scrape', firecrawlScrapeArgs(_tryInput.text)),
                child: const Text('Scrape')),
            OutlinedButton(onPressed: _busy ? null
                : () => _tryFirecrawl('firecrawl_search', firecrawlSearchArgs(_tryInput.text)),
                child: const Text('Search')),
            OutlinedButton(onPressed: _busy ? null
                : () => _tryFirecrawl('firecrawl_crawl', firecrawlCrawlArgs(_tryInput.text)),
                child: const Text('Crawl')),
          ]),
          const SizedBox(height: 8),
          TextField(controller: _domains,
              decoration: InputDecoration(labelText: t.firecrawlDomains)),
          const SizedBox(height: 8),
          FilledButton(onPressed: _busy ? null : _research,
              child: Text(t.firecrawlResearch)),
        ],
        if (_status != null) Padding(padding: const EdgeInsets.only(top: 12),
            child: SelectableText(_status!)),
        const Divider(height: 32),
        for (final s in _servers) ListTile(
          leading: const Icon(Icons.extension_outlined), title: Text(s['name'] ?? ''),
          subtitle: Text('${s['url']}\n${s['tools'] ?? ''}')),
      ]));
  }
}
