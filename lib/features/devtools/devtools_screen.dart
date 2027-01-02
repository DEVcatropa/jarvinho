import 'package:material_ui/material_ui.dart';

import '../../app_controller.dart';
import '../sentinel/sentinel.dart' show parseManifest;
import '../tasks/process_executor.dart';
import '../tasks/task_runner.dart';
import 'architecture_analysis.dart';
import 'auto_documentation.dart';
import 'dependency_analysis.dart';
import 'git_insight.dart';
import 'targeted_tests.dart';

/// Developer tools (backlog P2 items 29-35): smart Git analysis,
/// targeted tests, dependency analysis (via Sentinel), architecture
/// and documentation checks over a real workspace folder.
///
/// Supervised by construction: analyses are read-only; the only
/// commands ever run are the sandbox allowlist's own
/// (`git status --porcelain`, `git diff`, `git diff --cached`,
/// `flutter test ...`), each behind an explicit tap. Nothing stages,
/// commits, merges, upgrades or edits from this screen — suggestions
/// are text the user reviews and applies themselves (or through the
/// supervised task screen, with diff approval and auto-rollback).
class DevToolsScreen extends StatefulWidget {
  /// Creates the dev tools screen.
  const DevToolsScreen({super.key, required this.app});

  /// App controller (settings/provider access).
  final AppController app;

  @override
  State<DevToolsScreen> createState() => _DevToolsScreenState();
}

class _DevToolsScreenState extends State<DevToolsScreen> {
  final _root = TextEditingController();
  bool _busy = false;
  String? _report;
  String? _error;

  @override
  void dispose() {
    _root.dispose();
    super.dispose();
  }

  bool get _pt => Localizations.localeOf(context).languageCode == 'pt';
  String _s(String en, String pt) => _pt ? pt : en;

  ProcessSandboxExecutor get _executor =>
      ProcessSandboxExecutor(workingDirectory: _root.text.trim());

