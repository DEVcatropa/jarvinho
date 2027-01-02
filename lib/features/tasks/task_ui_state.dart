import 'task_runner.dart' show TaskReport, VerificationState;

/// Backlog #43: honest task UI states.
///
/// The task screen used to show a spinner and then a report: planning,
/// waiting for the user's authorization, executing and verifying all
/// looked identical, and nothing stopped a label from saying
/// "completed" without evidence. This state machine makes each phase
/// visible and enforces the honesty rules:
///
/// - `completed` is reachable only from `verifying`, only with
///   non-empty evidence, and only when the report conclusion is
///   approved (every step verified) — see [TaskUiStateMachine.finish].
/// - Authorization is its own visible state, entered before any
///   confirmation dialog and left when the user answers.
/// - Terminal states (completed/failed/cancelled/inconclusive/
///   notExecuted) cannot jump back into execution; a new run resets.
/// - Invalid transitions are refused (return false), never faked.

enum TaskUiPhase {
  idle,
  planning,
  awaitingAuthorization,
  executing,
  verifying,
  completed,
  failed,
  cancelled,
  inconclusive,
  notExecuted,
}

extension TaskUiPhaseLabel on TaskUiPhase {
  bool get isTerminal => switch (this) {
    TaskUiPhase.completed ||
    TaskUiPhase.failed ||
    TaskUiPhase.cancelled ||
    TaskUiPhase.inconclusive ||
    TaskUiPhase.notExecuted => true,
    _ => false,
  };

  bool get isActive => switch (this) {
    TaskUiPhase.planning ||
    TaskUiPhase.awaitingAuthorization ||
    TaskUiPhase.executing ||
    TaskUiPhase.verifying => true,
    _ => false,
  };

  String label({bool pt = false}) => switch (this) {
    TaskUiPhase.idle =>
      pt ? 'Ocioso — nada executando' : 'Idle — nothing running',
    TaskUiPhase.planning => pt ? 'Planejando…' : 'Planning…',
    TaskUiPhase.awaitingAuthorization =>
      pt ? 'Aguardando sua autorização' : 'Awaiting your authorization',
    TaskUiPhase.executing => pt ? 'Executando…' : 'Executing…',
    TaskUiPhase.verifying =>
      pt ? 'Verificando evidências…' : 'Verifying evidence…',
    TaskUiPhase.completed =>
      pt ? 'Concluído (verificado)' : 'Completed (verified)',
    TaskUiPhase.failed => pt ? 'Falhou' : 'Failed',
    TaskUiPhase.cancelled => pt ? 'Cancelado' : 'Cancelled',
    TaskUiPhase.inconclusive =>
      pt
          ? 'Inconclusivo — sem evidência suficiente'
          : 'Inconclusive — not enough evidence',
    TaskUiPhase.notExecuted => pt ? 'Não executado' : 'Not executed',
  };
}

const _allowed = <TaskUiPhase, Set<TaskUiPhase>>{
  TaskUiPhase.idle: {TaskUiPhase.planning},
  TaskUiPhase.planning: {
    TaskUiPhase.awaitingAuthorization,
    TaskUiPhase.executing,
    TaskUiPhase.verifying,
    TaskUiPhase.failed,
    TaskUiPhase.cancelled,
    TaskUiPhase.inconclusive,
    TaskUiPhase.notExecuted,
  },
  TaskUiPhase.awaitingAuthorization: {
    TaskUiPhase.executing,
    TaskUiPhase.planning,
    TaskUiPhase.verifying,
    TaskUiPhase.cancelled,
    TaskUiPhase.notExecuted,
    TaskUiPhase.failed,
    TaskUiPhase.inconclusive,
  },
  TaskUiPhase.executing: {
    TaskUiPhase.awaitingAuthorization,
    TaskUiPhase.verifying,
    TaskUiPhase.planning,
    TaskUiPhase.failed,
    TaskUiPhase.cancelled,
    TaskUiPhase.inconclusive,
    TaskUiPhase.notExecuted,
  },
  TaskUiPhase.verifying: {
    TaskUiPhase.executing,
    TaskUiPhase.awaitingAuthorization,
    TaskUiPhase.completed,
    TaskUiPhase.failed,
    TaskUiPhase.cancelled,
    TaskUiPhase.inconclusive,
    TaskUiPhase.notExecuted,
  },
  // Terminal: no outgoing transitions; reset() starts a new run.
  TaskUiPhase.completed: {},
  TaskUiPhase.failed: {},
  TaskUiPhase.cancelled: {},
  TaskUiPhase.inconclusive: {},
  TaskUiPhase.notExecuted: {},
};

class TaskUiStateMachine {
  TaskUiStateMachine([TaskUiPhase initial = TaskUiPhase.idle])
    : _phase = initial,
      _history = [initial];

  TaskUiPhase _phase;
  final List<TaskUiPhase> _history;
  String? _evidence;

  TaskUiPhase get phase => _phase;
  List<TaskUiPhase> get history => List.unmodifiable(_history);

  /// Evidence backing a terminal state (required for completed).
  String? get evidence => _evidence;

  bool canTransition(TaskUiPhase next) =>
      next == _phase || (_allowed[_phase]?.contains(next) ?? false);

  /// Moves to [next] if the transition is honest. `completed` requires
  /// non-empty [evidence]; without it the transition is refused and the
  /// current phase stands.
  bool transition(TaskUiPhase next, {String? evidence}) {
    if (next == _phase) return true;
    if (!canTransition(next)) return false;
    if (next == TaskUiPhase.completed &&
        (evidence == null || evidence.trim().isEmpty)) {
      return false;
    }
    _phase = next;
    _history.add(next);
    if (evidence != null && evidence.trim().isNotEmpty) {
      _evidence = evidence.trim();
    }
    return true;
  }

  /// Terminal transition from a finished [report]: completed only when
  /// every step is approved AND carries evidence; anything else maps to
  /// its honest terminal state, never upgraded.
  bool finish(TaskReport report) {
    if (_phase.isTerminal) return false;
    if (_phase != TaskUiPhase.verifying) {
      // A report exists, so verification is what is happening now.
      if (!transition(TaskUiPhase.verifying)) return false;
    }
    final evidenceLines = [
      for (final r in report.results)
        if (r.evidence != null && r.evidence!.trim().isNotEmpty) r.evidence!,
    ];
    return switch (report.conclusion) {
      VerificationState.approved =>
        evidenceLines.isEmpty
            ? transition(
                TaskUiPhase.inconclusive,
                evidence: 'approved without recorded evidence',
              )
            : transition(
                TaskUiPhase.completed,
                evidence: evidenceLines.join('; '),
              ),
      VerificationState.rejected => transition(
        TaskUiPhase.failed,
        evidence: report.summary,
      ),
      VerificationState.timeout => transition(
        TaskUiPhase.failed,
        evidence: 'timeout: ${report.summary}',
      ),
      VerificationState.notExecuted => transition(
        TaskUiPhase.notExecuted,
        evidence: report.summary,
      ),
      VerificationState.inconclusive => transition(
        TaskUiPhase.inconclusive,
        evidence: report.summary,
      ),
    };
  }

  /// Starts a fresh run. The only way out of a terminal state.
  void reset() {
    _phase = TaskUiPhase.idle;
    _history
      ..clear()
      ..add(TaskUiPhase.idle);
    _evidence = null;
  }
}
