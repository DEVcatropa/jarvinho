import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../devtools/patch_rollback.dart' show DeletableWorkspace;
import 'task_runner.dart';

/// Environment keys a sandbox command may inherit. Everything else —
/// API keys, tokens, cloud credentials in the host environment — is
/// stripped: commands run with includeParentEnvironment: false.
const sandboxEnvAllowlist = {
  'PATH',
  'HOME',
  'LANG',
  'LC_ALL',
  'TERM',
  'TMPDIR',
  'USER',
  'SHELL',
  'SystemRoot',
  'WINDIR',
  'PATHEXT',
};

/// Builds the child environment from [parent] keeping only allowlisted
/// keys. [extra] may add values only for allowlisted keys.
Map<String, String> sandboxEnvironment(
  Map<String, String> parent, {
  Map<String, String> extra = const {},
}) => {
  for (final e in parent.entries)
    if (sandboxEnvAllowlist.contains(e.key)) e.key: e.value,
  for (final e in extra.entries)
    if (sandboxEnvAllowlist.contains(e.key)) e.key: e.value,
};

/// Runs allowlisted commands as real processes (never through a shell).
/// Timeout and cancellation kill the process (SIGTERM, then SIGKILL
/// after a grace period) and clean up timers/subscriptions — unlike
/// Future.timeout, which abandons the process and keeps it running.
class ProcessSandboxExecutor implements SandboxExecutor {
  ProcessSandboxExecutor({
    this.workingDirectory,
    this.killGrace = const Duration(seconds: 2),
    this.drainGrace = const Duration(seconds: 2),
    this.maxOutputChars = 20000,
    this.startProcess,
    this.extraEnvironment = const {},
  });

  /// Test seam: replaces Process.start so cancellation/environment can
  /// be proven against a real process. Production leaves it null.
  final Future<Process> Function(List<String> argv, Map<String, String> env)?
  startProcess;
  final String? workingDirectory;
  final Duration killGrace;

  /// How long to wait for stdout/stderr to drain after the process
  /// exits. A grandchild that inherits the pipes can otherwise keep
  /// them open (and this future hanging) long after the parent is
  /// killed; after the grace period the subscriptions are cancelled
  /// and the output collected so far is returned as truncated.
  final Duration drainGrace;

  /// Hard cap: returned output never exceeds this many characters,
  /// truncation marker included.
  final int maxOutputChars;
  final Map<String, String> extraEnvironment;

  String _cap(String text, {bool truncated = false}) {
    if (maxOutputChars <= 0) return '';
    if (!truncated && text.length <= maxOutputChars) return text;
    const marker = '\n[truncated]';
    if (maxOutputChars <= marker.length) {
      final end = maxOutputChars < text.length ? maxOutputChars : text.length;
      return text.substring(0, end);
    }
    final room = maxOutputChars - marker.length;
    final end = room < text.length ? room : text.length;
    return text.substring(0, end) + marker;
  }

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
        _cap('command not in sandbox allowlist: $command'),
      );
    }
    if (token?.isCancelled ?? false) {
      return const ExecResult(
        VerificationState.notExecuted,
        'cancelled before start',
      );
    }
    final env = sandboxEnvironment(
      Platform.environment,
      extra: extraEnvironment,
    );
    Process process;
    try {
      process = startProcess != null
          ? await startProcess!(argv, env)
          : await Process.start(
              argv.first,
              argv.sublist(1),
              workingDirectory: workingDirectory,
              runInShell: false,
              environment: env,
              includeParentEnvironment: false,
            );
    } on ProcessException catch (e) {
      return ExecResult(
        VerificationState.inconclusive,
        _cap('could not start ${argv.first}: ${e.message}'),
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
    var truncated = false;
    void collect(String chunk) {
      if (maxOutputChars <= 0) {
        truncated = true;
        return;
      }
      final room = maxOutputChars - out.length;
      if (room <= 0) {
        truncated = true;
        return;
      }
      if (chunk.length > room) truncated = true;
      out.write(chunk.length <= room ? chunk : chunk.substring(0, room));
    }

    final subs = [
      process.stdout.transform(utf8.decoder).listen(collect, onError: (_) {}),
      process.stderr.transform(utf8.decoder).listen(collect, onError: (_) {}),
    ];
    final drained = Future.wait([for (final s in subs) s.asFuture<void>()]);
    final exitCode = await process.exitCode;
    // Drain stdout/stderr: exitCode can complete before buffered output
    // is delivered, which would silently drop it. But never wait
    // unboundedly - a grandchild inheriting the pipes keeps them open
    // after the parent dies, so race the drain against a grace period
    // and detach if it expires.
    try {
      await drained.timeout(drainGrace);
    } on TimeoutException {
      truncated = true;
      for (final s in subs) {
        await s.cancel();
      }
    }
    timeoutTimer?.cancel();
    killTimer?.cancel();
    unregister?.call();

    if (timedOut) {
      return ExecResult(
        VerificationState.timeout,
        _cap(
          'timed out after ${timeout!.inMilliseconds}ms; process killed\n$out',
          truncated: truncated,
        ),
        exitCode: exitCode,
      );
    }
    if (cancelled) {
      return ExecResult(
        VerificationState.notExecuted,
        _cap('cancelled; process killed\n$out', truncated: truncated),
        exitCode: exitCode,
      );
    }
    return ExecResult(
      exitCode == 0 ? VerificationState.approved : VerificationState.rejected,
      _cap(out.toString().trim(), truncated: truncated),
      exitCode: exitCode,
    );
  }
}

