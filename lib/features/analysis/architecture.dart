// Local static architecture analysis (backlog #34): duplication,
// coupling and oversized/complex components, computed from source
// text only — no network, no execution. Metrics are heuristics with
// named thresholds, meant to produce refactor candidates a human
// reviews, not verdicts.

/// Metrics for one source file.
class FileMetrics {
  /// Creates file metrics.
  const FileMetrics({
    required this.path,
    required this.lines,
    required this.codeLines,
    required this.complexity,
    required this.fanOut,
    required this.fanIn,
    required this.publicDeclarations,
  });

  /// Workspace-relative path.
  final String path;

  /// Total lines.
  final int lines;

  /// Non-empty, non-comment lines.
  final int codeLines;

  /// Approximate cyclomatic complexity: 1 + branch keywords/operators.
  final int complexity;

  /// Distinct project files this file imports.
  final int fanOut;

  /// Project files importing this file.
  final int fanIn;

  /// Public top-level declarations (class/enum/typedef/extension/fn).
  final int publicDeclarations;

  /// Coupling score: fan-in + fan-out.
  int get coupling => fanIn + fanOut;
}

/// One refactor candidate with the metric that flagged it.
class RefactorCandidate {
  /// Creates a refactor candidate.
  const RefactorCandidate(this.path, this.reason, this.metric);

  /// File (or file pair for duplication) concerned.
  final String path;

  /// Why it is a candidate.
  final String reason;

  /// The measured value that crossed the threshold.
  final num metric;
}

/// Architecture report over a set of sources.
class ArchitectureReport {
  /// Creates an architecture report.
  const ArchitectureReport({
    required this.files,
    required this.candidates,
    required this.duplicatedBlocks,
    this.cycles = const [],
  });

  /// Per-file metrics, largest code size first.
  final List<FileMetrics> files;

  /// Refactor candidates, worst metric first within each kind.
  final List<RefactorCandidate> candidates;

  /// Normalized code blocks (6+ lines) appearing in 2+ files,
  /// as `pathA <-> pathB (N shared blocks)` lines.
  final List<String> duplicatedBlocks;

  /// Import cycles, each a path chain ending where it started
  /// (ported from the devtools branch).
  final List<List<String>> cycles;

  /// Total code lines analyzed.
  int get totalCodeLines => files.fold(0, (a, f) => a + f.codeLines);

  /// Markdown report, suitable for docs/ or a PR comment.
  String toMarkdown() {
    final b = StringBuffer('# Architecture report\n\n')
      ..writeln(
        '${files.length} files, $totalCodeLines code lines, '
        '${candidates.length} refactor candidate(s), '
        '${duplicatedBlocks.length} duplicated block pair(s), '
        '${cycles.length} import cycle(s).\n',
      )
      ..writeln('| File | Code lines | Complexity | Fan-in | Fan-out |')
      ..writeln('|---|---:|---:|---:|---:|');
    for (final f in files.take(30)) {
      b.writeln(
        '| ${f.path} | ${f.codeLines} | ${f.complexity} | '
        '${f.fanIn} | ${f.fanOut} |',
      );
    }
    if (candidates.isNotEmpty) {
      b.writeln('\n## Refactor candidates\n');
      for (final c in candidates) {
        b.writeln('- `${c.path}` — ${c.reason} (${c.metric})');
      }
    }
    if (duplicatedBlocks.isNotEmpty) {
      b.writeln('\n## Duplication\n');
      for (final d in duplicatedBlocks) {
        b.writeln('- $d');
      }
    }
    if (cycles.isNotEmpty) {
      b.writeln('\n## Import cycles\n');
      for (final c in cycles) {
        b.writeln('- ${c.join(' -> ')}');
      }
    }
    return b.toString();
  }
}

/// Thresholds above which a file becomes a refactor candidate.
class ArchitectureThresholds {
  /// Creates thresholds; defaults fit a small Flutter app.
  const ArchitectureThresholds({
    this.maxCodeLines = 600,
    this.maxComplexity = 60,
    this.maxCoupling = 20,
    this.duplicateBlockLines = 6,
  });

  /// Code lines per file.
  final int maxCodeLines;

  /// Approximate cyclomatic complexity per file.
  final int maxComplexity;

  /// Fan-in + fan-out per file.
  final int maxCoupling;

  /// Minimum normalized block size counted as duplication.
  final int duplicateBlockLines;
}

final _branchPattern = RegExp(
  r'\b(if|else if|for|while|case|catch)\b|&&|\|\||\?\?',
);

/// Resolves an import URI against [fromPath]; null for SDK/external.
String? resolveImport(String fromPath, String uri) {
  if (uri.startsWith('package:jarvinho/')) {
    return 'lib/${uri.substring('package:jarvinho/'.length)}';
  }
  if (uri.contains(':')) return null;
  final parts = fromPath.split('/')..removeLast();
  for (final seg in uri.split('/')) {
    if (seg == '..') {
      if (parts.isNotEmpty) parts.removeLast();
    } else if (seg != '.') {
      parts.add(seg);
    }
  }
  return parts.join('/');
}

/// Project imports of one source file, resolved to workspace paths.
Set<String> projectImportsOf(String path, String source) {
  final out = <String>{};
  for (final m in RegExp(r"(?:import|export)\s+'([^']+)'").allMatches(source)) {
    final resolved = resolveImport(path, m.group(1)!);
    if (resolved != null) out.add(resolved);
  }
  return out;
}

bool _isCodeLine(String line) {
  final t = line.trim();
  return t.isNotEmpty && !t.startsWith('//') && !t.startsWith('*');
}

String _normalize(String line) => line.trim().replaceAll(RegExp(r'\s+'), ' ');

