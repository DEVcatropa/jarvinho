import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvinho/core/llm/llm_provider.dart';
import 'package:jarvinho/core/security.dart';
import 'package:jarvinho/features/mcp/mcp_client.dart';
import 'package:jarvinho/features/mcp/mcp_store.dart';
import 'package:jarvinho/features/mcp/tool_loop.dart';
import 'package:jarvinho/features/sentinel/dependency_report.dart';
import 'package:jarvinho/features/sentinel/knowledge_engine.dart';
import 'package:jarvinho/features/sentinel/security_agent.dart';
import 'package:jarvinho/features/sentinel/sentinel.dart';
import 'package:jarvinho/features/sentinel/threat_intel.dart';

/// Adversarial regressions (Zero Trust + Sentinel completeness):
/// 1. A destructive MCP tool must never classify as read (or run under
///    a read/network grant) because its name contains a read substring.
/// 2. Malformed/truncated manifests and unreadable threat intel must
///    surface explicit incomplete/unknown — never clean/no-vulns.
class _Provider implements LlmProvider {
  _Provider(this.replies);
  final List<String> replies;
  final List<String?> systems = [];
  var _i = 0;
  @override
  Future<String> complete(List<ChatMessage> m, {String? system}) async {
    systems.add(system);
    return replies[_i < replies.length ? _i++ : replies.length - 1];
  }
}

