import 'package:material_ui/material_ui.dart';

import '../../app_controller.dart';
import '../../l10n/app_localizations.dart';
import 'defense_lab.dart';
import 'self_test_screen.dart';

/// Defense Lab tab: AUP gate, synthetic data, abstract pattern
/// simulation, isolation self-check and the audit list. The concepts
/// mirror docs/SECURITY_LAB.md; nothing here runs a payload, touches
/// the network or accepts real data.
class DefenseLabScreen extends StatefulWidget {
  const DefenseLabScreen({super.key, required this.app});
  final AppController app;

  @override
  State<DefenseLabScreen> createState() => _DefenseLabScreenState();
}

class _DefenseLabScreenState extends State<DefenseLabScreen> {
  late final _store = DefenseLabStore(widget.app.store.prefs);
  final _defenseOn = <String, bool>{};
  final _results = <String, SimulationResult>{};
  List<IsolationCheck>? _checks;

  Future<void> _accept() async {
    await _store.acceptAup();
    if (mounted) setState(() {});
  }

  Future<void> _simulate(DefenseScenario scenario, int recordCount) async {
    final result = simulatePattern(
      scenario,
      defenseOn: _defenseOn[scenario.id] ?? true,
      syntheticRecords: recordCount,
    );
    await _store.recordSimulation(result);
    if (mounted) setState(() => _results[scenario.id] = result);
  }

  Future<void> _regenerate() async {
    await _store.regenerateSynthetic();
    if (mounted) {
      setState(() {
        _results.clear();
        _checks = null;
      });
    }
  }

  Future<void> _checkIsolation() async {
    await _store.recordIsolationCheck();
    if (mounted) {
      setState(
        () => _checks = isolationChecks(aupAccepted: _store.aupAccepted, auditRecording: true),
      );
    }
  }

  String _checkLabel(AppLocalizations t, String id) => switch (id) {
    'aup' => t.labCheckAup,
    'synthetic' => t.labCheckSynthetic,
    'noNetwork' => t.labCheckNoNetwork,
    'noPayloads' => t.labCheckNoPayloads,
    _ => t.labCheckAudit,
  };

  String _eventLabel(AppLocalizations t, LabAuditEvent e) {
    final what = switch (e.type) {
      LabEventType.aupAccepted => t.labEventAup,
      LabEventType.simulationRun => t.labEventSimulation,
      LabEventType.syntheticRegenerated => t.labEventRegenerated,
      LabEventType.isolationChecked => t.labEventIsolation,
    };
    final when = e.at.toLocal().toString().substring(0, 16);
    return e.detail.isEmpty ? '$when — $what' : '$when — $what (${e.detail})';
  }

  Widget _section(String title, IconData icon, List<Widget> children) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon),
              const SizedBox(width: 8),
              Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
            ],
          ),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final pt = Localizations.localeOf(context).languageCode == 'pt';
    final accepted = _store.aupAccepted;
    final records = syntheticRecords(_store.syntheticSeed);
    final events = _store.auditEvents().reversed.toList();
    return Scaffold(
      appBar: AppBar(title: Text(t.navLab)),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Text(t.labIntro),
          const SizedBox(height: 12),
          _section(t.labAupTitle, Icons.gavel_outlined, [
            Text(t.labAupBody),
            const SizedBox(height: 8),
            if (accepted)
              Row(
                children: [
                  const Icon(Icons.check_circle_outline),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      t.labAupAccepted(
                        (_store.aupAcceptedAt?.toLocal().toString() ?? '').substring(0, 10),
                      ),
                    ),
                  ),
                ],
              )
            else
              FilledButton.icon(
                onPressed: _accept,
                icon: const Icon(Icons.check),
                label: Text(t.labAupAccept),
              ),
          ]),
          if (!accepted)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  const Icon(Icons.lock_outline),
                  const SizedBox(width: 8),
                  Expanded(child: Text(t.labLocked)),
                ],
              ),
            )
          else ...[
            _section(t.labSyntheticTitle, Icons.dataset_outlined, [
              Text(t.labSyntheticBody),
              const SizedBox(height: 8),
              for (final r in records) Text('• $r'),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _regenerate,
                icon: const Icon(Icons.refresh),
                label: Text(t.labRegenerate),
              ),
            ]),
            _section(t.labScenariosTitle, Icons.shield_outlined, [
              Text(t.labScenariosBody),
              for (final s in defenseScenarios(pt)) ...[
                const Divider(height: 24),
                Text(s.title, style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 4),
                Text('${t.labPatternLabel}: ${s.pattern}'),
                const SizedBox(height: 4),
                Text('${t.labDefenseLabel}: ${s.defense}'),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _defenseOn[s.id] ?? true,
                  title: Text(t.labDefenseToggle),
                  onChanged: (v) => setState(() => _defenseOn[s.id] = v),
                ),
                FilledButton.tonalIcon(
                  onPressed: () => _simulate(s, records.length),
                  icon: const Icon(Icons.play_arrow_outlined),
                  label: Text(t.labSimulate),
                ),
                if (_results[s.id] case final r?) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(r.blocked ? Icons.verified_user_outlined : Icons.warning_amber_outlined),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          r.blocked
                              ? t.labResultBlocked(r.recordsTotal)
                              : t.labResultExposed(r.recordsExposed, r.recordsTotal),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ]),
            _section(t.selfTestTitle, Icons.shield_outlined, [
              Text(t.selfTestIntro),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => SelfTestScreen(app: widget.app))),
                icon: const Icon(Icons.play_arrow),
                label: Text(t.selfTestRun),
              ),
            ]),
            _section(t.labIsolationTitle, Icons.fence_outlined, [
              Text(t.labIsolationBody),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _checkIsolation,
                icon: const Icon(Icons.fact_check_outlined),
                label: Text(t.labIsolationCheck),
              ),
              if (_checks case final checks?) ...[
                const SizedBox(height: 8),
                for (final c in checks)
                  Row(
                    children: [
                      Icon(c.passed ? Icons.check_circle_outline : Icons.cancel_outlined),
                      const SizedBox(width: 8),
                      Expanded(child: Text(_checkLabel(t, c.id))),
                    ],
                  ),
              ],
            ]),
            _section(t.labAuditTitle, Icons.receipt_long_outlined, [
              if (events.isEmpty)
                Text(t.labAuditEmpty)
              else
                for (final e in events) Text(_eventLabel(t, e)),
            ]),
          ],
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(t.labDocsNote, style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}
