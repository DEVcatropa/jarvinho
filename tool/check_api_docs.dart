// CI check (backlog #35): public API added/changed in lib/ since a
// git ref must carry a doc comment; removed public API must be
// mentioned in CHANGELOG.md. Usage:
//   dart run tool/check_api_docs.dart [baseRef]   (default HEAD^1)
// Exits 1 with findings, 0 when docs and API are in sync.
import 'dart:io';

import 'package:jarvinho/features/analysis/api_docs.dart';

Future<String?> _git(List<String> args) async {
  final result = await Process.run('git', args);
  if (result.exitCode != 0) return null;
  return result.stdout as String;
}

Future<void> main(List<String> args) async {
  final baseRef = args.isEmpty ? 'HEAD^1' : args.first;
  final beforeFiles = await _git([
    'ls-tree',
    '-r',
    '--name-only',
    baseRef,
    '--',
    'lib',
  ]);
  if (beforeFiles == null) {
    stderr.writeln('check_api_docs: cannot read base ref $baseRef');
    exit(2);
  }
  final before = <String, String>{};
  for (final path in beforeFiles.split('\n')) {
    if (!path.endsWith('.dart')) continue;
    final content = await _git(['show', '$baseRef:$path']);
    if (content != null) before[path] = content;
  }
  final after = <String, String>{};
  await for (final entity in Directory('lib').list(recursive: true)) {
    if (entity is File && entity.path.endsWith('.dart')) {
      after[entity.path.replaceAll('\\', '/')] = await entity.readAsString();
    }
  }
  final changelogFile = File('CHANGELOG.md');
  final findings = checkApiDocs(
    before: before,
    after: after,
    changelog: await changelogFile.exists()
        ? await changelogFile.readAsString()
        : null,
  );
  if (findings.isEmpty) {
    stdout.writeln(
      'check_api_docs: public API changes since $baseRef are documented',
    );
    return;
  }
  stderr.writeln('check_api_docs: ${findings.length} finding(s):');
  for (final f in findings) {
    stderr.writeln('  $f');
  }
  exit(1);
}
