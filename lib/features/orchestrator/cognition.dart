import '../../core/security.dart';
import '../memory/memory_store.dart';
import 'orchestrator.dart' show RobotRole, TaskSkill, classifyTask;

/// Cognition layer for the orchestrator (backlog P2 #23-#28, #36-#38).
///
/// Everything here is local and deterministic: it reuses the existing
/// coordinator/specialist/verifier pipeline, [MemoryStore] and
/// self-evaluation instead of adding a second agent system. LLM calls stay
/// in `AgentOrchestrator`; this file only judges, routes and remembers.

// ---------------------------------------------------------------------------
// #28 Dynamic specialists: complexity decides how much team a task gets.
// ---------------------------------------------------------------------------

enum TaskComplexity { simple, moderate, complex }

/// Heuristic complexity from the task text and its classified skill.
/// Security work is never "simple": it always gets the full team with an
/// independent verifier. Short factual/explain questions are simple.
TaskComplexity assessComplexity(String task, [TaskSkill? skill]) {
  final s = skill ?? classifyTask(task);
  final t = task.toLowerCase();
  final words = t.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
  final multiStep = [
    ' e depois ',
    ' and then ',
    'primeiro',
    'first,',
    'passo a passo',
    'step by step',
    'refator',
    'refactor',
    'arquitetura',
    'architecture',
    'migrat',
    'integra',
    'integrat',
  ].any(t.contains);
  final separators = ';'.allMatches(t).length + '\n'.allMatches(task).length;
  if (s == TaskSkill.security || multiStep || words > 60 || separators >= 3) {
    return TaskComplexity.complex;
  }
  if ((s == TaskSkill.general || s == TaskSkill.explain) && words <= 15) {
    return TaskComplexity.simple;
  }
  return TaskComplexity.moderate;
}

/// Which roles a complexity level activates. Simple tasks run the
/// specialist alone (one call); moderate adds coordinator + verifier;
/// complex is the same trio, with the verifier kept distinct from both
/// other roles whenever enough providers are configured (#38).
Set<RobotRole> teamFor(TaskComplexity complexity) => switch (complexity) {
  TaskComplexity.simple => {RobotRole.specialist},
  TaskComplexity.moderate || TaskComplexity.complex => {
    RobotRole.coordinator,
    RobotRole.specialist,
    RobotRole.verifier,
  },
};

// ---------------------------------------------------------------------------
// #23 Self-critique: deterministic contradiction detection before delivery.
// ---------------------------------------------------------------------------

const _negations = {
  'não',
  'nao',
  'nunca',
  'jamais',
  'not',
  'never',
  'no',
  'cannot',
  "can't",
  'impossível',
  'impossible',
};

const _antonyms = [
  ('sempre', 'nunca'),
  ('always', 'never'),
  ('verdadeiro', 'falso'),
  ('true', 'false'),
  ('ativado', 'desativado'),
  ('enabled', 'disabled'),
  ('seguro', 'inseguro'),
  ('safe', 'unsafe'),
  ('permitido', 'proibido'),
  ('allowed', 'forbidden'),
];

List<String> _sentences(String text) => text
    .split(RegExp(r'(?<=[.!?])\s+|\n+'))
    .map((s) => s.trim())
    .where((s) => s.length > 3)
    .toList();

Set<String> _contentTokens(String s) => s
    .toLowerCase()
    .split(RegExp(r'[^a-z0-9áéíóúâêôãõç%]+'))
    .where((t) => t.length > 2)
    .toSet();

/// Finds internal contradictions in [answer]: the same statement affirmed
/// and negated, the same statement with two different numbers, or antonym
/// claims about the same subject. Returns human-readable issues; an empty
/// list means no contradiction was detected (not a proof of correctness).
List<String> critiqueAnswer(String answer) {
  final issues = <String>[];
  final sentences = _sentences(answer);
  for (var i = 0; i < sentences.length; i++) {
    for (var j = i + 1; j < sentences.length; j++) {
      final a = sentences[i];
      final b = sentences[j];
      final ta = _contentTokens(a);
      final tb = _contentTokens(b);
      final shared = ta.intersection(tb);
      // Same statement, different numbers: "the limit is 10" / "is 20".
      String mask(String s) =>
          s.toLowerCase().replaceAll(RegExp(r'\d+(?:[.,]\d+)?'), '#');
      List<String> numbers(String s) =>
          RegExp(r'\d+(?:[.,]\d+)?')
              .allMatches(s)
              .map((m) => m.group(0)!)
              .toList();
      if (mask(a) == mask(b) &&
          numbers(a).join() != numbers(b).join() &&
          numbers(a).isNotEmpty) {
        issues.add('contradictory numbers: "$a" vs "$b"');
        continue;
      }
      if (shared.length < 3) continue;
      final negA = ta.intersection(_negations).isNotEmpty;
      final negB = tb.intersection(_negations).isNotEmpty;
      final smaller = ta.length < tb.length ? ta.length : tb.length;
      if (negA != negB && shared.length >= smaller * 0.6) {
        issues.add('contradiction: "$a" vs "$b"');
        continue;
      }
      for (final (x, y) in _antonyms) {
        if ((ta.contains(x) && tb.contains(y)) ||
            (ta.contains(y) && tb.contains(x))) {
          issues.add('contradiction ($x/$y): "$a" vs "$b"');
          break;
        }
      }
    }
  }
  return issues.toSet().toList();
}

