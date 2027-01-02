import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/security.dart';
import '../../core/security/idempotency.dart' show canonicalJson;
import '../../core/security/sha256.dart';

/// Persisted state of one task step (backlog #17, recovery plan).
/// [state] is a VerificationState name; only `approved` steps — verified
/// with evidence in a previous run — are skipped on resume.
class CheckpointStep {
  const CheckpointStep({
    required this.index,
    required this.title,
    required this.kind,
    this.path,
    this.command,
    this.state = 'notExecuted',
    this.evidence,
    this.attempts = 0,
  });
  final int index;
  final String title;
  final String kind; // StepKind name
  final String? path;
  final String? command;
  final String state;
  final String? evidence;

  /// How many times this step has been started. A resume is a new attempt
  /// epoch, which is what distinguishes intentional recovery from an
  /// accidental replay of the same attempt.
  final int attempts;

  bool get verified => state == 'approved';

  CheckpointStep copyWith({String? state, String? evidence, int? attempts}) =>
      CheckpointStep(
        index: index,
        title: title,
        kind: kind,
        path: path,
        command: command,
        state: state ?? this.state,
        evidence: evidence ?? this.evidence,
        attempts: attempts ?? this.attempts,
      );

  Map<String, dynamic> toJson() => {
    'index': index,
    'title': capText(redactSecrets(title), 200),
    'kind': kind,
    'path': path,
    'command': command == null ? null : capText(redactSecrets(command!), 200),
    'state': state,
    'evidence': evidence == null
        ? null
        : capText(redactSecrets(evidence!), 300),
    'attempts': attempts,
  };

  static CheckpointStep? fromJson(Map<String, dynamic> j) {
    if (j['index'] is! num || j['title'] is! String || j['kind'] is! String) {
      return null;
    }
    return CheckpointStep(
      index: (j['index'] as num).toInt(),
      title: j['title'] as String,
      kind: j['kind'] as String,
      path: j['path'] as String?,
      command: j['command'] as String?,
      state: '${j['state'] ?? 'notExecuted'}',
      evidence: j['evidence'] as String?,
      attempts: (j['attempts'] as num?)?.toInt() ?? 0,
    );
  }
}

/// A whole interrupted task: enough to resume from the last verified step
/// without re-planning (a new plan could repeat finished work) and without
/// duplicating operations (verified steps are skipped; the idempotency
/// registry still guards sensitive ones). Permissions are deliberately
/// NOT persisted: resuming requires fresh per-task authorization.
class TaskCheckpoint {
  const TaskCheckpoint({
    required this.taskId,
    required this.task,
    required this.steps,
    required this.updatedAt,
    this.completed = false,
  });
  final String taskId;

  /// Redacted, capped task text so the user can see/resume what was asked.
  final String task;
  final List<CheckpointStep> steps;
  final DateTime updatedAt;
  final bool completed;

  int get verifiedCount => steps.where((s) => s.verified).length;

  /// First step that still needs to run, or null when all are verified.
  int? get resumeFromIndex {
    for (final step in steps) {
      if (!step.verified) return step.index;
    }
    return null;
  }

  TaskCheckpoint copyWith({
    List<CheckpointStep>? steps,
    DateTime? updatedAt,
    bool? completed,
  }) => TaskCheckpoint(
    taskId: taskId,
    task: task,
    steps: steps ?? this.steps,
    updatedAt: updatedAt ?? this.updatedAt,
    completed: completed ?? this.completed,
  );

  Map<String, dynamic> _body() => {
    'taskId': taskId,
    'task': capText(redactSecrets(task), 2000),
    'steps': [for (final s in steps) s.toJson()],
    'updatedMs': updatedAt.millisecondsSinceEpoch,
    'completed': completed,
  };

  /// Integrity hash over the canonical body. Any tampering with stored
  /// step states (e.g. flipping a step to approved to skip it, or to
  /// notExecuted to repeat a sensitive operation) breaks the hash and the
  /// checkpoint is refused on load.
  String get integrity => sha256OfString(canonicalJson(_body()));

  Map<String, dynamic> toJson() => {..._body(), 'integrity': integrity};