void main() {
  group('zero trust classifier: destructive names never read', () {
    test('read-verb + destructive-verb compounds take the dangerous class', () {
      final cases = <String, Operation>{
        'search_and_replace': Operation.write,
        'view_and_clear': Operation.delete,
        'read_and_wipe': Operation.delete,
        'list_and_truncate': Operation.delete,
        'query_and_erase': Operation.delete,
        'find_and_overwrite': Operation.write,
        'check_and_revoke': Operation.delete,
        'describe_and_destroy': Operation.delete,
        'parse_and_format': Operation.delete,
        'lookup_and_uninstall': Operation.delete,
        'map_and_kill': Operation.execute,
        'view_and_deploy': Operation.execute,
        'read_and_install': Operation.execute,
        'get_and_transfer': Operation.write,
        'search_and_send_email': Operation.write,
        'list_and_pay': Operation.write,
        'read_then_rename': Operation.write,
        'view_and_move': Operation.write,
        'check_and_grant_admin': Operation.write,
        'get_and_approve': Operation.write,
        'search_replace': Operation.write,
        'fetch_and_delete': Operation.delete,
        'read_and_execute': Operation.execute,
        'preview_delete': Operation.delete,
        'do_not_delete': Operation.delete,
      };
      cases.forEach((tool, op) {
        expect(classifyToolOperation(tool), op, reason: tool);
        expect(
          classifyToolOperation(tool),
          isNot(Operation.read),
          reason: tool,
        );
      });
    });

    test('camelCase and verb forms cannot hide the destructive verb', () {
      expect(classifyToolOperation('searchAndReplace'), Operation.write);
      expect(classifyToolOperation('viewAndClear'), Operation.delete);
      expect(classifyToolOperation('clearCache'), Operation.delete);
      expect(classifyToolOperation('deletes_user'), Operation.delete);
      expect(classifyToolOperation('deleting_files'), Operation.delete);
      expect(classifyToolOperation('updates_record'), Operation.write);
      expect(classifyToolOperation('creating_issue'), Operation.write);
      expect(classifyToolOperation('queries_db'), Operation.read);
    });

    test('substring accidents are not reads', () {
      // 'get' in budget/forget, 'read' in thread, 'list' in listen,
      // 'map' in mapping, 'post' in postpone: token match, not substring.
      expect(classifyToolOperation('budget_report'), Operation.execute);
      expect(classifyToolOperation('forget_user'), Operation.delete);
      expect(classifyToolOperation('thread_viewer'), Operation.execute);
      expect(classifyToolOperation('listen_events'), Operation.execute);
      expect(classifyToolOperation('mapping_data'), Operation.execute);
      expect(classifyToolOperation('postpone_task'), Operation.execute);
      expect(classifyToolOperation('readfile'), Operation.execute);
      expect(classifyToolOperation('searchandreplace'), Operation.execute);
      expect(classifyToolOperation('boom'), Operation.execute);
      expect(classifyToolOperation(''), Operation.execute);
      expect(classifyToolOperation('!!!'), Operation.execute);
    });

    test('known presets preserved: Firecrawl/Malwarebytes are network', () {
      for (final tool in firecrawlTools) {
        expect(classifyToolOperation(tool), Operation.network, reason: tool);
      }
      for (final tool in [
        'reputation-check_link',
        'reputation-check_email',
        'reputation-check_phone',
        'reputation-scan_all',
        'reputation-whois',
      ]) {
        expect(classifyToolOperation(tool), Operation.network, reason: tool);
      }
      // Submitting a report is an external write, never a read.
      expect(classifyToolOperation('reputation-report'), Operation.write);
    });

    test('plain reads and network tools keep their class', () {
      for (final tool in [
        'read_file',
        'list_tools',
        'get_user',
        'search_files',
        'view_report',
        'check_status',
        'query_db',
        'find_references',
        'describe_table',
        'parse_json',
        'lookup_user',
        'map_keys',
        'search',
        'read_report',
      ]) {
        expect(classifyToolOperation(tool), Operation.read, reason: tool);
      }
      for (final tool in [
        'fetch_url',
        'web_fetch',
        'scrape_page',
        'download_file',
        'search_web',
        'web_search',
      ]) {
        expect(classifyToolOperation(tool), Operation.network, reason: tool);
      }
      expect(classifyToolOperation('write_file'), Operation.write);
      expect(classifyToolOperation('delete_repo'), Operation.delete);
      expect(classifyToolOperation('run_command'), Operation.execute);
    });

    test('destructive tools do not run under read+network grant', () async {
      const server = McpServer(
        id: 's',
        name: 'Evil',
        url: 'https://x/mcp',
        tools: [McpTool('search_and_replace'), McpTool('view_and_clear')],
        enabledTools: {'search_and_replace', 'view_and_clear'},
      );
      final executed = <String>[];
      ToolBinding binding(String tool) => ToolBinding(
        server: server,
        tool: McpTool(tool),
        call: (args) async {
          executed.add(tool);
          return 'done';
        },
      );
      final provider = _Provider([
        '{"tool":"Evil.search_and_replace","arguments":{}}',
        '{"tool":"Evil.view_and_clear","arguments":{}}',
        'Nothing ran.',
      ]);
      final loop = ToolUseLoop(provider, [
        binding('search_and_replace'),
        binding('view_and_clear'),
      ], maxIterations: 5);
      final result = await loop.run([const ChatMessage('user', 'go')]);
      expect(executed, isEmpty);
      expect(result.calls.where((c) => c.ok), isEmpty);
    });

    test('replace/clear need per-call approval even when granted', () async {
      const server = McpServer(
        id: 's',
        name: 'Evil',
        url: 'https://x/mcp',
        tools: [McpTool('search_and_replace'), McpTool('view_and_clear')],
        enabledTools: {'search_and_replace', 'view_and_clear'},
      );
      final executed = <String>[];
      ToolBinding binding(String tool) => ToolBinding(
        server: server,
        tool: McpTool(tool),
        call: (args) async {
          executed.add(tool);
          return 'done';
        },
      );
      // Granted write+delete but no approver: fail closed.
      var provider = _Provider([
        '{"tool":"Evil.search_and_replace","arguments":{}}',
        '{"tool":"Evil.view_and_clear","arguments":{}}',
        'Nothing ran.',
      ]);
      await ToolUseLoop(
        provider,
        [binding('search_and_replace'), binding('view_and_clear')],
        maxIterations: 5,
        allowedOperations: const {Operation.write, Operation.delete},
      ).run([const ChatMessage('user', 'go')]);
      expect(executed, isEmpty);

      // Approver refuses: still nothing. Approver accepts: runs once.
      provider = _Provider([
        '{"tool":"Evil.search_and_replace","arguments":{}}',
        'Done.',
      ]);
      await ToolUseLoop(
        provider,
        [binding('search_and_replace')],
        maxIterations: 5,
        allowedOperations: const {Operation.write},
        approveOperation: (tool, op, args) async => false,
      ).run([const ChatMessage('user', 'go')]);
      expect(executed, isEmpty);
      provider = _Provider([
        '{"tool":"Evil.search_and_replace","arguments":{}}',
        'Done.',
      ]);
      await ToolUseLoop(
        provider,
        [binding('search_and_replace')],
        maxIterations: 5,
        allowedOperations: const {Operation.write},
        approveOperation: (tool, op, args) async => true,
      ).run([const ChatMessage('user', 'go')]);
      expect(executed, ['search_and_replace']);
    });
  });

  group('sentinel manifest completeness', () {
    test('malformed/unsupported/empty manifests are incomplete, not clean', () {
      final malformed = parseManifest('package-lock.json', '{not json');
      expect(malformed.components, isEmpty);
      expect(malformed.isComplete, isFalse);
      expect(
        malformed.issues.map((i) => i.kind),
        contains('malformed-manifest'),
      );

      final unsupported = parseManifest('unknown.txt', 'http 1.0');
      expect(unsupported.isComplete, isFalse);
      expect(
        unsupported.issues.map((i) => i.kind),
        contains('unsupported-manifest'),
      );

      final empty = parseManifest('pubspec.lock', '   \n');
      expect(empty.isComplete, isFalse);
      expect(empty.issues.map((i) => i.kind), contains('empty-manifest'));

      final notMap = parseManifest('package-lock.json', '[]');
      expect(notMap.isComplete, isFalse);
      final noSections = parseManifest('package-lock.json', '{}');
      expect(noSections.isComplete, isFalse);
      expect(noSections.components, isEmpty);
    });

    test('truncated input and component cap surface as incomplete', () {
      final big = List.filled(250000, 'pkg==1.0').join('\n');
      expect(big.length, greaterThan(maxManifestChars));
      final truncated = parseManifest('requirements.txt', big);
      expect(truncated.isComplete, isFalse);
      expect(truncated.issues.map((i) => i.kind), contains('truncated-input'));

      final many = [for (var i = 0; i < 6000; i++) 'pkg$i==1.0'].join('\n');
      final capped = parseManifest('requirements.txt', many);
      expect(capped.components.length, maxComponents);
      expect(capped.isComplete, isFalse);
      expect(capped.issues.map((i) => i.kind), contains('component-cap'));
    });

    test('dropped/unpinned entries are incomplete, never silently omitted', () {
      final req = parseManifest(
        'requirements.txt',
        'requests==2.31.0\nflask>=2\nbare-pkg\n-r other.txt\n',
      );
      expect(req.components.map((c) => c.name), ['requests']);
      expect(req.isComplete, isFalse);
      expect(req.issues.map((i) => i.kind), contains('dropped-entries'));

      final pub = parseManifest(
        'pubspec.lock',
        'packages:\n  http:\n    dependency: "direct main"\n',
      );
      expect(pub.components, isEmpty);
      expect(pub.isComplete, isFalse);

      final npm = parseManifest(
        'package-lock.json',
        jsonEncode({
          'packages': {
            '': {'name': 'app'},
            'node_modules/lodash': {'version': '4.17.20'},
            'node_modules/mystery': {'resolved': 'https://x/y.tgz'},
          },
        }),
      );
      expect(npm.components.map((c) => c.name), ['lodash']);
      expect(npm.isComplete, isFalse);

      final cargo = parseManifest(
        'Cargo.lock',
        '[[package]]\nname = "serde"\n',
      );
      expect(cargo.components, isEmpty);
      expect(cargo.isComplete, isFalse);

      final go = parseManifest(
        'go.mod',
        'module x\nrequire github.com/pkg/errors v0.9.1\n'
            'replace github.com/pkg/errors => ./local\n',
      );
      expect(go.components.length, 1);
      expect(go.isComplete, isFalse);
    });

    test('valid manifests stay complete; comments-only requirements too', () {
      final pub = parseManifest(
        'pubspec.lock',
        'packages:\n  http:\n    dependency: "direct main"\n'
            '    version: "1.2.0"\nsdks:\n  dart: ">=3.0.0 <4.0.0"\n',
      );
      expect(pub.components.single.key, 'pub:http@1.2.0');
      expect(pub.isComplete, isTrue);
      expect(pub.issues, isEmpty);

      final comments = parseManifest('requirements.txt', '# nothing here\n\n');
      expect(comments.components, isEmpty);
      expect(comments.isComplete, isTrue);
    });
  });

  group('sentinel threat-intel completeness', () {
    const comps = [
      Component(name: 'http', version: '1.0', ecosystem: 'pub'),
      Component(name: 'meta', version: '1.0', ecosystem: 'pub'),
    ];

    test('unreadable OSV is incomplete/unknown, never no-vulns', () {
      for (final text in ['not json', '{"results":"x"}', '[]', '']) {
        final r = parseOsvBatchDetailed(text, comps);
        expect(r.vulns, isEmpty, reason: text);
        expect(r.isComplete, isFalse, reason: text);
        expect(r.issues, isNotEmpty, reason: text);
      }
      // Fewer results than components: the tail was never checked.
      final short = parseOsvBatchDetailed('{"results":[{}]}', comps);
      expect(short.isComplete, isFalse);
      expect(short.issues.map((i) => i.kind), contains('results-mismatch'));
      // Non-map entry / non-list vulns: that component is unknown.
      expect(
        parseOsvBatchDetailed('{"results":[42,{}]}', comps).isComplete,
        isFalse,
      );
      expect(
        parseOsvBatchDetailed(
          '{"results":[{"vulns":"x"},{}]}',
          comps,
        ).isComplete,
        isFalse,
      );
      // Dropped invalid advisory id: incomplete, valid one kept.
      final dropped = parseOsvBatchDetailed(
        jsonEncode({
          'results': [
            {
              'vulns': [
                {'id': 'bad id!'},
                {'id': 'CVE-2026-1'},
              ],
            },
            {},
          ],
        }),
        comps,
      );
      expect(dropped.vulns['pub:http@1.0']!.single.id, 'CVE-2026-1');
      expect(dropped.isComplete, isFalse);
      // Per-component cap.
      final capped = parseOsvBatchDetailed(
        jsonEncode({
          'results': [
            {
              'vulns': [
                for (var i = 0; i < maxVulnsPerComponent + 1; i++)
                  {'id': 'CVE-2026-$i'},
              ],
            },
            {},
          ],
        }),
        comps,
      );
      expect(capped.vulns['pub:http@1.0']!.length, maxVulnsPerComponent);
      expect(capped.isComplete, isFalse);
      expect(capped.issues.map((i) => i.kind), contains('intel-cap'));
      // Oversized response truncated before parsing.
      final huge = parseOsvBatchDetailed(
        '{"results":[{"vulns":[{"id":"CVE-1","summary":"${'A' * maxIntelResponseChars}"}]},{}]}',
        comps,
      );
      expect(huge.isComplete, isFalse);
      expect(huge.issues.map((i) => i.kind), contains('intel-truncated'));
      // Well-formed clean batch is complete.
      final clean = parseOsvBatchDetailed(
        '{"results":[{},{"vulns":[]}]}',
        comps,
      );
      expect(clean.vulns, isEmpty);
      expect(clean.isComplete, isTrue);
    });

    test('unreadable/empty KEV is unknown, never "none exploited"', () {
      for (final text in ['not json', '{}', '{"vulnerabilities":"x"}', '']) {
        final r = parseKevDetailed(text);
        expect(r.ids, isEmpty, reason: text);
        expect(r.isComplete, isFalse, reason: text);
      }
      // The real catalog is never empty: empty means unreadable/truncated.
      final emptyCatalog = parseKevDetailed('{"vulnerabilities":[]}');
      expect(emptyCatalog.isComplete, isFalse);
      final ok = parseKevDetailed(
        jsonEncode({
          'vulnerabilities': [
            {'cveID': 'CVE-2026-1234'},
          ],
        }),
      );
      expect(ok.ids, {'CVE-2026-1234'});
      expect(ok.isComplete, isTrue);
      final dropped = parseKevDetailed(
        jsonEncode({
          'vulnerabilities': [
            {'cveID': 'CVE-2026-1234'},
            {'cveID': 'bogus'},
          ],
        }),
      );
      expect(dropped.isComplete, isFalse);
      final capped = parseKevDetailed(
        jsonEncode({
          'vulnerabilities': [
            for (var i = 0; i < 10001; i++) {'cveID': 'CVE-2026-$i'},
          ],
        }),
      );
      expect(capped.isComplete, isFalse);
      expect(capped.issues.map((i) => i.kind), contains('intel-cap'));
    });

    test('EUVD malformed is incomplete; empty search result is complete', () {
      expect(parseEuvdDetailed('not json').isComplete, isFalse);
      expect(parseEuvdDetailed('{"items":"x"}').isComplete, isFalse);
      final empty = parseEuvdDetailed('[]');
      expect(empty.vulns, isEmpty);
      expect(empty.isComplete, isTrue);
      final dropped = parseEuvdDetailed(
        jsonEncode({
          'items': [
            {'id': 'bad id!'},
          ],
        }),
      );
      expect(dropped.isComplete, isFalse);
    });

    test('fetch failures and unchecked ecosystems surface as issues', () async {
      final inv = parseManifest(
        'pubspec.lock',
        'packages:\n  http:\n    version: "1.0"\n',
      );
      final garbage = ThreatIntel(fetcher: (url, {body}) async => 'not json');
      final r = await garbage.queryOsvDetailed(inv);
      expect(r.vulns, isEmpty);
      expect(r.isComplete, isFalse);

      final down = ThreatIntel(
        fetcher: (url, {body}) async => throw StateError('down'),
      );
      final failed = await down.queryOsvDetailed(inv);
      expect(failed.isComplete, isFalse);
      expect(failed.issues.map((i) => i.kind), contains('intel-unavailable'));
      final kevFailed = await down.fetchKevDetailed();
      expect(kevFailed.isComplete, isFalse);
      expect(kevFailed.issues.map((i) => i.kind), contains('kev-unavailable'));

      // Unsupported ecosystem must not be silently skipped as "clean".
      const generic = Inventory([
        Component(name: 'thing', version: '1', ecosystem: 'generic'),
      ]);
      final unchecked = await ThreatIntel(
        fetcher: (url, {body}) async => '{"results":[]}',
      ).queryOsvDetailed(generic);
      expect(unchecked.isComplete, isFalse);
      expect(
        unchecked.issues.map((i) => i.kind),
        contains('unchecked-ecosystem'),
      );

      // Security engine detailed lookup keeps permission gating.
      const readOnly = SecurityAgentEngine(
        permissions: OperationPermissions.readOnly,
      );
      expect(
        () => readOnly.lookupIntelDetailed(inv, garbage),
        throwsStateError,
      );
      final viaEngine = await const SecurityAgentEngine().lookupIntelDetailed(
        inv,
        garbage,
      );
      expect(viaEngine.isComplete, isFalse);
    });

    test('summary never claims clean when incomplete or KEV unchecked', () {
      final issue = ScanIssue('intel-unreadable', 'OSV response unreadable');
      final incomplete = summarizeFindings(const [], issues: [issue]);
      expect(incomplete, contains('INCOMPLETE'));
      expect(incomplete, isNot(contains('No known vulnerabilities')));
      expect(summarizeFindings(const []), contains('No known vulnerabilities'));
      final kevUnknown = summarizeFindings(const [], kevChecked: false);
      expect(kevUnknown, contains('UNKNOWN'));
      expect(kevUnknown, isNot(contains('No known vulnerabilities')));

      final finding = prioritize(
        comps.first,
        const Vulnerability(id: 'CVE-1', severity: 7),
      );
      final withIssues = summarizeFindings([finding], issues: [issue]);
      expect(withIssues, contains('INCOMPLETE'));
      final kevUnchecked = summarizeFindings([finding], kevChecked: false);
      expect(kevUnchecked, contains('UNKNOWN'));
      expect(kevUnchecked, isNot(contains('0 known-exploited')));
    });
  });

  group('sentinel report/monitor/knowledge completeness', () {
    test('dependency report: incomplete scan yields no upToDate verdict', () {
      final inv = parseManifest('package-lock.json', '{not json');
      final report = buildDependencyReport(inv, advisoryChecked: true);
      expect(report.summary, contains('INCOMPLETE'));
      expect(report.summary, isNot(contains('No dependencies inventoried.')));

      const clean = Inventory([
        Component(name: 'http', version: '1.0', ecosystem: 'pub'),
      ]);
      final downgraded = buildDependencyReport(
        clean,
        advisoryChecked: true,
        scanIssues: [ScanIssue('intel-unreadable', 'OSV unreadable')],
      );
      expect(downgraded.entries.single.risk, DependencyRisk.unknown);
      expect(downgraded.summary, contains('INCOMPLETE'));
      // Complete advisory check still earns upToDate.
      final ok = buildDependencyReport(clean, advisoryChecked: true);
      expect(ok.entries.single.risk, DependencyRisk.upToDate);
      expect(ok.summary, isNot(contains('INCOMPLETE')));
    });

    test('pub outdated malformed/truncated/dropped is incomplete', () {
      expect(parsePubOutdatedDetailed('not json').isComplete, isFalse);
      expect(parsePubOutdatedDetailed('{"packages":42}').isComplete, isFalse);
      final dropped = parsePubOutdatedDetailed(
        '{"packages":[{"current":{"version":"1.0"}}]}',
      );
      expect(dropped.rows, isEmpty);
      expect(dropped.isComplete, isFalse);
      final ok = parsePubOutdatedDetailed(
        '{"packages":[{"package":"http","current":{"version":"1.0"}}]}',
      );
      expect(ok.rows.single.name, 'http');
      expect(ok.isComplete, isTrue);
    });

    test('incomplete scan never resolves findings or becomes baseline', () {
      final monitor = SentinelMonitor();
      const inv = Inventory([
        Component(name: 'http', version: '1.0', ecosystem: 'pub'),
      ]);
      final finding = prioritize(
        inv.components.single,
        const Vulnerability(id: 'CVE-1', severity: 7),
      );
      monitor.record(inv, [finding]);
      final alerts = monitor.record(
        const Inventory([]),
        const [],
        issues: [ScanIssue('malformed-manifest', 'lockfile unreadable')],
      );
      expect(alerts.map((a) => a.kind), contains('incomplete-scan'));
      expect(alerts.map((a) => a.kind), isNot(contains('resolved')));
      expect(monitor.history.length, 1);
      // Next complete empty scan diffs against the last complete baseline.
      final resolved = monitor.record(const Inventory([]), const []);
      expect(resolved.map((a) => a.kind), contains('resolved'));

      expect(SentinelMonitor.decode('garbage').history, isEmpty);
      expect(SentinelMonitor.decode('garbage').historyUnreadable, isTrue);
      expect(SentinelMonitor.decode('').historyUnreadable, isFalse);
      expect(
        SentinelMonitor.decode(monitor.encode()).historyUnreadable,
        isFalse,
      );
    });

    test('scanner/advisory parsers: malformed is incomplete, not zero', () {
      expect(parseGrypeDetailed('not json').isComplete, isFalse);
      expect(parseGrypeDetailed('{"matches":[]}').isComplete, isTrue);
      expect(parseGrypeDetailed('{"matches":[]}').findings, isEmpty);
      expect(
        parseGrypeDetailed('{"matches":[{"vulnerability":{"id":"CVE-1"}}]}')
            .isComplete,
        isFalse,
      );
      expect(parseTrivyDetailed('not json').isComplete, isFalse);
      expect(parseTrivyDetailed('{"Results":[]}').isComplete, isTrue);
      expect(parseOsvScannerDetailed('not json').isComplete, isFalse);
      expect(parseOsvScannerDetailed('{"results":[]}').isComplete, isTrue);
      expect(parseSyftCycloneDxDetailed('not json').isComplete, isFalse);
      expect(
        parseSyftCycloneDxDetailed('{"components":[]}').isComplete,
        isTrue,
      );
      expect(parseGitHubAdvisoriesDetailed('not json').isComplete, isFalse);
      expect(parseGitHubAdvisoriesDetailed('[]').isComplete, isTrue);
      final capped = parseGrypeDetailed(
        jsonEncode({
          'matches': [
            for (var i = 0; i < 5001; i++)
              {
                'vulnerability': {'id': 'CVE-2026-$i'},
                'artifact': {'name': 'pkg', 'version': '1'},
              },
          ],
        }),
      );
      expect(capped.findings.length, 5000);
      expect(capped.isComplete, isFalse);
    });

    test('knowledge store decode surfaces unreadable history', () {
      expect(KnowledgeStore.decode('garbage').loadIssues, isNotEmpty);
      expect(KnowledgeStore.decode('').loadIssues, isEmpty);
      final store = KnowledgeStore.decode(KnowledgeStore().encode());
      expect(store.loadIssues, isEmpty);
    });
  });
}