// ---------------------------------------------------------------------------
// #24 Hallucination detection: factual claims need a source.
// ---------------------------------------------------------------------------

class ClaimCheck {
  const ClaimCheck(this.claim, {required this.verified, this.source});
  final String claim;

  /// True only when the claim cites a provided source, carries a URL, or
  /// its key number appears in a provided source. Otherwise the claim is
  /// explicitly unverified — never silently trusted.
  final bool verified;
  final String? source;
}

final _claimSignal = RegExp(
  r'(\d|%|R\$|\$|€|sempre|nunca|todos|nenhum|always|never|every|none|'
  r'garant|guarantee|comprovad|proven)',
  caseSensitive: false,
);

/// Extracts checkable claims (numbers, amounts, absolutes) from [answer]
/// and marks each verified or unverified against [sources] (e.g. Researcher
/// / Firecrawl results). A `[n]` citation counts only when source n exists.
List<ClaimCheck> checkClaims(String answer, {List<String> sources = const []}) {
  final out = <ClaimCheck>[];
  for (final sentence in _sentences(answer)) {
    if (!_claimSignal.hasMatch(sentence)) continue;
    String? source;
    final citation = RegExp(r'\[(\d+)\]').firstMatch(sentence);
    if (citation != null) {
      final n = int.parse(citation.group(1)!);
      if (n >= 1 && n <= sources.length) source = sources[n - 1];
    }
    if (source == null && sentence.contains(RegExp(r'https?://'))) {
      source = RegExp(r'https?://\S+').firstMatch(sentence)!.group(0);
    }
    if (source == null && sources.isNotEmpty) {
      final nums = RegExp(r'\d+(?:[.,]\d+)?')
          .allMatches(sentence)
          .map((m) => m.group(0)!)
          .toList();
      for (final s in sources) {
        if (nums.isNotEmpty && nums.every(s.contains)) {
          source = s;
          break;
        }
      }
    }
    out.add(ClaimCheck(sentence, verified: source != null, source: source));
  }
  return out;
}

// ---------------------------------------------------------------------------
// #27 Confidence: tied to evidence, never to tone.
// ---------------------------------------------------------------------------

enum ConfidenceLevel { low, medium, high }

class ConfidenceEstimate {
  const ConfidenceEstimate(this.score, this.reasons);
  final double score; // 0..1
  final List<String> reasons;
  ConfidenceLevel get level => score >= 0.75
      ? ConfidenceLevel.high
      : (score >= 0.45 ? ConfidenceLevel.medium : ConfidenceLevel.low);

  /// No/insufficient evidence: the answer must declare uncertainty.
  bool get uncertain => level == ConfidenceLevel.low;
}

/// Evidence-based confidence. An unverified answer with unverified claims
/// scores low no matter how assertive it sounds; independent verification
/// and sourced claims raise it; contradictions and retries lower it.
ConfidenceEstimate estimateConfidence({
  required bool verified,
  required bool selfVerified,
  int totalClaims = 0,
  int unverifiedClaims = 0,
  int contradictions = 0,
  int attempts = 1,
  int sources = 0,
}) {
  var score = 0.35;
  final reasons = <String>[];
  if (verified && !selfVerified) {
    score += 0.4;
    reasons.add('independently verified');
  } else if (verified) {
    score += 0.2;
    reasons.add('self-verified only');
  } else {
    reasons.add('not verified');
  }
  if (sources > 0) {
    score += 0.1;
    reasons.add('$sources source(s) consulted');
  }
  if (totalClaims > 0) {
    final ratio = unverifiedClaims / totalClaims;
    score -= 0.3 * ratio;
    reasons.add(
      unverifiedClaims == 0
          ? 'all $totalClaims claim(s) sourced'
          : '$unverifiedClaims of $totalClaims claim(s) unverified',
    );
  } else if (sources == 0 && !verified) {
    reasons.add('no evidence');
  }
  if (contradictions > 0) {
    score -= 0.15 * contradictions;
    reasons.add('$contradictions contradiction(s) detected');
  }
  if (attempts > 1) {
    score -= 0.05 * (attempts - 1);
    reasons.add('needed $attempts attempts');
  }
  return ConfidenceEstimate(score.clamp(0.0, 1.0), reasons);
}

