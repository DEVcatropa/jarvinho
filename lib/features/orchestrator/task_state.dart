import '../tasks/task_runner.dart' show VerificationState;

/// Honest UX states (backlog #43): the user always sees whether Jarvinho
/// is planning, waiting for authorization, executing, verifying or
/// correcting — and "completed" is split into verified (with evidence)
/// and unverified (an answer exists, but nothing proved it). The state
/// machine below makes the dishonest transition unrepresentable:
/// [TaskPhase.completedVerified] is reachable only from verifying with
/// an approved [VerificationState] as evidence.
enum TaskPhase {
  idle,
  planning,
  awaitingAuthorization,
  executing,
  verifying,
  correcting,
  completedVerified,
  completedUnverified,
  failed,
  cancelled,
}

extension TaskPhaseInfo on TaskPhase {
  /// Work is actually happening (a spinner is honest only here).
  bool get isActive => switch (this) {
    TaskPhase.planning ||
    TaskPhase.executing ||
    TaskPhase.verifying ||
    TaskPhase.correcting => true,
    _ => false,
  };

  bool get isTerminal => switch (this) {
    TaskPhase.completedVerified ||
    TaskPhase.completedUnverified ||
    TaskPhase.failed ||
    TaskPhase.cancelled => true,
    _ => false,
  };

  /// Only a verified completion may be presented as success.
  bool get isSuccess => this == TaskPhase.completedVerified;

  String label({required bool pt}) => switch (this) {
    TaskPhase.idle => pt ? 'Pronto' : 'Ready',
    TaskPhase.planning => pt ? 'Planejando…' : 'Planning…',
    TaskPhase.awaitingAuthorization =>
      pt ? 'Aguardando sua autorização' : 'Waiting for your authorization',
    TaskPhase.executing => pt ? 'Executando…' : 'Executing…',
    TaskPhase.verifying => pt ? 'Verificando…' : 'Verifying…',
    TaskPhase.correcting => pt ? 'Corrigindo…' : 'Correcting…',
    TaskPhase.completedVerified =>
      pt ? 'Concluído e verificado' : 'Completed and verified',
    TaskPhase.completedUnverified =>
      pt
          ? 'Terminou SEM verificação (não comprovado)'
          : 'Finished WITHOUT verification (not proven)',
    TaskPhase.failed => pt ? 'Falhou' : 'Failed',
    TaskPhase.cancelled => pt ? 'Cancelado' : 'Cancelled',
  };
}

/// Guarded transitions for one task run. Invalid moves throw [StateError]
/// instead of letting the UI claim a state that never happened.
class TaskStateMachine {
  TaskPhase _phase = TaskPhase.idle;
  final _history = <TaskPhase>[TaskPhase.idle];

  TaskPhase get phase => _phase;

  /// Every phase entered, in order (for the report and tests).
  List<TaskPhase> get history => List.unmodifiable(_history);

  static const _allowed = <TaskPhase, Set<TaskPhase>>{
    TaskPhase.idle: {
      TaskPhase.planning,
      TaskPhase.awaitingAuthorization,
      TaskPhase.failed,
      TaskPhase.cancelled,
    },
    TaskPhase.planning: {
      TaskPhase.awaitingAuthorization,
      TaskPhase.executing,
      TaskPhase.failed,
      TaskPhase.cancelled,
    },
    TaskPhase.awaitingAuthorization: {
      TaskPhase.planning,
      TaskPhase.executing,
      TaskPhase.verifying,
      TaskPhase.correcting,
      TaskPhase.failed,
      TaskPhase.cancelled,
    },
    TaskPhase.executing: {
      TaskPhase.awaitingAuthorization,
      TaskPhase.verifying,
      // An answer with no verification step is honest only as unverified.
      TaskPhase.completedUnverified,
      TaskPhase.failed,
      TaskPhase.cancelled,
    },
    TaskPhase.verifying: {
      TaskPhase.awaitingAuthorization,
      TaskPhase.correcting,
      TaskPhase.completedVerified,
      TaskPhase.completedUnverified,
      TaskPhase.failed,
      TaskPhase.cancelled,
    },
    TaskPhase.correcting: {
      TaskPhase.awaitingAuthorization,
      TaskPhase.executing,
      TaskPhase.verifying,
      TaskPhase.completedUnverified,
      TaskPhase.failed,
      TaskPhase.cancelled,
    },
    TaskPhase.completedVerified: {},
    TaskPhase.completedUnverified: {},
    TaskPhase.failed: {},
    TaskPhase.cancelled: {},
  };

  bool canTransition(TaskPhase next, {VerificationState? evidence}) {
    if (next == TaskPhase.completedVerified &&
        evidence != VerificationState.approved) {
      return false; // no evidence, no "completed" claim
    }
    return _allowed[_phase]?.contains(next) ?? false;
  }

  TaskPhase transition(TaskPhase next, {VerificationState? evidence}) {
    if (!canTransition(next, evidence: evidence)) {
      throw StateError(
        'invalid task phase transition ${_phase.name} -> ${next.name}'
        '${next == TaskPhase.completedVerified ? ' without approved evidence' : ''}',
      );
    }
    _phase = next;
    _history.add(next);
    return _phase;
  }

  /// Back to idle for the next run; history restarts with it.
  void reset() {
    _phase = TaskPhase.idle;
    _history
      ..clear()
      ..add(TaskPhase.idle);
  }
}
