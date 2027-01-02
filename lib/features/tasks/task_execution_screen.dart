import 'package:material_ui/material_ui.dart';

import '../../app_controller.dart';
import '../../l10n/app_localizations.dart';
import 'process_executor.dart';
import 'task_recovery.dart';
import 'task_runner.dart';
import 'task_ui_state.dart';

/// Supervised task execution (PC Mode): the user authorizes operations
/// per task — execute/write start unchecked — approves each patch diff
/// explicitly, and can cancel; cancellation kills the process and
/// discards pending LLM replies.
class TaskExecutionScreen extends StatefulWidget {
  const TaskExecutionScreen({super.key, required this.app});
  final AppController app;

  @override
  State<TaskExecutionScreen> createState() => _TaskExecutionScreenState();
}

class _TaskExecutionScreenState extends State<TaskExecutionScreen> {
  final _task = TextEditingController();
  final _root = TextEditingController();
  bool _allowWrite = false;
  bool _allowExecute = false;
  bool _allowDelete = false;
  bool _busy = false;
  CancellationToken? _token;
  TaskReport? _report;
  String? _error;
  TaskCheckpoint? _resumable;
  final _uiState = TaskUiStateMachine();
  bool _cancelRequested = false;
  String? _resumeTaskId;

  @override
  void initState() {
    super.initState();
    // Recovery (#17): offer to resume an interrupted task. Permissions
    // are never restored — the checkboxes below must be re-authorized.
    _resumable = widget.app.checkpoints.latestIncomplete();
  }

  @override
  void dispose() {
    _task.dispose();
    _root.dispose();
    _token?.cancel();
    super.dispose();
  }

  bool get _pt => Localizations.localeOf(context).languageCode == 'pt';
  String _s(String en, String pt) => _pt ? pt : en;

