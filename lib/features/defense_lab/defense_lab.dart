import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Defense Lab: a defensive, authorized training corner inside the app.
///
/// The full-size architecture this teaches is docs/SECURITY_LAB.md: one
/// HTTPS edge, an isolated internal network with no egress, OAuth2/OIDC
/// with MFA, acceptable-use acceptance, synthetic data only and a
/// persistent audit trail. Here the same ideas run in miniature and
/// entirely on the device:
///
/// * the acceptable-use policy (AUP) must be accepted before anything
///   else unlocks, and the acceptance is stored with its version;
/// * every record the lab shows is synthetic, generated on the device;
/// * scenarios simulate a vulnerability *pattern* abstractly — inputs
///   are described, never executed, and no payload ever runs;
/// * an isolation self-check reports the lab's own guardrails;
/// * lab actions are written to an audit list kept on the device.
///
/// Pure Dart plus SharedPreferences, so the logic is unit-testable.

/// Bump when the AUP text changes; everyone accepts again.
const defenseLabAupVersion = 1;

enum LabEventType { aupAccepted, simulationRun, syntheticRegenerated, isolationChecked }

class LabAuditEvent {
  const LabAuditEvent(this.type, this.at, [this.detail = '']);
  final LabEventType type;
  final DateTime at;
  final String detail;

  Map<String, Object?> toJson() => {'type': type.name, 'at': at.toIso8601String(), 'detail': detail};

  static LabAuditEvent? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final type = LabEventType.values.asNameMap()[raw['type']];
    final at = DateTime.tryParse('${raw['at']}');
    if (type == null || at == null) return null;
    return LabAuditEvent(type, at, '${raw['detail'] ?? ''}');
  }
}

/// One abstract vulnerability pattern and the defense that stops it.
/// [pattern] describes the shape of the attack in words; it is never a
/// runnable payload, and the simulation never executes anything.
class DefenseScenario {
  const DefenseScenario(this.id, this.title, this.pattern, this.defense);
  final String id;
  final String title;
  final String pattern;
  final String defense;
}

/// Scenario seeds, Portuguese or English like the prompt library seeds;
/// other languages read the English set.
List<DefenseScenario> defenseScenarios(bool pt) => [
  DefenseScenario(
    'injection',
    pt ? 'Injeção em consulta' : 'Query injection',
    pt
        ? 'Uma entrada tenta mudar a lógica da consulta ao banco de dados em vez de ser tratada como um valor comum.'
        : 'An input tries to change the logic of the database query instead of being treated as an ordinary value.',
    pt
        ? 'Consultas parametrizadas: o valor vai separado do comando, então ele nunca vira lógica.'
        : 'Parameterized queries: the value travels separately from the command, so it never becomes logic.',
  ),
  DefenseScenario(
    'xss',
    pt ? 'Script na página (XSS)' : 'Script in the page (XSS)',
    pt
        ? 'Um texto salvo por um usuário tenta ser interpretado como código quando outra pessoa abre a página.'
        : 'Text saved by one user tries to be interpreted as code when someone else opens the page.',
    pt
        ? 'Codificação de saída: o texto é mostrado como texto, nunca como código, e uma CSP restringe scripts.'
        : 'Output encoding: text is shown as text, never as code, and a CSP restricts scripts.',
  ),
  DefenseScenario(
    'access',
    pt ? 'Acesso sem permissão' : 'Broken access control',
    pt
        ? 'Um usuário comum tenta abrir uma área ou registro que pertence a outra pessoa trocando um identificador.'
        : 'An ordinary user tries to open an area or record that belongs to someone else by changing an identifier.',
    pt
        ? 'Verificação de permissão no servidor, em cada pedido: ser dono do registro é conferido, não presumido.'
        : 'Server-side permission checks on every request: ownership is verified, never assumed.',
  ),
  DefenseScenario(
    'secrets',
    pt ? 'Segredo exposto' : 'Exposed secret',
    pt
        ? 'Uma chave ou senha aparece em código, log ou mensagem de erro, onde qualquer leitor pode copiá-la.'
        : 'A key or password shows up in code, logs or an error message, where any reader can copy it.',
    pt
        ? 'Segredos fora do código, em cofre próprio, com rotação; logs e erros nunca mostram o valor.'
        : 'Secrets outside the code, in a dedicated vault, with rotation; logs and errors never show the value.',
  ),
];

/// The outcome of one abstract simulation run.
class SimulationResult {
  const SimulationResult(this.scenarioId, this.defenseOn, this.recordsExposed, this.recordsTotal);
  final String scenarioId;
  final bool defenseOn;

