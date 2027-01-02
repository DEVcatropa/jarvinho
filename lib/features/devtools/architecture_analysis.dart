import 'targeted_tests.dart' show dartImportPaths;

/// Architectural analysis (backlog item 34): duplication, coupling
/// and over-complex components, from local static analysis only.
///
/// Input is a map of workspace-relative path -> source text supplied
/// by the caller (read through the confined workspace). Nothing is
/// executed and nothing is modified: the report names metrics and
/// refactor candidates with evidence, for a human to judge. Metrics
/// are deliberately simple and explainable (lines, import fan-in/
/// fan-out, duplicated line blocks, import cycles, layering) rather
/// than a black-box score.

/// Metrics for one analyzed file.
class FileMetrics {
  /// Creates file metrics.
  const FileMetrics({
    required this.path,
    required this.lines,
    required this.codeLines,
    required this.imports,
    required this.fanIn,
    required this.declarations,
  });

  /// Workspace-relative path.
  final String path;

  /// Total lines.
  final int lines;

  /// Non-blank, non-comment lines (approximation).
  final int codeLines;

  /// Workspace files this file imports (fan-out).
  final List<String> imports;

  /// How many analyzed files import this one.
  final int fanIn;

  /// Top-level class/enum/mixin/extension declarations found.
  final int declarations;
}

/// A refactor candidate with the evidence behind it.
class RefactorCandidate {
  /// Creates a refactor candidate.
  const RefactorCandidate(this.path, this.kind, this.detail, this.weight);

  /// File the candidate concerns (or the cycle, joined with ` -> `).
  final String path;

  /// `oversized`, `high-coupling`, `duplication`, `cycle` or `layering`.
  final String kind;

  /// Evidence: the metric and the threshold it crossed.
  final String detail;

  /// Ranking weight; higher is more worth attention. Explainable:
  /// derived directly from the metric that crossed its threshold.
  final double weight;
}

/// Architecture report over a set of files.
class ArchitectureReport {
  /// Creates an architecture report.
  const ArchitectureReport({
    required this.files,
    required this.candidates,
    required this.cycles,
    required this.summary,
  });

  /// Per-file metrics, largest first.
  final List<FileMetrics> files;

  /// Refactor candidates, highest weight first.
  final List<RefactorCandidate> candidates;

  /// Import cycles found, each as a path chain returning to its start.
  final List<List<String>> cycles;

  /// One-paragraph summary.
  final String summary;
}

/// Thresholds for refactor candidates. Named constants so the report
/// can cite exactly what was crossed.
const oversizedCodeLines = 600;

/// Fan-out above this is flagged as high coupling.
const highFanOut = 12;

/// Fan-in above this marks a widely depended-on hub.
const highFanIn = 15;

/// Minimum duplicated block size, in normalized code lines.
const duplicationBlockLines = 6;

final _declPattern = RegExp(
  r'^(?:abstract\s+|final\s+|sealed\s+|base\s+|interface\s+)?'
  r'(?:class|enum|mixin|extension)\s+[A-Za-z_]',
  multiLine: true,
);

String _normalizeLine(String line) =>
    line.trim().replaceAll(RegExp(r'\s+'), ' ');

bool _isCodeLine(String normalized) =>
    normalized.isNotEmpty &&
    !normalized.startsWith('//') &&
    !normalized.startsWith('/*') &&
    !normalized.startsWith('*') &&
    !normalized.startsWith('import ') &&
    !normalized.startsWith('export ');

