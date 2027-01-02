import 'dart:async';

import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';

import '../../app_controller.dart';
import '../../core/storage/settings_store.dart';
import '../../l10n/app_localizations.dart';
import 'compare_service.dart';

/// Asks one question to every AI the user has set up and shows the answers
/// side by side (stacked on a narrow screen). Pops with the picked answer,
/// or null when the user just goes back.
class CompareScreen extends StatefulWidget {
  const CompareScreen({super.key, required this.app, this.initialQuestion = '', this.loadEntries});

  final AppController app;
  final String initialQuestion;

  /// Test seam: where the entries come from. Defaults to the AIs set up in
  /// Settings, through [AppController.configuredProviders].
  final Future<List<CompareEntry>> Function(AppLocalizations t)? loadEntries;

  @override
  State<CompareScreen> createState() => _CompareScreenState();
}

class _CompareScreenState extends State<CompareScreen> {
  late final _question = TextEditingController(text: widget.initialQuestion);
  List<CompareEntry>? _entries;
  bool _loadFailed = false;
  bool _running = false;
  String _askedQuestion = '';
  final _outcomes = <CompareEntry, CompareOutcome>{};
  StreamSubscription<CompareOutcome>? _run;
  int _copyRequest = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _run?.cancel();
    _question.dispose();
    super.dispose();
  }

  String _nameFor(ProviderKind kind, AppLocalizations t) => switch (kind) {
    ProviderKind.demo => t.providerDemo,
    ProviderKind.deepseek => 'DeepSeek',
    ProviderKind.anthropic => 'Anthropic (Claude)',
    ProviderKind.openai => 'OpenAI',
    ProviderKind.gemini => 'Google Gemini',
    ProviderKind.compatible => t.providerCompatible,
    ProviderKind.ollama => 'Ollama',
  };

  Future<void> _load() async {
    final t = AppLocalizations.of(context);
    try {
      final entries =
          await (widget.loadEntries?.call(t) ??
              widget.app
                  .configuredProviders(demoReply: t.demoReply)
                  .then(
                    (configured) => [
                      for (final c in configured)
                        CompareEntry(name: _nameFor(c.kind, t), model: c.model, provider: c.provider),
                    ],
                  ));
      if (mounted) setState(() => _entries = entries);
    } catch (_) {
      if (mounted) {
        setState(() {
          _entries = const [];
          _loadFailed = true;
        });
      }
    }
  }

  void _ask() {
    final entries = _entries;
    final question = _question.text.trim();
    if (entries == null || entries.isEmpty || question.isEmpty || _running) return;
    final system = widget.app.systemPrompt(context);
    setState(() {
      _running = true;
      _askedQuestion = question;
      _outcomes.clear();
    });
    _run?.cancel();
    _run = compareAnswers(entries, question, system: system).listen(
      (outcome) {
        if (mounted) setState(() => _outcomes[outcome.entry] = outcome);
      },
      onDone: () {
        if (mounted) setState(() => _running = false);
      },
    );
  }

  Future<void> _copyAnswer(String answer) async {
    final t = AppLocalizations.of(context);
    final request = ++_copyRequest;
    String message;
    try {
      await Clipboard.setData(ClipboardData(text: answer));
      message = t.answerCopied;
    } on Exception {
      message = t.copyAnswerFailed;
    }
    if (!mounted || request != _copyRequest) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message), duration: const Duration(seconds: 2)));
  }

  Widget _card(CompareEntry entry, AppLocalizations t) {
    final outcome = _outcomes[entry];
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(entry.name, style: Theme.of(context).textTheme.titleMedium)),
                if (_running && outcome == null)
                  Semantics(
                    label: t.thinking,
                    child: const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
              ],
            ),
            if (entry.model.isNotEmpty && entry.model != 'demo')
              Text(entry.model, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 12),
            if (outcome == null && _running)
              Text(t.thinking, style: const TextStyle(fontStyle: FontStyle.italic))
            else if (outcome?.answer != null) ...[
              SelectableText(outcome!.answer!),
              const SizedBox(height: 8),
              Row(
                children: [
                  IconButton(
                    tooltip: t.copyAnswer,
                    icon: const Icon(Icons.copy_outlined, size: 18),
                    onPressed: () => _copyAnswer(outcome.answer!),
                  ),
                  TextButton.icon(
                    onPressed: () =>
                        Navigator.pop(context, (question: _askedQuestion, answer: outcome.answer!)),
                    icon: const Icon(Icons.check, size: 18),
                    label: Text(t.compareUseAnswer),
                  ),
                ],
              ),
            ] else if (outcome != null)
              SelectableText(
                outcome.error == null || outcome.error!.isEmpty
                    ? t.compareFailed
                    : t.errorMessage(outcome.error!),
                style: TextStyle(color: scheme.error),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final entries = _entries;
    return Scaffold(
      appBar: AppBar(title: Text(t.compareModels)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(t.compareHint),
          const SizedBox(height: 12),
          TextField(
            controller: _question,
            minLines: 1,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: t.compareQuestion,
              hintText: t.chatHint,
              border: const OutlineInputBorder(),
            ),
            onSubmitted: (_) => _ask(),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: _running || entries == null || entries.isEmpty ? null : _ask,
              icon: const Icon(Icons.compare_arrows),
              label: Text(t.compareAsk),
            ),
          ),
          const SizedBox(height: 16),
          if (entries == null)
            Center(
              child: Semantics(label: t.thinking, child: const CircularProgressIndicator()),
            )
          else if (entries.isEmpty)
            Text(_loadFailed ? t.compareFailed : t.noProviderConfigured)
          else ...[
            if (entries.length == 1) ...[Text(t.compareOnlyOne), const SizedBox(height: 12)],
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 760 ? 2 : 1;
                final width = (constraints.maxWidth - (columns - 1) * 12) / columns;
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final entry in entries) SizedBox(width: width, child: _card(entry, t)),
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}