  /// Synthetic records the pattern would have reached. Zero with the
  /// defense on; the point of the exercise is seeing that number drop.
  final int recordsExposed;
  final int recordsTotal;
  bool get blocked => recordsExposed == 0;
}

/// Simulates [scenario] against [syntheticRecords] invented records.
/// Abstract on purpose: it counts what the pattern *would* reach with
/// and without the defense. Nothing is executed, sent or stored.
SimulationResult simulatePattern(DefenseScenario scenario, {required bool defenseOn, required int syntheticRecords}) {
  final exposed = defenseOn ? 0 : syntheticRecords;
  return SimulationResult(scenario.id, defenseOn, exposed, syntheticRecords);
}

/// Invented records for the lab. Deterministic for a given [seed] so a
/// class can reproduce the same dataset; obviously fake by construction.
List<String> syntheticRecords(int seed, {int count = 8}) {
  const first = ['Ana', 'Bruno', 'Carla', 'Diego', 'Elisa', 'Fabio', 'Gabi', 'Heitor'];
  const kind = ['order', 'ticket', 'invoice', 'note'];
  return [
    for (var i = 0; i < count; i++)
      '${first[(seed + i * 3) % first.length]} Example — ${kind[(seed + i) % kind.length]} #${1000 + seed * 17 + i} (synthetic)',
  ];
}

/// One line of the isolation self-check.
class IsolationCheck {
  const IsolationCheck(this.id, this.passed);
  final String id;
  final bool passed;
}

/// The lab's own guardrails, checked from its actual state: AUP
/// accepted at the current version, synthetic data only, no network
/// use by design, and audit recording on. Mirrors the checklist in
/// docs/SECURITY_LAB.md, scaled down to this device.
List<IsolationCheck> isolationChecks({required bool aupAccepted, required bool auditRecording}) => [
  IsolationCheck('aup', aupAccepted),
  const IsolationCheck('synthetic', true),
  const IsolationCheck('noNetwork', true),
  const IsolationCheck('noPayloads', true),
  IsolationCheck('audit', auditRecording),
];

class DefenseLabStore {
  DefenseLabStore(this._prefs);
  final SharedPreferences _prefs;

  static const _aupVersionKey = 'defenseLabAupVersion';
  static const _aupAtKey = 'defenseLabAupAcceptedAt';
  static const _auditKey = 'defenseLabAudit';
  static const _seedKey = 'defenseLabSyntheticSeed';
  static const _maxAuditEvents = 200;

  bool get aupAccepted => _prefs.getInt(_aupVersionKey) == defenseLabAupVersion;

  DateTime? get aupAcceptedAt => DateTime.tryParse(_prefs.getString(_aupAtKey) ?? '');

  int get syntheticSeed => _prefs.getInt(_seedKey) ?? 1;

  List<LabAuditEvent> auditEvents() {
    final raw = _prefs.getString(_auditKey);
    if (raw == null) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return [for (final e in decoded) ?LabAuditEvent.fromJson(e)];
    } catch (_) {
      return [];
    }
  }

  Future<void> _record(LabEventType type, [String detail = '']) async {
    final events = [...auditEvents(), LabAuditEvent(type, DateTime.now().toUtc(), detail)];
    final kept = events.length > _maxAuditEvents ? events.sublist(events.length - _maxAuditEvents) : events;
    await _prefs.setString(_auditKey, jsonEncode([for (final e in kept) e.toJson()]));
  }

  /// Stores the acceptance (version + UTC time) and audits it, like
  /// the AUP gate in docs/SECURITY_LAB.md.
  Future<void> acceptAup() async {
    await _prefs.setInt(_aupVersionKey, defenseLabAupVersion);
    await _prefs.setString(_aupAtKey, DateTime.now().toUtc().toIso8601String());
    await _record(LabEventType.aupAccepted, 'v$defenseLabAupVersion');
  }

  Future<void> recordSimulation(SimulationResult result) =>
      _record(LabEventType.simulationRun, '${result.scenarioId}:${result.defenseOn ? 'defense-on' : 'defense-off'}');

  Future<int> regenerateSynthetic() async {
    final next = syntheticSeed + 1;
    await _prefs.setInt(_seedKey, next);
    await _record(LabEventType.syntheticRegenerated, 'seed $next');
    return next;
  }

  Future<void> recordIsolationCheck() => _record(LabEventType.isolationChecked);
}