// ---------------------------------------------------------------------------
// #26 Hierarchical planning: plan steps as a dependency graph.
// ---------------------------------------------------------------------------

class PlanNode {
  const PlanNode(this.id, this.title, {this.dependsOn = const []});
  final int id;
  final String title;
  final List<int> dependsOn;
}

/// A coordinator plan as a graph. Steps may declare dependencies with
/// `(depends: 1, 2)` / `(depende: 1)`; without declarations each step
/// depends on the previous one (the old linear behaviour).
class PlanGraph {
  PlanGraph(List<PlanNode> nodes) : nodes = List.unmodifiable(nodes);
  final List<PlanNode> nodes;

  /// Parses numbered plan lines. Returns an empty graph for free text
  /// without numbered steps (caller keeps the raw plan text).
  static PlanGraph parse(String plan) {
    final nodes = <PlanNode>[];
    final lineRe = RegExp(r'^\s*(\d+)[.)]\s*(.+)$');
    final depRe = RegExp(
      r'\((?:depends(?: on)?|depende(?: de)?|after|após)\s*:?\s*([\d,\s]+)\)',
      caseSensitive: false,
    );
    for (final line in plan.split('\n')) {
      final m = lineRe.firstMatch(line);
      if (m == null) continue;
      final id = int.parse(m.group(1)!);
      var title = m.group(2)!.trim();
      List<int> deps;
      final d = depRe.firstMatch(title);
      if (d != null) {
        deps = d
            .group(1)!
            .split(',')
            .map((s) => int.tryParse(s.trim()))
            .whereType<int>()
            .where((dep) => dep != id)
            .toList();
        title = title.replaceAll(depRe, '').trim();
      } else {
        deps = nodes.isEmpty ? const [] : [nodes.last.id];
      }
      nodes.add(PlanNode(id, title, dependsOn: deps));
    }
    return PlanGraph(nodes);
  }

  bool get isEmpty => nodes.isEmpty;

  /// Dependency problems: unknown ids or a cycle. Empty means executable.
  List<String> get problems {
    final ids = {for (final n in nodes) n.id};
    final out = <String>[
      for (final n in nodes)
        for (final d in n.dependsOn)
          if (!ids.contains(d)) 'step ${n.id} depends on unknown step $d',
    ];
    if (out.isEmpty && nodes.isNotEmpty && executionOrder == null) {
      out.add('plan has a dependency cycle');
    }
    return out;
  }

  /// Topological order of step ids, or null when cyclic/unknown deps make
  /// a valid order impossible. Never guesses an order for a broken plan.
  List<int>? get executionOrder {
    final byId = {for (final n in nodes) n.id: n};
    final done = <int>[];
    final remaining = {...byId.keys};
    while (remaining.isNotEmpty) {
      final ready =
          remaining
              .where(
                (id) => byId[id]!.dependsOn.every(
                  (d) => done.contains(d) || !byId.containsKey(d),
                ),
              )
              .toList()
            ..sort();
      // Unknown dependency: not ready, ever — surface via [problems].
      final trulyReady = ready
          .where((id) => byId[id]!.dependsOn.every(byId.containsKey))
          .toList();
      if (trulyReady.isEmpty) return null;
      done.add(trulyReady.first);
      remaining.remove(trulyReady.first);
    }
    return done;
  }

  /// Steps blocked because a (transitive) dependency failed. A failed
  /// dependency blocks its dependents; independent steps stay runnable.
  Set<int> blockedBy(Set<int> failed) {
    final blocked = <int>{};
    var grew = true;
    while (grew) {
      grew = false;
      for (final n in nodes) {
        if (failed.contains(n.id) || blocked.contains(n.id)) continue;
        if (n.dependsOn.any((d) => failed.contains(d) || blocked.contains(d))) {
          blocked.add(n.id);
          grew = true;
        }
      }
    }
    return blocked;
  }

  /// Steps whose dependencies all completed and which are not blocked.
  List<int> ready({required Set<int> completed, Set<int> failed = const {}}) {
    final blocked = blockedBy(failed);
    return [
      for (final n in nodes)
        if (!completed.contains(n.id) &&
            !failed.contains(n.id) &&
            !blocked.contains(n.id) &&
            n.dependsOn.every(completed.contains))
          n.id,
    ];
  }
}

// ---------------------------------------------------------------------------
// #25 Learn from errors: technical failure memory over MemoryStore.
// ---------------------------------------------------------------------------

