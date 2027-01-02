import 'package:material_ui/material_ui.dart';
import '../../app_controller.dart';
import '../../core/llm/deepseek_provider.dart';
import '../../core/llm/llm_provider.dart';
import '../../core/storage/settings_store.dart';
import '../../l10n/app_localizations.dart';

/// Guided AI setup: demo instantly, Ollama detection, or paste a cloud key once.
class ProviderSetupScreen extends StatefulWidget {
  const ProviderSetupScreen({super.key, required this.app});
  final AppController app;
  @override State<ProviderSetupScreen> createState() => _State();
}
class _State extends State<ProviderSetupScreen> {
  final _key = TextEditingController();
  // DeepSeek first: low-cost with free signup credits, easiest start.
  ProviderKind _kind = ProviderKind.deepseek;
  String? _status; bool _busy = false;
  Secret get _secret => switch (_kind) {
    ProviderKind.deepseek => Secret.deepseekKey,
    ProviderKind.anthropic => Secret.anthropicKey,
    ProviderKind.openai => Secret.openaiKey,
    _ => Secret.geminiKey,
  };
  Future<void> _save(ProviderKind kind) async {
    final t = AppLocalizations.of(context);
    setState(() { _busy = true; _status = null; });
    try {
      if (kind != ProviderKind.demo && kind != ProviderKind.ollama) {
        if (_key.text.trim().isEmpty) throw Exception(t.setupPasteKey);
        await widget.app.store.writeSecret(_secret, _key.text.trim());
      }
      await widget.app.saveSettings(widget.app.settings.copyWith(
        provider: kind, model: AppSettings.defaultModelFor(kind),
        allowLanHttp: kind == ProviderKind.ollama ? true : widget.app.settings.allowLanHttp));
      final provider = await widget.app.provider(demoReply: t.demoReply);
      if (provider == null) throw Exception(t.setupFailed);
      await provider.complete(const [ChatMessage('user', 'ping')], system: 'Reply with OK only.');
      if (!mounted) return;
      setState(() => _status = t.setupDone);
      widget.app.voice.speak(t.setupDone, widget.app.languageTag(context),
          rate: widget.app.settings.speechSpeed.rate);
    } catch (e) {
      if (mounted) setState(() => _status = '${t.setupFailed} $e');
    } finally { if (mounted) setState(() => _busy = false); }
  }
  @override Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(appBar: AppBar(title: Text(t.setupTitle)), body: ListView(
      padding: const EdgeInsets.all(16), children: [
        Text(t.setupIntro), const SizedBox(height: 16),
        FilledButton(onPressed: _busy ? null : () => _save(ProviderKind.demo), child: Text(t.setupDemo)),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: _busy ? null : () => _save(ProviderKind.ollama), child: Text(t.setupOllama)),
        const Divider(height: 32), Text(t.setupCloud),
        Wrap(spacing: 8, children: [
          for (final k in [ProviderKind.deepseek, ProviderKind.gemini, ProviderKind.anthropic, ProviderKind.openai])
            ChoiceChip(label: Text(k.name), selected: _kind == k,
                onSelected: (_) => setState(() => _kind = k)),
        ]),
        if (_kind == ProviderKind.deepseek) ...[
          const SizedBox(height: 8), Text(t.setupDeepSeek),
          const SelectableText(DeepSeekProvider.signupUrl),
        ],
        TextField(controller: _key, obscureText: true,
            decoration: InputDecoration(labelText: t.setupPasteKey)),
        const SizedBox(height: 8),
        FilledButton(onPressed: _busy ? null : () => _save(_kind), child: Text(t.setupSaveTest)),
        if (_status != null) Padding(padding: const EdgeInsets.only(top: 16), child: Text(_status!)),
      ]));
  }
}
