// Documentation/API synchronization check (backlog #35): a change
// that adds or alters public API must document it, and removing
// public API must be called out (changelog). The check compares
// before/after sources, so pre-existing undocumented API is not
// flagged — only what this change introduces or touches.

/// One public top-level declaration found in a source file.
class PublicDeclaration {
  /// Creates a public declaration record.
  const PublicDeclaration({
    required this.path,
    required this.name,
    required this.signature,
    required this.documented,
  });

  /// File declaring it.
  final String path;

  /// Declaration name (class/enum/function/…).
  final String name;

  /// Normalized signature line(s), used to detect changes.
  final String signature;

  /// True when a `///` doc comment immediately precedes it
  /// (annotations may sit between doc and declaration).
  final bool documented;
}

/// One docs/API synchronization problem.
class ApiDocsFinding {
  /// Creates a finding.
  const ApiDocsFinding(this.path, this.name, this.problem);

  /// File concerned.
  final String path;

  /// Declaration concerned.
  final String name;

  /// What is missing.
  final String problem;

  @override
  String toString() => '$path: $name — $problem';
}

final _declPattern = RegExp(
  r'^(?:abstract\s+|final\s+|sealed\s+|base\s+|interface\s+)?'
  r'(class|enum|typedef|extension|mixin)\s+([A-Za-z_][A-Za-z0-9_]*)'
  r'|^(?:Future<[^>]+>|Stream<[^>]+>|[A-Z][A-Za-z0-9_<>?, ]*|void|bool|int|double|String)'
  r'\s+([a-z][A-Za-z0-9_]*)\s*\(',
);

/// Extracts public top-level declarations from one Dart [source].
/// Private (`_`-prefixed) and indented (member) declarations are
/// ignored; only the public API surface counts.
List<PublicDeclaration> publicDeclarationsOf(String path, String source) {
  final lines = source.split('\n');
  final out = <PublicDeclaration>[];
  var docPending = false;
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    final trimmed = line.trim();
    if (trimmed.startsWith('///')) {
      docPending = true;
      continue;
    }
    if (trimmed.startsWith('@')) continue; // annotation keeps the doc
    if (trimmed.isEmpty) {
      docPending = false;
      continue;
    }
    final isTopLevel = !line.startsWith(' ') && !line.startsWith('\t');
    if (isTopLevel) {
      final m = _declPattern.firstMatch(line);
      final name = m?.group(2) ?? m?.group(3);
      if (m != null && name != null && !name.startsWith('_')) {
        // Signature: declaration line plus following continuation
        // lines until '{' or ';' or '=>' (bounded).
        final sig = StringBuffer(trimmed);
        var j = i;
        while (!sig.toString().contains('{') &&
            !sig.toString().contains(';') &&
            !sig.toString().contains('=>') &&
            j + 1 < lines.length &&
            j - i < 6) {
          j++;
          sig.write(' ${lines[j].trim()}');
        }
        out.add(
          PublicDeclaration(
            path: path,
            name: name,
            signature: sig.toString().replaceAll(RegExp(r'\s+'), ' '),
            documented: docPending,
          ),
        );
      }
    }
    if (!trimmed.startsWith('//')) docPending = false;
  }
  return out;
}

/// Compares [before] and [after] sources (path -> Dart source) and
/// returns findings: new public API without a doc comment, changed
/// public signature without a doc comment, and removed public API
/// not mentioned in [changelog] (when provided). Files only in
/// [after] are new; files only in [before] are deletions.
List<ApiDocsFinding> checkApiDocs({
  required Map<String, String> before,
  required Map<String, String> after,
  String? changelog,
}) {
  final findings = <ApiDocsFinding>[];
  Map<String, PublicDeclaration> index(Map<String, String> sources) => {
    for (final e in sources.entries)
      for (final d in publicDeclarationsOf(e.key, e.value))
        '${d.path}#${d.name}': d,
  };
  final beforeIndex = index(before);
  final afterIndex = index(after);
  for (final entry in afterIndex.entries) {
    final decl = entry.value;
    final prior = beforeIndex[entry.key];
    if (prior == null) {
      if (!decl.documented) {
        findings.add(
          ApiDocsFinding(
            decl.path,
            decl.name,
            'new public API without a doc comment',
          ),
        );
      }
    } else if (prior.signature != decl.signature && !decl.documented) {
      findings.add(
        ApiDocsFinding(
          decl.path,
          decl.name,
          'public API signature changed without a doc comment',
        ),
      );
    }
  }
  for (final entry in beforeIndex.entries) {
    if (afterIndex.containsKey(entry.key)) continue;
    final decl = entry.value;
    // A rename/move keeps the name in another file: not a removal.
    if (afterIndex.values.any((d) => d.name == decl.name)) continue;
    if (changelog != null && changelog.contains(decl.name)) continue;
    findings.add(
      ApiDocsFinding(
        decl.path,
        decl.name,
        'public API removed without a changelog mention',
      ),
    );
  }
  findings.sort((a, b) => a.toString().compareTo(b.toString()));
  return findings;
}

/// Drafts documentation for [findings] as Markdown, from the
/// declarations in [after] (path -> Dart source). Ported from the
/// devtools branch's auto-documentation draft: a draft for human
/// review — placeholders are marked TODO and the text is never
/// applied automatically. Returns '' when there is nothing to draft.
String draftDocumentation(
  List<ApiDocsFinding> findings,
  Map<String, String> after,
) {
  if (findings.isEmpty) return '';
  final declarations = <String, PublicDeclaration>{
    for (final e in after.entries)
      for (final d in publicDeclarationsOf(e.key, e.value))
        '${d.path}#${d.name}': d,
  };
  final out = StringBuffer(
    '<!-- Draft generated by Jarvinho dev tools; '
    'review before committing. -->\n',
  );
  String? currentPath;
  for (final finding in findings) {
    if (finding.path != currentPath) {
      currentPath = finding.path;
      out.writeln('\n## `${finding.path}`\n');
    }
    final decl = declarations['${finding.path}#${finding.name}'];
    out.writeln('### `${finding.name}`\n');
    out.writeln('${finding.problem}.\n');
    if (decl != null) {
      out.writeln('```dart\n${decl.signature}\n```\n');
    }
    out.writeln(
      'TODO: describe what `${finding.name}` does, its inputs, and '
      'what a caller must know.',
    );
    out.writeln();
  }
  return out.toString().trimRight();
}
