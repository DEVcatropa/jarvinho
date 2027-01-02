import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jarvinho/core/execution_context.dart';
import 'package:jarvinho/core/llm/llm_provider.dart';
import 'package:jarvinho/core/security/idempotency.dart';
import 'package:jarvinho/core/security/permission_audit.dart';
import 'package:jarvinho/core/security/sha256.dart';
import 'package:jarvinho/features/mcp/mcp_client.dart';
import 'package:jarvinho/features/mcp/mcp_store.dart';
import 'package:jarvinho/features/mcp/tool_loop.dart';
import 'package:jarvinho/features/orchestrator/orchestrator.dart';
import 'package:jarvinho/features/tasks/task_recovery.dart';
import 'package:jarvinho/features/tasks/task_runner.dart';
import 'package:jarvinho/features/update/update_check.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Scripted implements LlmProvider {
  Scripted(this.replies);
  final List<String> replies;
  int i = 0;
  @override
  Future<String> complete(List<ChatMessage> m, {String? system}) async =>
      replies[i < replies.length ? i++ : replies.length - 1];
}

class FakeSandbox implements SandboxExecutor {
  FakeSandbox(this.states);
  final List<VerificationState> states;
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
      state == VerificationState.approved ? 'green' : 'red',
      exitCode: state == VerificationState.approved ? 0 : 1,
    );
  }
}

class CountingWorkspace extends InMemoryWorkspace {
  CountingWorkspace(super.files);
  int writes = 0;
  @override
  Future<bool> writeFile(String path, String content) {
    writes++;
    return super.writeFile(path, content);
  }
}

Future<SharedPreferences> prefsWith(Map<String, Object> values) async {
  SharedPreferences.setMockInitialValues(values);
  return SharedPreferences.getInstance();
}

