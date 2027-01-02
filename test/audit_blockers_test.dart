import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvinho/core/security.dart';
import 'package:jarvinho/features/tasks/process_executor_io.dart';
import 'package:jarvinho/features/tasks/task_runner.dart';

void main() {
  group('cat/ls symlink escape (blocker 1)', () {
    test('cat and ls are not in the allowlist at all', () {
      for (final cmd in [
        'cat lib/main.dart',
        'cat link.txt',
        'ls',
        'ls lib',
        'ls linkdir',
      ]) {
        expect(isAllowedCommand(cmd), isFalse, reason: cmd);
        expect(parseAllowedCommand(cmd), isNull, reason: cmd);
      }
    });

    test(
      'executor cannot read outside secret through in-workspace symlink',
      () async {
        final outside = await Directory.systemTemp.createTemp('outside');
        final workspace = await Directory.systemTemp.createTemp('workspace');
        addTearDown(() async {
          await outside.delete(recursive: true);
          await workspace.delete(recursive: true);
        });
        await File('${outside.path}/secret.txt')
            .writeAsString('TOP-SECRET-OUTSIDE');
        await Link('${workspace.path}/link.txt')
            .create('${outside.path}/secret.txt');
        await Link('${workspace.path}/linkdir').create(outside.path);

        final executor = ProcessSandboxExecutor(
          workingDirectory: workspace.path,
        );
        for (final cmd in ['cat link.txt', 'ls linkdir', 'ls']) {
          final result = await executor.run(cmd);
          expect(result.state, VerificationState.rejected, reason: cmd);
          expect(result.output, isNot(contains('TOP-SECRET-OUTSIDE')));
          expect(result.output, isNot(contains('secret.txt')));
        }
      },
    );
  });

  group('grandchild holding stdout (blocker 2)', () {
    ProcessSandboxExecutor spawner() => ProcessSandboxExecutor(
      killGrace: const Duration(milliseconds: 200),
      drainGrace: const Duration(milliseconds: 300),
      startProcess: (_, _) =>
          Process.start('/bin/sh', ['-c', 'sleep 10 & echo started; wait']),
    );

    test('timeout returns despite grandchild inheriting stdout', () async {
      final sw = Stopwatch()..start();
      final result = await spawner().run(
        'flutter test',
        timeout: const Duration(milliseconds: 300),
      );
      expect(result.state, VerificationState.timeout);
      expect(sw.elapsed, lessThan(const Duration(seconds: 5)));
    });

    test('cancel returns despite grandchild inheriting stdout', () async {
      final token = CancellationToken();
      final sw = Stopwatch()..start();
      final future = spawner().run('flutter test', token: token);
      Timer(const Duration(milliseconds: 300), token.cancel);
      final result = await future;
      expect(result.state, VerificationState.notExecuted);
      expect(sw.elapsed, lessThan(const Duration(seconds: 5)));
    });

    test('normal exit with pipe-holding grandchild does not hang', () async {
      final executor = ProcessSandboxExecutor(
        drainGrace: const Duration(milliseconds: 300),
        startProcess: (_, _) =>
            Process.start('/bin/sh', ['-c', 'sleep 10 & echo done']),
      );
      final sw = Stopwatch()..start();
      final result = await executor.run('flutter test');
      expect(result.state, VerificationState.approved);
      expect(result.output, contains('done'));
      expect(sw.elapsed, lessThan(const Duration(seconds: 5)));
    });
  });

  group('MCP classifier network operation', () {
    test('fetch/scrape/crawl require network, not read', () {
      for (final tool in [
        'fetch_url',
        'firecrawl_scrape',
        'firecrawl_crawl',
        'web_fetch',
        'scrape_page',
      ]) {
        expect(classifyToolOperation(tool), Operation.network, reason: tool);
      }
    });

    test('plain reads stay read; destructive fetch stays delete', () {
      expect(classifyToolOperation('read_file'), Operation.read);
      expect(classifyToolOperation('list_tools'), Operation.read);
      expect(classifyToolOperation('fetch_and_delete'), Operation.delete);
    });
  });
}