/// File workspace confined to [root].
///
/// Symlink policy (stricter than resolve-and-check): any symlink
/// component in the path, including the final file, is refused.
/// Writes go to an exclusively-created temp file in the same directory
/// and are renamed over the target, so even if the target is swapped
/// for a symlink between check and write (TOCTOU), rename replaces the
/// link itself instead of following it outside the root. Reads check
/// before and after opening; a residual read race remains possible on
/// platforms without openat/O_NOFOLLOW in Dart and is documented in
/// docs/AUDIT_ROADMAP.md.
class FileWorkspace implements DeletableWorkspace {
  FileWorkspace(this.root);
  final String root;

  Future<String?> _rootPath() async {
    try {
      return await Directory(root).resolveSymbolicLinks();
    } catch (_) {
      return null;
    }
  }

  /// Returns the absolute target path, or null if any existing
  /// component (directory or final file) is a symlink, or the parent
  /// resolves outside the root.
  Future<String?> _resolve(String path) async {
    if (!isSafeRelativePath(path)) return null;
    final rootPath = await _rootPath();
    if (rootPath == null) return null;
    final parts = path.split('/');
    var current = rootPath;
    for (final part in parts) {
      current = '$current/$part';
      final type = await FileSystemEntity.type(current, followLinks: false);
      if (type == FileSystemEntityType.link) return null;
    }
    if (parts.length > 1) {
      final parentDir = Directory(
        '$rootPath/${parts.sublist(0, parts.length - 1).join('/')}',
      );
      if (await parentDir.exists()) {
        final parent = await parentDir.resolveSymbolicLinks();
        if (parent != parentDir.path) return null;
      }
    }
    return current;
  }

  @override
  Future<String?> readFile(String path) async {
    final target = await _resolve(path);
    if (target == null) return null;
    final file = File(target);
    if (!await file.exists()) return null;
    final content = await file.readAsString();
    // Re-check after reading: if it became a symlink mid-read, discard.
    if (await FileSystemEntity.type(target, followLinks: false) ==
        FileSystemEntityType.link) {
      return null;
    }
    return content;
  }

  @override
  Future<bool> writeFile(String path, String content) async {
    var target = await _resolve(path);
    if (target == null) return false;
    final parentDir = File(target).parent;
    await parentDir.create(recursive: true);
    // Re-resolve after creating directories (swapped-symlink guard).
    target = await _resolve(path);
    if (target == null) return false;
    final tmp = File(
      '${parentDir.path}/.jarvinho-tmp-${Random.secure().nextInt(1 << 32)}',
    );
    try {
      await tmp.create(exclusive: true);
      // If the parent was swapped for a symlink, the temp file may have
      // landed outside; detect and abort before renaming anything.
      final tmpParent = await tmp.parent.resolveSymbolicLinks();
      if (tmpParent != parentDir.path) return false;
      await tmp.writeAsString(content, flush: true);
      // Final check, then rename: rename replaces a swapped-in symlink
      // itself rather than following it outside the root.
      if (await _resolve(path) == null) return false;
      await tmp.rename(target);
      return true;
    } catch (_) {
      return false;
    } finally {
      if (await tmp.exists()) await tmp.delete();
    }
  }

  /// Deletes a file inside the root, under the same confinement as
  /// reads/writes: any symlink component refuses. Exists for patch
  /// rollback (backlog item 30) removing a file the approved patch
  /// itself created; it is not a general delete operation.
  @override
  Future<bool> deleteFile(String path) async {
    final target = await _resolve(path);
    if (target == null) return false;
    final file = File(target);
    try {
      if (!await file.exists()) return false;
      // Re-check immediately before deleting: a swapped-in symlink
      // must never be followed outside the root.
      if (await _resolve(path) == null) return false;
      await file.delete();
      return !await file.exists();
    } catch (_) {
      return false;
    }
  }
}
