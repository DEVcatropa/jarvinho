import '../../core/security.dart' show capText, redactSecrets;

/// Automatic documentation (backlog item 35): keep docs in sync with
/// code by flagging public-API changes that arrive without
/// documentation, and drafting the missing documentation for review.
///
/// Deterministic and local: public declarations are extracted from
/// Dart source, compared before/after, and checked for a `///` doc
/// comment and for a mention in the supplied docs text. Generated
/// drafts are proposals — applying them goes through the supervised
/// patch flow with diff approval, never silently. The same check
/// runs in CI via `tool/check_public_api_docs.dart` (warn mode by
/// default: flagged, not blocked, until the team chooses strict).

/// One public top-level declaration found in Dart source.
class PublicDeclaration {
  /// Creates a public declaration record.
  const PublicDeclaration({
    required this.name,
    required this.kind,
    required this.signature,
    required this.documented,
    this.docComment = '',
  });

  /// Declaration name (never starts with `_`).
  final String name;

  /// `class`, `enum`, `mixin`, `extension`, `typedef`, `function`,
  /// `getter`, `const` or `variable`.
  final String kind;

  /// First line of the declaration, capped.
  final String signature;

  /// True when a `///` doc comment directly precedes it.
  final bool documented;

  /// The doc comment text, when present.
  final String docComment;
}

final _typeDecl = RegExp(
  r'^(?:abstract\s+|final\s+|sealed\s+|base\s+|interface\s+|mixin\s+)*'
  r'(class|enum|mixin|extension|typedef)\s+([A-Za-z][A-Za-z0-9_]*)',
);
final _funcDecl = RegExp(
  r'^(?:Future<[^>]*>|Stream<[^>]*>|[A-Za-z_][A-Za-z0-9_<>,? ]*?)\s+'
  r'([a-z][A-Za-z0-9_]*)\s*(?:<[^>]*>)?\s*\(',
);
final _getterDecl = RegExp(
  r'^[A-Za-z_][A-Za-z0-9_<>,? ]*?\s+get\s+([a-z][A-Za-z0-9_]*)\b',
);
final _constDecl = RegExp(
  r'^(?:const|final)\s+(?:[A-Za-z_][A-Za-z0-9_<>,? ]*?\s+)?'
  r'([a-z][A-Za-z0-9_]*)\s*=',
);

/// Extracts public top-level declarations from Dart [source].
/// Approximation by design: line-anchored patterns at column 0,
/// which is where `dart format` puts top-level declarations.
/// Members inside classes are not public API surface here.
List<PublicDeclaration> extractPublicDeclarations(String source) {
  final lines = capText(source, 500000).split('\n');
  final out = <PublicDeclaration>[];
  var docLines = <String>[];
  for (final line in lines) {
    final trimmed = line.trimLeft();
    if (line.startsWith('///')) {
      docLines.add(line.substring(3).trim());
      continue;
    }
    if (trimmed.startsWith('@') && line == trimmed) {
      continue; // Annotation between doc comment and declaration.
    }
    if (line.isNotEmpty && !line.startsWith(' ') && !line.startsWith('\t')) {
      final decl = _matchDeclaration(line, docLines);
      if (decl != null) out.add(decl);
    }
    if (trimmed.isNotEmpty) docLines = [];
  }
  return out.take(1000).toList();
}

PublicDeclaration? _matchDeclaration(String line, List<String> docLines) {
  String? kind;
  String? name;
  final type = _typeDecl.firstMatch(line);
  if (type != null) {
    kind = type.group(1);
    name = type.group(2);
  } else {
    final getter = _getterDecl.firstMatch(line);
    final constDecl = _constDecl.firstMatch(line);
    final func = _funcDecl.firstMatch(line);
    if (getter != null) {
      kind = 'getter';
      name = getter.group(1);
    } else if (constDecl != null) {
      kind = 'const';
      name = constDecl.group(1);
    } else if (func != null &&
        !const {
          'if',
          'for',
          'while',
          'switch',
          'return',
          'catch',
        }.contains(func.group(1))) {
      kind = 'function';
      name = func.group(1);
    }
  }
  if (kind == null || name == null || name.startsWith('_')) return null;
  return PublicDeclaration(
    name: name,
    kind: kind,
    signature: capText(redactSecrets(line.trim()), 200),
    documented: docLines.isNotEmpty,
    docComment: docLines.join(' '),
  );
}

/// How one public declaration changed between two versions.
enum ApiChangeKind {
  /// New public declaration.
  added,

