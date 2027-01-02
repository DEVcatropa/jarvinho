import '../../core/security.dart'
    show capText, isSafeRelativePath, redactSecrets;

/// Local smart Git analysis (backlog item 29, ported from the
/// devtools branch; the GitHub PR-diff side lives in
/// `lib/features/github/diff_analysis.dart`): read-only insight over the
/// output of the two Git commands the sandbox allowlist already
/// permits — `git status --porcelain` and `git diff` (optionally
/// `--cached`). Nothing here runs Git, stages, commits or merges:
/// the analysis is data the user reviews, and the suggested commit
/// message is a suggestion only. Diff/status text is untrusted input:
/// paths are validated, secrets are redacted before they can reach a
/// report, and embedded instructions in a diff can never authorize
/// anything.

/// One path reported by `git status --porcelain`.
class GitStatusEntry {
  /// Creates a status entry from the two porcelain status letters.
  const GitStatusEntry({
    required this.indexStatus,
    required this.worktreeStatus,
    required this.path,
    this.previousPath,
  });

  /// Status letter for the index (staged side); `' '` when unchanged.
  final String indexStatus;

  /// Status letter for the worktree side; `' '` when unchanged.
  final String worktreeStatus;

  /// Workspace-relative path (current name for renames).
  final String path;

  /// Original path for renames/copies, when Git reported one.
  final String? previousPath;

  /// True when Git reports an unmerged (conflicted) path.
  bool get conflicted =>
      indexStatus == 'U' ||
      worktreeStatus == 'U' ||
      (indexStatus == 'A' && worktreeStatus == 'A') ||
      (indexStatus == 'D' && worktreeStatus == 'D');

  /// True for untracked paths (`??`).
  bool get untracked => indexStatus == '?' && worktreeStatus == '?';

  /// True when a change is staged in the index.
  bool get staged => indexStatus != ' ' && indexStatus != '?' && !conflicted;
}

/// Parses `git status --porcelain` (v1) output. Malformed lines and
/// paths that are not safe workspace-relative paths are skipped, never
/// trusted; quoted paths (Git C-style quoting) are unquoted only for
/// the common escapes and still validated afterwards.
List<GitStatusEntry> parseGitStatusPorcelain(String output) {
  final entries = <GitStatusEntry>[];
  for (final raw in capText(output, 200000).split('\n')) {
    if (raw.length < 4) continue;
    final index = raw[0];
    final worktree = raw[1];
    if (raw[2] != ' ') continue;
    var rest = raw.substring(3).trim();
    String? previous;
    final arrow = rest.indexOf(' -> ');
    if (arrow >= 0) {
      previous = _unquote(rest.substring(0, arrow).trim());
      rest = rest.substring(arrow + 4).trim();
    }
    final path = _unquote(rest);
    if (!isSafeRelativePath(path)) continue;
    if (previous != null && !isSafeRelativePath(previous)) previous = null;
    entries.add(
      GitStatusEntry(
        indexStatus: index,
        worktreeStatus: worktree,
        path: path,
        previousPath: previous,
      ),
    );
    if (entries.length >= 2000) break;
  }
  return entries;
}

