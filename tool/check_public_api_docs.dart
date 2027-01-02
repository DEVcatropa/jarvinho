/// CI check (backlog item 35): flag public-API changes in a PR diff
/// that arrive without documentation (no `///` doc comment and no
/// mention in README/docs).
///
/// Usage: `dart tool/check_public_api_docs.dart <diff-file> [--strict]`
/// where the diff file is `git diff <base>...HEAD` output. Default
/// is warn mode: findings are printed and the exit code stays 0
/// (flagged, not blocked). `--strict` exits 1 when anything is
/// flagged, for when the team chooses to enforce it.
///
/// This is repository tooling, not app code: it reads the diff file
/// it is given and the repo docs, and runs nothing.
library;

import 'dart:io';

import 'package:jarvinho/features/devtools/auto_documentation.dart';

void main(List<String> args) {
  final strict = args.contains('--strict');
  final files = args.where((a) => !a.startsWith('--')).toList();
  if (files.isEmpty) {
    stderr.writeln(
      'usage: dart tool/check_public_api_docs.dart <diff-file> [--strict]',
    );
    exitCode = 2;
    return;
  }
  final diff = File(files.first).readAsStringSync();
  final (before, after) = _reconstruct(diff);

  final docs = StringBuffer();
  for (final path in ['README.md', 'README.pt-BR.md', 'CHANGELOG.md']) {
    final file = File(path);
    if (file.existsSync()) docs.write(file.readAsStringSync());
  }
  final docsDir = Directory('docs');
  if (docsDir.existsSync()) {
    for (final entity in docsDir.listSync()) {
      if (entity is File && entity.path.endsWith('.md')) {
        docs.write(entity.readAsStringSync());
      }
    }
  }

  final report = checkDocumentationSync(
    before: before,
    after: after,
    docsText: docs.toString(),
  );
  stdout.writeln('Public API documentation check: ${report.summary}');
  for (final change in report.flagged) {
    stdout.writeln(
      '::warning file=${change.path}::undocumented public '
      '${change.declaration.kind} ${change.declaration.name} '
      '(${change.change.name}): add a /// doc comment or mention it '
      'in docs/',
    );
  }
  if (strict && !report.inSync) exitCode = 1;
}

/// Reconstructs approximate before/after source per Dart file from a
/// unified diff: context+removed lines are "before", context+added
/// lines are "after". Declaration extraction only needs top-level
/// lines and their preceding doc comments, which this preserves.
(Map<String, String>, Map<String, String>) _reconstruct(String diff) {
  final before = <String, StringBuffer>{};
  final after = <String, StringBuffer>{};
  String? path;
  for (final line in diff.split('\n')) {
    if (line.startsWith('diff --git ')) {
      final m = RegExp(r'^diff --git a/(.+?) b/(.+)$').firstMatch(line);
      path = m?.group(2)?.trim();
      continue;
    }
    if (path == null || !path.endsWith('.dart')) continue;
    if (line.startsWith('+++ ') || line.startsWith('--- ')) continue;
    if (line.startsWith('+')) {
      after.putIfAbsent(path, StringBuffer.new).writeln(line.substring(1));
    } else if (line.startsWith('-')) {
      before.putIfAbsent(path, StringBuffer.new).writeln(line.substring(1));
    } else if (line.startsWith(' ')) {
      before.putIfAbsent(path, StringBuffer.new).writeln(line.substring(1));
      after.putIfAbsent(path, StringBuffer.new).writeln(line.substring(1));
    }
  }
  return (
    {for (final e in before.entries) e.key: e.value.toString()},
    {for (final e in after.entries) e.key: e.value.toString()},
  );
}
