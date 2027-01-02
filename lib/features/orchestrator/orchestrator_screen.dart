import 'package:material_ui/material_ui.dart';

import '../../app_controller.dart';
import '../../core/llm/llm_provider.dart';
import '../../l10n/app_localizations.dart';
import '../evaluation/autonomy_benchmark.dart';
import '../evaluation/self_evaluation.dart';
import 'orchestrator.dart';
import 'task_phase_banner.dart';

/// Robot team: coordinator plans, specialist executes, verifier checks.
/// Shows honest phases (#43), the per-task cost report (#41) and can run
/// the autonomy benchmark (#40) on demand.
class OrchestratorScreen extends StatefulWidget {
  const OrchestratorScreen({super.key, required this.app});
  final AppController app;

  @override
  State<OrchestratorScreen> createState() => _OrchestratorScreenState();
}

class _OrchestratorScreenState extends State<OrchestratorScreen> {
  final _task = TextEditingController();
  bool _busy = false;
  TaskPhase _phase = TaskPhase.idle;
  OrchestratedResult? _result;
  AutonomyScorecard? _scorecard;
  String? _error;
  String? _budgetWarning;

  /// Per-task estimated-spend cap; exceeding it asks first (#41/#43).
  static const _budget = CostBudget(maxUsd: 1.0);

  @override
  void dispose() {
    _task.dispose();
    super.dispose();
  }

  bool get _pt => Localizations.localeOf(context).languageCode == 'pt';
  String _s(String en, String pt) => _pt ? pt : en;

  Future<bool> _authorizeOverBudget(CostReport report) async {
    if (!mounted) return false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_s('Cost budget exceeded', 'Orçamento de custo excedido')),
        content: Text(
          '${_s('This task already cost an estimated', 'Esta tarefa já custou estimados')} '
          '${report.summaryLine}. '
          '${_s('Continue spending?', 'Continuar gastando?')}',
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

  void _onPhase(TaskPhase phase) {
    if (mounted) setState(() => _phase = phase);
  }

  Future<AgentOrchestrator> _orchestrator(
    String demoReply,
    String noProvider,
  ) async {
    final providers = await widget.app.providersByKind(demoReply: demoReply);
    if (providers.isEmpty) throw LlmException(noProvider);
    return AgentOrchestrator(providers, LearningStats(widget.app.store.prefs));
  }

  Future<void> _run() async {
    final t = AppLocalizations.of(context);
    final task = _task.text.trim();
    if (task.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _result = null;
      _budgetWarning = null;
      _phase = TaskPhase.idle;
    });
    final langName = widget.app.languageName(context);
    final langTag = widget.app.languageTag(context);
    try {
      final orchestrator = await _orchestrator(
        t.demoReply,
        t.noProviderConfigured,
      );
      final sw = Stopwatch()..start();
      final result = await orchestrator.run(
        task,
        language: langName,
        onPhase: _onPhase,
        costBudget: _budget,
        authorizeOverBudget: _authorizeOverBudget,
        onBudgetWarning: (report) {
          if (mounted) {
            setState(
              () => _budgetWarning =
                  '${_s('Budget warning', 'Aviso de orçamento')}: '
                  '${report.summaryLine}',
            );
          }
        },
      );
      await SelfEvaluation(widget.app.store.prefs).record(
        EvaluationRecord(
          feature: 'orchestrator',
          verified: result.verified,
          attempts: result.attempts,
          toolCalls: result.costReport.calls,
          latencyMs: sw.elapsedMilliseconds,
          atMs: DateTime.now().millisecondsSinceEpoch,
        ),
      );
      await CostHistoryStore(widget.app.store.prefs)
          .record('orchestrator', result.costReport);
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

  /// Autonomy benchmark (#40): standard tasks through the same robot
  /// team. Costs real provider calls, so it asks first and never runs
  /// on its own.
  Future<void> _runBenchmark() async {
    if (_busy) return;
    final t = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_s('Autonomy benchmark', 'Benchmark de autonomia')),
        content: Text(
          _s(
            'Runs ${defaultAutonomyCases.length} standard tasks through '
                'the robot team using your configured AIs. This spends '
                'provider calls. Continue?',
            'Executa ${defaultAutonomyCases.length} tarefas padrão na '
                'equipe de robôs usando suas IAs configuradas. Isso gasta '
                'chamadas do provedor. Continuar?',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_s('Cancel', 'Cancelar')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(_s('Run', 'Executar')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
      _scorecard = null;
      _phase = TaskPhase.planning;
    });
    final langName = widget.app.languageName(context);
    try {
      final orchestrator = await _orchestrator(
        t.demoReply,
        t.noProviderConfigured,
      );
      final benchmark = AutonomyBenchmark();
      final scorecard = await benchmark.runOrchestrator(
        orchestrator,
        language: langName,
      );
      await benchmark.recordTo(
        SelfEvaluation(widget.app.store.prefs),
        scorecard,
      );
      if (!mounted) return;
      setState(() {
        _scorecard = scorecard;
        _phase = scorecard.unverifiedClaims == 0 && scorecard.failedCount == 0
            ? TaskPhase.completedVerified
            : TaskPhase.completedUnverified;
      });
    } on LlmException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _phase = TaskPhase.failed;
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
    final scorecard = _scorecard;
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
          Row(
            children: [
              FilledButton.icon(
                icon: const Icon(Icons.smart_toy_outlined),
                label: Text(t.orchestratorRun),
                onPressed: _busy ? null : _run,
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.speed_outlined),
                label: Text(_s('Benchmark', 'Benchmark')),
                onPressed: _busy ? null : _runBenchmark,
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Honest state (#43) + cost (#41): never a spinner while waiting
          // for authorization, never "completed" without verification.
          TaskPhaseBanner(
            phase: _phase,
            detail: [
              ?_budgetWarning,
              if (r != null)
                '${_s('Cost (estimate)', 'Custo (estimativa)')}: '
                    '${r.costReport.summaryLine}',
              if (r != null && r.fallbacks.isNotEmpty)
                'Fallback: ${r.fallbacks.join(', ')}',
              if (r != null && !r.verified && r.issues.isNotEmpty)
                r.issues.map((i) => '• $i').join('\n'),
            ].join('\n'),
          ),
          if (_error != null)
            _card(t.orchestrator, Icons.error_outline, _error!),
          if (scorecard != null)
            _card(
              _s('Autonomy benchmark', 'Benchmark de autonomia'),
              Icons.speed_outlined,
              '${scorecard.summaryLine}\n'
              '${scorecard.results.map((c) => '${c.caseId}: ${c.outcome.name}').join('\n')}',
            ),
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
            _card(t.roleVerifier, Icons.fact_check_outlined, r.verification),
          ],
        ],
      ),
    );
  }
}
