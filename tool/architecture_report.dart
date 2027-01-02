// Architecture report (backlog #34): metrics, coupling, duplication
// and refactor candidates for lib/. Usage:
//   dart run tool/architecture_report.dart [--write docs/ARCHITECTURE.md]
import 'dart:io';

import 'package:jarvinho/features/analysis/architecture.dart';

Future<void> main(List<String> args) async {
  final sources = <String, String>{};
  await for (final entity in Directory('lib').list(recursive: true)) {
    if (entity is File && entity.path.endsWith('.dart')) {
      sources[entity.path.replaceAll('\\', '/')] = await entity.readAsString();
    }
  }
  final report = analyzeArchitecture(sources);
  final markdown = report.toMarkdown();
  final writeIndex = args.indexOf('--write');
  if (writeIndex >= 0 && writeIndex + 1 < args.length) {
    await File(args[writeIndex + 1]).writeAsString(markdown);
    stdout.writeln('wrote ${args[writeIndex + 1]}');
  } else {
    stdout.write(markdown);
  }
}
