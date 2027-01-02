import 'task_runner.dart' show VerificationState;

/// One node of a hierarchical plan (backlog #26): a goal broken into
/// smaller tasks. [parentId] groups subtasks under a parent goal;
/// [dependsOn] orders execution — a node runs only after every
/// dependency finished approved.
class PlanNode {
  /// Creates a plan node; [id] must be unique inside its graph.
  const PlanNode({
    required this.id,
    required this.title,
    this.parentId,
    this.dependsOn = const {},
  });

  /// Unique identifier inside the graph.
  final String id;

  /// Human-readable title.
  final String title;

  /// Parent goal this node belongs to, when hierarchical.
  final String? parentId;

  /// Ids that must finish approved before this node may run.
  final Set<String> dependsOn;
}

/// Outcome of one [PlanNode] after graph execution.
class PlanNodeResult {
  /// Creates a node result.
  const PlanNodeResult(this.node, this.state, this.detail);

  /// The node that was (or was not) executed.
  final PlanNode node;

  /// Approved only when the executor really ran and approved it;
  /// blocked dependents are [VerificationState.notExecuted].
  final VerificationState state;

  /// Evidence or the reason it was blocked.
  final String detail;
}

/// A validated task graph: topological order, cycle/unknown/duplicate
/// detection, and execution that blocks dependents of a failed node
/// while independent branches still run (backlog #26).
class TaskGraph {
  /// Builds a graph, throwing [ArgumentError] on duplicate ids,
  /// unknown parents/dependencies, self-dependency or a cycle.
  TaskGraph(List<PlanNode> nodes) : nodes = List.unmodifiable(nodes) {
    final byId = <String, PlanNode>{};
    for (final n in nodes) {
      if (n.id.isEmpty) throw ArgumentError('plan node id must not be empty');
      if (byId.containsKey(n.id)) {
        throw ArgumentError('duplicate plan node id: ${n.id}');
      }
      byId[n.id] = n;
    }
    for (final n in nodes) {
      if (n.dependsOn.contains(n.id)) {
        throw ArgumentError('plan node ${n.id} depends on itself');
      }
      for (final d in n.dependsOn) {
        if (!byId.containsKey(d)) {
          throw ArgumentError('plan node ${n.id} depends on unknown $d');
        }
      }
      final parent = n.parentId;
      if (parent != null && !byId.containsKey(parent)) {
        throw ArgumentError('plan node ${n.id} has unknown parent $parent');
      }
      // A parent chain must not cycle either.
      var cursor = parent;
      final seen = <String>{n.id};
      while (cursor != null) {
        if (!seen.add(cursor)) {
          throw ArgumentError('parent cycle involving ${n.id}');
        }
        cursor = byId[cursor]!.parentId;
      }
    }
    _byId = Map.unmodifiable(byId);
    _order = _topologicalOrder();
  }

  /// All nodes, in the order they were declared.
  final List<PlanNode> nodes;
  late final Map<String, PlanNode> _byId;
  late final List<PlanNode> _order;

  /// Deterministic valid execution order (Kahn; declaration order
  /// breaks ties). Every dependency appears before its dependents.
  List<PlanNode> get executionOrder => _order;

  /// Execution waves: nodes in the same wave have no dependency on
  /// each other and could run in parallel.
  List<List<PlanNode>> get waves {
    final depth = <String, int>{};
    for (final n in _order) {
      depth[n.id] = n.dependsOn.isEmpty
          ? 0
          : 1 +
                n.dependsOn
                    .map((d) => depth[d]!)
                    .reduce((a, b) => a > b ? a : b);
    }
    if (depth.isEmpty) return const [];
    final maxDepth = depth.values.reduce((a, b) => a > b ? a : b);
    return [
      for (var d = 0; d <= maxDepth; d++)
        [
          for (final n in _order)
            if (depth[n.id] == d) n,
        ],
    ];
  }

  /// Direct children of [parentId] in declaration order.
  List<PlanNode> childrenOf(String parentId) => [
    for (final n in nodes)
      if (n.parentId == parentId) n,
  ];

  List<PlanNode> _topologicalOrder() {
    final done = <String>{};
    final order = <PlanNode>[];
    var progressed = true;
    while (order.length < nodes.length && progressed) {
      progressed = false;
      for (final n in nodes) {
        if (done.contains(n.id)) continue;
        if (n.dependsOn.every(done.contains)) {
          done.add(n.id);
          order.add(n);
          progressed = true;
        }
      }
    }
    if (order.length != nodes.length) {
      final stuck = [
        for (final n in nodes)
          if (!done.contains(n.id)) n.id,
      ];
      throw ArgumentError('dependency cycle involving: ${stuck.join(', ')}');
    }
    return List.unmodifiable(order);
  }

  /// Runs [execute] for each node in [executionOrder]. A node whose
  /// dependency did not finish approved is never executed: it is
  /// reported [VerificationState.notExecuted] naming the blocker.
  /// Independent branches are unaffected by a failure elsewhere.
  /// A parent goal node with children is a rollup: it is not executed
  /// itself; its state is approved only when every child is approved.
  Future<List<PlanNodeResult>> execute(
    Future<PlanNodeResult> Function(PlanNode node) execute,
  ) async {
    final results = <String, PlanNodeResult>{};
    // Leaves first in topological order; parents roll up afterwards.
    for (final node in _order) {
      if (childrenOf(node.id).isNotEmpty) continue;
      final blocker = node.dependsOn
          .where((d) => results[d]?.state != VerificationState.approved)
          .firstOrNull;
      // Dependencies on parent goals resolve through their children.
      final parentBlocker = node.dependsOn
          .where((d) => childrenOf(d).isNotEmpty)
          .where(
            (d) => childrenOf(d)
                .any((c) => results[c.id]?.state != VerificationState.approved),
          )
          .firstOrNull;
      final blockedBy = parentBlocker ?? blocker;
      if (blockedBy != null &&
          !(childrenOf(blockedBy).isNotEmpty && parentBlocker == null)) {
        results[node.id] = PlanNodeResult(
          node,
          VerificationState.notExecuted,
          'blocked: dependency $blockedBy did not finish approved',
        );
        continue;
      }
      results[node.id] = await execute(node);
    }
    // Roll up parents bottom-up (deepest first).
    final parents = nodes.where((n) => childrenOf(n.id).isNotEmpty).toList()
      ..sort((a, b) => _depth(b).compareTo(_depth(a)));
    for (final parent in parents) {
      final kids = childrenOf(parent.id);
      final allOk = kids.every(
        (c) => results[c.id]?.state == VerificationState.approved,
      );
      results[parent.id] = PlanNodeResult(
        parent,
        allOk ? VerificationState.approved : VerificationState.notExecuted,
        allOk
            ? 'all ${kids.length} subtasks approved'
            : 'subtasks not all approved: '
                  '${kids.where((c) => results[c.id]?.state != VerificationState.approved).map((c) => c.id).join(', ')}',
      );
    }
    return [for (final n in _order) results[n.id]!];
  }

  int _depth(PlanNode node) {
    var depth = 0;
    var cursor = node.parentId;
    while (cursor != null) {
      depth++;
      cursor = _byId[cursor]!.parentId;
    }
    return depth;
  }
}