  /// Public declaration removed (breaking for consumers).
  removed,

  /// Same name, different signature line.
  signatureChanged,
}

/// One public-API change with its documentation status.
class ApiChange {
  /// Creates an API change record.
  const ApiChange({
    required this.path,
    required this.declaration,
    required this.change,
    required this.documented,
    required this.mentionedInDocs,
  });

  /// File the declaration lives in.
  final String path;

  /// The declaration (after-version, or before-version for removals).
  final PublicDeclaration declaration;

  /// What changed.
  final ApiChangeKind change;

  /// True when the declaration carries a `///` doc comment.
  final bool documented;

  /// True when the supplied docs text mentions the name.
  final bool mentionedInDocs;

  /// True when this change should be flagged: added/changed public
  /// API with neither a doc comment nor a docs mention.
  bool get needsDocumentation =>
      change != ApiChangeKind.removed && !documented && !mentionedInDocs;
}

/// Documentation-sync report for a change set.
class DocumentationReport {
  /// Creates a documentation report.
  const DocumentationReport(this.changes, this.summary);

  /// All public-API changes found.
  final List<ApiChange> changes;

  /// One-paragraph summary.
  final String summary;

  /// Changes flagged as undocumented public API.
  List<ApiChange> get flagged => [
    for (final c in changes)
      if (c.needsDocumentation) c,
  ];

  /// True when nothing is flagged.
  bool get inSync => flagged.isEmpty;
}

/// Compares public API before/after per file and checks
/// documentation. [before] and [after] map path -> source; a path
/// only in [after] is a new file, only in [before] a deleted one.
/// [docsText] is the concatenated documentation to search for
/// mentions (README/docs), when available.
DocumentationReport checkDocumentationSync({
  required Map<String, String> before,
  required Map<String, String> after,
  String docsText = '',
}) {
  final changes = <ApiChange>[];
  final paths = {...before.keys, ...after.keys}.toList()..sort();
  for (final path in paths) {
    if (!path.endsWith('.dart')) continue;
    final beforeDecls = {
      for (final d in extractPublicDeclarations(before[path] ?? '')) d.name: d,
    };
    final afterDecls = {
      for (final d in extractPublicDeclarations(after[path] ?? '')) d.name: d,
    };
    for (final decl in afterDecls.values) {
      final old = beforeDecls[decl.name];
      final change = old == null
          ? ApiChangeKind.added
          : old.signature != decl.signature
          ? ApiChangeKind.signatureChanged
          : null;
      if (change == null) continue;
      changes.add(
        ApiChange(
          path: path,
          declaration: decl,
          change: change,
          documented: decl.documented,
          mentionedInDocs: docsText.contains(decl.name),
        ),
      );
    }
    for (final decl in beforeDecls.values) {
      if (afterDecls.containsKey(decl.name)) continue;
      changes.add(
        ApiChange(
          path: path,
          declaration: decl,
          change: ApiChangeKind.removed,
          documented: decl.documented,
          mentionedInDocs: docsText.contains(decl.name),
        ),
      );
    }
  }
  final flagged = changes.where((c) => c.needsDocumentation).length;
  final summary = changes.isEmpty
      ? 'No public API changes; documentation in sync.'
      : '${changes.length} public API change(s), $flagged without '
            'documentation (no doc comment, no docs mention).';
  return DocumentationReport(changes, summary);
}

/// Drafts documentation for the flagged/added declarations in
/// [report] as Markdown, from signatures and existing doc comments.
/// A draft for human review: placeholders are marked TODO and the
/// text is never applied automatically.
String draftDocumentation(DocumentationReport report) {
  final relevant = report.changes
      .where((c) => c.change != ApiChangeKind.removed)
      .toList();
  if (relevant.isEmpty) return '';
  final out = StringBuffer(
    '<!-- Draft generated by Jarvinho dev tools; '
    'review before committing. -->\n',
  );
  String? currentPath;
  for (final change in relevant) {
    if (change.path != currentPath) {
      currentPath = change.path;
      out.writeln('\n## `${change.path}`\n');
    }
    final d = change.declaration;
    out.writeln('### `${d.name}` (${d.kind})\n');
    out.writeln('```dart\n${d.signature}\n```\n');
    out.writeln(
      d.docComment.isNotEmpty
          ? d.docComment
          : 'TODO: describe what `${d.name}` does, its inputs, and '
                'what a caller must know.',
    );
    out.writeln();
  }
  return out.toString().trimRight();
}