void main() {
  group('#22 SHA-256 implementation (standard vectors)', () {
    test('empty, abc, multi-block and 1M bytes', () {
      expect(
        sha256Hex(const []),
        'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
      );
      expect(
        sha256OfString('abc'),
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      );
      expect(
        sha256OfString(
          'abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq',
        ),
        '248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1',
      );
      expect(
        sha256Hex(List.filled(1000000, 0x61)),
        'cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0',
      );
    });
    test('malformed digests are never equal, even to themselves', () {
      expect(sha256Equals('xyz', 'xyz'), isFalse);
      expect(sha256Equals(sha256OfString('a'), sha256OfString('a')), isTrue);
      expect(sha256Equals(sha256OfString('a'), sha256OfString('b')), isFalse);
    });
  });

  group('#8 replay protection / idempotency registry', () {
    test(
      'same id executed twice is refused; conflict and scope differ',
      () async {
        final registry = IdempotencyRegistry(await prefsWith({}));
        Future<IdempotencyClaim> claim({
          String scope = 's',
          String key = 'k1',
          Operation op = Operation.write,
          String fp = 'patch-a',
        }) => registry.claim(
          scope: scope,
          key: key,
          operation: op,
          fingerprint: fp,
        );
        expect(await claim(), IdempotencyClaim.claimed);
        expect(await claim(), IdempotencyClaim.replay);
        expect(await claim(fp: 'patch-b'), IdempotencyClaim.conflict);
        expect(await claim(op: Operation.delete), IdempotencyClaim.conflict);
        expect(await claim(scope: 'other'), IdempotencyClaim.claimed);
        expect(await claim(key: 'k2'), IdempotencyClaim.claimed);
        expect(
          await registry.claim(
            scope: '',
            key: 'k',
            operation: Operation.write,
            fingerprint: 'x',
          ),
          IdempotencyClaim.unavailable,
        );
      },
    );

    test(
      'persisted across instances, hashed: no raw key or payload stored',
      () async {
        final prefs = await prefsWith({});
        await IdempotencyRegistry(prefs).claim(
          scope: 'task-42',
          key: 'secret-key-name',
          operation: Operation.execute,
          fingerprint: 'token=supersecretvalue',
        );
        final raw = prefs.getStringList('idempotencyRegistryV1')!.join();
        expect(raw, isNot(contains('secret-key-name')));
        expect(raw, isNot(contains('supersecretvalue')));
        expect(raw, isNot(contains('task-42')));
        // A fresh registry (app restart) still refuses the replay.
        expect(
          await IdempotencyRegistry(prefs).claim(
            scope: 'task-42',
            key: 'secret-key-name',
            operation: Operation.execute,
            fingerprint: 'token=supersecretvalue',
          ),
          IdempotencyClaim.replay,
        );
      },
    );

    test('corrupt storage and full registry fail closed', () async {
      final corrupt = IdempotencyRegistry(
        await prefsWith({
          'idempotencyRegistryV1': ['{"h": 1, broken'],
        }),
      );
      expect(
        await corrupt.claim(
          scope: 's',
          key: 'k',
          operation: Operation.write,
          fingerprint: 'f',
        ),
        IdempotencyClaim.unavailable,
      );
      final full = IdempotencyRegistry.inMemory(maxEntries: 1);
      expect(
        await full.claim(
          scope: 's',
          key: 'a',
          operation: Operation.write,
          fingerprint: 'f',
        ),
        IdempotencyClaim.claimed,
      );
      expect(
        await full.claim(
          scope: 's',
          key: 'b',
          operation: Operation.write,
          fingerprint: 'f',
        ),
        IdempotencyClaim.unavailable,
      );
    });

    test('concurrent claims of the same key: exactly one wins', () async {
      final registry = IdempotencyRegistry(await prefsWith({}));
      final results = await Future.wait([
        for (var i = 0; i < 8; i++)
          registry.claim(
            scope: 's',
            key: 'same',
            operation: Operation.delete,
            fingerprint: 'f',
          ),
      ]);
      expect(results.where((r) => r == IdempotencyClaim.claimed), hasLength(1));
      expect(results.where((r) => r == IdempotencyClaim.replay), hasLength(7));
    });

    test(
      'TTL expires completed only; reserved (unknown outcome) never',
      () async {
        var now = DateTime(2027, 1, 1);
        final registry = IdempotencyRegistry.inMemory(
          now: () => now,
          ttl: const Duration(days: 1),
        );
        await registry.claim(
          scope: 's',
          key: 'done',
          operation: Operation.write,
          fingerprint: 'f',
        );
        await registry.complete(scope: 's', key: 'done');
        await registry.claim(
          scope: 's',
          key: 'crashed',
          operation: Operation.write,
          fingerprint: 'f',
        );
        now = now.add(const Duration(days: 2));
        expect(
          await registry.claim(
            scope: 's',
            key: 'done',
            operation: Operation.write,
            fingerprint: 'f',
          ),
          IdempotencyClaim.claimed,
        );
        expect(
          await registry.claim(
            scope: 's',
            key: 'crashed',
            operation: Operation.write,
            fingerprint: 'f',
          ),
          IdempotencyClaim.replay,
        );
      },
    );

    test('canonicalJson: key order irrelevant, values are not', () {
      expect(
        canonicalJson({
          'b': 1,
          'a': {
            'y': 2,
            'x': [1, 2],
          },
        }),
        canonicalJson({
          'a': {
            'x': [1, 2],
            'y': 2,
          },
          'b': 1,
        }),
      );
      expect(canonicalJson({'a': 1}), isNot(canonicalJson({'a': 2})));
    });
  });

  group('#10 permission audit', () {
    test(
      'report tool x operation x last use; revoke/restore persist',
      () async {
        final prefs = await prefsWith({});
        final audit = PermissionAuditRegistry(prefs);
        await audit.recordUse('GitHub.write_file', Operation.write);
        await audit.recordUse('GitHub.write_file', Operation.write);
        await audit.recordDenied('GitHub.write_file', Operation.delete);
        await audit.recordUse('GitHub.search', Operation.read);
        final report = audit.report();
        expect(report, hasLength(3));
        final write = audit.entry('GitHub.write_file', Operation.write)!;
        expect(write.useCount, 2);
        expect(write.lastUsedAt, isNotNull);
        expect(write.revoked, isFalse);
        await audit.revoke('GitHub.write_file', Operation.write);
        expect(audit.isRevoked('GitHub.write_file', Operation.write), isTrue);
        expect(audit.isRevoked('GitHub.write_file', Operation.read), isFalse);
        // Survives restart; restore is explicit.
        final reopened = PermissionAuditRegistry(prefs);
        expect(
          reopened.isRevoked('GitHub.write_file', Operation.write),
          isTrue,
        );
        await reopened.restore('GitHub.write_file', Operation.write);
        expect(
          reopened.isRevoked('GitHub.write_file', Operation.write),
          isFalse,
        );
        // Pre-emptive revocation of a never-used tool sticks.
        await reopened.revoke('Evil.delete_all', Operation.delete);
        expect(reopened.isRevoked('Evil.delete_all', Operation.delete), isTrue);
      },
    );

    test('corrupt registry fails closed until explicit reset', () async {
      final audit = PermissionAuditRegistry(
        await prefsWith({
          'permissionAuditV1': ['not json'],
        }),
      );
      expect(audit.isCorrupt, isTrue);
      expect(audit.isRevoked('anything', Operation.read), isTrue);
      expect(await audit.recordUse('x', Operation.read), isFalse);
      expect(await audit.restore('x', Operation.read), isFalse);
      expect(await audit.resetCorrupt(), isTrue);
      expect(audit.isRevoked('anything', Operation.read), isFalse);
    });
  });

  group('#18 task isolation', () {
    test('context is immutable and derivation cannot widen permissions', () {
      final permissions = {Operation.read};
      final variables = {'k': 'v'};
      final ctx = ExecutionContext(
        id: 'task-a',
        permissions: permissions,
        variables: variables,
      );
      permissions.add(Operation.delete);
      variables['k'] = 'mutated';
      expect(ctx.permissions, {Operation.read});
      expect(ctx.variables, {'k': 'v'});
      expect(
        () => ctx.permissions.add(Operation.write),
        throwsUnsupportedError,
      );
      expect(() => ctx.variables['x'] = 'y', throwsUnsupportedError);
      final derived = ctx.withVariable('other', '1');
      expect(ctx.variables.containsKey('other'), isFalse);
      expect(derived.variables['other'], '1');
      expect(ctx.restrictTo({Operation.read, Operation.delete}).permissions, {
        Operation.read,
      });
      expect(ctx.restrictTo({}).permissions, isEmpty);
      expect(ExecutionContext.fresh().id, isNot(ExecutionContext.fresh().id));
    });

    test('call budgets are per execution', () {
      final a = CallBudget(2);
      final b = CallBudget(2);
      expect(a.tryConsume() && a.tryConsume(), isTrue);
      expect(a.tryConsume(), isFalse);
      expect(b.remaining, 2);
    });

    test('concurrent orchestrator runs do not share the call budget', () async {
      final prefs = await prefsWith({});
      final provider = Scripted(['plan', 'answer', 'VERDICT: OK']);
      // Scripted replies cycle by index; use prompt-aware fake instead.
      final orch = AgentOrchestrator(
        {'anthropic': _RoleProvider()},
        LearningStats(prefs),
        maxCalls: 3,
      );
      final results = await Future.wait([
        // Code tasks route standard (#28): specialist + verifier,
        // 2 calls each, inside the per-run budget of 3.
        orch.run('implemente código um', language: 'English'),
        orch.run('implemente código dois', language: 'English'),
      ]);
      expect(results.every((r) => r.verified), isTrue);
      expect(provider.i, 0); // unused, isolation is in the budget
    });

    test(
      'concurrent runner runs keep separate audit logs and permissions',
      () async {
        final runner = SupervisedTaskRunner(
          _PlanProvider(),
          FakeSandbox([VerificationState.approved]),
          workspace: InMemoryWorkspace({'a.txt': 'hello'}),
          permissions: const {Operation.read, Operation.execute},
          confirm: (_) async => true,
        );
        final reports = await Future.wait([
          runner.run(
            'read only task',
            language: 'English',
            authorized: const {Operation.read},
            context: ExecutionContext(id: 'ctx-read'),
          ),
          runner.run(
            'execute task',
            language: 'English',
            authorized: const {Operation.read, Operation.execute},
            context: ExecutionContext(
              id: 'ctx-exec',
              permissions: const {Operation.read, Operation.execute},
            ),
          ),
        ]);
        // Read-only run: TEST step denied, never executed for it.
        expect(reports[0].results.last.state, VerificationState.notExecuted);
        expect(reports[1].results.last.state, VerificationState.approved);
        expect(
          reports[0].auditLog.map((e) => e.detail).join(),
          contains('not authorized'),
        );
        expect(
          reports[1].auditLog.map((e) => e.detail).join(),
          isNot(contains('not authorized')),
        );
      },
    );
  });

  group('#17 recovery / checkpoints', () {
    TaskCheckpoint sample() => TaskCheckpoint(
      taskId: 'task-1',
      task: 'fix it token=supersecretvalue',
      updatedAt: DateTime(2027, 1, 2),
      steps: const [
        CheckpointStep(
          index: 0,
          title: 'a.txt',
          kind: 'read',
          path: 'a.txt',
          state: 'approved',
          evidence: 'hash=1',
          attempts: 1,
        ),
        CheckpointStep(
          index: 1,
          title: 'flutter test',
          kind: 'runTest',
          command: 'flutter test',
          state: 'rejected',
          attempts: 1,
        ),
      ],
    );

    test('save/load/latest, secrets redacted in storage', () async {
      final prefs = await prefsWith({});
      final store = TaskCheckpointStore(prefs);
      await store.save(sample());
      final loaded = store.load('task-1')!;
      expect(loaded.verifiedCount, 1);
      expect(loaded.resumeFromIndex, 1);
      expect(store.latestIncomplete()?.taskId, 'task-1');
      final raw = prefs.getStringList('taskCheckpointsV1')!.join();
      expect(raw, isNot(contains('supersecretvalue')));
    });

    test('tampered step state breaks integrity and is refused', () async {
      final prefs = await prefsWith({});
      final store = TaskCheckpointStore(prefs);
      await store.save(sample());
      final raw = prefs.getStringList('taskCheckpointsV1')!;
      final decoded = (jsonDecode(raw.single) as Map).cast<String, dynamic>();
      // Attacker flips the rejected test step to approved to skip it.
      (decoded['steps'] as List)[1]['state'] = 'approved';
      await prefs.setStringList('taskCheckpointsV1', [jsonEncode(decoded)]);
      expect(store.load('task-1'), isNull);
      expect(store.latestIncomplete(), isNull);
      expect(store.corruptCount, 1);
    });

    test(
      'resume skips verified steps, reruns the rest, re-authorizes',
      () async {
        final prefs = await prefsWith({});
        final checkpoints = TaskCheckpointStore(prefs);
        final sandbox = FakeSandbox([
          VerificationState.rejected,
          VerificationState.approved,
        ]);
        final provider = Scripted(['READ: a.txt\nTEST: flutter test']);
        final runner = SupervisedTaskRunner(
          provider,
          sandbox,
          workspace: InMemoryWorkspace({'a.txt': 'hello'}),
          permissions: const {Operation.read, Operation.execute},
          maxFixRounds: 0,
          confirm: (_) async => true,
          idempotency: IdempotencyRegistry(prefs),
          checkpoints: checkpoints,
          permissionAudit: PermissionAuditRegistry(prefs),
        );
        final context = ExecutionContext(
          id: 'resume-task',
          permissions: const {Operation.read, Operation.execute},
        );
        final first = await runner.run(
          'check a',
          language: 'English',
          authorized: const {Operation.read, Operation.execute},
          context: context,
        );
        expect(first.results[0].state, VerificationState.approved);
        expect(first.results[1].state, VerificationState.rejected);
        expect(checkpoints.latestIncomplete()?.taskId, 'resume-task');
        final providerCallsAfterFirst = provider.i;

        // Resume without execute authorization: read skipped as verified,
        // test NOT run (permissions are never restored from storage).
        final denied = await runner.run(
          'check a',
          language: 'English',
          authorized: const {Operation.read},
          resumeTaskId: 'resume-task',
        );
        expect(denied.results[0].output, contains('skipped on resume'));
        expect(denied.results[1].state, VerificationState.notExecuted);
        expect(sandbox.ran, hasLength(1));
        expect(provider.i, providerCallsAfterFirst); // no re-planning

        // Resume with authorization: test runs as a new attempt epoch
        // (idempotency does not block intentional recovery).
        final resumed = await runner.run(
          'check a',
          language: 'English',
          authorized: const {Operation.read, Operation.execute},
          resumeTaskId: 'resume-task',
        );
        expect(resumed.results[0].output, contains('skipped on resume'));
        expect(resumed.results[1].state, VerificationState.approved);
        expect(sandbox.ran, ['flutter test', 'flutter test']);
        expect(checkpoints.latestIncomplete(), isNull); // completed
      },
    );

    test('resume of missing/tampered checkpoint executes nothing', () async {
      final sandbox = FakeSandbox([VerificationState.approved]);
      final runner = SupervisedTaskRunner(
        Scripted(['TEST: flutter test']),
        sandbox,
        permissions: const {Operation.read, Operation.execute},
        confirm: (_) async => true,
        checkpoints: TaskCheckpointStore.inMemory(),
      );
      final report = await runner.run(
        'x',
        language: 'English',
        authorized: const {Operation.read, Operation.execute},
        resumeTaskId: 'does-not-exist',
      );
      expect(report.results.single.state, VerificationState.rejected);
      expect(sandbox.ran, isEmpty);
    });
  });

  group('#8 replay in the task runner and tool loop', () {
    test('same patch operation twice in one task id: second refused', () async {
      final prefs = await prefsWith({});
      final ws = CountingWorkspace({'lib/a.dart': 'old'});
      SupervisedTaskRunner makeRunner() => SupervisedTaskRunner(
        Scripted([
          'CHANGE: lib/a.dart :: fix',
          'PATCH: lib/a.dart\nBASE_HASH: ${contentHash('old')}\n'
              '<<<FILE>>>\nnew\n<<<END>>>',
        ]),
        DenyingExecutor(),
        workspace: ws,
        permissions: const {Operation.read, Operation.write},
        confirm: (_) async => true,
        confirmPatch: (_) async => true,
        idempotency: IdempotencyRegistry(prefs),
      );
      final context = ExecutionContext(
        id: 'patch-task',
        permissions: const {Operation.read, Operation.write},
      );
      final first = await makeRunner().run(
        'fix',
        language: 'English',
        authorized: const {Operation.read, Operation.write},
        context: context,
      );
      expect(first.results.single.state, VerificationState.approved);
      expect(ws.writes, 1);
      // Replay attack: file reset to the old content, same task id and
      // same patch presented again.
      ws.files['lib/a.dart'] = 'old';
      final replay = await makeRunner().run(
        'fix',
        language: 'English',
        authorized: const {Operation.read, Operation.write},
        context: context,
      );
      expect(replay.results.single.state, VerificationState.rejected);
      expect(replay.results.single.output, contains('replay refused'));
      expect(ws.writes, 1);
      expect(ws.files['lib/a.dart'], 'old');
    });

    test('same command twice in one task id runs once', () async {
      final prefs = await prefsWith({});
      final sandbox = FakeSandbox([VerificationState.approved]);
      final runner = SupervisedTaskRunner(
        Scripted(['TEST: flutter test']),
        sandbox,
        permissions: const {Operation.read, Operation.execute},
        confirm: (_) async => true,
        idempotency: IdempotencyRegistry(prefs),
      );
      final context = ExecutionContext(
        id: 'cmd-task',
        permissions: const {Operation.read, Operation.execute},
      );
      await runner.run(
        'test',
        language: 'English',
        authorized: const {Operation.read, Operation.execute},
        context: context,
      );
      final replay = await runner.run(
        'test',
        language: 'English',
        authorized: const {Operation.read, Operation.execute},
        context: context,
      );
      expect(sandbox.ran, ['flutter test']);
      expect(replay.results.single.state, VerificationState.rejected);
      expect(replay.results.single.output, contains('replay refused'));
    });

    test('tool loop: identical sensitive call executes once, '
        'different arguments are a new operation, audit records use', () async {
      final prefs = await prefsWith({});
      final audit = PermissionAuditRegistry(prefs);
      const server = McpServer(
        id: 's',
        name: 'GitHub',
        url: 'https://x/mcp',
        tools: [McpTool('write_file')],
        enabledTools: {'write_file'},
      );
      var executions = 0;
      final provider = Scripted([
        '{"tool":"GitHub.write_file","arguments":{"path":"a","content":"1"}}',
        '{"tool":"GitHub.write_file","arguments":{"content":"1","path":"a"}}',
        '{"tool":"GitHub.write_file","arguments":{"path":"b","content":"2"}}',
        'Done.',
      ]);
      final loop = ToolUseLoop(
        provider,
        [
          ToolBinding(
            server: server,
            tool: const McpTool('write_file'),
            call: (args) async {
              executions++;
              return 'written ${args['path']}';
            },
          ),
        ],
        allowedOperations: const {Operation.write},
        permissionAudit: audit,
        idempotency: IdempotencyRegistry(prefs),
        context: ExecutionContext(
          id: 'tool-task',
          permissions: const {Operation.write},
        ),
      );
      final result = await loop.run([const ChatMessage('user', 'write')]);
      expect(executions, 2); // a once (replay refused), b once
      expect(
        result.calls.where((c) => c.detail.contains('replay refused')),
        hasLength(1),
      );
      final entry = audit.entry('GitHub.write_file', Operation.write)!;
      expect(entry.useCount, 2);
      expect(entry.deniedCount, 1);
      expect(entry.lastUsedAt, isNotNull);
    });

    test('tool loop: revoked tool never executes', () async {
      final prefs = await prefsWith({});
      final audit = PermissionAuditRegistry(prefs);
      await audit.revoke('GitHub.write_file', Operation.write);
      const server = McpServer(
        id: 's',
        name: 'GitHub',
        url: 'https://x/mcp',
        tools: [McpTool('write_file')],
        enabledTools: {'write_file'},
      );
      var executions = 0;
      final loop = ToolUseLoop(
        Scripted(['I cannot write that.']),
        [
          ToolBinding(
            server: server,
            tool: const McpTool('write_file'),
            call: (args) async {
              executions++;
              return 'written';
            },
          ),
        ],
        allowedOperations: const {Operation.write},
        permissionAudit: audit,
      );
      await loop.run([const ChatMessage('user', 'write')]);
      expect(executions, 0);
    });
  });

  group('#22 safe updates', () {
    final apkBytes = utf8.encode('fake-apk-bytes');
    String releaseJson({
      String tag = 'v0.7.0',
      bool checksum = true,
      String apkUrl = 'https://github.com/DEVcatropa/jarvinho/releases/download/v0.7.0/jarvinho-v0.7.0.apk',
    }) => jsonEncode({
      'tag_name': tag,
      'assets': [
        {
          'name': 'jarvinho-v0.7.0.apk',
          'browser_download_url': apkUrl,
          'size': apkBytes.length,
        },
        if (checksum)
          {
            'name': 'jarvinho-v0.7.0.apk.sha256',
            'browser_download_url': 'https://github.com/DEVcatropa/jarvinho/releases/download/v0.7.0/jarvinho-v0.7.0.apk.sha256',
            'size': 90,
          },
      ],
    });

    MockClient clientFor({
      String? release,
      List<int>? apk,
      String? checksumBody,
    }) => MockClient((request) async {
      final url = request.url.toString();
      if (url.contains('api.github.com')) {
        return http.Response(release ?? releaseJson(), 200);
      }
      if (url.endsWith('.sha256')) {
        return http.Response(
          checksumBody ?? '${sha256Hex(apkBytes)}  jarvinho-v0.7.0.apk\n',
          200,
        );
      }
      return http.Response.bytes(apk ?? apkBytes, 200);
    });

    test('verified update returns bytes only on hash match', () async {
      final update = await fetchVerifiedUpdate(
        clientFor(),
        currentVersion: '0.6.0',
      );
      expect(update?.tag, 'v0.7.0');
      expect(update?.bytes, apkBytes);
      expect(update?.sha256, sha256Hex(apkBytes));
    });

    test('hash mismatch is refused, bytes never returned', () async {
      expect(
        fetchVerifiedUpdate(
          clientFor(apk: utf8.encode('tampered-apk')),
          currentVersion: '0.6.0',
        ),
        throwsA(isA<UpdateVerificationException>()),
      );
    });

    test(
      'missing checksum, wrong-name checksum and evil host refused',
      () async {
        expect(
          fetchVerifiedUpdate(
            clientFor(release: releaseJson(checksum: false)),
            currentVersion: '0.6.0',
          ),
          throwsA(isA<UpdateVerificationException>()),
        );
        expect(
          fetchVerifiedUpdate(
            clientFor(checksumBody: '${sha256Hex(apkBytes)}  some-other.apk\n'),
            currentVersion: '0.6.0',
          ),
          throwsA(isA<UpdateVerificationException>()),
        );
        expect(
          fetchVerifiedUpdate(
            clientFor(
              release: releaseJson(
                apkUrl: 'https://evil.example.com/jarvinho-v0.7.0.apk',
              ),
            ),
            currentVersion: '0.6.0',
          ),
          throwsA(isA<UpdateVerificationException>()),
        );
        expect(
          fetchVerifiedUpdate(
            clientFor(checksumBody: 'not-a-hash  jarvinho-v0.7.0.apk'),
            currentVersion: '0.6.0',
          ),
          throwsA(isA<UpdateVerificationException>()),
        );
      },
    );

    test('no newer version returns null; checksum parser is strict', () async {
      expect(
        await fetchVerifiedUpdate(clientFor(), currentVersion: '0.7.0'),
        isNull,
      );
      expect(
        parseChecksumFile(
          '${sha256Hex(apkBytes)} *jarvinho-v0.7.0.apk',
          'jarvinho-v0.7.0.apk',
        ),
        sha256Hex(apkBytes),
      );
      expect(parseChecksumFile('', 'x.apk'), isNull);
      expect(verifyAssetBytes(apkBytes, sha256Hex(apkBytes)), isTrue);
      expect(verifyAssetBytes(const [], sha256Hex(const [])), isFalse);
    });
  });
}

/// Prompt-aware provider for orchestrator isolation: answers by role.
class _RoleProvider implements LlmProvider {
  @override
  Future<String> complete(List<ChatMessage> m, {String? system}) async {
    await Future<void>.delayed(const Duration(milliseconds: 5));
    final prompt = m.last.text;
    if (prompt.contains('coordinator')) return '1. do it';
    if (prompt.contains('verifier')) return 'VERDICT: OK';
    return 'answer';
  }
}

/// Plans READ + TEST for every task.
class _PlanProvider implements LlmProvider {
  @override
  Future<String> complete(List<ChatMessage> m, {String? system}) async =>
      'READ: a.txt\nTEST: flutter test';
}
