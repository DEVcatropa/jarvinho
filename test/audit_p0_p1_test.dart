import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvinho/core/llm/llm_provider.dart';
import 'package:jarvinho/features/tasks/process_executor_io.dart';
import 'package:jarvinho/features/tasks/task_runner.dart';

class Scripted implements LlmProvider {
  Scripted(this.replies);
  final List<String> replies;
  int i = 0;
  @override
  Future<String> complete(List<ChatMessage> m, {String? system}) async =>
      replies[i < replies.length ? i++ : replies.length - 1];
}

class SlowProvider implements LlmProvider {
  bool finished = false;
  @override
  Future<String> complete(List<ChatMessage> m, {String? system}) async {
    await Future<void>.delayed(const Duration(seconds: 5));
    finished = true;
    return 'TEST: flutter test';
  }
}

class FakeSandbox implements SandboxExecutor {
  final ran = <String>[];
  @override
  Future<ExecResult> run(
    String command, {
    CancellationToken? token,
    Duration? timeout,
  }) async {
    ran.add(command);
    return const ExecResult(VerificationState.approved, 'ok', exitCode: 0);
  }
}

void main() {
  group('P0 symlink / TOCTOU', () {
    test('directory symlink component refused for read and write', () async {
      final root = await Directory.systemTemp.createTemp('ws_root');
      final outside = await Directory.systemTemp.createTemp('ws_out');
      addTearDown(() async {
        await root.delete(recursive: true);
        await outside.delete(recursive: true);
      });
      await File('${outside.path}/secret.txt').writeAsString('outside');
      await Link('${root.path}/dir').create(outside.path);
      final ws = FileWorkspace(root.path);
      expect(await ws.readFile('dir/secret.txt'), isNull);
      expect(await ws.writeFile('dir/secret.txt', 'pwned'), isFalse);
      expect(await ws.writeFile('dir/new.txt', 'pwned'), isFalse);
      expect(
        await File('${outside.path}/secret.txt').readAsString(),
        'outside',
      );
      expect(await File('${outside.path}/new.txt').exists(), isFalse);
    });

    test('write does not follow swapped-in final symlink', () async {
      final root = await Directory.systemTemp.createTemp('ws_root');
      final outside = await Directory.systemTemp.createTemp('ws_out');
      addTearDown(() async {
        await root.delete(recursive: true);
        await outside.delete(recursive: true);
      });
      await File('${outside.path}/secret.txt').writeAsString('outside');
      await Link('${root.path}/a.txt').create('${outside.path}/secret.txt');
      final ws = FileWorkspace(root.path);
      expect(await ws.writeFile('a.txt', 'pwned'), isFalse);
      expect(
        await File('${outside.path}/secret.txt').readAsString(),
        'outside',
      );
      // Normal write still works and leaves no temp files behind.
      expect(await ws.writeFile('lib/b.txt', 'hello'), isTrue);
      expect(await ws.readFile('lib/b.txt'), 'hello');
      final leftovers = await Directory('${root.path}/lib')
          .list()
          .where((e) => e.path.contains('jarvinho-tmp'))
          .toList();
      expect(leftovers, isEmpty);
    });
  });

  group('P0 execute denied by default', () {
    test('no per-task authorization: command never runs', () async {
      final sandbox = FakeSandbox();
      final runner = SupervisedTaskRunner(
        Scripted(['TEST: flutter test']),
        sandbox,
        confirm: (_) async => true,
      );
      final r = (await runner.run('t', language: 'English')).results.single;
      expect(r.state, VerificationState.notExecuted);
      expect(sandbox.ran, isEmpty);
    });

    test('ceiling without per-task grant still denied; grant runs', () async {
      final sandbox = FakeSandbox();
      final runner = SupervisedTaskRunner(
        Scripted(['TEST: flutter test']),
        sandbox,
        permissions: const {Operation.read, Operation.execute},
        confirm: (_) async => true,
      );
      final denied = await runner.run('t', language: 'English');
      expect(denied.results.single.state, VerificationState.notExecuted);
      expect(sandbox.ran, isEmpty);
      final allowed = await runner.run(
        't',
        language: 'English',
        authorized: const {Operation.read, Operation.execute},
      );
      expect(allowed.results.single.state, VerificationState.approved);
      expect(sandbox.ran, ['flutter test']);
    });
  });

  group('P0 environment allowlist', () {
    test('host secrets stripped, allowlisted keys kept', () {
      final env = sandboxEnvironment(
        {
          'PATH': '/bin',
          'HOME': '/home/x',
          'API_KEY': 's',
          'AWS_SECRET_ACCESS_KEY': 's',
        },
        extra: {'LANG': 'pt_BR', 'TOKEN': 'nope'},
      );
      expect(env, {'PATH': '/bin', 'HOME': '/home/x', 'LANG': 'pt_BR'});
    });

    test('executor passes only allowlisted env to process', () async {
      Map<String, String>? seen;
      final executor = ProcessSandboxExecutor(
        extraEnvironment: {'MY_SECRET': 'nope', 'LANG': 'C'},
        startProcess: (argv, env) {
          seen = env;
          return Process.start('/bin/true', []);
        },
      );
      final r = await executor.run('flutter test');
      expect(r.state, VerificationState.approved);
      expect(seen!.containsKey('MY_SECRET'), isFalse);
      expect(seen!['LANG'], 'C');
      for (final k in seen!.keys) {
        expect(sandboxEnvAllowlist, contains(k));
      }
    });
  });

  group('P1 strict output cap', () {
    test('output never exceeds maxOutputChars', () async {
      final executor = ProcessSandboxExecutor(
        maxOutputChars: 100,
        startProcess: (_, _) =>
            Process.start('/bin/sh', ['-c', 'printf "x%.0s" \$(seq 1 5000)']),
      );
      final r = await executor.run('flutter test');
      expect(r.output.length, lessThanOrEqualTo(100));
      expect(r.output, contains('[truncated]'));
    });
  });

  group('P1 cancellation propagation incl LLM', () {
    test('cancel during planning discards reply, nothing runs', () async {
      final provider = SlowProvider();
      final sandbox = FakeSandbox();
      final runner = SupervisedTaskRunner(
        provider,
        sandbox,
        permissions: const {Operation.read, Operation.execute},
        confirm: (_) async => true,
      );
      final token = CancellationToken();
      final future = runner.run(
        't',
        language: 'English',
        token: token,
        authorized: const {Operation.read, Operation.execute},
      );
      Timer(const Duration(milliseconds: 100), token.cancel);
      final report = await future.timeout(const Duration(seconds: 2));
      expect(report.conclusion, VerificationState.notExecuted);
      expect(sandbox.ran, isEmpty);
    });
  });

  group('P1 patch hash / integrity / structured format', () {
    test('wrong BASE_HASH rejected, file untouched', () async {
      final ws = InMemoryWorkspace({'lib/a.dart': 'old'});
      final runner = SupervisedTaskRunner(
        Scripted([
          'CHANGE: lib/a.dart :: update',
          'PATCH: lib/a.dart\nBASE_HASH: deadbeef\n<<<FILE>>>\nnew\n<<<END>>>',
        ]),
        DenyingExecutor(),
        workspace: ws,
        permissions: const {Operation.read, Operation.write},
        confirm: (_) async => true,
        confirmPatch: (_) async => true,
      );
      final r = (await runner.run(
        't',
        language: 'English',
        authorized: const {Operation.read, Operation.write},
      )).results.single;
      expect(r.state, VerificationState.inconclusive);
      expect(ws.files['lib/a.dart'], 'old');
    });

    test('duplicate PATCH headers rejected by parser', () {
      expect(
        parseFileProposal(
          'PATCH: lib/a.dart\nPATCH: lib/b.dart\n'
          'BASE_HASH: 0123abcd\n<<<FILE>>>\nx\n<<<END>>>',
        ),
        isNull,
      );
      expect(
        parseFileProposal('PATCH: lib/a.dart\n<<<FILE>>>\nx\n<<<END>>>'),
        isNull,
      );
    });

    test('file changed after approval is not overwritten', () async {
      final ws = InMemoryWorkspace({'lib/a.dart': 'old'});
      final runner = SupervisedTaskRunner(
        Scripted([
          'CHANGE: lib/a.dart :: update',
          'PATCH: lib/a.dart\nBASE_HASH: ${contentHash('old')}\n'
              '<<<FILE>>>\nnew\n<<<END>>>',
        ]),
        DenyingExecutor(),
        workspace: ws,
        permissions: const {Operation.read, Operation.write},
        confirm: (_) async => true,
        confirmPatch: (_) async {
          // Someone else edits the file while approval is on screen.
          ws.files['lib/a.dart'] = 'someone else';
          return true;
        },
      );
      final r = (await runner.run(
        't',
        language: 'English',
        authorized: const {Operation.read, Operation.write},
      )).results.single;
      expect(r.state, VerificationState.rejected);
      expect(ws.files['lib/a.dart'], 'someone else');
    });

    test('diff shows context and hunk header', () {
      final before = [for (var i = 1; i <= 10; i++) 'line$i'].join('\n');
      final after = before.replaceFirst('line5', 'changed5');
      final diff = unifiedDiff('lib/a.dart', before, after);
      expect(diff, contains('@@ -2,7 +2,7 @@'));
      expect(diff, contains(' line4'));
      expect(diff, contains('-line5'));
      expect(diff, contains('+changed5'));
      expect(diff, contains(' line6'));
    });
  });
  blockers();
}