  Future<void> _run(Future<String> Function() body) async {
    if (_busy) return;
    if (_root.text.trim().isEmpty) {
      setState(
        () => _error = _s(
          'Enter the workspace folder first.',
          'Informe a pasta do workspace primeiro.',
        ),
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _report = null;
    });
    try {
      final report = await body();
      if (mounted) setState(() => _report = report);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<GitInsight> _gitInsight() async {
    final executor = _executor;
    final status = await executor.run('git status --porcelain');
    if (status.state != VerificationState.approved) {
      throw Exception('git status: ${status.state.name} ${status.output}');
    }
    final diff = await executor.run('git diff');
    final cached = await executor.run('git diff --cached');
    return analyzeGitChange(
      statusOutput: status.output,
      diffOutput: '${diff.output}\n${cached.output}',
    );
  }

  Future<String> _analyzeGit() async {
    final insight = await _gitInsight();
    final out = StringBuffer(insight.summary);
    if (insight.hasConflicts) {
      out.writeln(
        '\n${_s('Conflicts (resolve before merge/commit)', 'Conflitos (resolva antes de merge/commit)')}: '
        '${insight.conflictedPaths.join(', ')}',
      );
    }
    for (final risk in insight.risks) {
      out.writeln('\n[${risk.severity}] ${risk.detail}');
    }
    if (insight.suggestedCommitMessage.isNotEmpty) {
      out.writeln(
        '\n${_s('Suggested commit message (suggestion only, nothing was committed)', 'Mensagem de commit sugerida (só sugestão, nada foi commitado)')}:\n'
        '${insight.suggestedCommitMessage}',
      );
    }
    return out.toString();
  }

  Future<String> _targetedTests({required bool runGate}) async {
    final insight = await _gitInsight();
    final changed = [for (final e in insight.entries) e.path];
    // Probe existence so convention guesses never point the test
    // command at a file that is not there.
    final workspace = FileWorkspace(_root.text.trim());
    final candidates = <String>{
      for (final path in changed) ...conventionalTestPaths(path),
      for (final path in changed)
        if (path.startsWith('test/')) path,
    };
    final knownFiles = <String>{
      for (final candidate in candidates)
        if (await workspace.readFile(candidate) != null) candidate,
    };
    final plan = selectTargetedTests(
      changedFiles: changed,
      knownFiles: knownFiles,
    );
    final out = StringBuffer(plan.summary);
    for (final reason in plan.reasons) {
      out.writeln('\n- ${reason.testPath}: ${reason.reason}');
    }
    final report = await runTargetedTests(
      executor: _executor,
      plan: plan,
      runFinalGate: runGate,
    );
    out.writeln('\n${report.summary}');
    final targeted = report.targeted;
    if (targeted != null && targeted.output.isNotEmpty) {
      out.writeln('\n${targeted.output}');
    }
    final gate = report.gate;
    if (gate != null && gate.output.isNotEmpty) {
      out.writeln('\n${gate.output}');
    }
    return out.toString();
  }

  Future<String> _dependencies() async {
    final workspace = FileWorkspace(_root.text.trim());
    final lock = await workspace.readFile('pubspec.lock');
    if (lock == null) {
      return _s(
        'pubspec.lock not found/readable in this workspace.',
        'pubspec.lock não encontrado/legível neste workspace.',
      );
    }
    final pubspec = await workspace.readFile('pubspec.yaml') ?? '';
    final report = analyzeDependencies(
      inventory: parseManifest('pubspec.lock', lock),
      constraints: parsePubspecConstraints(pubspec),
    );
    final out = StringBuffer(report.summary);
    for (final entry in report.entries) {
      if (entry.risk == DependencyRisk.ok) continue;
      out.writeln(
        '\n[${entry.risk.name}] ${entry.name} ${entry.currentVersion}'
        '${entry.direct ? ' (direct)' : ''}\n${entry.detail}\n'
        '-> ${entry.suggestedAction}',
      );
    }
    out.writeln(
      '\n${_s('Vulnerability data comes from Sentinel (advisory lookup in the Sentinel screen); this view adds constraints/currency. Upgrades are proposals, never applied here.', 'Vulnerabilidades vêm do Sentinel (consulta de advisories na tela Sentinel); esta visão adiciona restrições/atualidade. Upgrades são propostas, nunca aplicados aqui.')}',
    );
    return out.toString();
  }

  Future<Map<String, String>> _changedDartSources() async {
    final insight = await _gitInsight();
    final workspace = FileWorkspace(_root.text.trim());
    final sources = <String, String>{};
    for (final entry in insight.entries) {
      if (!entry.path.endsWith('.dart')) continue;
      final content = await workspace.readFile(entry.path);
      if (content != null) sources[entry.path] = content;
    }
    return sources;
  }

  Future<String> _architecture() async {
    final sources = await _changedDartSources();
    final report = analyzeArchitecture(sources);
    final out = StringBuffer(
      '${report.summary}\n${_s('(scope: Dart files changed in git status)', '(escopo: arquivos Dart alterados no git status)')}',
    );
    for (final candidate in report.candidates) {
      out.writeln(
        '\n[${candidate.kind}] ${candidate.path}\n${candidate.detail}',
      );
    }
    return out.toString();
  }

  Future<String> _documentation() async {
    final sources = await _changedDartSources();
    // Without the before-version here, every public declaration in a
    // changed file is checked for a doc comment; the CI tool does
    // the exact before/after comparison on the PR diff.
    final report = checkDocumentationSync(before: const {}, after: sources);
    final out = StringBuffer(report.summary);
    for (final change in report.flagged) {
      out.writeln(
        '\n[undocumented] ${change.path}: ${change.declaration.kind} '
        '${change.declaration.name}',
      );
    }
    final draft = draftDocumentation(report);
    if (draft.isNotEmpty) {
      out.writeln(
        '\n${_s('Documentation draft (review before using)', 'Rascunho de documentação (revise antes de usar)')}:\n$draft',
      );
    }
    return out.toString();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Dev tools')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Text(
            _s(
              'Read-only analyses over your workspace. Only allowlisted '
                  'commands run (git status/diff, flutter test), each '
                  'behind your tap; nothing is committed, upgraded or '
                  'edited here.',
              'Análises somente leitura do seu workspace. Só comandos '
                  'da allowlist rodam (git status/diff, flutter test), '
                  'cada um com seu toque; nada é commitado, atualizado '
                  'ou editado aqui.',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _root,
            decoration: InputDecoration(
              labelText: _s(
                'Workspace folder (desktop/PC Mode)',
                'Pasta do workspace (desktop/PC Mode)',
              ),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                icon: const Icon(Icons.account_tree_outlined),
                label: Text(_s('Smart Git', 'Git inteligente')),
                onPressed: _busy ? null : () => _run(_analyzeGit),
              ),
              FilledButton.icon(
                icon: const Icon(Icons.fact_check_outlined),
                label: Text(_s('Targeted tests', 'Testes direcionados')),
                onPressed: _busy
                    ? null
                    : () => _run(() => _targetedTests(runGate: false)),
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.verified_outlined),
                label: Text(
                  _s(
                    'Targeted + full-suite gate',
                    'Direcionados + suíte completa',
                  ),
                ),
                onPressed: _busy
                    ? null
                    : () => _run(() => _targetedTests(runGate: true)),
              ),
              FilledButton.icon(
                icon: const Icon(Icons.inventory_2_outlined),
                label: Text(_s('Dependencies', 'Dependências')),
                onPressed: _busy ? null : () => _run(_dependencies),
              ),
              FilledButton.icon(
                icon: const Icon(Icons.architecture_outlined),
                label: Text(_s('Architecture', 'Arquitetura')),
                onPressed: _busy ? null : () => _run(_architecture),
              ),
              FilledButton.icon(
                icon: const Icon(Icons.menu_book_outlined),
                label: Text(_s('Documentation', 'Documentação')),
                onPressed: _busy ? null : () => _run(_documentation),
              ),
            ],
          ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.all(12),
              child: LinearProgressIndicator(),
            ),
          if (_error != null) ...[const SizedBox(height: 12), Text(_error!)],
          if (_report != null) ...[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: SelectableText(_report!),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
