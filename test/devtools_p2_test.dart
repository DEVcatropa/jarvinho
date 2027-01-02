import 'package:flutter_test/flutter_test.dart';
import 'package:jarvinho/core/llm/llm_provider.dart';
import 'package:jarvinho/features/devtools/architecture_analysis.dart';
import 'package:jarvinho/features/devtools/auto_documentation.dart';
import 'package:jarvinho/features/devtools/bug_fix.dart';
import 'package:jarvinho/features/devtools/dependency_analysis.dart';
import 'package:jarvinho/features/devtools/git_insight.dart';
import 'package:jarvinho/features/devtools/patch_rollback.dart';
import 'package:jarvinho/features/devtools/targeted_tests.dart';
import 'package:jarvinho/features/sentinel/sentinel.dart';
import 'package:jarvinho/features/tasks/task_runner.dart';

class _Scripted implements LlmProvider {
  _Scripted(this.replies);
  final List<String> replies;
  int i = 0;
  @override
  Future<String> complete(List<ChatMessage> m, {String? system}) async =>
      replies[i < replies.length ? i++ : replies.length - 1];
}

class _FakeSandbox implements SandboxExecutor {
  _FakeSandbox(this.states, {this.output = 'test failed'});
  final List<VerificationState> states;
  final String output;
  int i = 0;
  final ran = <String>[];
  @override
  Future<ExecResult> run(
    String command, {
    CancellationToken? token,
    Duration? timeout,
  }) async {
    ran.add(command);
    final state = states[i < states.length ? i++ : states.length - 1];
    return ExecResult(
      state,
      state == VerificationState.approved ? 'all green' : output,
      exitCode: state == VerificationState.approved ? 0 : 1,
    );
  }
}