  static TaskCheckpoint? fromJson(Map<String, dynamic> j) {
    final storedIntegrity = j['integrity'];
    if (storedIntegrity is! String) return null;
    final body = {...j}..remove('integrity');
    if (!sha256Equals(sha256OfString(canonicalJson(body)), storedIntegrity)) {
      return null;
    }
    if (j['taskId'] is! String || j['task'] is! String || j['steps'] is! List) {
      return null;
    }
    final steps = <CheckpointStep>[];
    for (final raw in j['steps'] as List) {
      if (raw is! Map) return null;
      final step = CheckpointStep.fromJson(raw.cast<String, dynamic>());
      if (step == null) return null;
      steps.add(step);
    }
    steps.sort((a, b) => a.index.compareTo(b.index));
    // Indices must be exactly 0..n-1: a gap or duplicate would let a
    // tampered checkpoint skip or repeat a step position.
    for (var i = 0; i < steps.length; i++) {
      if (steps[i].index != i) return null;
    }
    return TaskCheckpoint(
      taskId: j['taskId'] as String,
      task: j['task'] as String,
      steps: steps,
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        (j['updatedMs'] as num?)?.toInt() ?? 0,
      ),
      completed: j['completed'] == true,
    );
  }
}

/// Local checkpoint store. Keeps the most recent [maxCheckpoints] tasks;
/// corrupt/tampered records are refused (never resumed from), and saving
/// reports failure so the runner can warn instead of promising recovery
/// it cannot deliver.
class TaskCheckpointStore {
  TaskCheckpointStore(this._prefs, {DateTime Function()? now})
    : _now = now ?? DateTime.now;
  TaskCheckpointStore.inMemory({DateTime Function()? now})
    : _prefs = null,
      _now = now ?? DateTime.now;

  final SharedPreferences? _prefs;
  final DateTime Function() _now;
  static const _storageKey = 'taskCheckpointsV1';
  static const maxCheckpoints = 10;

  List<TaskCheckpoint>? _memory;
  Future<void> _tail = Future.value();

  Future<T> _serialized<T>(Future<T> Function() body) {
    final result = _tail.then((_) => body());
    _tail = result.then((_) {}, onError: (_) {});
    return result;
  }

  /// Valid checkpoints only; tampered/corrupt records are dropped from the
  /// result and counted by [corruptCount].
  List<TaskCheckpoint> _loadAll() {
    final prefs = _prefs;
    if (prefs == null) return [...?_memory];
    final out = <TaskCheckpoint>[];
    for (final record in prefs.getStringList(_storageKey) ?? const []) {
      try {
        final decoded = jsonDecode(record);
        if (decoded is Map) {
          final checkpoint = TaskCheckpoint.fromJson(
            decoded.cast<String, dynamic>(),
          );
          if (checkpoint != null) out.add(checkpoint);
        }
      } catch (_) {}
    }
    return out;
  }

  int get corruptCount {
    final prefs = _prefs;
    if (prefs == null) return 0;
    final raw = prefs.getStringList(_storageKey) ?? const [];
    return raw.length - _loadAll().length;
  }

  Future<bool> _saveAll(List<TaskCheckpoint> checkpoints) async {
    final trimmed = checkpoints.length > maxCheckpoints
        ? checkpoints.sublist(checkpoints.length - maxCheckpoints)
        : checkpoints;
    final prefs = _prefs;
    if (prefs == null) {
      _memory = trimmed;
      return true;
    }
    try {
      return await prefs.setStringList(_storageKey, [
        for (final c in trimmed) jsonEncode(c.toJson()),
      ]);
    } catch (_) {
      return false;
    }
  }

  Future<bool> save(TaskCheckpoint checkpoint) => _serialized(() async {
    final all = _loadAll()
      ..removeWhere((c) => c.taskId == checkpoint.taskId)
      ..add(checkpoint.copyWith(updatedAt: _now()));
    return _saveAll(all);
  });

  /// Null when absent OR tampered/corrupt — resume must refuse either way.
  TaskCheckpoint? load(String taskId) {
    for (final c in _loadAll()) {
      if (c.taskId == taskId) return c;
    }
    return null;
  }

  /// Most recent unfinished task, for the "resume?" offer after restart.
  TaskCheckpoint? latestIncomplete() {
    TaskCheckpoint? latest;
    for (final c in _loadAll()) {
      if (c.completed) continue;
      if (latest == null || c.updatedAt.isAfter(latest.updatedAt)) latest = c;
    }
    return latest;
  }

  Future<bool> clear(String taskId) => _serialized(() async {
    final all = _loadAll()..removeWhere((c) => c.taskId == taskId);
    return _saveAll(all);
  });
}