/// Analyzes [sources] (path -> Dart source) and returns metrics,
/// refactor candidates and duplication pairs.
ArchitectureReport analyzeArchitecture(
  Map<String, String> sources, {
  ArchitectureThresholds thresholds = const ArchitectureThresholds(),
}) {
  final imports = {
    for (final e in sources.entries) e.key: projectImportsOf(e.key, e.value),
  };
  final fanIn = <String, int>{for (final p in sources.keys) p: 0};
  for (final targets in imports.values) {
    for (final t in targets) {
      if (fanIn.containsKey(t)) fanIn[t] = fanIn[t]! + 1;
    }
  }
  final files = <FileMetrics>[];
  for (final e in sources.entries) {
    final lines = e.value.split('\n');
    final code = lines.where(_isCodeLine).toList();
    files.add(
      FileMetrics(
        path: e.key,
        lines: lines.length,
        codeLines: code.length,
        complexity: 1 + _branchPattern.allMatches(code.join('\n')).length,
        fanOut: imports[e.key]!.where(sources.containsKey).length,
        fanIn: fanIn[e.key] ?? 0,
        publicDeclarations: RegExp(
          r'^(?:abstract\s+|final\s+|sealed\s+|base\s+)?'
          r'(?:class|enum|typedef|extension|mixin)\s+[A-Z]',
          multiLine: true,
        ).allMatches(e.value).length,
      ),
    );
  }
  files.sort((a, b) => b.codeLines.compareTo(a.codeLines));

  final candidates = <RefactorCandidate>[];
  for (final f in files) {
    if (f.codeLines > thresholds.maxCodeLines) {
      candidates.add(
        RefactorCandidate(
          f.path,
          'oversized component: split by responsibility',
          f.codeLines,
        ),
      );
    }
    if (f.complexity > thresholds.maxComplexity) {
      candidates.add(
        RefactorCandidate(
          f.path,
          'high branching complexity: extract decision logic',
          f.complexity,
        ),
      );
    }
    if (f.coupling > thresholds.maxCoupling) {
      candidates.add(
        RefactorCandidate(
          f.path,
          'high coupling (fan-in ${f.fanIn} + fan-out ${f.fanOut})',
          f.coupling,
        ),
      );
    }
  }

  // Duplication: hash normalized blocks; a block in 2+ files counts
  // once per file pair. Blocks of pure braces/imports are ignored.
  final blockOwners = <String, Set<String>>{};
  final n = thresholds.duplicateBlockLines;
  for (final e in sources.entries) {
    final code = [
      for (final line in e.value.split('\n'))
        if (_isCodeLine(line) &&
            !line.trim().startsWith('import ') &&
            !line.trim().startsWith('export '))
          _normalize(line),
    ];
    for (var i = 0; i + n <= code.length; i++) {
      final block = code.sublist(i, i + n);
      if (block.every((l) => l.length <= 2)) continue;
      blockOwners.putIfAbsent(block.join('\n'), () => {}).add(e.key);
    }
  }
  final pairCounts = <String, int>{};
  for (final owners in blockOwners.values) {
    if (owners.length < 2) continue;
    final sorted = owners.toList()..sort();
    for (var i = 0; i < sorted.length; i++) {
      for (var j = i + 1; j < sorted.length; j++) {
        final key = '${sorted[i]} <-> ${sorted[j]}';
        pairCounts[key] = (pairCounts[key] ?? 0) + 1;
      }
    }
  }
  final duplicated = [
    for (final e in pairCounts.entries) '${e.key} (${e.value} shared block(s))',
  ]..sort();
  for (final e in pairCounts.entries) {
    candidates.add(RefactorCandidate(e.key, 'duplicated code blocks', e.value));
  }

  // Layering (ported from the devtools branch): core must not depend
  // on features. Cross-feature imports are this codebase's norm and
  // are not flagged here.
  for (final e in imports.entries) {
    if (!e.key.startsWith('lib/core/')) continue;
    for (final target in e.value) {
      if (target.startsWith('lib/features/')) {
        candidates.add(
          RefactorCandidate(
            e.key,
            'layering: core imports feature file $target; core must '
            'stay feature-independent',
            2,
          ),
        );
      }
    }
  }

  final cycles = _findCycles({
    for (final e in imports.entries)
      e.key: e.value.where(sources.containsKey).toList()..sort(),
  });
  for (final cycle in cycles) {
    candidates.add(
      RefactorCandidate(
        cycle.join(' -> '),
        'import cycle of ${cycle.length - 1} files: break it by '
        'moving the shared piece down a layer',
        3,
      ),
    );
  }
  return ArchitectureReport(
    files: files,
    candidates: candidates,
    duplicatedBlocks: duplicated,
    cycles: cycles,
  );
}

/// Import cycles via DFS (bounded, deduplicated by member set).
List<List<String>> _findCycles(Map<String, List<String>> imports) {
  final cycles = <List<String>>[];
  final seenKeys = <String>{};
  final state = <String, int>{}; // 1 = in stack, 2 = done
  final stack = <String>[];

  void visit(String node) {
    state[node] = 1;
    stack.add(node);
    for (final next in imports[node] ?? const <String>[]) {
      if (cycles.length >= 20) return;
      if (state[next] == 1) {
        final start = stack.indexOf(next);
        final cycle = [...stack.sublist(start), next];
        final key = (cycle.toSet().toList()..sort()).join('|');
        if (seenKeys.add(key)) cycles.add(cycle);
      } else if (state[next] == null) {
        visit(next);
      }
    }
    stack.removeLast();
    state[node] = 2;
  }

  for (final node in imports.keys) {
    if (state[node] == null) visit(node);
    if (cycles.length >= 20) break;
  }
  return cycles;
}
