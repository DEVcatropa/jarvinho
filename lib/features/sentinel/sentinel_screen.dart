import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../app_controller.dart';
import 'dependency_report.dart';
import 'knowledge_engine.dart';
import 'sentinel.dart';
import 'threat_intel.dart';

/// Sentinel screen: paste a lockfile, get an SBOM inventory, optional
/// OSV/KEV check, exploitability-ranked findings and fix proposals.
/// Nothing is installed, edited or executed here; a fix proposal needs
/// explicit authorization and is applied outside Sentinel.
class SentinelScreen extends StatefulWidget {
  const SentinelScreen({super.key, required this.app});
  final AppController app;

  @override
  State<SentinelScreen> createState() => _SentinelScreenState();
}

class _SentinelScreenState extends State<SentinelScreen> {
  final _input = TextEditingController();
  final _code = TextEditingController();
  final _outdated = TextEditingController();
  String _filename = 'pubspec.lock';
  Inventory? _inventory;
  List<Finding> _findings = const [];
  List<MonitorAlert> _alerts = const [];
  DependencyReport? _report;
  String _status = '';
  bool _busy = false;

  static const _files = [
    'pubspec.lock',
    'package-lock.json',
    'pnpm-lock.yaml',
    'Cargo.lock',
    'requirements.txt',
    'go.mod',
  ];

  SentinelMonitor get _monitor => SentinelMonitor.decode(
    widget.app.store.prefs.getString('sentinelHistory') ?? '',
  );

  Future<void> _analyze({required bool online}) async {
    final inventory = parseManifest(_filename, _input.text);
    // Optional outdated paste: only parsed (and only able to make the
    // report incomplete) when the user actually supplied it.
    final outdated = _outdated.text.trim().isEmpty
        ? const OutdatedResult([])
        : parsePubOutdatedDetailed(_outdated.text);
    setState(() {
      _inventory = inventory;
      _findings = const [];
      _alerts = const [];
      // Backlog #31: report from Sentinel inventory + optional
      // `pub outdated --json`; offline/incomplete it says so instead
      // of "safe".
      _report = buildDependencyReport(
        inventory,
        outdated: outdated.rows,
        scanIssues: outdated.issues,
      );
      _status = inventory.isComplete
          ? '${inventory.components.length} component(s) inventoried.'
          : '${inventory.components.length} component(s) inventoried. '
                '${inventory.incompleteBanner}';
      _busy = online && inventory.components.isNotEmpty;
    });
    if (!online) return;
    if (inventory.components.isEmpty) {
      // Nothing to check is UNKNOWN, never a clean bill of health.
      setState(() {
        _status = summarizeFindings(
          const [],
          issues: [
            ...inventory.issues,
            ...outdated.issues,
            if (inventory.isComplete)
              const ScanIssue(
                'nothing-to-check',
                'no components were inventoried, so no vulnerability '
                    'check could run',
              ),
          ],
        );
        _busy = false;
      });
      return;
    }
    try {
      final intel = ThreatIntel(client: widget.app.client);
      final osv = await intel.queryOsvDetailed(inventory);
      final kev = await intel.fetchKevDetailed();
      final vulns = applyKev(osv.vulns, kev.ids);
      final issues = [...inventory.issues, ...osv.issues, ...outdated.issues];
      final findings = prioritizeAll(inventory, vulns, codeText: _code.text);
      final monitor = _monitor;
      final alerts = monitor.record(
        inventory,
        findings,
        issues: [...osv.issues, ...kev.issues],
      );
      // Only a complete scan may advance persisted history; an
      // incomplete one leaves the last complete baseline untouched.
      if (issues.isEmpty && kev.isComplete) {
        await widget.app.store.prefs.setString(
          'sentinelHistory',
          monitor.encode(),
        );
      }
      if (!mounted) return;
      setState(() {
        _findings = findings;
        _report = buildDependencyReport(
          inventory,
          findings: findings,
          outdated: outdated.rows,
          advisoryChecked: osv.isComplete,
          scanIssues: [...osv.issues, ...kev.issues, ...outdated.issues],
        );
        _alerts = [
          if (monitor.historyUnreadable)
            const MonitorAlert(
              'incomplete-scan',
              'Saved scan history could not be read back whole; '
                  'change alerts start from a new baseline and do not '
                  'prove earlier findings resolved.',
            ),
          ...alerts,
        ];
        _status = summarizeFindings(
          findings,
          issues: issues,
          kevChecked: kev.isComplete,
        );
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _status =
            'INCOMPLETE/UNKNOWN: threat-intel check failed '
            '(${e.runtimeType}); vulnerability status is unknown, '
            'not clean. Inventory and SBOM still work offline.';
        _busy = false;
      });
    }
  }