/// Analyzes [sources] (path -> Dart source). Non-Dart files are
/// ignored. Input is capped so a huge tree cannot blow up memory:
/// at most 2000 files, 200k chars each.
ArchitectureReport analyzeArchitecture(Map<String, String> sources) {
  final paths = sources.keys.where((p) => p.endsWith('.dart')).toList()..sort();
  final capped = paths.take(2000).toList();
  final importsByPath = <String, List<String>>{};
  final fanIn = <String, int>{};
  for (final path in capped) {
    final source = sources[path]!;
    final imports = dartImportPaths(
      path,
      source.length > 200000 ? source.substring(0, 200000) : source,
    ).where(capped.contains).toList()..sort();
    importsByPath[path] = imports;
    for (final target in imports) {
      fanIn[target] = (fanIn[target] ?? 0) + 1;
    }
  }

  final files = <FileMetrics>[];
  final candidates = <RefactorCandidate>[];
  // Duplication: hash normalized blocks of consecutive code lines.
  final blockOwners = <String, Set<String>>{};
  for (final path in capped) {
    final source = sources[path]!;
    final lines = source.split('\n');
    final code = [
      for (final line in lines)
        if (_isCodeLine(_normalizeLine(line))) _normalizeLine(line),
    ];
    files.add(
      FileMetrics(
        path: path,
        lines: lines.length,
        codeLines: code.length,
        imports: importsByPath[path]!,
        fanIn: fanIn[path] ?? 0,
        declarations: _declPattern.allMatches(source).length,
      ),
    );
    for (var i = 0; i + duplicationBlockLines <= code.length; i++) {
      final block = code.sublist(i, i + duplicationBlockLines).join('\n');
      // Skip blocks of pure punctuation/boilerplate closers.
      if (block.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').length < 40) continue;
      blockOwners.putIfAbsent(block, () => {}).add(path);
    }
  }
  files.sort((a, b) => b.codeLines.compareTo(a.codeLines));

  for (final f in files) {
    if (f.codeLines > oversizedCodeLines) {
      candidates.add(
        RefactorCandidate(
          f.path,
          'oversized',
          '${f.codeLines} code lines (threshold $oversizedCodeLines), '
              '${f.declarations} declarations: consider splitting by '
              'responsibility.',
          f.codeLines / oversizedCodeLines,
        ),
      );
    }
    if (f.imports.length > highFanOut) {
      candidates.add(
        RefactorCandidate(
          f.path,
          'high-coupling',
          'imports ${f.imports.length} workspace files '
              '(threshold $highFanOut): fan-out this wide usually '
              'means mixed responsibilities.',
          f.imports.length / highFanOut,
        ),
      );
    }
    if (f.fanIn > highFanIn) {
      candidates.add(
        RefactorCandidate(
          f.path,
          'high-coupling',
          '${f.fanIn} files import this hub (threshold $highFanIn): '
              'changes here have a wide blast radius; keep its API '
              'small and stable.',
          f.fanIn / highFanIn,
        ),
      );
    }
    // Layering: core must not depend on features; features should
    // not reach into another feature's internals.
    for (final target in f.imports) {
      if (f.path.startsWith('lib/core/') &&
          target.startsWith('lib/features/')) {
        candidates.add(
          RefactorCandidate(
            f.path,
            'layering',
            'core imports feature file $target: core must stay '
                'feature-independent.',
            2,
          ),
        );
      }
      final from = RegExp(r'^lib/features/([^/]+)/').firstMatch(f.path);
      final to = RegExp(r'^lib/features/([^/]+)/').firstMatch(target);
      if (from != null && to != null && from.group(1) != to.group(1)) {
        candidates.add(
          RefactorCandidate(
            f.path,
            'layering',
            'feature ${from.group(1)} imports feature '
                '${to.group(1)} internals ($target): prefer a shared '
                'core API.',
            1.2,
          ),
        );
      }
    }
  }

  final duplicated = <String, int>{};
  for (final owners in blockOwners.values) {
    if (owners.length < 2) continue;
    for (final owner in owners) {
      duplicated[owner] = (duplicated[owner] ?? 0) + 1;
    }
  }
  duplicated.forEach((path, blocks) {
    candidates.add(
      RefactorCandidate(
        path,
        'duplication',
        '$blocks duplicated block(s) of $duplicationBlockLines+ code '
            'lines shared with other files: extract a shared helper.',
        1 + blocks / 10,
      ),
    );
  });

  final cycles = _findCycles(importsByPath);
  for (final cycle in cycles) {
    candidates.add(
      RefactorCandidate(
        cycle.join(' -> '),
        'cycle',
        'import cycle of ${cycle.length - 1} files: break it by '
            'moving the shared piece down a layer.',
        3,
      ),
    );
  }

  candidates.sort((a, b) => b.weight.compareTo(a.weight));
  final summary = capped.isEmpty
      ? 'No Dart files supplied to analyze.'
      : '${capped.length} files, '
            '${files.fold<int>(0, (s, f) => s + f.codeLines)} code lines, '
            '${cycles.length} import cycle(s), '
            '${candidates.length} refactor candidate(s)'
            '${candidates.isEmpty ? '.' : '; top: ${candidates.first.kind} in ${candidates.first.path}.'}';
  return ArchitectureReport(
    files: files,
    candidates: candidates.take(100).toList(),
    cycles: cycles,
    summary: summary,
  );
}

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