  Future<bool> _confirmDialog(String title, String body) async {
    if (!mounted) return false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: SelectableText(body)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_s('Cancel', 'Cancelar')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(_s('Approve', 'Aprovar')),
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
    final token = CancellationToken();
    final language = widget.app.languageName(context);
    setState(() {
      _busy = true;
      _token = token;
      _report = null;
      _error = null;
      _cancelRequested = false;
      _uiState.reset();
      _uiState.transition(TaskUiPhase.planning);
    });
    try {
      final provider = await widget.app.provider(demoReply: t.demoReply);
      if (provider == null) throw Exception(t.noProviderConfigured);
      final root = _root.text.trim();
      final authorized = <Operation>{
        Operation.read,
        if (_allowWrite) Operation.write,
        if (_allowExecute) Operation.execute,
        if (_allowDelete) Operation.delete,
      };
      final runner = SupervisedTaskRunner(
        provider,
        ProcessSandboxExecutor(workingDirectory: root.isEmpty ? null : root),
        workspace: root.isEmpty ? null : FileWorkspace(root),
        permissions: authorized,
        idempotency: widget.app.idempotency,
        checkpoints: widget.app.checkpoints,
        permissionAudit: widget.app.permissionAudit,
        confirm: (step) => _confirmDialog('Sensitive step', step.title),
        onPhase: (phase) {
          if (mounted) setState(() => _uiState.transition(phase));
        },
        confirmPatch: (patch) => _confirmDialog(
          'Approve patch: ${patch.path}',
          '${patch.diff}\n\nbase=${patch.baseHash} integrity=${patch.integrity}',
        ),
      );
      final report = await runner.run(
        task,
        language: language,
        token: token,
        authorized: authorized,
        resumeTaskId: _resumeTaskId,
      );
      _resumeTaskId = null;
      _resumable = widget.app.checkpoints.latestIncomplete();
      if (mounted) {
        setState(() {
          _report = report;
          // Completed only with verified evidence (#43); every other
          // conclusion keeps its honest terminal label.
          _uiState.finish(report);
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '$e';
          _uiState.transition(
            TaskUiPhase.failed,
            evidence: 'run failed before a report was produced',
          );
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _token = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _s(
            'Task execution (supervised)',
            'Execução de tarefas (supervisionada)',
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Text(
            _s(
              'Jarvinho plans, you authorize per task. Execute and write '
                  'are off by default; every patch diff needs your approval.',
              'O Jarvinho planeja, você autoriza por tarefa. Executar e '
                  'escrever vêm desligados; todo diff precisa da sua aprovação.',
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: Icon(
                _uiState.phase == TaskUiPhase.completed
                    ? Icons.check_circle_outline
                    : _uiState.phase.isActive
                    ? Icons.hourglass_top
                    : Icons.info_outline,
              ),
              title: Text(_uiState.phase.label(pt: _pt)),
              subtitle: Text(
                [
                  if (_cancelRequested && _busy)
                    _s(
                      'Cancellation requested — waiting for the runner to stop.',
                      'Cancelamento solicitado — aguardando o executor parar.',
                    ),
                  if (_uiState.evidence != null) _uiState.evidence!,
                ].join('\n'),
              ),
            ),
          ),
          if (_resumable != null) ...[
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                leading: const Icon(Icons.restore),
                title: Text(
                  _s(
                    'Interrupted task found',
                    'Tarefa interrompida encontrada',
                  ),
                ),
                subtitle: Text(
                  '${_resumable!.task}\n'
                  '${_resumable!.verifiedCount}/${_resumable!.steps.length} '
                  '${_s('steps verified; resume skips them. Re-authorize operations below.', 'passos verificados; retomar pula esses passos. Reautorize as operações abaixo.')}',
                ),
                trailing: FilledButton(
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                          _task.text = _resumable!.task;
                          _resumeTaskId = _resumable!.taskId;
                        }),
                  child: Text(_s('Resume', 'Retomar')),
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: _task,
            decoration: InputDecoration(
              labelText: _s('Task', 'Tarefa'),
              border: OutlineInputBorder(),
            ),
            minLines: 2,
            maxLines: 5,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _root,
            decoration: InputDecoration(
              labelText: _s(
                'Workspace folder (desktop/PC Mode)',
                'Pasta do workspace (desktop/PC Mode)',
              ),
              border: OutlineInputBorder(),
            ),
          ),
          CheckboxListTile(
            value: _allowWrite,
            onChanged: _busy
                ? null
                : (v) => setState(() => _allowWrite = v ?? false),
            title: Text(
              _s(
                'Allow writing files (diff approval still required)',
                'Permitir escrever arquivos (diff ainda precisa de aprovação)',
              ),
            ),
          ),
          CheckboxListTile(
            value: _allowDelete,
            onChanged: _busy
                ? null
                : (v) => setState(() => _allowDelete = v ?? false),
            title: Text(
              _s(
                'Allow rollback to delete files the patch itself '
                    'created (off by default; write + execute alone '
                    'never delete)',
                'Permitir que o rollback apague arquivos criados pelo '
                    'próprio patch (desligado por padrão; escrever + '
                    'executar sozinhos nunca apagam)',
              ),
            ),
          ),
          CheckboxListTile(
            value: _allowExecute,
            onChanged: _busy
                ? null
                : (v) => setState(() => _allowExecute = v ?? false),
            title: Text(
              _s(
                'Allow running allowlisted commands',
                'Permitir comandos da allowlist',
              ),
            ),
          ),
          Row(
            children: [
              FilledButton.icon(
                icon: const Icon(Icons.play_arrow),
                label: Text(_s('Run supervised', 'Executar supervisionado')),
                onPressed: _busy ? null : _run,
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.stop),
                label: Text(_s('Cancel', 'Cancelar')),
                onPressed: _busy
                    ? () => setState(() {
                        // Honest: cancellation is requested, not done,
                        // until the runner returns its report.
                        _cancelRequested = true;
                        _token?.cancel();
                      })
                    : null,
              ),
            ],
          ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.all(12),
              child: LinearProgressIndicator(),
            ),
          if (_error != null) Text(_error!),
          if (report != null) ...[
            const SizedBox(height: 12),
            Text(report.summary),
            for (final r in report.results)
              Card(
                child: ListTile(
                  title: Text('${r.step.kind.name}: ${r.step.title}'),
                  subtitle: SelectableText(
                    '${r.state.name} (${r.phase.name})'
                    '${r.evidence == null ? '' : '\n${r.evidence}'}\n${r.output}',
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
