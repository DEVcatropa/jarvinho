// Consolidated devtools tests: the #86-only parts ported onto the
// #87 skeleton (local Git analysis, dependency constraints, transitive
// test graph, architecture cycles/layering, documentation draft,
// bug-fix authorization) plus the mandatory deletion gate.
//
// Adversarial core: rollback deleting a patch-created file and the
// bug-fix delete path must require Operation.delete or explicit
// consent naming the deletion. Write + execute alone never delete.
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvinho/core/llm/llm_provider.dart';
import 'package:jarvinho/features/analysis/api_docs.dart';
import 'package:jarvinho/features/analysis/architecture.dart';
import 'package:jarvinho/features/devtools/git_insight.dart';
import 'package:jarvinho/features/sentinel/dependency_report.dart';
import 'package:jarvinho/features/sentinel/sentinel.dart';
import 'package:jarvinho/features/tasks/bug_fix.dart';
import 'package:jarvinho/features/tasks/rollback.dart';
import 'package:jarvinho/features/tasks/task_runner.dart';
import 'package:jarvinho/features/tasks/test_selection.dart';

class _FakeProvider implements LlmProvider {
  _FakeProvider(this.replies);
  final List<String> replies;
  var calls = 0;
  @override
  Future<String> complete(List<ChatMessage> m, {String? system}) async =>
      replies[calls++ % replies.length];
}

class _ScriptedExecutor implements SandboxExecutor {
  _ScriptedExecutor(this.results);
  final List<ExecResult> results;
  final commands = <String>[];
  var _i = 0;
  @override
  Future<ExecResult> run(
    String command, {
    CancellationToken? token,
    Duration? timeout,
  }) async {
    commands.add(command);
    return results[_i++ % results.length];
  }
}

const _fail = ExecResult(
  VerificationState.rejected,
  'Expected: 2 Actual: 3 failure',
  exitCode: 1,
);
const _pass = ExecResult(VerificationState.approved, 'ok', exitCode: 0);