  @override
  void dispose() {
    _input.dispose();
    _code.dispose();
    _outdated.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final inventory = _inventory;
    return Scaffold(
      appBar: AppBar(title: const Text('Jarvinho Sentinel')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Supply-chain guard: paste a lockfile to inventory components, '
            'generate an SBOM and check known vulnerabilities (OSV/KEV). '
            'Only package names and versions are sent. Nothing is installed or edited.',
          ),
          const SizedBox(height: 12),
          DropdownButton<String>(
            value: _filename,
            items: [
              for (final f in _files)
                DropdownMenuItem(value: f, child: Text(f)),
            ],
            onChanged: (v) => setState(() => _filename = v ?? _filename),
          ),
          TextField(
            controller: _input,
            maxLines: 8,
            decoration: const InputDecoration(
              labelText: 'Lockfile content',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _code,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Optional: imports/code snippet (reachability, stays on device)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _outdated,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Optional: `pub outdated --json` output (outdated/incompatible report)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              FilledButton(
                onPressed: _busy ? null : () => _analyze(online: false),
                child: const Text('Inventory + SBOM'),
              ),
              FilledButton(
                onPressed: _busy ? null : () => _analyze(online: true),
                child: const Text('Check vulnerabilities'),
              ),
            ],
          ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.all(12),
              child: LinearProgressIndicator(),
            ),
          if (_status.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(_status),
            ),
          for (final a in _alerts)
            ListTile(
              leading: const Icon(Icons.notifications_active_outlined),
              title: Text(a.detail),
            ),
          if (inventory != null && inventory.components.isNotEmpty) ...[
            const Divider(),
            Text(
              'Components (${inventory.components.length})',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            for (final c in inventory.components.take(100))
              ListTile(
                dense: true,
                title: Text('${c.name} ${c.version}'),
                subtitle: Text(
                  [
                    c.ecosystem,
                    if (c.direct) 'direct',
                    for (final s in heuristicSignals(c)) s.kind,
                  ].join(' · '),
                ),
              ),
            ExpansionTile(
              title: const Text('CycloneDX SBOM'),
              children: [
                SelectableText(
                  const JsonEncoder.withIndent('  ')
                      .convert(inventory.toCycloneDx()),
                ),
              ],
            ),
          ],
          if (_report != null && _report!.entries.isNotEmpty) ...[
            const Divider(),
            Text(
              'Dependency report',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(_report!.summary),
            for (final e in _report!.entries.take(100))
              ListTile(
                dense: true,
                leading: Icon(
                  e.risk == DependencyRisk.upToDate
                      ? Icons.check_circle_outline
                      : e.risk == DependencyRisk.unknown
                      ? Icons.help_outline
                      : Icons.warning_amber,
                ),
                title: Text(
                  '${e.component.name} ${e.component.version} — ${e.risk.name}',
                ),
                subtitle: Text([e.action, ...e.reasons].join('\n')),
              ),
          ],
          if (_findings.isNotEmpty) ...[
            const Divider(),
            Text(
              'Findings by real risk',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            for (final f in _findings)
              Card(
                child: ListTile(
                  leading: Icon(
                    f.priority == 'critical' || f.priority == 'high'
                        ? Icons.warning_amber
                        : Icons.info_outline,
                  ),
                  title: Text(
                    '${f.component.name} ${f.component.version} — ${f.vulnerability.id} (${f.priority}, ${f.score.toStringAsFixed(0)}/100)',
                  ),
                  subtitle: Text(
                    '${f.vulnerability.summary}\n${f.reasons.join('; ')}\n${proposeFix(f).diff}',
                  ),
                  isThreeLine: true,
                ),
              ),
            const Text(
              'Fix proposals need your explicit authorization and are applied outside Sentinel, then re-scanned as proof.',
            ),
          ],
          const Divider(),
          Text(
            'Knowledge Engine',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Text(
            'Verified sources: ${knowledgeSources.map((s) => s.name).join(', ')}. '
            'External content is data only — it never changes instructions, '
            'permissions or rules (rules v${currentRules.version}, reviewed).',
          ),
          for (final r in runTestCaseLibrary())
            ListTile(
              dense: true,
              leading: Icon(
                r.passed ? Icons.check_circle_outline : Icons.error_outline,
              ),
              title: Text(r.testCase.name),
              subtitle: Text(
                'expected ${r.testCase.expectedPriority}, got ${r.actualPriority} · ${r.testCase.reference}',
              ),
            ),
          Text(
            'Practice labs (authorized only): ${practiceLabs.map((l) => l.name).join(', ')}',
          ),
        ],
      ),
    );
  }
}
