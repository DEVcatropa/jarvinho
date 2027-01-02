import 'dart:math';

import 'security.dart';

/// Immutable per-execution context (backlog #18, task isolation).
///
/// Every execution gets its own id, permission set, variables and limits.
/// Collections are copied on construction and exposed unmodifiable, so
/// mutating the caller's set/map afterwards — or anything another task
/// does — can never change what this execution may do or see. Derived
/// contexts are new objects; the original is never modified, and
/// [restrictTo] can only narrow permissions, never widen them.
class ExecutionContext {
  ExecutionContext({
    required String id,
    Set<Operation> permissions = const {Operation.read},
    Map<String, String> variables = const {},
    this.maxCalls = 12,
    DateTime? createdAt,
  }) : id = _requireId(id),
       permissions = Set.unmodifiable(permissions),
       variables = Map.unmodifiable(variables),
       createdAt = createdAt ?? DateTime.now();

  /// A fresh context with a random id. This is the normal way to start an
  /// execution: nothing is inherited from any previous task.
  factory ExecutionContext.fresh({
    Set<Operation> permissions = const {Operation.read},
    Map<String, String> variables = const {},
    int maxCalls = 12,
  }) => ExecutionContext(
    id: _randomId(),
    permissions: permissions,
    variables: variables,
    maxCalls: maxCalls,
  );

  final String id;
  final Set<Operation> permissions;
  final Map<String, String> variables;

  /// Call budget for this execution only (never shared between tasks).
  final int maxCalls;
  final DateTime createdAt;

  static String _requireId(String id) {
    final trimmed = id.trim();
    if (trimmed.isEmpty || trimmed.length > 128) {
      throw ArgumentError.value(id, 'id', 'execution id must be 1-128 chars');
    }
    return trimmed;
  }

  static String _randomId() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  bool allows(Operation operation) => permissions.contains(operation);

  /// Child context for a sub-step: same id lineage, own copies. Permissions
  /// default to this context's and can only be narrowed via [restrictTo].
  ExecutionContext derive({Map<String, String> variables = const {}}) =>
      ExecutionContext(
        id: id,
        permissions: permissions,
        variables: {...this.variables, ...variables},
        maxCalls: maxCalls,
        createdAt: createdAt,
      );

  ExecutionContext withVariable(String name, String value) =>
      derive(variables: {name: value});

  ExecutionContext withoutVariable(String name) => ExecutionContext(
    id: id,
    permissions: permissions,
    variables: {...variables}..remove(name),
    maxCalls: maxCalls,
    createdAt: createdAt,
  );

  /// Intersection only: asking for more than this context holds grants
  /// nothing extra (no permission escalation through derivation).
  ExecutionContext restrictTo(Set<Operation> allowed) => ExecutionContext(
    id: id,
    permissions: permissions.intersection(allowed),
    variables: variables,
    maxCalls: maxCalls,
    createdAt: createdAt,
  );
}

/// Mutable call counter owned by exactly one execution. Kept separate from
/// the immutable [ExecutionContext] so concurrent tasks each consume their
/// own budget instead of a shared field on a long-lived orchestrator.
class CallBudget {
  CallBudget(this.maxCalls);
  final int maxCalls;
  int _used = 0;
  int get used => _used;
  int get remaining => maxCalls - _used;

  /// Consumes one call; false (and consumes nothing) when exhausted.
  bool tryConsume() {
    if (_used >= maxCalls) return false;
    _used++;
    return true;
  }
}
