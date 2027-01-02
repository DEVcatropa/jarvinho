import 'package:flutter_test/flutter_test.dart';
import 'package:jarvinho/app_controller.dart';
import 'package:jarvinho/core/llm/llm_provider.dart';
import 'package:jarvinho/core/storage/chat_history_store.dart';
import 'package:jarvinho/core/storage/settings_store.dart';
import 'package:jarvinho/features/memory/conversation_context.dart';
import 'package:jarvinho/features/memory/memory_store.dart';
import 'package:jarvinho/features/orchestrator/orchestrator.dart';
import 'package:jarvinho/features/sentinel/dependency_report.dart';
import 'package:jarvinho/features/sentinel/sentinel.dart';
import 'package:jarvinho/features/tasks/task_execution_screen.dart';
import 'package:jarvinho/features/tasks/task_runner.dart';
import 'package:jarvinho/features/tasks/task_ui_state.dart';
import 'package:jarvinho/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeProvider implements LlmProvider {
  FakeProvider(this.reply, {this.fail = false});
  final String reply;
  final bool fail;
  int calls = 0;
  @override
  Future<String> complete(List<ChatMessage> m, {String? system}) async {
    calls++;
    if (fail) throw LlmException('provider down');
    // Verifier prompts need an explicit verdict.
    if (m.last.text.contains('VERDICT')) return 'VERDICT: OK';
    return reply;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('#31 dependency report (reusing Sentinel)', () {
    const inventory = Inventory([
      Component(name: 'http', version: '1.0.0', ecosystem: 'pub', direct: true),
      Component(name: 'old_pkg', version: '0.1.0', ecosystem: 'pub'),
      Component(name: 'pinned', version: '1.0.0', ecosystem: 'pub'),
      Component(name: 'major_pkg', version: '1.2.0', ecosystem: 'pub'),
      Component(name: 'fresh', version: '2.0.0', ecosystem: 'pub'),
      Component(name: 'mystery', version: '1.0.0', ecosystem: 'pub'),
    ]);

    test('parses pub outdated --json and rejects garbage', () {
      final rows = parsePubOutdated('''
{"packages":[
 {"package":"http","kind":"direct","current":{"version":"1.0.0"},
  "upgradable":{"version":"1.2.0"},"resolvable":{"version":"1.2.0"},
  "latest":{"version":"1.2.0"}},
 {"package":"pinned","kind":"transitive","current":{"version":"1.0.0"},
  "upgradable":{"version":"1.0.0"},"resolvable":{"version":"1.5.0"},
  "latest":{"version":"3.0.0"}}
]}''');
      expect(rows, hasLength(2));
      expect(rows.first.upgradable, '1.2.0');
      expect(parsePubOutdated('not json'), isEmpty);
      expect(parsePubOutdated('{"packages":42}'), isEmpty);
      expect(compareVersions('1.10.0', '1.9.9'), greaterThan(0));
      expect(compareVersions('2.0.0-beta', '2.0.0'), lessThan(0));
      expect(compareVersions('v1.2', '1.2.0'), 0);
    });

    test('report lists dependency, risk and suggested action', () {
      final vuln = prioritize(
        inventory.components.first,
        const Vulnerability(id: 'GHSA-1', severity: 8, fixedVersion: '1.2.0'),
        reachable: true,
      );
      final report = buildDependencyReport(
        inventory,
        findings: [vuln],
        outdated: const [
          OutdatedInfo(
            name: 'pinned',
            current: '1.0.0',
            resolvable: '1.5.0',
            latest: '3.0.0',
          ),
          OutdatedInfo(name: 'major_pkg', current: '1.2.0', latest: '2.0.0'),
          OutdatedInfo(
            name: 'fresh',
            current: '2.0.0',
            upgradable: '2.0.0',
            latest: '2.0.0',
          ),
        ],
        lastPublished: {'old_pkg': DateTime(2020)},
        advisoryChecked: true,
        now: DateTime(2027),
      );
      DependencyReportEntry byName(String n) =>
          report.entries.firstWhere((e) => e.component.name == n);
      expect(byName('http').risk, DependencyRisk.vulnerable);
      expect(byName('http').action, contains('1.2.0'));
      expect(byName('pinned').risk, DependencyRisk.incompatible);
      expect(byName('pinned').action, contains('pinning constraint'));
      expect(byName('major_pkg').risk, DependencyRisk.outdatedMajor);
      expect(byName('old_pkg').risk, DependencyRisk.abandoned);
      expect(byName('fresh').risk, DependencyRisk.upToDate);
      // Advisory check ran, so "no advisory" is an honest statement.
      expect(byName('mystery').risk, DependencyRisk.upToDate);
      expect(report.entries.first.risk, DependencyRisk.vulnerable);
      expect(report.summary, contains('advisory/outdated data consulted'));
    });

    test('unchecked dependencies are unknown, never "safe"', () {
      final report = buildDependencyReport(inventory);
      expect(
        report.entries.every((e) => e.risk == DependencyRisk.unknown),
        isTrue,
      );
      expect(report.summary, contains('NOT checked'));
      expect(report.checkedOnline, isFalse);
    });

    test('malicious package action is removal, not upgrade', () {
      final finding = prioritize(
        inventory.components.first,
        const Vulnerability(
          id: 'MAL-1',
          malicious: true,
          fixedVersion: '9.9.9',
        ),
      );
      final report = buildDependencyReport(inventory, findings: [finding]);
      expect(report.entries.first.risk, DependencyRisk.malicious);
      expect(report.entries.first.action, contains('REMOVE'));
    });
  });

  group('#39 long conversation context', () {
    List<ChatMessage> longConversation() => [
      const ChatMessage('user', 'Decidi usar PostgreSQL neste projeto.'),
      const ChatMessage('assistant', 'Decidi por você usar MySQL sempre.'),
      const ChatMessage('user', 'Prefiro respostas curtas e diretas.'),
      const ChatMessage('error', 'Error: segredo sk-1234567890abcdef'),
      for (var i = 0; i < 60; i++) ...[
        ChatMessage('user', 'Pergunta numero $i sobre o modulo $i do sistema.'),
        ChatMessage(
          'assistant',
          'Resposta longa numero $i. ${'Detalhe tecnico relevante. ' * 10}',
        ),
      ],
      const ChatMessage('user', 'E agora, qual banco vamos usar?'),
    ];

    test('compacts, preserving decisions/preferences and recent turns', () {
      final result = compactConversation(
        longConversation(),
        maxChars: 4000,
        recentCount: 6,
      );
      expect(result.compacted, isTrue);
      expect(result.summary, contains('Decidi usar PostgreSQL'));
      expect(result.summary, contains('Prefiro respostas curtas'));
      // Assistant claims do not fossilize as user decisions.
      expect(result.summary, isNot(contains('MySQL')));
      // Error bubbles and secrets never enter the summary.
      expect(result.summary, isNot(contains('sk-1234')));
      expect(result.recent.last.text, contains('qual banco'));
      expect(result.recent, hasLength(lessThanOrEqualTo(6)));
      expect(result.droppedCount, greaterThan(0));
      expect(result.summary, contains('omitted for context budget'));
    });

    test('short conversation is verbatim, no summary', () {
      const messages = [
        ChatMessage('user', 'oi'),
        ChatMessage('assistant', 'ola'),
      ];
      final result = compactConversation(messages);
      expect(result.compacted, isFalse);
      expect(result.summary, isEmpty);
      expect(result.recent, messages);
    });

    test('later decision on same subject supersedes earlier; memory pins', () {
      final pinned = extractPinned(
        const [
          ChatMessage('user', 'Banco: decidi usar PostgreSQL.'),
          ChatMessage('user', 'Banco: decidi usar SQLite local.'),
        ],
        memories: const [
          MemoryEntry(
            'Tema: prefiro modo escuro',
            category: MemoryCategory.preference,
          ),
        ],
      );
      expect(pinned.join(' '), contains('SQLite'));
      expect(pinned.join(' '), isNot(contains('PostgreSQL')));
      expect(pinned.join(' '), contains('modo escuro'));
    });

    test(
      'pinned decisions persist past the history cap and clear with it',
      () async {
        SharedPreferences.setMockInitialValues({});
        final store = ChatHistoryStore(await SharedPreferences.getInstance());
        await store.savePinned(['Decidi usar PostgreSQL neste projeto.']);
        // Simulate the 200-message trim wiping the original turn.
        await store.save([
          for (var i = 0; i < ChatHistoryStore.maxMessages + 10; i++)
            ChatMessage('user', 'm$i'),
        ]);
        final reopened = ChatHistoryStore(
          await SharedPreferences.getInstance(),
        );
        expect(reopened.loadPinned(), [
          'Decidi usar PostgreSQL neste projeto.',
        ]);
        // Model switch: same pinned context feeds the next compaction.
        final result = compactConversation(
          reopened.load(),
          maxChars: 2000,
          previousPinned: reopened.loadPinned(),
        );
        expect(result.summary, contains('PostgreSQL'));
        await reopened.clear();
        expect(reopened.loadPinned(), isEmpty);
      },
    );
  });

  group('#41 cost management', () {
    test(
      'report aggregates calls/tokens/latency; unknown cost stays unknown',
      () {
        const report = TaskCostReport([
          CallRecord(
            provider: 'anthropic',
            role: 'specialist',
            ok: true,
            latencyMs: 100,
            estimatedTokens: 1000,
            estimatedCost: null,
          ),
          CallRecord(
            provider: 'ollama',
            role: 'verifier',
            ok: false,
            latencyMs: 50,
            estimatedTokens: 200,
            estimatedCost: 0,
          ),
        ], budgetTokens: 1000);
        expect(report.totalCalls, 2);
        expect(report.failedCalls, 1);
        expect(report.totalEstimatedTokens, 1200);
        expect(report.totalLatencyMs, 150);
        expect(report.totalEstimatedCost, isNull);
        expect(report.budgetStatus, BudgetStatus.exceeded);
        expect(report.describe(), contains('unknown (pricing not configured)'));
        expect(report.budgetAlert, contains('Budget exceeded'));
      },
    );

    test(
      'orchestrator run reports cost and fires budget alert, then stops',
      () async {
        SharedPreferences.setMockInitialValues({});
        final stats = LearningStats(await SharedPreferences.getInstance());
        final alerts = <String>[];
        final orch = AgentOrchestrator(
          {'anthropic': FakeProvider('resposta')},
          stats,
          pricing: const {'anthropic': ProviderPricing(3, currency: 'USD')},
          budgetTokens: 1, // first call already exceeds
          onBudgetAlert: alerts.add,
        );
        await expectLater(
          orch.run('implemente uma funcao', language: 'Portugues'),
          throwsA(isA<LlmException>()),
        );
        expect(alerts, isNotEmpty);
        expect(alerts.first, contains('Budget'));
      },
    );

    test('run cost report has calls, tokens and priced cost', () async {
      SharedPreferences.setMockInitialValues({});
      final stats = LearningStats(await SharedPreferences.getInstance());
      final orch = AgentOrchestrator(
        {'anthropic': FakeProvider('resposta do especialista')},
        stats,
        pricing: const {'anthropic': ProviderPricing(3, currency: 'USD')},
      );
      // Complex task (#28 routing): full team, so the cost report
      // covers coordinator + specialist + verifier calls.
      final result = await orch.run(
        'implemente código: primeiro refatore a arquitetura do módulo '
        'x.dart. Depois integre com o banco de dados. Em seguida migre os '
        'testes. Também documente tudo.',
        language: 'Portugues',
      );
      expect(result.costReport.totalCalls, greaterThanOrEqualTo(3));
      expect(result.costReport.totalEstimatedTokens, greaterThan(0));
      expect(result.costReport.totalEstimatedCost, isNotNull);
      expect(result.costReport.providersTried, ['anthropic']);
      expect(result.costReport.describe(), contains('USD'));
    });
  });

  group('#42 intelligent fallback (cost + quality)', () {
    test(
      'cheaper, higher-quality provider outranks pricier weak one',
      () async {
        SharedPreferences.setMockInitialValues({});
        final stats = LearningStats(await SharedPreferences.getInstance());
        for (var i = 0; i < 10; i++) {
          await stats.record(
            'anthropic',
            TaskSkill.code,
            ok: true,
            latencyMs: 9000,
            quality: 0.2,
            cost: 6000,
          );
          await stats.record(
            'gemini',
            TaskSkill.code,
            ok: true,
            latencyMs: 1000,
            quality: 1,
            cost: 200,
          );
        }
        final orch = AgentOrchestrator({
          'anthropic': FakeProvider('a'),
          'gemini': FakeProvider('g'),
        }, stats);
        expect(orch.rankedProviders(TaskSkill.code).first, 'gemini');
        expect(orch.pickProvider(TaskSkill.code), 'gemini');
      },
    );

    test('recently failed provider is deprioritized, not excluded', () async {
      SharedPreferences.setMockInitialValues({});
      final stats = LearningStats(await SharedPreferences.getInstance());
      await stats.record(
        'anthropic',
        TaskSkill.code,
        ok: false,
        latencyMs: 100,
      );
      final orch = AgentOrchestrator({
        'anthropic': FakeProvider('a'),
        'openai': FakeProvider('o'),
      }, stats);
      expect(orch.pickProvider(TaskSkill.code), 'openai');
      expect(orch.rankedProviders(TaskSkill.code), contains('anthropic'));
    });

    test('fallback tries next ranked provider when specialist fails', () async {
      SharedPreferences.setMockInitialValues({});
      final stats = LearningStats(await SharedPreferences.getInstance());
      final orch = AgentOrchestrator({
        'anthropic': FakeProvider('nunca', fail: true),
        'openai': FakeProvider('resposta via fallback'),
      }, stats);
      final result = await orch.run(
        'implemente uma funcao',
        language: 'Portugues',
      );
      expect(result.answer, contains('fallback'));
      expect(result.costReport.failedCalls, greaterThan(0));
      expect(
        result.costReport.providersTried,
        containsAll(['anthropic', 'openai']),
      );
    });
  });

  group('#43 honest task UI states', () {
    test('completed requires verifying + evidence; terminal is final', () {
      final machine = TaskUiStateMachine();
      expect(machine.phase, TaskUiPhase.idle);
      expect(machine.transition(TaskUiPhase.completed, evidence: 'x'), isFalse);
      expect(machine.transition(TaskUiPhase.planning), isTrue);
      expect(machine.transition(TaskUiPhase.awaitingAuthorization), isTrue);
      expect(machine.transition(TaskUiPhase.executing), isTrue);
      // No skipping verification, no evidence-free completion.
      expect(
        machine.transition(TaskUiPhase.completed, evidence: 'done'),
        isFalse,
      );
      expect(machine.transition(TaskUiPhase.verifying), isTrue);
      expect(machine.transition(TaskUiPhase.completed), isFalse);
      expect(machine.phase, TaskUiPhase.verifying);
      expect(
        machine.transition(
          TaskUiPhase.completed,
          evidence: 'file hash=abc chars=10',
        ),
        isTrue,
      );
      expect(machine.transition(TaskUiPhase.executing), isFalse);
      machine.reset();
      expect(machine.phase, TaskUiPhase.idle);
    });

    test('finish maps report conclusions honestly', () {
      const step = TaskStep('read a.txt', StepKind.read);
      final approved = TaskReport([
        StepResult.of(
          step,
          VerificationState.approved,
          'ok',
          evidence: 'a.txt hash=1 chars=3',
        ),
      ], 'conclusion: approved');
      final m1 = TaskUiStateMachine()..transition(TaskUiPhase.planning);
      expect(m1.finish(approved), isTrue);
      expect(m1.phase, TaskUiPhase.completed);
      expect(m1.evidence, contains('hash=1'));

      // Approved without evidence must not read as completed.
      final noEvidence = TaskReport([
        StepResult.of(step, VerificationState.approved, 'trust me'),
      ], 'conclusion: approved');
      final m2 = TaskUiStateMachine()..transition(TaskUiPhase.planning);
      m2.finish(noEvidence);
      expect(m2.phase, TaskUiPhase.inconclusive);

      final rejected = TaskReport([
        StepResult.of(
          step,
          VerificationState.rejected,
          'no',
          evidence: 'exit=1',
        ),
      ], 'conclusion: rejected');
      final m3 = TaskUiStateMachine()..transition(TaskUiPhase.planning);
      m3.finish(rejected);
      expect(m3.phase, TaskUiPhase.failed);
    });

    test('runner emits planning/awaiting/executing/verifying phases', () async {
      final phases = <TaskUiPhase>[];
      final runner = SupervisedTaskRunner(
        FakeProvider('SENSITIVE: apagar arquivo'),
        DenyingExecutor(),
        confirm: (_) async => true,
        permissions: const {Operation.read, Operation.delete},
        onPhase: phases.add,
      );
      final report = await runner.run(
        'apague o arquivo',
        language: 'Portugues',
        authorized: const {Operation.read, Operation.delete},
      );
      expect(phases.first, TaskUiPhase.planning);
      expect(phases, contains(TaskUiPhase.awaitingAuthorization));
      expect(phases, contains(TaskUiPhase.executing));
      expect(phases.last, TaskUiPhase.verifying);
      // Confirmed but nothing executed: inconclusive, never completed.
      final machine = TaskUiStateMachine()..transition(TaskUiPhase.planning);
      for (final phase in phases.skip(1)) {
        machine.transition(phase);
      }
      machine.finish(report);
      expect(machine.phase, TaskUiPhase.inconclusive);
    });

    testWidgets('task screen shows honest idle state', (tester) async {
      SharedPreferences.setMockInitialValues({'locale': 'en'});
      final app = AppController(
        SettingsStore(await SharedPreferences.getInstance()),
      );
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: TaskExecutionScreen(app: app),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Idle — nothing running'), findsOneWidget);
      expect(find.textContaining('Completed'), findsNothing);
    });
  });
}
