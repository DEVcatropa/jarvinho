import 'package:material_ui/material_ui.dart';

import '../../app_controller.dart';
import '../../core/llm/llm_provider.dart';
import '../../l10n/app_localizations.dart';
import '../evaluation/self_evaluation.dart';
import '../memory/memory_store.dart';
import 'orchestrator.dart';

/// Robot team: coordinator plans, specialist executes, verifier checks.
class OrchestratorScreen extends StatefulWidget {
  const OrchestratorScreen({super.key, required this.app});
  final AppController app;

  @override
  State<OrchestratorScreen> createState() => _OrchestratorScreenState();
}

class _OrchestratorScreenState extends State<OrchestratorScreen> {
  final _task = TextEditingController();
  final _budget = TextEditingController();
  String? _budgetAlert;
  bool _busy = false;
  OrchestratedResult? _result;
  String? _error;

  Future<void> _run() async {
    final t = AppLocalizations.of(context);
    final task = _task.text.trim();
    if (task.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _result = null;
      _budgetAlert = null;
    });
    final langName = widget.app.languageName(context);
    final langTag = widget.app.languageTag(context);
    try {
      final providers = await widget.app.providersByKind(
        demoReply: t.demoReply,
      );
      if (providers.isEmpty) throw LlmException(t.noProviderConfigured);
      // Optional per-task token budget (#41): alert at 80%, stop
      // starting new calls once exceeded. Empty = report only.
      final budgetTokens = int.tryParse(_budget.text.trim());
      final orchestrator = AgentOrchestrator(
        providers,
        LearningStats(widget.app.store.prefs),
        dynamicTeam: true,
        failureMemory: FailureMemory(MemoryStore(widget.app.store.prefs)),
        budgetTokens: (budgetTokens != null && budgetTokens > 0)
            ? budgetTokens
            : null,
        onBudgetAlert: (alert) {
          if (mounted) setState(() => _budgetAlert = alert);
        },
      );
      final sw = Stopwatch()..start();
      final result = await orchestrator.run(task, language: langName);
      await SelfEvaluation(widget.app.store.prefs).record(
        EvaluationRecord(
          feature: 'orchestrator',
          verified: result.verified,
          attempts: result.attempts,
          latencyMs: sw.elapsedMilliseconds,
          atMs: DateTime.now().millisecondsSinceEpoch,
          confidence: result.confidence,
        ),
      );
      if (!mounted) return;
      setState(() => _result = result);
      widget.app.voice.speak(
        result.answer,
        langTag,
        rate: widget.app.settings.speechSpeed.rate,
      );
    } on LlmException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _card(String title, IconData icon, String body) => Card(
    child: ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: SelectableText(body),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final r = _result;
    return Scaffold(
      appBar: AppBar(title: Text(t.orchestrator)),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Text(t.orchestratorHint),
          const SizedBox(height: 12),
          TextField(
            controller: _task,
            decoration: InputDecoration(
              hintText: t.orchestratorTask,
              border: const OutlineInputBorder(),
            ),
            minLines: 2,
            maxLines: 5,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _budget,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Optional token budget for this task (alert at 80%)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            icon: const Icon(Icons.smart_toy_outlined),
            label: Text(t.orchestratorRun),
            onPressed: _busy ? null : _run,
          ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.all(12),
              child: LinearProgressIndicator(),
            ),
          if (_budgetAlert != null)
            _card('Budget', Icons.warning_amber, _budgetAlert!),
          if (_error != null)
            _card(t.orchestrator, Icons.error_outline, _error!),
          if (r != null) ...[
            if (r.plan.isNotEmpty)
              _card(
                '${t.roleCoordinator} · ${r.skill.name}',
                Icons.account_tree_outlined,
                r.plan,
              ),
            _card(
              '${t.roleSpecialist} · ${r.providerUsed}',
              Icons.precision_manufacturing_outlined,
              r.answer,
            ),
            _card(
              '${t.roleVerifier} · ${(r.confidence * 100).round()}%',
              Icons.fact_check_outlined,
              [
                if (r.verification.isNotEmpty) r.verification,
                if (r.uncertain) '⚠ ${r.confidenceReasons.join('; ')}',
                for (final c in r.unverifiedClaims) '⚠ $c',
                if (r.requiresApproval) '⚠ ${r.operation.name}',
              ].join('\n'),
            ),
            _card(
              'Cost report',
              Icons.receipt_long_outlined,
              r.costReport.describe(),
            ),
          ],
        ],
      ),
    );
  }
}
