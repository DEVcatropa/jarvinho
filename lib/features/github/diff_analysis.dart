import 'pr_summary.dart' show PrFileChange, PullRequestDetails;

/// Severity of a diff risk finding (backlog #29).
enum DiffRiskLevel {
  /// Worth a look before merge.
  warning,

  /// Should block merge until a human decides.
  blocker,
}

/// One risk found in a diff, with the file that carries it.
class DiffRisk {
  /// Creates a diff risk.
  const DiffRisk(this.level, this.path, this.message);

  /// Warning or blocker.
  final DiffRiskLevel level;

  /// File the risk belongs to ('' for whole-diff risks).
  final String path;

  /// What was found; never contains secret values.
  final String message;
}

/// Deterministic analysis of a pull-request diff (backlog #29):
/// summary, risks, conflict signals and a suggested commit message.
/// No LLM: every claim is computed from the diff itself, so it can
/// run before merge and in tests.
class DiffAnalysis {
  /// Creates a diff analysis.
  const DiffAnalysis({
    required this.summary,
    required this.risks,
    required this.conflictSignals,
    required this.suggestedCommit,
    required this.filesChanged,
    required this.additions,
    required this.deletions,
  });

  /// One-paragraph factual summary (areas touched, size).
  final String summary;

  /// Risks found, blockers first.
  final List<DiffRisk> risks;

  /// Signs this diff will conflict or already contains a conflict:
  /// conflict markers, GitHub reporting not-mergeable, or overlapping
  /// hunks against another diff (see [detectDiffConflicts]).
  final List<String> conflictSignals;

  /// Conventional-commit style suggestion derived from the paths.
  final String suggestedCommit;

  /// Number of files in the analysis.
  final int filesChanged;

  /// Total added lines.
  final int additions;

  /// Total deleted lines.
  final int deletions;

  /// True when nothing blocks merge from the diff's side.
  bool get mergeReady =>
      conflictSignals.isEmpty &&
      risks.every((r) => r.level != DiffRiskLevel.blocker);
}

const _sensitivePathParts = {
  '.env',
  'id_rsa',
  'id_ed25519',
  'credentials',
  'secrets',
  '.pem',
  '.key',
  '.p12',
  '.keystore',
};

bool _isSensitivePath(String path) {
  final lower = path.toLowerCase();
  return _sensitivePathParts.any(lower.contains);
}

bool _isTestPath(String path) =>
    path.startsWith('test/') || path.contains('_test.');

bool _isGenerated(String path) =>
    path.endsWith('.g.dart') ||
    path.endsWith('.freezed.dart') ||
    path.contains('/generated/') ||
    path.startsWith('docs/app/');

/// Added lines of a unified-diff [patch] (without the leading '+').
List<String> _addedLines(String? patch) => [
  if (patch != null)
    for (final line in patch.split('\n'))
      if (line.startsWith('+') && !line.startsWith('+++')) line.substring(1),
];

/// Hunk ranges `(start, count)` on the new side of a unified diff.
List<(int, int)> _hunkRanges(String? patch) {
  if (patch == null) return const [];
  return [
    for (final m in RegExp(
      r'^@@ -\d+(?:,\d+)? \+(\d+)(?:,(\d+))? @@',
      multiLine: true,
    ).allMatches(patch))
      (int.parse(m.group(1)!), int.parse(m.group(2) ?? '1')),
  ];
}

/// Detects likely merge conflicts between two sets of file changes
/// (e.g. this PR vs another branch): same file touched with
/// overlapping new-side hunk ranges, or one side deleting a file the
/// other modifies. Returns human-readable signals; empty means no
/// overlap detected (not a proof of a clean merge).
List<String> detectDiffConflicts(
  List<PrFileChange> ours,
  List<PrFileChange> theirs,
) {
  final signals = <String>[];
  final theirByPath = {for (final f in theirs) f.path: f};
  for (final a in ours) {
    final b = theirByPath[a.path];
    if (b == null) continue;
    if ((a.status == 'removed') != (b.status == 'removed')) {
      signals.add('${a.path}: deleted on one side, modified on the other');
      continue;
    }
    final rangesA = _hunkRanges(a.patch);
    final rangesB = _hunkRanges(b.patch);
    if (rangesA.isEmpty || rangesB.isEmpty) {
      signals.add(
        '${a.path}: changed on both sides (no patch to compare ranges)',
      );
      continue;
    }
    var overlap = false;
    for (final (startA, countA) in rangesA) {
      for (final (startB, countB) in rangesB) {
        // 3 lines of context each side: hunks closer than that
        // usually conflict in a three-way merge too.
        if (startA - 3 < startB + countB + 3 &&
            startB - 3 < startA + countA + 3) {
          overlap = true;
        }
      }
    }
    if (overlap) {
      signals.add('${a.path}: overlapping hunks on both sides');
    }
  }
  return signals;
}

String _areaOf(String path) {
  final parts = path.split('/');
  if (parts.length > 2 && parts[0] == 'lib' && parts[1] == 'features') {
    return parts[2];
  }
  if (parts.length > 1) return parts.first;
  return 'root';
}

