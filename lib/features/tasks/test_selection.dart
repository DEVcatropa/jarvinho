import '../../core/security.dart' show isAllowedCommand, isSafeRelativePath;

/// Targeted test selection (backlog #32): pick only the tests a
/// change can affect during development, while the final gate still
/// runs the whole suite. Selection is evidence-based — a test is
/// picked because it imports the changed file, mirrors its name, or
/// lives in the same feature area — and every pick carries its reason.
/// Anything the mapping cannot reason about (build config, shared
/// core, unknown paths) falls back to the full suite instead of
/// silently skipping tests.
class TestSelection {
  /// Creates a selection result.
  const TestSelection({
    required this.tests,
    required this.reasons,
    required this.fullSuite,
    required this.fullSuiteReason,
  });

  /// Selected test files, sorted; empty only for docs-only changes
  /// (or when [fullSuite] makes the list moot).
  final List<String> tests;

  /// Why each test was selected.
  final Map<String, String> reasons;

  /// True when selection is unsafe and everything must run.
  final bool fullSuite;

  /// Why the full suite is required, when [fullSuite].
  final String? fullSuiteReason;

  /// Development command: targeted tests, the full suite when
  /// required, or empty when nothing needs running (docs-only).
  /// Non-empty commands are always inside the sandbox allowlist.
  String get command => fullSuite
      ? finalGateCommand
      : tests.isEmpty
      ? ''
      : 'flutter test ${tests.join(' ')}';

  /// The delivery gate: always the complete suite (backlog #32).
  static const finalGateCommand = 'flutter test';
}

/// Paths whose change can affect anything: never select narrowly.
const _fullSuitePaths = {
  'pubspec.yaml',
  'pubspec.lock',
  'analysis_options.yaml',
  'l10n.yaml',
};

bool _isDoc(String p) =>
    p.endsWith('.md') || p.startsWith('docs/') && !p.endsWith('.dart');

String _base(String p) => p.split('/').last.replaceAll('.dart', '');

/// Import URIs a Dart source references, as workspace-relative paths
/// when they can be resolved against [fromPath].
Set<String> _importsOf(String fromPath, String source) {
  final out = <String>{};
  for (final m in RegExp(r"(?:import|export)\s+'([^']+)'").allMatches(source)) {
    final uri = m.group(1)!;
    if (uri.startsWith('package:jarvinho/')) {
      out.add('lib/${uri.substring('package:jarvinho/'.length)}');
    } else if (!uri.contains(':')) {
      // Resolve ../ and ./ against the importing file's directory.
      final parts = fromPath.split('/')..removeLast();
      for (final seg in uri.split('/')) {
        if (seg == '..') {
          if (parts.isNotEmpty) parts.removeLast();
        } else if (seg != '.') {
          parts.add(seg);
        }
      }
      out.add(parts.join('/'));
    }
  }
  return out;
}

/// Selects tests for [changedFiles] out of [availableTests]
/// (workspace-relative `test/..._test.dart` paths). [testSources]
/// optionally maps test path to source so import-based selection can
/// see what each test actually exercises; without it, name/feature
/// mirroring still applies.
TestSelection selectTargetedTests(
  List<String> changedFiles,
  List<String> availableTests, {
  Map<String, String> testSources = const {},
}) {
  final changed = [
    for (final p in changedFiles)
      if (isSafeRelativePath(p)) p,
  ];
  if (changed.length != changedFiles.length) {
    return const TestSelection(
      tests: [],
      reasons: {},
      fullSuite: true,
      fullSuiteReason: 'unsafe or unknown changed path; cannot select safely',
    );
  }
  for (final p in changed) {
    if (_fullSuitePaths.contains(p) ||
        p.startsWith('lib/core/') ||
        p == 'lib/main.dart' ||
        p.startsWith('android/') ||
        p.startsWith('ios/') ||
        p.startsWith('web/') ||
        p.startsWith('.github/')) {
      return TestSelection(
        tests: const [],
        reasons: const {},
        fullSuite: true,
        fullSuiteReason: '$p can affect the whole app',
      );
    }
  }
  final codeChanges = changed.where((p) => !_isDoc(p)).toList();
  if (codeChanges.isEmpty) {
    return const TestSelection(
      tests: [],
      reasons: {},
      fullSuite: false,
      fullSuiteReason: null,
    );
  }
  final reasons = <String, String>{};
  void pick(String test, String reason) =>
      reasons.putIfAbsent(test, () => reason);

  for (final p in codeChanges) {
    if (p.startsWith('test/') && p.endsWith('_test.dart')) {
      if (availableTests.contains(p)) pick(p, 'changed test itself');
      continue;
    }
    if (!p.startsWith('lib/') || !p.endsWith('.dart')) {
      return TestSelection(
        tests: const [],
        reasons: const {},
        fullSuite: true,
        fullSuiteReason: 'no mapping rule for $p',
      );
    }
    var matched = false;
    for (final test in availableTests) {
      final source = testSources[test];
      if (source != null && _importsOf(test, source).contains(p)) {
        pick(test, 'imports $p');
        matched = true;
      }
    }
    // Name mirror: lib/features/x/foo.dart -> test/foo_test.dart,
    // also test files whose name contains the module name.
    final mirror = 'test/${_base(p)}_test.dart';
    if (availableTests.contains(mirror)) {
      pick(mirror, 'name mirror of $p');
      matched = true;
    }
    // Feature area: lib/features/<area>/... -> tests naming the area.
    final parts = p.split('/');
    if (parts.length > 2 && parts[1] == 'features') {
      final area = parts[2];
      for (final test in availableTests) {
        if (_base(test).contains(area)) {
          pick(test, 'same feature area ($area) as $p');
          matched = true;
        }
      }
    }
    if (!matched) {
      // A changed library file nothing maps to: coverage unknown.
      // Running everything is honest; skipping silently is not.
      return TestSelection(
        tests: const [],
        reasons: const {},
        fullSuite: true,
        fullSuiteReason: 'no test maps to $p; coverage unknown',
      );
    }
  }
  final tests = reasons.keys.toList()..sort();
  final selection = TestSelection(
    tests: tests,
    reasons: Map.unmodifiable(reasons),
    fullSuite: false,
    fullSuiteReason: null,
  );
  // The generated command must stay inside the sandbox allowlist.
  if (!isAllowedCommand(selection.command)) {
    return const TestSelection(
      tests: [],
      reasons: {},
      fullSuite: true,
      fullSuiteReason: 'targeted command outside the allowlist',
    );
  }
  return selection;
}