String _unquote(String p) {
  if (p.length >= 2 && p.startsWith('"') && p.endsWith('"')) {
    return p
        .substring(1, p.length - 1)
        .replaceAll(r'\"', '"')
        .replaceAll(r'\\', r'\');
  }
  return p;
}

/// Per-file change summary extracted from a unified diff.
class GitFileDiff {
  /// Creates a per-file diff summary.
  const GitFileDiff({
    required this.path,
    required this.additions,
    required this.deletions,
    this.binary = false,
    this.newFile = false,
    this.deletedFile = false,
    this.conflictMarkers = 0,
    this.secretLikeAdditions = 0,
    this.addedLines = const [],
  });

  /// Workspace-relative path of the changed file.
  final String path;

  /// Added line count in the diff.
  final int additions;

  /// Deleted line count in the diff.
  final int deletions;

  /// True when Git reported a binary change (no textual patch).
  final bool binary;

  /// True when the diff creates the file.
  final bool newFile;

  /// True when the diff deletes the file.
  final bool deletedFile;

  /// Merge-conflict markers (`<<<<<<<`, `=======`, `>>>>>>>`) seen in
  /// added/context lines — a conflict that would be committed as-is.
  final int conflictMarkers;

  /// Added lines that look like they carry a secret. The lines
  /// themselves are never kept; only the count is reported.
  final int secretLikeAdditions;

  /// Added lines, capped and secret-redacted, for downstream checks
  /// (documentation, architecture). Never contains a raw secret.
  final List<String> addedLines;
}

final _secretLike = RegExp(
  r'(sk-[A-Za-z0-9_-]{8,}|ghp_[A-Za-z0-9]{8,}|github_pat_[A-Za-z0-9_]{8,}|'
  r'Bearer\s+[A-Za-z0-9._-]{8,}|'
  r'(api[_-]?key|access[_-]?token|password|passwd|secret|token)\s*[:=]\s*\S+|'
  r'BEGIN [A-Z ]*PRIVATE KEY)',
  caseSensitive: false,
);

/// Parses unified-diff text (`git diff`, `git diff --cached`) into
/// per-file summaries. Input is capped; unsafe paths are skipped.
List<GitFileDiff> parseUnifiedDiff(String diff) {
  final files = <GitFileDiff>[];
  String? path;
  var additions = 0;
  var deletions = 0;
  var binary = false;
  var newFile = false;
  var deletedFile = false;
  var conflicts = 0;
  var secrets = 0;
  var added = <String>[];

  void flush() {
    final p = path;
    if (p != null && isSafeRelativePath(p)) {
      files.add(
        GitFileDiff(
          path: p,
          additions: additions,
          deletions: deletions,
          binary: binary,
          newFile: newFile,
          deletedFile: deletedFile,
          conflictMarkers: conflicts,
          secretLikeAdditions: secrets,
          addedLines: List.unmodifiable(added),
        ),
      );
    }
    path = null;
    additions = 0;
    deletions = 0;
    binary = false;
    newFile = false;
    deletedFile = false;
    conflicts = 0;
    secrets = 0;
    added = <String>[];
  }

  for (final line in capText(diff, 1000000).split('\n')) {
    if (line.startsWith('diff --git ')) {
      flush();
      // diff --git a/<path> b/<path>; paths with spaces are ambiguous
      // in this header, so prefer the +++ line when it arrives.
      final m = RegExp(r'^diff --git a/(.+?) b/(.+)$').firstMatch(line);
      path = m?.group(2)?.trim();
      continue;
    }
    if (path == null && !line.startsWith('+++ ')) continue;
    if (line.startsWith('new file mode')) newFile = true;
    if (line.startsWith('deleted file mode')) deletedFile = true;
    if (line.startsWith('Binary files') || line.startsWith('GIT binary')) {
      binary = true;
    }
    if (line.startsWith('+++ ')) {
      final p = line.substring(4).trim();
      if (p != '/dev/null') {
        path = p.startsWith('b/') ? p.substring(2) : p;
      } else {
        deletedFile = true;
      }
      continue;
    }
    if (line.startsWith('--- ')) {
      final p = line.substring(4).trim();
      if (p == '/dev/null') newFile = true;
      continue;
    }
    if (line.startsWith('+')) {
      additions++;
      final content = line.substring(1);
      if (_isConflictMarker(content)) conflicts++;
      if (_secretLike.hasMatch(content)) {
        secrets++;
      } else if (added.length < 400) {
        added.add(capText(redactSecrets(content), 300));
      }
    } else if (line.startsWith('-')) {
      deletions++;
    } else if (line.startsWith(' ')) {
      if (_isConflictMarker(line.substring(1))) conflicts++;
    }
  }
  flush();
  return files.take(2000).toList();
}

bool _isConflictMarker(String line) =>
    line.startsWith('<<<<<<<') ||
    line.startsWith('>>>>>>>') ||
    line == '=======';

/// A single risk or observation about a change set.
class GitRisk {
  /// Creates a risk note; [severity] is `high`, `medium` or `low`.
  const GitRisk(this.severity, this.detail);

  /// `high`, `medium` or `low`.
  final String severity;

  /// Human-readable, secret-free explanation.
  final String detail;
}

/// Read-only analysis of a change set: summary, risks, conflicts and
/// a suggested (never applied) commit message.
class GitInsight {
  /// Creates an insight report.
  const GitInsight({
    required this.entries,
    required this.files,
    required this.risks,
    required this.suggestedCommitMessage,
    required this.summary,
  });

  /// Status entries the analysis was based on.
  final List<GitStatusEntry> entries;

  /// Per-file diff summaries.
  final List<GitFileDiff> files;

  /// Risks found, highest severity first.
  final List<GitRisk> risks;

  /// Conventional-commit style suggestion. Suggestion only: nothing
  /// stages or commits it; the user copies/edits it themselves.
  final String suggestedCommitMessage;

  /// One-paragraph, evidence-based summary.
  final String summary;

  /// Paths Git reports as unmerged, plus files whose diff still
  /// contains conflict markers. Non-empty means: do not merge/commit
  /// until resolved.
  List<String> get conflictedPaths => [
    for (final e in entries)
      if (e.conflicted) e.path,
    for (final f in files)
      if (f.conflictMarkers > 0 &&
          !entries.any((e) => e.conflicted && e.path == f.path))
        f.path,
  ];

  /// True when a merge/commit should be blocked on conflicts.
  bool get hasConflicts => conflictedPaths.isNotEmpty;
}

const _sensitivePathParts = {
  '.env',
  'credentials',
  'secrets',
  'id_rsa',
  'id_ed25519',
};

bool _isTestPath(String p) =>
    p.startsWith('test/') || p.contains('_test.') || p.contains('/test_');

bool _isDocPath(String p) =>
    p.endsWith('.md') || p.startsWith('docs/') || p == 'CHANGELOG.md';

/// Analyzes a change set from allowlisted Git output. Pure and
/// deterministic: same input, same report. [statusOutput] comes from
/// `git status --porcelain`; [diffOutput] from `git diff` and/or
/// `git diff --cached` (concatenated is fine).
GitInsight analyzeGitChange({
  required String statusOutput,
  String diffOutput = '',
}) {
  final entries = parseGitStatusPorcelain(statusOutput);
  final files = parseUnifiedDiff(diffOutput);
  final risks = <GitRisk>[];

  for (final e in entries) {
    if (e.conflicted) {
      risks.add(
        GitRisk(
          'high',
          'Unmerged conflict in ${e.path} '
              '(${e.indexStatus}${e.worktreeStatus}): resolve before '
              'merge/commit.',
        ),
      );
    }
    if (e.path.split('/').any(_sensitivePathParts.contains)) {
      risks.add(
        GitRisk(
          'high',
          'Sensitive-looking path changed: ${e.path}. Verify no secret '
              'is being committed.',
        ),
      );
    }
  }
  var totalAdd = 0;
  var totalDel = 0;
  for (final f in files) {
    totalAdd += f.additions;
    totalDel += f.deletions;
    if (f.conflictMarkers > 0) {
      risks.add(
        GitRisk(
          'high',
          '${f.path} still contains ${f.conflictMarkers} conflict '
              'marker(s) in the diff.',
        ),
      );
    }
    if (f.secretLikeAdditions > 0) {
      risks.add(
        GitRisk(
          'high',
          '${f.path} adds ${f.secretLikeAdditions} line(s) that look '
              'like secrets (content redacted). Rotate anything real '
              'before committing.',
        ),
      );
    }
    if (f.binary) {
      risks.add(
        GitRisk('medium', '${f.path} is a binary change; review manually.'),
      );
    }
    if (f.additions + f.deletions > 800) {
      risks.add(
        GitRisk(
          'medium',
          '${f.path} changes ${f.additions + f.deletions} lines; '
              'consider splitting the commit.',
        ),
      );
    }
    if (f.deletedFile) {
      risks.add(GitRisk('medium', '${f.path} is deleted by this change.'));
    }
  }
  final changedPaths = {
    for (final e in entries) e.path,
    for (final f in files) f.path,
  };
  final codeChanged = changedPaths.any(
    (p) => p.startsWith('lib/') && p.endsWith('.dart'),
  );
  final testsChanged = changedPaths.any(_isTestPath);
  if (codeChanged && !testsChanged) {
    risks.add(
      const GitRisk(
        'medium',
        'Library code changed but no test file changed; add or update '
            'a regression test.',
      ),
    );
  }
  if (changedPaths.contains('pubspec.yaml') &&
      !changedPaths.contains('pubspec.lock')) {
    risks.add(
      const GitRisk(
        'medium',
        'pubspec.yaml changed without pubspec.lock; run pub get and '
            'commit the lockfile so CI --enforce-lockfile passes.',
      ),
    );
  }
  if (entries.any((e) => e.untracked)) {
    final n = entries.where((e) => e.untracked).length;
    risks.add(
      GitRisk(
        'low',
        '$n untracked path(s): they are not in the diff and will not '
            'be committed unless added explicitly.',
      ),
    );
  }

  const order = {'high': 0, 'medium': 1, 'low': 2};
  risks.sort(
    (a, b) => (order[a.severity] ?? 3).compareTo(order[b.severity] ?? 3),
  );

  final staged = entries.where((e) => e.staged).length;
  final summary = entries.isEmpty && files.isEmpty
      ? 'Clean tree: no status entries and no diff.'
      : '${changedPaths.length} path(s) changed '
            '(+$totalAdd -$totalDel lines in diff), $staged staged, '
            '${entries.where((e) => e.conflicted).length} conflicted, '
            '${risks.length} risk note(s).';
  return GitInsight(
    entries: entries,
    files: files,
    risks: risks,
    suggestedCommitMessage: _suggestCommit(changedPaths, files),
    summary: summary,
  );
}

String _suggestCommit(Set<String> paths, List<GitFileDiff> files) {
  if (paths.isEmpty) return '';
  final sorted = paths.toList()..sort();
  final onlyDocs = sorted.every(_isDocPath);
  final onlyTests = sorted.every(_isTestPath);
  final type = onlyDocs
      ? 'docs'
      : onlyTests
      ? 'test'
      : sorted.any((p) => p.startsWith('.github/'))
      ? 'ci'
      : 'feat';
  // Scope: the single feature directory touched, when there is one.
  final scopes = <String>{};
  for (final p in sorted) {
    final parts = p.split('/');
    if (parts.length >= 3 && parts[0] == 'lib' && parts[1] == 'features') {
      scopes.add(parts[2]);
    }
  }
  final scope = scopes.length == 1 ? '(${scopes.single})' : '';
  final subject = sorted.length == 1
      ? 'update ${sorted.single.split('/').last}'
      : 'update ${sorted.length} files';
  final body = StringBuffer('$type$scope: $subject');
  final notable = files.take(10).toList();
  if (notable.isNotEmpty) {
    body.write('\n\n');
    for (final f in notable) {
      body.writeln('- ${f.path} (+${f.additions} -${f.deletions})');
    }
  }
  return body.toString().trimRight();
}
