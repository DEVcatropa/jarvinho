// Targeted test selection (backlog #32). Usage:
//   dart run tool/select_tests.dart <changed-file>...
//   dart run tool/select_tests.dart --since <gitRef>
// Prints the development test command and why each test was picked.
// The delivery gate is always the full suite: `flutter test`.
import 'dart:io';

import 'package:jarvinho/features/tasks/test_selection.dart';

Future<void> main(List<String> args) async {
  var changed = args;
  if (args.length == 2 && args.first == '--since') {
    final result = await Process.run('git', ['diff', '--name-only', args[1]]);
    if (result.exitCode != 0) {
      stderr.writeln('select_tests: git diff failed for ${args[1]}');
      exit(2);
    }
    changed = (result.stdout as String)
        .split('\n')
        .where((l) => l.isNotEmpty)
        .toList();
  }
  final tests = <String>[];
  final sources = <String, String>{};
  await for (final entity in Directory('test').list(recursive: true)) {
    if (entity is File && entity.path.endsWith('_test.dart')) {
      final path = entity.path.replaceAll('\\', '/');
      tests.add(path);
      sources[path] = await entity.readAsString();
    }
  }
  final librarySources = <String, String>{};
  await for (final entity in Directory('lib').list(recursive: true)) {
    if (entity is File && entity.path.endsWith('.dart')) {
      librarySources[entity.path.replaceAll('\\', '/')] = await entity
          .readAsString();
    }
  }
  final selection = selectTargetedTests(
    changed,
    tests,
    testSources: sources,
    librarySources: librarySources,
  );
  if (selection.fullSuite) {
    stdout.writeln(
      'full suite required: ${selection.fullSuiteReason}\n'
      '${TestSelection.finalGateCommand}',
    );
  } else if (selection.tests.isEmpty) {
    stdout.writeln(
      'no tests affected (docs-only); final gate still runs: '
      '${TestSelection.finalGateCommand}',
    );
  } else {
    for (final t in selection.tests) {
      stdout.writeln('$t — ${selection.reasons[t]}');
    }
    stdout.writeln(selection.command);
    stdout.writeln('final gate: ${TestSelection.finalGateCommand}');
  }
}
