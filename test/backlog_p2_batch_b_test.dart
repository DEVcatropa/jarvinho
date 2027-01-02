import 'package:flutter_test/flutter_test.dart';
import 'package:jarvinho/core/llm/llm_provider.dart';
import 'package:jarvinho/features/analysis/api_docs.dart';
import 'package:jarvinho/features/analysis/architecture.dart';
import 'package:jarvinho/features/github/diff_analysis.dart';
import 'package:jarvinho/features/github/pr_summary.dart';
import 'package:jarvinho/features/orchestrator/orchestrator.dart';
import 'package:jarvinho/features/tasks/bug_fix.dart';
import 'package:jarvinho/features/tasks/rollback.dart';
import 'package:jarvinho/features/tasks/task_graph.dart';
import 'package:jarvinho/features/tasks/task_runner.dart';
import 'package:jarvinho/features/tasks/test_selection.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  group('#26 hierarchical DAG', () {
    test('executes in valid order; failure blocks dependents only', () async {
      final graph = TaskGraph(const [
        PlanNode(id: 'goal', title: 'Goal'),
        PlanNode(id: 'a', title: 'A', parentId: 'goal'),
        PlanNode(id: 'b', title: 'B', parentId: 'goal', dependsOn: {'a'}),
        PlanNode(id: 'c', title: 'C', dependsOn: {'b'}),
        PlanNode(id: 'free', title: 'Free'),
      ]);
      final order = graph.executionOrder.map((n) => n.id).toList();
      expect(order.indexOf('a'), lessThan(order.indexOf('b')));
      expect(order.indexOf('b'), lessThan(order.indexOf('c')));
      final ran = <String>[];
      final results = await graph.execute((node) async {
        ran.add(node.id);
        return PlanNodeResult(
          node,
          node.id == 'a'
              ? VerificationState.rejected
              : VerificationState.approved,
          'done',
        );
      });
      expect(ran, containsAll(['a', 'free']));
      expect(ran, isNot(contains('b')));
      expect(ran, isNot(contains('c')));
      final byId = {for (final r in results) r.node.id: r};
      expect(byId['b']!.state, VerificationState.notExecuted);
      expect(byId['b']!.detail, contains('blocked'));
      expect(byId['free']!.state, VerificationState.approved);
      expect(byId['goal']!.state, VerificationState.notExecuted);
    });

    test('cycle, duplicate and unknown dependency are refused', () {
      expect(
        () => TaskGraph(const [
          PlanNode(id: 'a', title: 'A', dependsOn: {'b'}),
          PlanNode(id: 'b', title: 'B', dependsOn: {'a'}),
        ]),
        throwsArgumentError,
      );
      expect(
        () => TaskGraph(const [
          PlanNode(id: 'a', title: 'A'),
          PlanNode(id: 'a', title: 'A2'),
        ]),
        throwsArgumentError,
      );
      expect(
        () => TaskGraph(const [
          PlanNode(id: 'a', title: 'A', dependsOn: {'ghost'}),
        ]),
        throwsArgumentError,
      );
    });

    test('runner plan graph blocks dependent of failed step', () async {
      final provider = _FakeProvider([
        'READ: missing.dart [id=read]\n'
            'READ: present.dart [id=next depends=read]',
      ]);
      final runner = SupervisedTaskRunner(
        provider,
        DenyingExecutor(),
        confirm: (_) async => true,
        workspace: InMemoryWorkspace({'present.dart': 'x'}),
        permissions: const {Operation.read},
      );
      final report = await runner.run('t', language: 'English');
      expect(report.results[0].state, VerificationState.rejected);
      expect(report.results[1].state, VerificationState.notExecuted);
      expect(report.results[1].output, contains('blocked'));
    });
  });

  group('#28 complexity routing', () {
    test('simple task does not wake the whole team', () async {
      SharedPreferences.setMockInitialValues({});
      final stats = LearningStats(await SharedPreferences.getInstance());
      final provider = _FakeProvider(['oi!']);
      final orch = AgentOrchestrator({'anthropic': provider}, stats);
      final result = await orch.run('oi', language: 'Português');
      expect(result.complexity, TaskComplexity.simple);
      expect(result.rolesUsed, [RobotRole.specialist]);
      expect(provider.calls, 1);
      expect(result.verified, isFalse);
      expect(result.verificationState, VerificationState.notExecuted);
    });

    test('code task gets verifier; complex gets coordinator too', () async {
      SharedPreferences.setMockInitialValues({});
      final stats = LearningStats(await SharedPreferences.getInstance());
      final provider = _FakeProvider(['answer', 'VERDICT: OK']);
      final orch = AgentOrchestrator({'anthropic': provider}, stats);
      final standard = await orch.run(
        'implemente uma função',
        language: 'Português',
      );
      expect(standard.complexity, TaskComplexity.standard);
      expect(standard.rolesUsed, contains(RobotRole.verifier));
      expect(standard.rolesUsed, isNot(contains(RobotRole.coordinator)));
      expect(standard.verified, isTrue);

      final complexTask =
          'Refatore a arquitetura de segurança e depois migre o banco '
          'de dados. Primeiro analise lib/features/tasks/task_runner.dart '
          'e também lib/features/orchestrator/orchestrator.dart. '
          'Em seguida implemente a integração completa com testes. '
          '${'Detalhe adicional do escopo. ' * 20}';
      final assessment = assessComplexity(complexTask);
      expect(assessment.level, TaskComplexity.complex);
      expect(assessment.signals, isNotEmpty);
      expect(assessment.roles, hasLength(3));
    });
  });

  group('#29 git diff/conflict analysis', () {
    PrFileChange file(
      String path, {
      String status = 'modified',
      int add = 5,
      int del = 2,
      String? patch = '@@ -1,2 +1,3 @@\n+new line',
    }) => PrFileChange(
      path: path,
      status: status,
      additions: add,
      deletions: del,
      patch: patch,
    );

    test('summary, risks and suggested commit from the diff itself', () {
      final analysis = analyzeDiff([
        file('lib/features/tasks/task_runner.dart'),
        file('.env', status: 'added'),
      ], mergeable: false);
      expect(analysis.summary, contains('2 file(s)'));
      expect(analysis.mergeReady, isFalse);
      expect(
        analysis.risks.any((r) => r.level == DiffRiskLevel.blocker),
        isTrue,
      );
      expect(analysis.conflictSignals.join(), contains('not mergeable'));
      expect(analysis.suggestedCommit, startsWith('feat'));
    });

    test('conflict markers and secret-shaped lines are blockers', () {
      final analysis = analyzeDiff([
        file(
          'lib/a.dart',
          // Built at runtime so secret scanners don't flag the fixture.
          patch: '@@ -1 +1 @@\n+<<<<<<< HEAD\n+api_key = "${'abcd'}1234efgh"',
        ),
        file('test/a_test.dart'),
      ]);
      expect(analysis.conflictSignals.join(), contains('conflict markers'));
      expect(analysis.risks.any((r) => r.message.contains('secret')), isTrue);
      // The secret value itself never appears in the report.
      expect(
        analysis.risks.map((r) => r.message).join(),
        isNot(contains('${'abcd'}1234')),
      );
    });

    test('overlapping hunks on both sides signal a conflict', () {
      final ours = [file('lib/a.dart', patch: '@@ -10,3 +10,4 @@\n+x')];
      final theirs = [file('lib/a.dart', patch: '@@ -11,3 +11,4 @@\n+y')];
      final far = [file('lib/a.dart', patch: '@@ -100,3 +100,4 @@\n+y')];
      expect(detectDiffConflicts(ours, theirs), isNotEmpty);
      expect(detectDiffConflicts(ours, far), isEmpty);
      expect(
        detectDiffConflicts(ours, [file('lib/a.dart', status: 'removed')]),
        isNotEmpty,
      );
    });

    test('analysis reaches the PR summary prompt', () {
      final pr = PullRequestDetails(
        repo: 'o/r',
        number: 1,
        title: 't',
        body: '',
        changedFiles: 1,
        additions: 5,
        deletions: 2,
        files: [file('lib/a.dart')],
        mergeable: false,
      );
      final prompt = prSummaryPrompt(pr, 'English');
      expect(prompt, contains('Local diff analysis'));
      expect(prompt, contains('Conflict signals'));
      expect(prompt, contains('Suggested commit'));
    });
  });

  group('#30 selective rollback', () {
    test(
      'restores our change, skips foreign change, deletes created',
      () async {
        final ws = InMemoryWorkspace({
          'a.dart': 'ours',
          'b.dart': 'user edited after us',
          'new.dart': 'created by us',
        });
        final report = await rollbackSnapshots(
          ws,
          const [
            FileSnapshot('a.dart', before: 'original', after: 'ours'),
            FileSnapshot('b.dart', before: 'original b', after: 'ours b'),
            FileSnapshot('new.dart', before: null, after: 'created by us'),
          ],
          // Deleting the patch-created file needs Operation.delete.
          authorized: const {Operation.delete},
        );
        expect(ws.files['a.dart'], 'original');
        // Pre-existing / later user change is never touched.
        expect(ws.files['b.dart'], 'user edited after us');
        expect(ws.files.containsKey('new.dart'), isFalse);
        expect(report.skippedForeign, ['b.dart']);
        expect(report.clean, isTrue);
      },
    );

    test('runner rolls back CHANGE patch when later test fails', () async {
      final ws = InMemoryWorkspace({'lib/a.dart': 'before'});
      final provider = _FakeProvider([
        'CHANGE: lib/a.dart :: change it\nTEST: flutter test',
        'PATCH: lib/a.dart\nBASE_HASH: ${contentHash('before')}\n'
            '<<<FILE>>>\nafter\n<<<END>>>',
        // Fix-round proposal: no structured patch.
        'no patch here',
      ]);
      final runner = SupervisedTaskRunner(
        provider,
        _ScriptedExecutor([_fail]),
        confirm: (_) async => true,
        confirmPatch: (_) async => true,
        workspace: ws,
        permissions: const {Operation.read, Operation.write, Operation.execute},
        maxFixRounds: 1,
      );
      final report = await runner.run(
        'change and test',
        language: 'English',
        authorized: const {Operation.read, Operation.write, Operation.execute},
      );
      expect(report.results.last.state, VerificationState.inconclusive);
      expect(report.results.last.output, contains('rollback'));
      expect(ws.files['lib/a.dart'], 'before');
    });
  });

  group('#32 targeted test selection', () {
    final tests = [
      'test/task_runner_test.dart',
      'test/orchestrator_test.dart',
      'test/other_test.dart',
    ];
    final sources = {
      'test/task_runner_test.dart':
          "import 'package:jarvinho/features/tasks/task_runner.dart';",
      'test/orchestrator_test.dart':
          "import 'package:jarvinho/features/orchestrator/orchestrator.dart';",
      'test/other_test.dart':
          "import 'package:flutter_test/flutter_test.dart';",
    };

    test('selects importing/mirroring tests with reasons', () {
      final selection = selectTargetedTests(
        ['lib/features/tasks/task_runner.dart'],
        tests,
        testSources: sources,
      );
      expect(selection.fullSuite, isFalse);
      expect(selection.tests, ['test/task_runner_test.dart']);
      expect(selection.reasons.values.single, contains('imports'));
      expect(selection.command, 'flutter test test/task_runner_test.dart');
      expect(isAllowedCommand(selection.command), isTrue);
      // Final gate is always everything.
      expect(TestSelection.finalGateCommand, 'flutter test');
    });

    test('core/config/unknown changes fall back to full suite', () {
      for (final path in [
        'pubspec.yaml',
        'lib/core/security.dart',
        'lib/features/unknown/thing.dart',
      ]) {
        final s = selectTargetedTests([path], tests, testSources: sources);
        expect(s.fullSuite, isTrue, reason: path);
        expect(s.command, 'flutter test');
      }
    });

    test('docs-only selects nothing but gate stays full', () {
      final s = selectTargetedTests(['docs/X.md'], tests);
      expect(s.tests, isEmpty);
      expect(s.command, '');
      expect(TestSelection.finalGateCommand, 'flutter test');
    });
  });

  group('#33 bug-fix flow', () {
    BugFixFlow flow({
      required _ScriptedExecutor executor,
      required InMemoryWorkspace ws,
      required bool approve,
    }) => BugFixFlow(
      provider: _FakeProvider([
        'PATCH: lib/a.dart\nBASE_HASH: ${contentHash('buggy')}\n'
            '<<<FILE>>>\nfixed\n<<<END>>>',
      ]),
      executor: executor,
      workspace: ws,
      confirmPatch: (_) async => approve,
      authorized: const {Operation.read, Operation.write, Operation.execute},
      availableTests: const ['test/a_test.dart'],
    );

    test('full flow: reproduce, approve diff, regression passes', () async {
      final ws = InMemoryWorkspace({'lib/a.dart': 'buggy'});
      final executor = _ScriptedExecutor([_fail, _pass, _pass]);
      final report = await flow(executor: executor, ws: ws, approve: true).run(
        description: 'a returns wrong value',
        regressionCommand: 'flutter test test/a_test.dart',
        language: 'English',
      );
      expect(report.stage, BugFixStage.verified);
      expect(report.fixed, isTrue);
      expect(ws.files['lib/a.dart'], 'fixed');
      expect(report.probableCause, contains('Expected'));
      expect(report.testsRun.first, 'flutter test test/a_test.dart');
    });

    test('diff not approved changes nothing', () async {
      final ws = InMemoryWorkspace({'lib/a.dart': 'buggy'});
      final report =
          await flow(
            executor: _ScriptedExecutor([_fail]),
            ws: ws,
            approve: false,
          ).run(
            description: 'bug',
            regressionCommand: 'flutter test test/a_test.dart',
            language: 'English',
          );
      expect(report.stage, BugFixStage.notApproved);
      expect(ws.files['lib/a.dart'], 'buggy');
    });

    test('verification failure rolls the patch back', () async {
      final ws = InMemoryWorkspace({'lib/a.dart': 'buggy'});
      final report =
          await flow(
            executor: _ScriptedExecutor([_fail, _fail]),
            ws: ws,
            approve: true,
          ).run(
            description: 'bug',
            regressionCommand: 'flutter test test/a_test.dart',
            language: 'English',
          );
      expect(report.stage, BugFixStage.rolledBack);
      expect(ws.files['lib/a.dart'], 'buggy');
      expect(report.rollback!.clean, isTrue);
    });

    test(
      'not reproduced and missing regression test refuse honestly',
      () async {
        final ws = InMemoryWorkspace({'lib/a.dart': 'buggy'});
        final notReproduced =
            await flow(
              executor: _ScriptedExecutor([_pass]),
              ws: ws,
              approve: true,
            ).run(
              description: 'bug',
              regressionCommand: 'flutter test test/a_test.dart',
              language: 'English',
            );
        expect(notReproduced.stage, BugFixStage.notReproduced);
        final refused =
            await flow(
              executor: _ScriptedExecutor([_fail]),
              ws: ws,
              approve: true,
            ).run(
              description: 'bug',
              regressionCommand: 'flutter analyze',
              language: 'English',
            );
        expect(refused.stage, BugFixStage.inconclusive);
        expect(ws.files['lib/a.dart'], 'buggy');
      },
    );
  });

  group('#34 architecture metrics', () {
    test('metrics, coupling, duplication and candidates', () {
      final block = List.generate(
        8,
        (i) => 'final v$i = compute($i);',
      ).join('\n');
      final report = analyzeArchitecture(
        {
          'lib/a.dart': "import 'b.dart';\nclass A {\n$block\n}\n",
          'lib/b.dart': 'class B {\n$block\n}\n',
          'lib/big.dart': List.generate(
            50,
            (i) => 'int f$i() { if (x) return $i; return 0; }',
          ).join('\n'),
        },
        thresholds: const ArchitectureThresholds(
          maxCodeLines: 20,
          maxComplexity: 10,
          maxCoupling: 5,
        ),
      );
      final a = report.files.firstWhere((f) => f.path == 'lib/a.dart');
      expect(a.fanOut, 1);
      expect(report.files.firstWhere((f) => f.path == 'lib/b.dart').fanIn, 1);
      expect(report.duplicatedBlocks.join(), contains('lib/a.dart'));
      expect(report.candidates.any((c) => c.path == 'lib/big.dart'), isTrue);
      expect(report.toMarkdown(), contains('Refactor candidates'));
    });
  });

  group('#35 docs/API check', () {
    test('new undocumented public API is flagged; documented passes', () {
      final findings = checkApiDocs(
        before: const {'lib/a.dart': '/// Old.\nclass Old {}\n'},
        after: const {
          'lib/a.dart':
              '/// Old.\nclass Old {}\nclass NewThing {}\n'
              '/// Documented.\nclass Fine {}\n',
        },
      );
      expect(findings, hasLength(1));
      expect(findings.single.name, 'NewThing');
    });

    test('changed signature and silent removal are flagged', () {
      final changed = checkApiDocs(
        before: const {'lib/a.dart': 'int compute(int x) => x;\n'},
        after: const {'lib/a.dart': 'int compute(int x, int y) => x + y;\n'},
      );
      expect(changed.single.problem, contains('signature changed'));
      final removed = checkApiDocs(
        before: const {'lib/a.dart': '/// Gone.\nclass Gone {}\n'},
        after: const {'lib/a.dart': ''},
        changelog: 'nothing here',
      );
      expect(removed.single.problem, contains('removed'));
      final removedButLogged = checkApiDocs(
        before: const {'lib/a.dart': '/// Gone.\nclass Gone {}\n'},
        after: const {'lib/a.dart': ''},
        changelog: 'Removed Gone (breaking)',
      );
      expect(removedButLogged, isEmpty);
    });

    test('pre-existing undocumented API is not flagged', () {
      final findings = checkApiDocs(
        before: const {'lib/a.dart': 'class Legacy {}\n'},
        after: const {'lib/a.dart': 'class Legacy {}\n// comment\n'},
      );
      expect(findings, isEmpty);
    });
  });
}
