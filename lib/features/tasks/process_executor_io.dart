import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'task_runner.dart';

/// Runs allowlisted commands as real processes (never through a shell).
/// Timeout and cancellation kill the process (SIGTERM, then SIGKILL
/// after a grace period) and clean up timers/subscriptions — unlike
/// Future.timeout, which abandons the process and keeps it running.
class ProcessSandboxExecutor implements SandboxExecutor {
  ProcessSandboxExecutor({
    this.workingDirectory,
    this.killGrace = const Duration(seconds: 2),
    this.maxOutputChars = 20000,
    this.startProcess,
  });

  /// Test seam: replaces Process.start so cancellation can be proven
  /// against a real long-running process. Production leaves it null.
  final Future<Process> Function(List<String> argv)? startProcess;
  final String? workingDirectory;
  final Duration killGrace;
  final int maxOutputChars;

  @override
  Future<ExecResult> run(
    String command, {
    CancellationToken? token,
    Duration? timeout,
  }) async {
    final argv = parseAllowedCommand(command);
    if (argv == null) {
      return ExecResult(
        VerificationState.rejected,
        'command not in sandbox allowlist: $command',
      );
    }
    if (token?.isCancelled ?? false) {
      return const ExecResult(
        VerificationState.notExecuted,
        'cancelled before start',
      );
    }
    Process process;
    try {
      process = startProcess != null
          ? await startProcess!(argv)
          : await Process.start(
              argv.first,
              argv.sublist(1),
              workingDirectory: workingDirectory,
              runInShell: false,
            );
    } on ProcessException catch (e) {
      return ExecResult(
        VerificationState.inconclusive,
        'could not start ${argv.first}: ${e.message}',
      );
    }

    var timedOut = false;
    var cancelled = false;
    Timer? killTimer;
    void terminate() {
      process.kill(ProcessSignal.sigterm);
      killTimer ??= Timer(killGrace, () => process.kill(ProcessSignal.sigkill));
    }

    final unregister = token?.onCancel(() {
      cancelled = true;
      terminate();
    });
    final timeoutTimer = timeout == null
        ? null
        : Timer(timeout, () {
            timedOut = true;
            terminate();
          });

    final out = StringBuffer();
    void collect(String chunk) {
      if (out.length < maxOutputChars) out.write(chunk);
    }

    final subs = [
      process.stdout.transform(utf8.decoder).listen(collect),
      process.stderr.transform(utf8.decoder).listen(collect),
    ];
    final exitCode = await process.exitCode;
    // Cleanup: no timers, subscriptions or callbacks outlive the process.
    timeoutTimer?.cancel();
    killTimer?.cancel();
    unregister?.call();
    for (final sub in subs) {
      await sub.cancel();
    }

    if (timedOut) {
      return ExecResult(
        VerificationState.timeout,
        'timed out after ${timeout!.inMilliseconds}ms; process killed\n$out',
        exitCode: exitCode,
      );
    }
    if (cancelled) {
      return ExecResult(
        VerificationState.notExecuted,
        'cancelled; process killed\n$out',
        exitCode: exitCode,
      );
    }
    return ExecResult(
      exitCode == 0 ? VerificationState.approved : VerificationState.rejected,
      out.toString().trim(),
      exitCode: exitCode,
    );
  }
}

/// File workspace confined to [root]: safe relative paths only, and the
/// resolved path must stay under the root (symlinks included).
class FileWorkspace implements TaskWorkspace {
  FileWorkspace(this.root);
  final String root;

  Future<File?> _resolve(String path) async {
    if (!isSafeRelativePath(path)) return null;
    final rootDir = Directory(root);
    final rootPath = await rootDir.resolveSymbolicLinks();
    final file = File('$rootPath/$path');
    final parent = await file.parent.resolveSymbolicLinks().catchError(
      (_) => file.parent.path,
    );
    if (parent != rootPath && !parent.startsWith('$rootPath/')) return null;
    // A symlinked file inside the root can still point outside it; the
    // parent check above does not catch that. Refuse links outright.
    if (await FileSystemEntity.type(file.path, followLinks: false) ==
        FileSystemEntityType.link) {
      return null;
    }
    return file;
  }

  @override
  Future<String?> readFile(String path) async {
    final file = await _resolve(path);
    if (file == null || !await file.exists()) return null;
    return file.readAsString();
  }

  @override
  Future<bool> writeFile(String path, String content) async {
    final file = await _resolve(path);
    if (file == null) return false;
    await file.parent.create(recursive: true);
    // Re-resolve after creating directories so a swapped symlink in a
    // freshly created path cannot redirect the write outside the root.
    final checked = await _resolve(path);
    if (checked == null) return false;
    await checked.writeAsString(content, flush: true);
    return true;
  }
}