/// Records orchestrator failures in the existing structured memory
/// (technical category) so the next similar task is warned not to repeat
/// the same solution. No second store, no new persistence format.
class FailureMemory {
  FailureMemory(this._memory);
  final MemoryStore _memory;
  static const source = 'orchestrator-failure';

  Future<void> recordFailure({
    required String task,
    required TaskSkill skill,
    required List<String> issues,
  }) async {
    if (issues.isEmpty) return;
    final cleanTask = task.replaceAll(RegExp(r'\s+'), ' ').trim();
    final shortTask = cleanTask.length > 120
        ? cleanTask.substring(0, 120)
        : cleanTask;
    // Unique subject prefix: MemoryStore replaces same-subject entries, and
    // distinct failures must accumulate instead of overwriting each other.
    await _memory.add(
      'Past failure (${skill.name}) on "$shortTask": ${issues.join('; ')}',
      category: MemoryCategory.technical,
      confidence: 0.9,
      source: source,
    );
  }

  /// Lessons relevant to [task], newest/most relevant first, capped so the
  /// prompt stays small.
  List<String> lessonsFor(String task, {int limit = 3}) => [
    for (final e in _memory.relevant(
      task,
      limit: limit * 3,
      category: MemoryCategory.technical,
    ))
      if (e.source == source) e.text,
  ].take(limit).toList();
}

// ---------------------------------------------------------------------------
// #36 Controlled autonomy: what may finish alone vs needs a human.
// ---------------------------------------------------------------------------

enum AutonomyLevel {
  /// May complete without asking (read-only work).
  autonomous,

  /// Needs explicit human approval before acting.
  approvalRequired,

  /// Never autonomous, even with high confidence: a human decides.
  neverAutonomous,
}

/// Published autonomy matrix (docs/AUTONOMY.md), over the existing
/// [Operation] permission classes. Confidence never upgrades delete or
/// execute to autonomous; low confidence escalates even writes/network.
const autonomyMatrix = <Operation, AutonomyLevel>{
  Operation.read: AutonomyLevel.autonomous,
  Operation.network: AutonomyLevel.approvalRequired,
  Operation.write: AutonomyLevel.approvalRequired,
  Operation.delete: AutonomyLevel.neverAutonomous,
  Operation.execute: AutonomyLevel.neverAutonomous,
};

AutonomyLevel autonomyFor(Operation operation, {double confidence = 1}) {
  final base = autonomyMatrix[operation]!;
  if (base == AutonomyLevel.autonomous && confidence < 0.45) {
    // Even read-only conclusions are flagged for a human when the evidence
    // is too weak to present as settled.
    return AutonomyLevel.approvalRequired;
  }
  return base;
}

bool requiresApproval(Operation operation, {double confidence = 1}) =>
    autonomyFor(operation, confidence: confidence) != AutonomyLevel.autonomous;

/// Classifies what a task would *do*, for the autonomy gate. Unknown or
/// purely informational tasks are read; destructive/executing verbs win
/// over weaker ones so approval is never skipped by phrasing.
Operation classifyTaskOperation(String task) {
  final t = task.toLowerCase();
  bool has(List<String> words) => words.any(t.contains);
  if (has([
    'apag',
    'delet',
    'remov',
    'exclu',
    'delete',
    'remove',
    'destroy',
    'purge',
  ])) {
    return Operation.delete;
  }
  if (has([
    'execut',
    'rode ',
    'rodar',
    'execute',
    'run ',
    'instale',
    'install',
    'deploy',
    'publique',
    'publish',
    'merge',
  ])) {
    return Operation.execute;
  }
  if (has([
    'escrev',
    'crie',
    'criar',
    'edite',
    'altere',
    'envie',
    'write',
    'create',
    'edit',
    'update',
    'send',
    'upload',
  ])) {
    return Operation.write;
  }
  if (has(['pesquis', 'busque na web', 'search the web', 'fetch', 'scrape'])) {
    return Operation.network;
  }
  return Operation.read;
}

// ---------------------------------------------------------------------------
// #37 Adaptive planning: bounded replans, then stop and report.
// ---------------------------------------------------------------------------

/// Budget of plan revisions for one run. When exhausted the orchestrator
/// stops replanning and reports the unverified result with its issues —
/// never an infinite plan/fail loop.
class ReplanBudget {
  ReplanBudget(this.maxReplans);
  final int maxReplans;
  int _used = 0;
  int get used => _used;
  int get remaining => maxReplans - _used;
  bool get exhausted => _used >= maxReplans;

  bool tryReplan() {
    if (exhausted) return false;
    _used++;
    return true;
  }
}
