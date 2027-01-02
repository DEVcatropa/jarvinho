import '../../core/llm/llm_provider.dart';

enum StepKind { read, proposeChange, runTest, sensitive }

class TaskStep {
  const TaskStep(this.title, this.kind, {this.command});
  final String title;
  final StepKind kind;
  final String? command;
}

class StepResult {
  const StepResult(this.step, this.ok, this.output);
  final TaskStep step;
  final bool ok;
  final String output;
}

class TaskReport {
  const TaskReport(this.results, this.summary);
  final List<StepResult> results;
  final String summary;
  bool get allOk => results.every((r) => r.ok);
}

/// Sandbox boundary: the app itself never runs shell commands. A PC Mode
/// companion implements this with an allowlisted command set; the default
/// executor denies everything.
abstract class SandboxExecutor {
  Future<({bool ok, String output})> run(String command);
}

class DenyingExecutor implements SandboxExecutor {
  @override
  Future<({bool ok, String output})> run(String command) async =>
      (ok: false, output: 'PC Mode not connected: command not run');
}

/// Only these read/test commands may ever be proposed to a sandbox.
/// Strict by design (audit 2027-01-02): no shell metacharacters at all —
/// a prefix check alone allowed `ls\nrm`, `cat ~/.ssh/id_rsa`,
/// `flutter test $(...)` and `git diff --output=file`.
bool isAllowedCommand(String command) {
  final c = command.trim();
  if (c.isEmpty || c.length > 200) return false;
  if (RegExp(r'[;&|<>$`\\\n\r(){}*?~#!]').hasMatch(c) ||
      c.contains("'") ||
      c.contains('"')) {
    return false;
  }
  final parts = c.split(RegExp(r'\s+'));
  bool safePath(String p) =>
      RegExp(r'^[A-Za-z0-9_][A-Za-z0-9_./-]*$').hasMatch(p) &&
      !p.split('/').any((s) => s == '..' || s.startsWith('.'));
  switch (parts.first) {
    case 'flutter':
    case 'dart':
      return parts.length == 2 &&
              (parts[1] == 'analyze' || parts[1] == 'test') ||
          parts.length == 3 && parts[1] == 'test' && safePath(parts[2]);
    case 'git':
      return parts.length == 2 && (parts[1] == 'status' || parts[1] == 'diff');
    case 'ls':
      return parts.length == 1 || (parts.length == 2 && safePath(parts[1]));
    case 'cat':
      return parts.length == 2 && safePath(parts[1]);
    default:
      return false;
  }
}

/// Supervised autonomous task execution: plan, ask confirmation before
/// sensitive steps, run authorized tests in the sandbox, interpret errors,
/// propose fixes, retest within a bounded loop, final report. Nothing
/// sensitive runs without the user's confirmation callback approving it.
class SupervisedTaskRunner {
  SupervisedTaskRunner(
    this.provider,
    this.executor, {
    required this.confirm,
    this.maxFixRounds = 2,
    this.stepTimeout = const Duration(minutes: 5),
  });
  final LlmProvider provider;
  final SandboxExecutor executor;
  final Future<bool> Function(TaskStep step) confirm;
  final int maxFixRounds;
  final Duration stepTimeout;

  static String _cap(String s) =>
      s.length > 4000 ? '${s.substring(0, 4000)}…[truncated]' : s;

  Future<List<TaskStep>> plan(String task, {required String language}) async {
    final reply = await provider.complete([
      ChatMessage(
        'user',
        'In $language, plan this task as lines "READ: ...", "CHANGE: ...", '
            '"TEST: <command>", "SENSITIVE: ...". Max 8 lines.\nTask: $task',
      ),
    ]);
    final steps = <TaskStep>[];
    for (final line in reply.split('\n')) {
      final t = line.trim();
      if (t.startsWith('READ:')) {
        steps.add(TaskStep(t.substring(5).trim(), StepKind.read));
      }
      if (t.startsWith('CHANGE:')) {
        steps.add(TaskStep(t.substring(7).trim(), StepKind.proposeChange));
      }
      if (t.startsWith('TEST:')) {
        final cmd = t.substring(5).trim();
        steps.add(TaskStep(cmd, StepKind.runTest, command: cmd));
      }
      if (t.startsWith('SENSITIVE:')) {
        steps.add(TaskStep(t.substring(10).trim(), StepKind.sensitive));
      }
    }
    return steps.take(8).toList();
  }

  Future<TaskReport> run(String task, {required String language}) async {
    final steps = await plan(task, language: language);
    final results = <StepResult>[];
    for (final step in steps) {
      switch (step.kind) {
        case StepKind.read:
        case StepKind.proposeChange:
          final out = await provider.complete([
            ChatMessage(
              'user',
              'In $language, do this step for the task and report briefly.\n'
                  'Task: $task\nStep: ${step.title}',
            ),
          ]);
          results.add(StepResult(step, true, out));
        case StepKind.sensitive:
          if (!await confirm(step)) {
            results.add(
              StepResult(step, false, 'not confirmed by user, skipped'),
            );
          } else {
            results.add(StepResult(step, true, 'confirmed by user'));
          }
        case StepKind.runTest:
          results.add(await _runTestWithFixes(task, step, language));
      }
    }
    final summary = await provider.complete([
      ChatMessage(
        'user',
        'In $language, summarize this task report in 3 lines.\n'
            '${results.map((r) => '${r.ok ? 'OK' : 'FAIL'} ${r.step.title}: ${_cap(r.output)}').join('\n')}',
      ),
    ]);
    return TaskReport(results, summary);
  }

  Future<StepResult> _runTestWithFixes(
    String task,
    TaskStep step,
    String language,
  ) async {
    final command = step.command ?? '';
    if (!isAllowedCommand(command)) {
      return StepResult(
        step,
        false,
        'command not in sandbox allowlist: $command',
      );
    }
    var result = await executor
        .run(command)
        .timeout(
          stepTimeout,
          onTimeout: () => (ok: false, output: 'command timed out'),
        );
    var rounds = 0;
    while (!result.ok && rounds < maxFixRounds) {
      rounds++;
      final fix = await provider.complete([
        ChatMessage(
          'user',
          'In $language, interpret this test error and propose the fix.\n'
              'Task: $task\nCommand: $command\nError:\n${_cap(result.output)}',
        ),
      ]);
      if (!await confirm(
        TaskStep('Apply proposed fix: $fix', StepKind.sensitive),
      )) {
        return StepResult(step, false, 'fix not confirmed. Proposed: $fix');
      }
      result = await executor
          .run(command)
          .timeout(
            stepTimeout,
            onTimeout: () => (ok: false, output: 'command timed out'),
          );
    }
    return StepResult(step, result.ok, result.output);
  }
}