void main() {
  group('#29 local smart Git (ported from #86)', () {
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
            '+const k = "sk-${'1' * 20}";\n',
      );
      expect(
        insight.risks.map((r) => r.detail).join(' '),
        contains('look like secrets'),
      );
      expect(
        insight.files.single.addedLines.join(' '),
        isNot(contains('sk-${'1' * 20}')),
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

  group('#30/#33 deletion gate (default-deny)', () {
    test(
      'adversarial: write+execute alone cannot delete a created file',
      () async {
        final ws = InMemoryWorkspace({
          'lib/a.dart': 'ours',
          'lib/new.dart': 'created by patch',
        });
        final report = await rollbackSnapshots(
          ws,
          const [
            FileSnapshot('lib/a.dart', before: 'original', after: 'ours'),
            FileSnapshot(
              'lib/new.dart',
              before: null,
              after: 'created by patch',
            ),
          ],
          // Everything except delete: still not enough.
          authorized: const {
            Operation.read,
            Operation.write,
            Operation.execute,
            Operation.network,
          },
        );
        // Restoring a pre-existing file is a write and still happens.
        expect(ws.files['lib/a.dart'], 'original');
        // The patch-created file is kept, and the report says so.
        expect(ws.files['lib/new.dart'], 'created by patch');
        expect(report.keptDeleteNotAuthorized, ['lib/new.dart']);
        expect(report.clean, isFalse);
        expect(
          report.entries.first.outcome,
          RollbackOutcome.skippedDeleteNotAuthorized,
        );
        expect(report.summary, contains('skippedDeleteNotAuthorized'));
      },
    );

    test('no authorization at all also cannot delete (default)', () async {
      final ws = InMemoryWorkspace({'lib/new.dart': 'created by patch'});
      final report = await rollbackSnapshots(ws, const [
        FileSnapshot('lib/new.dart', before: null, after: 'created by patch'),
      ]);
      expect(ws.files.containsKey('lib/new.dart'), isTrue);
      expect(report.clean, isFalse);
    });

    test('Operation.delete authorizes deleting the created file', () async {
      final ws = InMemoryWorkspace({'lib/new.dart': 'created by patch'});
      final report = await rollbackSnapshots(
        ws,
        const [
          FileSnapshot('lib/new.dart', before: null, after: 'created by patch'),
        ],
        authorized: const {Operation.delete},
      );
      expect(ws.files.containsKey('lib/new.dart'), isFalse);
      expect(report.clean, isTrue);
    });

    test('explicit deletion consent authorizes the delete', () async {
      final ws = InMemoryWorkspace({'lib/new.dart': 'created by patch'});
      final report = await rollbackSnapshots(
        ws,
        const [
          FileSnapshot('lib/new.dart', before: null, after: 'created by patch'),
        ],
        authorized: const {Operation.write, Operation.execute},
        deletionConsented: true,
      );
      expect(ws.files.containsKey('lib/new.dart'), isFalse);
      expect(report.clean, isTrue);
    });

    test(
      'runner: write+execute run keeps patch-created file on rollback',
      () async {
        final ws = InMemoryWorkspace({});
        final provider = _FakeProvider([
          'CHANGE: lib/new.dart :: create it\nTEST: flutter test',
          'PATCH: lib/new.dart\nBASE_HASH: ${contentHash('')}\n'
              '<<<FILE>>>\ncreated\n<<<END>>>',
          'no patch here',
        ]);
        final runner = SupervisedTaskRunner(
          provider,
          _ScriptedExecutor([_fail]),
          confirm: (_) async => true,
          // Diff approval is NOT deletion consent.
          confirmPatch: (_) async => true,
          workspace: ws,
          permissions: const {
            Operation.read,
            Operation.write,
            Operation.execute,
          },
          maxFixRounds: 1,
        );
        final report = await runner.run(
          'create and test',
          language: 'English',
          authorized: const {
            Operation.read,
            Operation.write,
            Operation.execute,
          },
        );
        expect(ws.files['lib/new.dart'], 'created');
        expect(
          report.results.last.output,
          contains('skippedDeleteNotAuthorized'),
        );
      },
    );

    test(
      'runner: Operation.delete lets rollback remove the created file',
      () async {
        final ws = InMemoryWorkspace({});
        final provider = _FakeProvider([
          'CHANGE: lib/new.dart :: create it\nTEST: flutter test',
          'PATCH: lib/new.dart\nBASE_HASH: ${contentHash('')}\n'
              '<<<FILE>>>\ncreated\n<<<END>>>',
          'no patch here',
        ]);
        const ops = {
          Operation.read,
          Operation.write,
          Operation.execute,
          Operation.delete,
        };
        final runner = SupervisedTaskRunner(
          provider,
          _ScriptedExecutor([_fail]),
          confirm: (_) async => true,
          confirmPatch: (_) async => true,
          workspace: ws,
          permissions: ops,
          maxFixRounds: 1,
        );
        await runner.run(
          'create and test',
          language: 'English',
          authorized: ops,
        );
        expect(ws.files.containsKey('lib/new.dart'), isFalse);
      },
    );
  });

  group('#31 dependency constraints (ported from #86)', () {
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

    test('fixed version outside constraint is called out', () {
      final inventory = parseManifest('pubspec.lock', lock);
      final http = inventory.components.firstWhere((c) => c.name == 'http');
      final findings = prioritizeAll(inventory, {
        http.key: [
          const Vulnerability(
            id: 'GHSA-test',
            severity: 9,
            fixedVersion: '2.0.0',
          ),
        ],
      });
      final report = buildDependencyReport(
        inventory,
        findings: findings,
        constraints: const {'http': '^1.2.0'},
      );
      final entry = report.entries.first;
      expect(entry.component.name, 'http');
      expect(entry.risk, DependencyRisk.vulnerable);
      expect(entry.constraint, '^1.2.0');
      expect(entry.reasons.join(' '), contains('outside constraint'));
      expect(entry.action, contains('Widen the constraint'));
    });

    test('reachable fixed version suggests the plain upgrade', () {
      final inventory = parseManifest('pubspec.lock', lock);
      final http = inventory.components.firstWhere((c) => c.name == 'http');
      final findings = prioritizeAll(inventory, {
        http.key: [
          const Vulnerability(
            id: 'GHSA-test',
            severity: 8,
            fixedVersion: '1.3.0',
          ),
        ],
      });
      final report = buildDependencyReport(
        inventory,
        findings: findings,
        constraints: const {'http': '^1.2.0'},
      );
      expect(report.entries.first.action, contains('Upgrade http'));
      expect(report.entries.first.action, contains('1.3.0'));
    });

    test('pubspec constraints and constraintAllows are safe', () {
      final constraints = parsePubspecConstraints(
        'name: x\ndependencies:\n  http: ^1.2.0\n  flutter:\n'
        '    sdk: flutter\ndev_dependencies:\n  test: ">=1.0.0 <2.0.0"\n',
      );
      expect(constraints['http'], '^1.2.0');
      expect(constraints['test'], '>=1.0.0 <2.0.0');
      expect(constraintAllows('^1.2.0', '1.9.0'), isTrue);
      expect(constraintAllows('^1.2.0', '2.0.0'), isFalse);
      expect(constraintAllows('^0.2.0', '0.3.0'), isFalse);
      expect(constraintAllows('^0.2.0', '0.2.9'), isTrue);
      expect(constraintAllows('>=1.0.0 <2.0.0', '1.5.0'), isTrue);
      expect(constraintAllows('any', '9.9.9'), isTrue);
      expect(constraintAllows('', '1.0.0'), isNull);
      expect(constraintAllows('git: ../x', '1.0.0'), isNull);
    });
  });

  group('#32 transitive test graph (ported from #86)', () {
    test('test importing an intermediate that imports the change', () {
      final selection = selectTargetedTests(
        ['lib/features/x/base.dart'],
        ['test/y_test.dart', 'test/other_test.dart'],
        testSources: const {
          'test/y_test.dart': "import 'package:jarvinho/features/x/y.dart';",
          'test/other_test.dart':
              "import 'package:flutter_test/flutter_test.dart';",
        },
        librarySources: const {
          'lib/features/x/y.dart': "import 'base.dart';\nclass Y {}",
          'lib/features/x/base.dart': 'class Base {}',
        },
      );
      expect(selection.fullSuite, isFalse);
      expect(selection.tests, ['test/y_test.dart']);
      expect(
        selection.reasons['test/y_test.dart'],
        contains('depends on a changed file'),
      );
    });

    test('conventional paths cover flat and mirrored layouts', () {
      expect(conventionalTestPaths('lib/features/x/y.dart'), [
        'test/y_test.dart',
        'test/features/x/y_test.dart',
      ]);
      expect(conventionalTestPaths('docs/x.md'), isEmpty);
      expect(dartImportPaths('lib/features/x/y.dart', "import '../z.dart';"), {
        'lib/features/z.dart',
      });
    });
  });

  group('#33 bug-fix authorization (ported from #86)', () {
    BugFixFlow flow({
      required _ScriptedExecutor executor,
      required InMemoryWorkspace ws,
      Set<Operation> authorized = const {
        Operation.read,
        Operation.write,
        Operation.execute,
      },
      Future<bool> Function(String path)? confirmDeletion,
      String patchPath = 'lib/a.dart',
      String base = 'buggy',
    }) => BugFixFlow(
      provider: _FakeProvider([
        'PATCH: $patchPath\nBASE_HASH: ${contentHash(base)}\n'
            '<<<FILE>>>\nfixed\n<<<END>>>',
      ]),
      executor: executor,
      workspace: ws,
      confirmPatch: (_) async => true,
      confirmDeletion: confirmDeletion,
      authorized: authorized,
      availableTests: const ['test/a_test.dart'],
    );

    test('without execute authorization nothing runs', () async {
      final ws = InMemoryWorkspace({'lib/a.dart': 'buggy'});
      final executor = _ScriptedExecutor([_fail, _pass]);
      final report =
          await flow(
            executor: executor,
            ws: ws,
            authorized: const {Operation.read, Operation.write},
          ).run(
            description: 'bug',
            regressionCommand: 'flutter test test/a_test.dart',
            language: 'English',
          );
      expect(report.stage, BugFixStage.inconclusive);
      expect(report.evidence, contains('Operation.execute'));
      expect(executor.commands, isEmpty);
      expect(ws.files['lib/a.dart'], 'buggy');
    });

    test('without write authorization the patch is never applied', () async {
      final ws = InMemoryWorkspace({'lib/a.dart': 'buggy'});
      final report =
          await flow(
            executor: _ScriptedExecutor([_fail]),
            ws: ws,
            authorized: const {Operation.read, Operation.execute},
          ).run(
            description: 'bug',
            regressionCommand: 'flutter test test/a_test.dart',
            language: 'English',
          );
      expect(report.stage, BugFixStage.notApproved);
      expect(report.evidence, contains('Operation.write'));
      expect(ws.files['lib/a.dart'], 'buggy');
    });

    test(
      'adversarial: write+execute bug fix cannot delete created file',
      () async {
        final ws = InMemoryWorkspace({});
        final report =
            await flow(
              executor: _ScriptedExecutor([_fail, _fail]),
              ws: ws,
              patchPath: 'lib/new.dart',
              base: '',
            ).run(
              description: 'bug',
              regressionCommand: 'flutter test test/a_test.dart',
              language: 'English',
            );
        expect(report.stage, BugFixStage.rolledBack);
        // Verification failed, but deleting the created file was not
        // authorized: it remains, and the report is honest about it.
        expect(ws.files['lib/new.dart'], 'fixed');
        expect(report.rollback!.keptDeleteNotAuthorized, ['lib/new.dart']);
        expect(report.rollback!.clean, isFalse);
      },
    );

    test('confirmDeletion naming the file allows the delete', () async {
      final ws = InMemoryWorkspace({});
      String? askedAbout;
      final report =
          await flow(
            executor: _ScriptedExecutor([_fail, _fail]),
            ws: ws,
            patchPath: 'lib/new.dart',
            base: '',
            confirmDeletion: (path) async {
              askedAbout = path;
              return true;
            },
          ).run(
            description: 'bug',
            regressionCommand: 'flutter test test/a_test.dart',
            language: 'English',
          );
      expect(askedAbout, 'lib/new.dart');
      expect(report.stage, BugFixStage.rolledBack);
      expect(ws.files.containsKey('lib/new.dart'), isFalse);
      expect(report.rollback!.clean, isTrue);
    });

    test('Operation.delete allows the bug-fix rollback delete', () async {
      final ws = InMemoryWorkspace({});
      final report =
          await flow(
            executor: _ScriptedExecutor([_fail, _fail]),
            ws: ws,
            patchPath: 'lib/new.dart',
            base: '',
            authorized: const {
              Operation.read,
              Operation.write,
              Operation.execute,
              Operation.delete,
            },
          ).run(
            description: 'bug',
            regressionCommand: 'flutter test test/a_test.dart',
            language: 'English',
          );
      expect(ws.files.containsKey('lib/new.dart'), isFalse);
      expect(report.rollback!.clean, isTrue);
    });
  });

  group('#34 architecture cycles/layering (ported from #86)', () {
    test('import cycle and core->feature layering are candidates', () {
      final report = analyzeArchitecture(const {
        'lib/a.dart': "import 'b.dart';\nclass A {}",
        'lib/b.dart': "import 'a.dart';\nclass B {}",
        'lib/core/x.dart': "import '../features/y/y.dart';\nclass X {}",
        'lib/features/y/y.dart': 'class Y {}',
      });
      expect(report.cycles, hasLength(1));
      expect(report.cycles.single, containsAll(['lib/a.dart', 'lib/b.dart']));
      expect(
        report.candidates.any((c) => c.reason.contains('import cycle')),
        isTrue,
      );
      expect(
        report.candidates.any(
          (c) => c.path == 'lib/core/x.dart' && c.reason.contains('layering'),
        ),
        isTrue,
      );
      expect(report.toMarkdown(), contains('Import cycles'));
    });
  });

  group('#35 documentation draft (ported from #86)', () {
    test('draft marks TODOs and is never applied automatically', () {
      const after = {'lib/a.dart': 'class NewThing {}\n'};
      final findings = checkApiDocs(before: const {}, after: after);
      final draft = draftDocumentation(findings, after);
      expect(draft, contains('review before committing'));
      expect(draft, contains('### `NewThing`'));
      expect(draft, contains('TODO: describe what `NewThing` does'));
      expect(draftDocumentation(const [], after), '');
    });
  });
}
