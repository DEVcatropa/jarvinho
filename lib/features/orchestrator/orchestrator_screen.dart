import 'package:material_ui/material_ui.dart';

import '../../app_controller.dart';
import '../../core/llm/llm_provider.dart';
import '../../l10n/app_localizations.dart';
import '../evaluation/self_evaluation.dart';
import '../tasks/task_phase_banner.dart';
import '../tasks/task_ui_state.dart';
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
  final _uiState = TaskUiStateMachine();
  OrchestratedResult? _result;
  String? _error;

  bool get _pt => Localizations.localeOf(context).languageCode == 'pt';
  String _s(String en, String pt) => _pt ? pt : en;

  /// Pre-call authorization (#41): shown BEFORE an over-budget call
  /// starts, with the projection. Unknown pricing is said out loud.
  Future<bool> _authorizeOverBudget(CostProjection projection) async {
    if (!mounted) return false;
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text(
          _s('Cost budget would be exceeded', 'Orçamento seria excedido'),
        ),
        content: SingleChildScrollView(
          child: Text(
            '${projection.describe()}\n\n'
            '${_s('Start this call anyway?', 'Iniciar esta chamada mesmo assim?')}',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_s('Stop', 'Parar')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(_s('Continue', 'Continuar')),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> _run() async {
    final t = AppLocalizations.of(context);
    final task = _task.text.trim();
    if (task.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _result = null;
      _budgetAlert = null;
      _uiState.reset();
      _uiState.transition(TaskUiPhase.planning);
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
        budgetTokens: (budgetTokens != null && budgetTokens > 0)
            ? budgetTokens
            : null,
        onBudgetAlert: (alert) {
          if (mounted) setState(() => _budgetAlert = alert);
        },
        authorizeOverBudget: _authorizeOverBudget,
      );
      final sw = Stopwatch()..start();
      final result = await orchestrator.run(
        task,
        language: langName,
        onPhase: (phase) {
          if (mounted) {
            setState(() {
              // completed needs evidence; the verifier verdict is it.
              _uiState.transition(
                phase,
                evidence: phase == TaskUiPhase.completed
                    ? 'verifier approved'
                    : null,
              );
            });
          }
        },
      );
      await SelfEvaluation(widget.app.store.prefs).record(
        EvaluationRecord(
          feature: 'orchestrator',
          verified: result.verified,
          attempts: result.attempts,
          latencyMs: sw.elapsedMilliseconds,
          atMs: DateTime.now().millisecondsSinceEpoch,
          claimedComplete: result.claimedComplete,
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
      if (mounted) {
        setState(() {
          _error = e.message;
          _uiState.transition(TaskUiPhase.failed);
        });
      }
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
          if (_busy || _uiState.phase.isTerminal) ...[
            const SizedBox(height: 12),
            TaskPhaseBanner(
              phase: _uiState.phase,
              detail: r?.costReport.describe(),
            ),
          ],
          if (_budgetAlert != null)
            _card('Budget', Icons.warning_amber, _budgetAlert!),
          if (_error != null)
            _card(t.orchestrator, Icons.error_outline, _error!),
          if (r != null) ...[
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
              '${t.roleVerifier} · ${r.verifierProvider}',
              Icons.fact_check_outlined,
              '${r.verification}\n'
                  'Confidence: ${(r.confidence * 100).round()}%'
                  '${r.uncertaintyDeclared ? ' — uncertainty declared: not enough evidence' : ''}'
                  '${r.selfVerified ? '\nSelf-verified (only one provider)' : ''}'
                  '${r.contradictions.isEmpty ? '' : '\nContradictions: ${r.contradictions.join('; ')}'}'
                  '${r.unsupportedClaims.isEmpty ? '' : '\nUnverified claims: ${r.unsupportedClaims.length}'}'
                  '${r.replansUsed == 0 ? '' : '\nReplans: ${r.replansUsed}'}',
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