void main() {
  group('29 smart Git', () {
    test('diff analyzed with summary, risks and commit suggestion', () {
      final insight = analyzeGitChange(
        statusOutput:
            ' M lib/features/tasks/task_runner.dart\n'
            '?? notes.txt\n',
        diffOutput:
            'diff --git a/lib/features/tasks/task_runner.dart '
            'b/lib/features/tasks/task_runner.dart\n'
            '--- a/lib/features/tasks/task_runner.dart\n'
            '+++ b/lib/features/tasks/task_runner.dart\n'
            '@@ -1,2 +1,2 @@\n'
            '-old line\n'
            '+new line\n'
            ' context\n',
      );
      expect(insight.summary, contains('2 path(s) changed'));
      expect(insight.summary, contains('+1 -1'));
      expect(
        insight.risks.map((r) => r.detail).join(' '),
        contains('no test file changed'),
      );
      expect(insight.suggestedCommitMessage, startsWith('feat(tasks):'));
      expect(insight.hasConflicts, isFalse);
    });

    test('conflict detected before merge from status and markers', () {
      final insight = analyzeGitChange(
        statusOutput: 'UU lib/a.dart\nAA lib/b.dart\n',
        diffOutput:
            'diff --git a/lib/c.dart b/lib/c.dart\n'
            '+++ b/lib/c.dart\n'
            '+<<<<<<< HEAD\n'
            '+=======\n'
            '+>>>>>>> branch\n',
      );
      expect(insight.hasConflicts, isTrue);
      expect(
        insight.conflictedPaths,
        containsAll(['lib/a.dart', 'lib/b.dart', 'lib/c.dart']),
      );
      expect(insight.risks.first.severity, 'high');
    });

    test('secret-like additions flagged, content never kept', () {
      final insight = analyzeGitChange(
        statusOutput: ' M lib/config.dart\n',
        diffOutput:
            'diff --git a/lib/config.dart b/lib/config.dart\n'
            '+++ b/lib/config.dart\n'
            '+const k = "sk-1234567890abcdef";\n',
      );
      expect(
        insight.risks.map((r) => r.detail).join(' '),
        contains('look like secrets'),
      );
      expect(
        insight.files.single.addedLines.join(' '),
        isNot(contains('sk-1234567890abcdef')),
      );
    });

    test('unsafe paths in status are skipped, renames parsed', () {
      final entries = parseGitStatusPorcelain(
        ' M ../outside.dart\n'
        'R  lib/old.dart -> lib/new.dart\n'
        ' M .env\n',
      );
      expect(entries.map((e) => e.path), ['lib/new.dart']);
      expect(entries.single.previousPath, 'lib/old.dart');
    });
  });

  group('30 auto rollback', () {
    test('patch that breaks verification is reverted and verified', () async {
      final ws = InMemoryDeletableWorkspace({'lib/a.dart': 'original'});
      const patch = FilePatch('lib/a.dart', 'original', 'broken');
      final snapshot = await PatchSnapshot.capture(ws, ['lib/a.dart']);
      await ws.writeFile('lib/a.dart', 'broken');
      final report = await rollbackPatches(
        workspace: ws,
        snapshot: snapshot,
        patches: [patch],
        reason: 'retest rejected',
      );
      expect(report.fullyRestored, isTrue);
      expect(ws.files['lib/a.dart'], 'original');
    });

    test('file with later user change is not touched', () async {
      final ws = InMemoryDeletableWorkspace({'lib/a.dart': 'original'});
      const patch = FilePatch('lib/a.dart', 'original', 'patched');
      final snapshot = await PatchSnapshot.capture(ws, ['lib/a.dart']);
      await ws.writeFile('lib/a.dart', 'user work after patch');
      final report = await rollbackPatches(
        workspace: ws,
        snapshot: snapshot,
        patches: [patch],
        reason: 'retest rejected',
      );
      expect(report.fullyRestored, isFalse);
      expect(report.entries.single.outcome, RollbackOutcome.conflictUntouched);
      expect(ws.files['lib/a.dart'], 'user work after patch');
    });

    test('created file removed only by deletable workspace', () async {
      const patch = FilePatch('lib/new.dart', '', 'created');
      final ws = InMemoryDeletableWorkspace();
      final snapshot = await PatchSnapshot.capture(ws, ['lib/new.dart']);
      await ws.writeFile('lib/new.dart', 'created');
      final report = await rollbackPatches(
        workspace: ws,
        snapshot: snapshot,
        patches: [patch],
        reason: 'retest rejected',
      );
      expect(report.fullyRestored, isTrue);
      expect(ws.files.containsKey('lib/new.dart'), isFalse);

      final plain = InMemoryWorkspace();
      final snapshot2 = await PatchSnapshot.capture(plain, ['lib/new.dart']);
      await plain.writeFile('lib/new.dart', 'created');
      final report2 = await rollbackPatches(
        workspace: plain,
        snapshot: snapshot2,
        patches: [patch],
        reason: 'retest rejected',
      );
      expect(
        report2.entries.single.outcome,
        RollbackOutcome.createdFileRemains,
      );
      expect(report2.fullyRestored, isFalse);
    });

    test('runner rolls back a fix patch when retest still fails', () async {
      final sandbox = _FakeSandbox([
        VerificationState.rejected,
        VerificationState.rejected,
        VerificationState.rejected,
      ]);
      final ws = InMemoryWorkspace({'lib/a.dart': 'expect(1, 2);'});
      final runner = SupervisedTaskRunner(
        _Scripted([
          'TEST: flutter test',
          'PATCH: lib/a.dart\n'
              'BASE_HASH: ${contentHash('expect(1, 2);')}\n'
              '<<<FILE>>>\nexpect(1, 1);\n<<<END>>>',
          'PATCH: lib/a.dart\n'
              'BASE_HASH: ${contentHash('expect(1, 2);')}\n'
              '<<<FILE>>>\nexpect(2, 2);\n<<<END>>>',
        ]),
        sandbox,
        workspace: ws,
        maxFixRounds: 2,
        autoRollback: true,
        permissions: const {Operation.read, Operation.write, Operation.execute},
        confirm: (_) async => false,
        confirmPatch: (_) async => true,
      );
      final report = await runner.run(
        'fix tests',
        language: 'Português',
        authorized: const {Operation.read, Operation.write, Operation.execute},
      );
      // Both fix attempts failed verification, so the original
      // content is back — not the last broken patch.
      expect(ws.files['lib/a.dart'], 'expect(1, 2);');
      expect(report.results.single.output, contains('rollback'));
      expect(report.results.single.state, VerificationState.rejected);
    });
  });

  group('31 dependency analysis (Sentinel reuse)', () {
    const lock = '''
packages:
  http:
    dependency: "direct main"
    description:
      name: http
    source: hosted
    version: "1.2.0"
  old_pkg:
    dependency: transitive
    description:
      name: old_pkg
    source: hosted
    version: "0.1.0"
''';

    test('report lists dependency, risk and suggested action', () {
      final inventory = parseManifest('pubspec.lock', lock);
      final http = inventory.components.firstWhere((c) => c.name == 'http');
      final report = analyzeDependencies(
        inventory: inventory,
        vulnerabilities: {
          http.key: [
            const Vulnerability(
              id: 'GHSA-test',
              severity: 8,
              fixedVersion: '1.3.0',
            ),
          ],
        },
        constraints: {'http': '^1.2.0'},
        outdated: parsePubOutdatedJson(
          '{"packages":[{"package":"old_pkg","kind":"transitive",'
          '"current":{"version":"0.1.0"},'
          '"resolvable":{"version":"0.1.0"},'
          '"latest":{"version":"2.0.0"}}]}',
        ),
      );
      final first = report.entries.first;
      expect(first.name, 'http');
      expect(first.risk, DependencyRisk.vulnerable);
      expect(first.suggestedAction, contains('1.3.0'));
      final old = report.entries.firstWhere((e) => e.name == 'old_pkg');
      expect(old.risk, DependencyRisk.incompatible);
      expect(old.suggestedAction, contains('Incompatible'));
      expect(report.summary, contains('need attention'));
    });

    test('fixed version outside constraint is called out', () {
      final inventory = parseManifest('pubspec.lock', lock);
      final http = inventory.components.firstWhere((c) => c.name == 'http');
      final report = analyzeDependencies(
        inventory: inventory,
        vulnerabilities: {
          http.key: [
            const Vulnerability(
              id: 'GHSA-test',
              severity: 9,
              fixedVersion: '2.0.0',
            ),
          ],
        },
        constraints: {'http': '^1.2.0'},
      );
      final entry = report.entries.first;
      expect(entry.detail, contains('outside constraint'));
      expect(entry.suggestedAction, contains('Widen the constraint'));
    });

    test('pubspec constraints and outdated JSON parsing are safe', () {
      final constraints = parsePubspecConstraints(
        'name: x\ndependencies:\n  http: ^1.2.0\n  flutter:\n'
        '    sdk: flutter\ndev_dependencies:\n  test: ">=1.0.0 <2.0.0"\n',
      );
      expect(constraints['http'], '^1.2.0');
      expect(constraints['test'], '>=1.0.0 <2.0.0');
      expect(constraintAllows('^1.2.0', '1.9.0'), isTrue);
      expect(constraintAllows('^1.2.0', '2.0.0'), isFalse);
      expect(constraintAllows('^0.2.0', '0.3.0'), isFalse);
      expect(parsePubOutdatedJson('not json'), isEmpty);
      expect(parsePubOutdatedJson('{"packages":"x"}'), isEmpty);
    });

    test('abandoned heuristic surfaces as suspicious', () {
      final inventory = parseManifest('pubspec.lock', lock);
      final report = analyzeDependencies(
        inventory: inventory,
        lastPublished: {'old_pkg': DateTime(2020)},
        now: DateTime(2027),
      );
      final old = report.entries.firstWhere((e) => e.name == 'old_pkg');
      expect(old.risk, DependencyRisk.suspicious);
      expect(old.detail, contains('abandoned'));
    });
  });

  group('32 targeted tests', () {
    test('selection by changed files, full gate before delivery', () {
      final plan = selectTargetedTests(
        changedFiles: ['lib/features/tasks/task_runner.dart'],
        knownFiles: {'test/task_runner_test.dart'},
      );
      expect(plan.testFiles, ['test/task_runner_test.dart']);
      expect(plan.targetedCommand, 'flutter test test/task_runner_test.dart');
      expect(isAllowedCommand(plan.targetedCommand!), isTrue);
      expect(plan.finalGateCommand, 'flutter test');
      expect(plan.requiresFullSuite, isFalse);
    });

    test('verified-empty knownFiles selects no convention guess', () {
      // Regression: a missing conventional test file must not become
      // a test command (it would fail validation and roll back a
      // good fix).
      final plan = selectTargetedTests(
        changedFiles: ['lib/a.dart'],
        knownFiles: const {},
      );
      expect(plan.testFiles, isEmpty);
      expect(plan.targetedCommand, isNull);
    });

    test('import graph selects tests convention would miss', () {
      final plan = selectTargetedTests(
        changedFiles: ['lib/core/security.dart'],
        knownFiles: {'test/security_test.dart', 'test/other_test.dart'},
        fileContents: {
          'test/other_test.dart':
              "import 'package:jarvinho/core/security.dart';\n",
          'lib/features/x/y.dart': "import '../../core/security.dart';\n",
          'test/y_test.dart': "import 'package:jarvinho/features/x/y.dart';\n",
        },
      );
      expect(
        plan.testFiles,
        containsAll(['test/other_test.dart', 'test/y_test.dart']),
      );
      expect(
        plan.reasons.map((r) => r.reason).join(' '),
        contains('imports lib/core/security.dart (changed)'),
      );
    });

    test('build config and shared helpers require the full suite', () {
      expect(
        selectTargetedTests(changedFiles: ['pubspec.yaml']).requiresFullSuite,
        isTrue,
      );
      expect(
        selectTargetedTests(changedFiles: ['test/helpers.dart'])
            .requiresFullSuite,
        isTrue,
      );
      final docsOnly = selectTargetedTests(
        changedFiles: ['docs/BACKLOG_40.md'],
      );
      expect(docsOnly.requiresFullSuite, isFalse);
      expect(docsOnly.testFiles, isEmpty);
    });

    test('targeted failure stops before the gate; gate runs on pass', () async {
      final plan = selectTargetedTests(
        changedFiles: ['lib/a.dart'],
        knownFiles: {'test/a_test.dart'},
      );
      final failing = _FakeSandbox([VerificationState.rejected]);
      final report = await runTargetedTests(
        executor: failing,
        plan: plan,
        runFinalGate: true,
      );
      expect(failing.ran, ['flutter test test/a_test.dart']);
      expect(report.gate, isNull);
      expect(report.state, VerificationState.rejected);

      final passing = _FakeSandbox([
        VerificationState.approved,
        VerificationState.approved,
      ]);
      final report2 = await runTargetedTests(
        executor: passing,
        plan: plan,
        runFinalGate: true,
      );
      expect(passing.ran, ['flutter test test/a_test.dart', 'flutter test']);
      expect(report2.summary, contains('full-suite gate: approved'));
    });
  });

  group('33 supervised bug fixing', () {
    const failureOutput =
        '00:01 +0 -1: adds numbers [E]\n'
        '  Expected: <2>\n  Actual: <3>\n'
        '  package:jarvinho/features/calc/calc.dart 10:5  add\n'
        '  (lib/features/calc/calc.dart:10)\n';

    test('probable cause from failure output, secrets redacted', () {
      final analysis = analyzeFailure(
        '$failureOutput token=sk-1234567890abcdef\n',
      );
      expect(analysis.frames.first, 'lib/features/calc/calc.dart:10');
      expect(analysis.probableCauses.join(' '), contains('Assertion'));
      expect(
        analysis.probableCauses.join(' '),
        isNot(contains('sk-1234567890abcdef')),
      );
    });

    test('full flow: reproduce, approve diff, validate, fixed', () async {
      final ws = InMemoryDeletableWorkspace({
        'lib/features/calc/calc.dart': 'int add() => 3;',
      });
      final sandbox = _FakeSandbox([
        VerificationState.rejected,
        VerificationState.approved,
      ], output: failureOutput);
      FilePatch? shown;
      final report = await runSupervisedBugFix(
        bug: const BugReport(
          title: 'add returns 3',
          regressionCommand: 'flutter test test/calc_test.dart',
        ),
        executor: sandbox,
        workspace: ws,
        propose: (_) async =>
            'PATCH: lib/features/calc/calc.dart\n'
            'BASE_HASH: ${contentHash('int add() => 3;')}\n'
            '<<<FILE>>>\nint add() => 2;\n<<<END>>>',
        confirmPatch: (patch) async {
          shown = patch;
          return true;
        },
        authorized: const {Operation.read, Operation.write, Operation.execute},
      );
      expect(report.state, VerificationState.approved);
      expect(shown?.diff, contains('+int add() => 2;'));
      expect(ws.files['lib/features/calc/calc.dart'], 'int add() => 2;');
      expect(sandbox.ran.first, 'flutter test test/calc_test.dart');
    });

    test('not reproduced: nothing proposed or changed', () async {
      final ws = InMemoryDeletableWorkspace({'lib/a.dart': 'x'});
      var proposed = false;
      final report = await runSupervisedBugFix(
        bug: const BugReport(
          title: 'ghost bug',
          regressionCommand: 'flutter test test/a_test.dart',
          suspectedFile: 'lib/a.dart',
        ),
        executor: _FakeSandbox([VerificationState.approved]),
        workspace: ws,
        propose: (_) async {
          proposed = true;
          return null;
        },
        confirmPatch: (_) async => true,
        authorized: const {Operation.read, Operation.write, Operation.execute},
      );
      expect(report.state, VerificationState.inconclusive);
      expect(report.summary, contains('not reproduced'));
      expect(proposed, isFalse);
      expect(ws.files['lib/a.dart'], 'x');
    });

    test('fix that still fails is rolled back', () async {
      final ws = InMemoryDeletableWorkspace({
        'lib/features/calc/calc.dart': 'int add() => 3;',
      });
      final sandbox = _FakeSandbox([
        VerificationState.rejected,
        VerificationState.rejected,
      ], output: failureOutput);
      final report = await runSupervisedBugFix(
        bug: const BugReport(
          title: 'add returns 3',
          regressionCommand: 'flutter test test/calc_test.dart',
        ),
        executor: sandbox,
        workspace: ws,
        propose: (_) async =>
            'PATCH: lib/features/calc/calc.dart\n'
            'BASE_HASH: ${contentHash('int add() => 3;')}\n'
            '<<<FILE>>>\nint add() => 4;\n<<<END>>>',
        confirmPatch: (_) async => true,
        authorized: const {Operation.read, Operation.write, Operation.execute},
      );
      expect(report.state, VerificationState.rejected);
      expect(report.rollback?.fullyRestored, isTrue);
      expect(ws.files['lib/features/calc/calc.dart'], 'int add() => 3;');
    });

    test('unapproved or unauthorized fix is never applied', () async {
      final ws = InMemoryDeletableWorkspace({
        'lib/features/calc/calc.dart': 'int add() => 3;',
      });
      final report = await runSupervisedBugFix(
        bug: const BugReport(
          title: 'add returns 3',
          regressionCommand: 'flutter test test/calc_test.dart',
        ),
        executor: _FakeSandbox([
          VerificationState.rejected,
        ], output: failureOutput),
        workspace: ws,
        propose: (_) async =>
            'PATCH: lib/features/calc/calc.dart\n'
            'BASE_HASH: ${contentHash('int add() => 3;')}\n'
            '<<<FILE>>>\nint add() => 2;\n<<<END>>>',
        confirmPatch: (_) async => false,
        authorized: const {Operation.read, Operation.write, Operation.execute},
      );
      expect(report.state, VerificationState.notExecuted);
      expect(ws.files['lib/features/calc/calc.dart'], 'int add() => 3;');

      final denied = await runSupervisedBugFix(
        bug: const BugReport(
          title: 'x',
          regressionCommand: 'flutter test; rm -rf /',
        ),
        executor: _FakeSandbox([VerificationState.approved]),
        workspace: ws,
        propose: (_) async => null,
        confirmPatch: null,
        authorized: const {Operation.read, Operation.write, Operation.execute},
      );
      expect(denied.state, VerificationState.rejected);
      expect(denied.summary, contains('not an allowlisted test command'));
    });
  });

  group('34 architectural analysis', () {
    test('metrics, coupling, duplication, cycle and layering', () {
      final shared = List.generate(
        8,
        (i) => '  final value$i = computeSomething($i, other);',
      ).join('\n');
      final report = analyzeArchitecture({
        'lib/core/a.dart':
            "import '../features/x/b.dart';\nclass A {\n$shared\n}\n",
        'lib/features/x/b.dart':
            "import '../../core/a.dart';\nclass B {\n$shared\n}\n",
        'lib/features/y/c.dart': "import '../x/b.dart';\nclass C {}\n",
      });
      expect(report.cycles, isNotEmpty);
      final kinds = report.candidates.map((c) => c.kind).toSet();
      expect(kinds, containsAll(['cycle', 'layering', 'duplication']));
      expect(report.summary, contains('3 files'));
      final b = report.files.firstWhere(
        (f) => f.path == 'lib/features/x/b.dart',
      );
      expect(b.fanIn, 2);
      expect(b.imports, ['lib/core/a.dart']);
    });

    test('oversized component is a refactor candidate with metrics', () {
      final big = StringBuffer('class Big {\n');
      for (var i = 0; i < 700; i++) {
        big.writeln('  int method$i() => $i;');
      }
      big.writeln('}');
      final report = analyzeArchitecture({'lib/big.dart': big.toString()});
      final candidate = report.candidates.first;
      expect(candidate.kind, 'oversized');
      expect(candidate.detail, contains('code lines'));
      expect(report.files.single.declarations, 1);
    });
  });

  group('35 automatic documentation', () {
    test('public API change without doc is flagged; documented is not', () {
      final report = checkDocumentationSync(
        before: {'lib/api.dart': '/// Old.\nclass Old {}\n'},
        after: {
          'lib/api.dart':
              '/// Old.\nclass Old {}\n'
              'class NewThing {}\n'
              '/// Documented.\nclass Documented {}\n'
              'int computeAnswer() => 42;\n',
        },
        docsText: 'computeAnswer is described here',
      );
      expect(report.inSync, isFalse);
      expect(report.flagged.map((c) => c.declaration.name), ['NewThing']);
      final draft = draftDocumentation(report);
      expect(draft, contains('### `NewThing` (class)'));
      expect(draft, contains('TODO'));
      expect(draft, contains('Documented.'));
    });

    test('removed and signature-changed API are reported', () {
      final report = checkDocumentationSync(
        before: {
          'lib/api.dart':
              '/// Gone.\nclass Gone {}\n'
              '/// F.\nint f(int a) => a;\n',
        },
        after: {'lib/api.dart': '/// F.\nint f(int a, int b) => a + b;\n'},
      );
      final byName = {
        for (final c in report.changes) c.declaration.name: c.change,
      };
      expect(byName['Gone'], ApiChangeKind.removed);
      expect(byName['f'], ApiChangeKind.signatureChanged);
      // Removals are reported but not flagged as undocumented.
      expect(report.flagged, isEmpty);
    });

    test('private declarations are not public API', () {
      final decls = extractPublicDeclarations(
        'class _Private {}\nclass Public {}\nint _hidden() => 1;\n',
      );
      expect(decls.map((d) => d.name), ['Public']);
    });
  });
}