/// Analyzes [pr]'s diff. [mergeable] is GitHub's own verdict when
/// known (null = still computing); false is a conflict signal.
DiffAnalysis analyzePullRequestDiff(PullRequestDetails pr, {bool? mergeable}) =>
    analyzeDiff(pr.files, mergeable: mergeable);

/// Analyzes a list of file changes (see [analyzePullRequestDiff]).
DiffAnalysis analyzeDiff(List<PrFileChange> files, {bool? mergeable}) {
  final risks = <DiffRisk>[];
  final conflicts = <String>[];
  var additions = 0, deletions = 0;
  var touchesCode = false, touchesTests = false, touchesDocsOnly = true;
  final areas = <String>{};

  for (final f in files) {
    additions += f.additions;
    deletions += f.deletions;
    areas.add(_areaOf(f.path));
    final isCode = f.path.endsWith('.dart') && !_isTestPath(f.path);
    if (isCode) touchesCode = true;
    if (_isTestPath(f.path)) touchesTests = true;
    if (!f.path.endsWith('.md') && !f.path.startsWith('docs/')) {
      touchesDocsOnly = false;
    }
    if (_isSensitivePath(f.path)) {
      risks.add(
        DiffRisk(
          DiffRiskLevel.blocker,
          f.path,
          'sensitive-looking file in the diff; verify no secret is committed',
        ),
      );
    }
    final added = _addedLines(f.patch);
    for (final line in added) {
      final t = line.trimLeft();
      if (t.startsWith('<<<<<<<') ||
          t.startsWith('=======') && added.any((l) => l.contains('>>>>>>>')) ||
          t.startsWith('>>>>>>>')) {
        conflicts.add('${f.path}: unresolved conflict markers in added lines');
        break;
      }
    }
    // A secret-shaped added line: known token prefixes, or a quoted
    // literal assigned to a secret-looking name. Plain code like
    // `token: token` must not false-positive.
    final secretShaped = RegExp(
      r'''(sk-[A-Za-z0-9_-]{8,}|ghp_[A-Za-z0-9]{8,}|github_pat_[A-Za-z0-9_]{8,}|(api[_-]?key|access[_-]?token|password|passwd|secret)\s*[:=]\s*['"][^'"]{8,}['"])''',
      caseSensitive: false,
    );
    if (added.any(secretShaped.hasMatch)) {
      risks.add(
        DiffRisk(
          DiffRiskLevel.blocker,
          f.path,
          'added line looks like it contains a secret (value redacted)',
        ),
      );
    }
    if (f.patch == null && f.additions + f.deletions > 0) {
      risks.add(
        DiffRisk(
          DiffRiskLevel.warning,
          f.path,
          'no patch available (binary or very large); cannot review content',
        ),
      );
    }
    if (_isTestPath(f.path) && f.status == 'removed') {
      risks.add(
        DiffRisk(
          DiffRiskLevel.warning,
          f.path,
          'test file deleted; coverage may drop',
        ),
      );
    }
    if (_isGenerated(f.path) && f.status != 'removed') {
      risks.add(
        DiffRisk(
          DiffRiskLevel.warning,
          f.path,
          'generated file changed by hand or regenerated; check the source',
        ),
      );
    }
    if (f.additions + f.deletions > 800) {
      risks.add(
        DiffRisk(
          DiffRiskLevel.warning,
          f.path,
          'very large change (+${f.additions} -${f.deletions}); '
          'consider splitting',
        ),
      );
    }
  }
  if (touchesCode && !touchesTests && files.isNotEmpty) {
    risks.add(
      const DiffRisk(
        DiffRiskLevel.warning,
        '',
        'code changed without any test change',
      ),
    );
  }
  if (mergeable == false) {
    conflicts.add('GitHub reports this pull request is not mergeable');
  }
  risks.sort(
    (a, b) => a.level == b.level
        ? a.path.compareTo(b.path)
        : a.level == DiffRiskLevel.blocker
        ? -1
        : 1,
  );

  final sortedAreas = areas.toList()..sort();
  final summary =
      '${files.length} file(s) in ${sortedAreas.join(', ')}: '
      '+$additions -$deletions lines'
      '${risks.isEmpty ? '; no risks detected' : '; ${risks.length} risk(s)'}'
      '${conflicts.isEmpty ? '' : '; ${conflicts.length} conflict signal(s)'}';
  final type = touchesDocsOnly && files.isNotEmpty
      ? 'docs'
      : touchesTests && !touchesCode
      ? 'test'
      : files.any((f) => f.status == 'added')
      ? 'feat'
      : 'fix';
  final scope = sortedAreas.length == 1 ? '(${sortedAreas.single})' : '';
  final subject = files.isEmpty
      ? 'no changes'
      : files.length == 1
      ? 'update ${files.single.path}'
      : 'update ${sortedAreas.join(', ')}';
  return DiffAnalysis(
    summary: summary,
    risks: risks,
    conflictSignals: conflicts,
    suggestedCommit: '$type$scope: $subject',
    filesChanged: files.length,
    additions: additions,
    deletions: deletions,
  );
}
