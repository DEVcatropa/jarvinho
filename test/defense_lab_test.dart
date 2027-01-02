import 'package:flutter_test/flutter_test.dart';
import 'package:jarvinho/features/defense_lab/defense_lab.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('simulation is abstract: defense on exposes nothing', () {
    final scenario = defenseScenarios(false).first;
    final on = simulatePattern(scenario, defenseOn: true, syntheticRecords: 8);
    expect(on.blocked, isTrue);
    expect(on.recordsExposed, 0);
    final off = simulatePattern(scenario, defenseOn: false, syntheticRecords: 8);
    expect(off.recordsExposed, 8);
    // Patterns are described in words, never runnable payloads.
    for (final s in [...defenseScenarios(true), ...defenseScenarios(false)]) {
      expect(s.pattern, isNot(contains("' OR")));
      expect(s.pattern, isNot(contains('<script')));
    }
  });

  test('synthetic records are deterministic and obviously fake', () {
    expect(syntheticRecords(3), syntheticRecords(3));
    expect(syntheticRecords(3), isNot(syntheticRecords(4)));
    for (final r in syntheticRecords(1)) {
      expect(r, contains('synthetic'));
    }
  });

  test('AUP acceptance and audit events persist', () async {
    SharedPreferences.setMockInitialValues({});
    final store = DefenseLabStore(await SharedPreferences.getInstance());
    expect(store.aupAccepted, isFalse);
    await store.acceptAup();
    expect(store.aupAccepted, isTrue);
    expect(store.aupAcceptedAt, isNotNull);
    await store.recordSimulation(
      simulatePattern(defenseScenarios(true).first, defenseOn: true, syntheticRecords: 8),
    );
    await store.regenerateSynthetic();
    await store.recordIsolationCheck();
    final reopened = DefenseLabStore(await SharedPreferences.getInstance());
    expect(reopened.aupAccepted, isTrue);
    expect(reopened.syntheticSeed, 2);
    expect(
      reopened.auditEvents().map((e) => e.type),
      [
        LabEventType.aupAccepted,
        LabEventType.simulationRun,
        LabEventType.syntheticRegenerated,
        LabEventType.isolationChecked,
      ],
    );
  });

  test('isolation checks reflect AUP and audit state', () {
    final before = isolationChecks(aupAccepted: false, auditRecording: true);
    expect(before.firstWhere((c) => c.id == 'aup').passed, isFalse);
    expect(before.where((c) => !c.passed).length, 1);
    final after = isolationChecks(aupAccepted: true, auditRecording: true);
    expect(after.every((c) => c.passed), isTrue);
  });

  test('tampered audit data is ignored, not fatal', () async {
    SharedPreferences.setMockInitialValues({'defenseLabAudit': 'not json'});
    final store = DefenseLabStore(await SharedPreferences.getInstance());
    expect(store.auditEvents(), isEmpty);
  });
}