void blockers() {
  group('robot-team blockers', () {
    test('fix round cannot write without Operation.write', () async {
      final ws = InMemoryWorkspace({'lib/a.dart': 'old'});
      var patchAsked = false;
      final runner = SupervisedTaskRunner(
        Scripted([
          'TEST: flutter test',
          'PATCH: lib/a.dart\nBASE_HASH: ${contentHash('old')}\n'
              '<<<FILE>>>\nnew\n<<<END>>>',
        ]),
        _FailingSandbox(),
        workspace: ws,
        permissions: const {Operation.read, Operation.execute},
        confirm: (_) async => true,
        confirmPatch: (_) async {
          patchAsked = true;
          return true;
        },
      );
      final r = (await runner.run(
        't',
        language: 'English',
        authorized: const {Operation.read, Operation.execute},
      )).results.single;
      expect(r.state, VerificationState.notExecuted);
      expect(patchAsked, isFalse);
      expect(ws.files['lib/a.dart'], 'old');
    });

    test('negative/zero maxOutputChars never throws', () async {
      for (final cap in [-5, 0, 1]) {
        final executor = ProcessSandboxExecutor(
          maxOutputChars: cap,
          startProcess: (_, _) =>
              Process.start('/bin/sh', ['-c', 'printf "   x   "']),
        );
        final r = await executor.run('flutter test');
        expect(r.output.length, lessThanOrEqualTo(cap < 0 ? 0 : cap));
      }
    });

    test('pre-cancelled token never fires LLM request', () async {
      var calls = 0;
      final provider = _CountingProvider(() => calls++);
      final runner = SupervisedTaskRunner(
        provider,
        FakeSandbox(),
        confirm: (_) async => true,
      );
      final token = CancellationToken()..cancel();
      final report = await runner.run('t', language: 'English', token: token);
      expect(calls, 0);
      expect(report.conclusion, VerificationState.notExecuted);
    });

    test('cancel during patch approval prevents write', () async {
      final ws = InMemoryWorkspace({'lib/a.dart': 'old'});
      final token = CancellationToken();
      final runner = SupervisedTaskRunner(
        Scripted([
          'CHANGE: lib/a.dart :: update',
          'PATCH: lib/a.dart\nBASE_HASH: ${contentHash('old')}\n'
              '<<<FILE>>>\nnew\n<<<END>>>',
        ]),
        DenyingExecutor(),
        workspace: ws,
        permissions: const {Operation.read, Operation.write},
        confirm: (_) async => true,
        confirmPatch: (_) async {
          token.cancel();
          return true;
        },
      );
      final r = (await runner.run(
        't',
        language: 'English',
        token: token,
        authorized: const {Operation.read, Operation.write},
      )).results.single;
      expect(r.state, VerificationState.notExecuted);
      expect(ws.files['lib/a.dart'], 'old');
    });

    test('real process receives only allowlisted environment', () async {
      final executor = ProcessSandboxExecutor(
        extraEnvironment: {'LANG': 'C', 'MY_SECRET': 'nope'},
        startProcess: (argv, env) => Process.start(
          '/usr/bin/env',
          [],
          environment: env,
          includeParentEnvironment: false,
        ),
      );
      final r = await executor.run('flutter test');
      expect(r.state, VerificationState.approved);
      expect(r.output, contains('LANG=C'));
      expect(r.output, isNot(contains('MY_SECRET')));
    });

    test('multi-hunk diff separates distant changes', () {
      final before = [for (var i = 1; i <= 30; i++) 'line$i'].join('\n');
      final after = before
          .replaceFirst('line2', 'changed2')
          .replaceFirst('line29', 'changed29');
      final diff = unifiedDiff('lib/a.dart', before, after);
      expect('@@'.allMatches(diff).length, 4); // two hunk headers
      expect(diff, contains('-line2'));
      expect(diff, contains('+changed29'));
      expect(diff, isNot(contains(' line15')));
    });
  });
}

class _FailingSandbox implements SandboxExecutor {
  @override
  Future<ExecResult> run(
    String command, {
    CancellationToken? token,
    Duration? timeout,
  }) async => const ExecResult(VerificationState.rejected, 'fail', exitCode: 1);
}

class _CountingProvider implements LlmProvider {
  _CountingProvider(this.onCall);
  final void Function() onCall;
  @override
  Future<String> complete(List<ChatMessage> m, {String? system}) async {
    onCall();
    return 'READ: lib/a.dart';
  }
}
