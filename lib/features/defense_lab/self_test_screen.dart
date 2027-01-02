import 'package:material_ui/material_ui.dart';
import '../../app_controller.dart';
import '../../core/security/site_check.dart';
import '../../l10n/app_localizations.dart';

/// Authorized self-test of YOUR OWN system: ownership gate, then safe
/// passive checks only (public headers via Mozilla Observatory) plus an
/// OWASP checklist with plain-language fixes. No exploitation, ever.
class SelfTestScreen extends StatefulWidget {
  const SelfTestScreen({super.key, required this.app});
  final AppController app;
  @override State<SelfTestScreen> createState() => _State();
}
class _State extends State<SelfTestScreen> {
  final _domain = TextEditingController();
  bool _own = false, _busy = false;
  String? _report;
  Future<void> _run() async {
    final t = AppLocalizations.of(context);
    final host = publicHost(_domain.text);
    if (host == null || !_own) { setState(() => _report = t.selfTestGate); return; }
    setState(() { _busy = true; _report = null; });
    try {
      final check = await checkSite(host, widget.app.client);
      final lines = [
        '$host: ${check.grade} (${check.passed}/${check.total})',
        for (final e in check.weakPoints.entries) '✗ ${e.key}: ${e.value}',
        if (check.weakPoints.isEmpty) '✓ ${t.selfTestHeadersOk}',
        '', t.selfTestChecklist,
      ];
      if (!mounted) return;
      setState(() => _report = lines.join('\n'));
      widget.app.voice.speak(lines.first, widget.app.languageTag(context),
          rate: widget.app.settings.speechSpeed.rate);
    } catch (e) {
      if (mounted) setState(() => _report = '${t.selfTestFailed} $e');
    } finally { if (mounted) setState(() => _busy = false); }
  }
  @override Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(appBar: AppBar(title: Text(t.selfTestTitle)), body: ListView(
      padding: const EdgeInsets.all(16), children: [
        Text(t.selfTestIntro),
        TextField(controller: _domain, decoration: InputDecoration(labelText: t.selfTestDomain)),
        CheckboxListTile(value: _own, onChanged: (v) => setState(() => _own = v ?? false),
            title: Text(t.selfTestOwn)),
        FilledButton(onPressed: _busy || !_own ? null : _run, child: Text(t.selfTestRun)),
        if (_report != null) Padding(padding: const EdgeInsets.only(top: 16),
            child: SelectableText(_report!)),
      ]));
  }
}
