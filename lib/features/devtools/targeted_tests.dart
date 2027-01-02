import '../tasks/task_runner.dart';

/// Targeted tests (backlog item 32): during development run only the
/// tests relevant to the changed files; before delivery the full
/// suite is the gate, always. Selection is deterministic and honest:
/// when relevance cannot be established (build config, shared test
/// helpers, unknown files), it falls back to the full suite instead
/// of pretending a subset covers the change.
///
/// Commands produced here are validated against the existing sandbox
/// allowlist ([parseAllowedCommand]); this module adds no new shell
/// surface. `flutter test <path>` and `flutter test` are already
/// allowlisted forms.

/// The full-suite gate command, run before delivery regardless of
/// what targeted selection chose during development.
const fullSuiteCommand = 'flutter test';

/// Why a test file was selected, for the report the user reviews.
class TestSelectionReason {
  /// Creates a selection reason.
  const TestSelectionReason(this.testPath, this.reason);

  /// Selected test file, workspace-relative.
  final String testPath;

  /// Evidence for selecting it (changed file, import edge, convention).
  final String reason;
}

/// Result of targeted test selection for a set of changed files.
class TargetedTestPlan {
  /// Creates a targeted test plan.
  const TargetedTestPlan({
    required this.changedFiles,
    required this.reasons,
    required this.requiresFullSuite,
    required this.fullSuiteReason,
  });

  /// Changed files the plan was computed from (safe paths only).
  final List<String> changedFiles;

  /// Selected test files with reasons, sorted by path.
  final List<TestSelectionReason> reasons;

  /// True when selection cannot honestly cover the change and the
  /// full suite must run even during development.
  final bool requiresFullSuite;

  /// Why the full suite is required, when it is.
  final String? fullSuiteReason;

  /// Selected test paths, sorted and deduplicated.
  List<String> get testFiles => [for (final r in reasons) r.testPath];

  /// Allowlisted command for the targeted run, or null when there is
  /// nothing targeted to run (full suite required, or no tests map).
  String? get targetedCommand {
    if (requiresFullSuite || testFiles.isEmpty) return null;
    final command = 'flutter test ${testFiles.join(' ')}';
    return parseAllowedCommand(command) == null ? null : command;
  }

  /// The delivery gate: always the full suite (item 32 acceptance).
  String get finalGateCommand => fullSuiteCommand;

  /// One-paragraph summary of the plan.
  String get summary => requiresFullSuite
      ? 'Full suite required: $fullSuiteReason'
      : testFiles.isEmpty
      ? 'No test files map to the changed files; run the full suite '
            'before delivery.'
      : '${testFiles.length} targeted test file(s) selected; full '
            'suite still gates delivery.';
}

const _fullSuiteTriggers = {
  'pubspec.yaml',
  'pubspec.lock',
  'analysis_options.yaml',
  'l10n.yaml',
};

bool _isDartTest(String p) => p.startsWith('test/') && p.endsWith('_test.dart');

/// Conventional test path for a library file:
/// `lib/features/x/y.dart` -> `test/y_test.dart` (this repo's layout)
/// and `test/features/x/y_test.dart` (mirrored layout).
List<String> conventionalTestPaths(String libPath) {
  if (!libPath.startsWith('lib/') || !libPath.endsWith('.dart')) {
    return const [];
  }
  final base = libPath.split('/').last.replaceAll('.dart', '');
  final mirrored =
      'test/${libPath.substring(4).replaceAll('.dart', '_test.dart')}';
  return [
    'test/${base}_test.dart',
    if (mirrored != 'test/${base}_test.dart') mirrored,
  ];
}

/// Extracts import/export targets from Dart source as
/// workspace-relative paths where resolvable: `package:<pkg>/a/b.dart`
/// becomes `lib/a/b.dart`; relative imports resolve against [fromPath].
/// Unresolvable/external imports are dropped, never guessed.
List<String> dartImportPaths(String fromPath, String source) {
  final out = <String>[];
  final dir = fromPath.contains('/')
      ? fromPath.substring(0, fromPath.lastIndexOf('/'))
      : '';
  for (final m in RegExp(
    "^\\s*(?:import|export)\\s+'([^']+)'",
    multiLine: true,
  ).allMatches(source)) {
    final uri = m.group(1)!;
    if (uri.startsWith('dart:')) continue;
    String? resolved;
    if (uri.startsWith('package:')) {
      final rest = uri.substring('package:'.length);
      final slash = rest.indexOf('/');
      if (slash > 0) resolved = 'lib/${rest.substring(slash + 1)}';
    } else if (!uri.contains(':')) {
      resolved = _normalize('$dir/$uri');
    }
    if (resolved != null && isSafeRelativePath(resolved)) out.add(resolved);
  }
  return out;
}

String? _normalize(String path) {
  final parts = <String>[];
  for (final part in path.split('/')) {
    if (part.isEmpty || part == '.') continue;
    if (part == '..') {
      if (parts.isEmpty) return null;
      parts.removeLast();
    } else {
      parts.add(part);
    }
  }
  return parts.join('/');
}

/// Selects targeted tests for [changedFiles].
///
/// [knownFiles], when given (even empty), is the verified set of
/// files that exist, so convention guesses are only selected when
/// real; when null, convention selection is unverified and says so.
/// [fileContents] optionally supplies
/// source text so tests importing a changed file — directly or
/// transitively through library imports — are selected with the
/// import edge as evidence. Without contents, selection is
/// convention-only and says so in each reason.
TargetedTestPlan selectTargetedTests({
  required Iterable<String> changedFiles,
  Set<String>? knownFiles,
  Map<String, String> fileContents = const {},
}) {
  final changed = [
    for (final p in changedFiles)
      if (isSafeRelativePath(p)) p,
  ]..sort();
  final reasons = <String, String>{};
  String? fullReason;

  for (final path in changed) {
    if (_fullSuiteTriggers.contains(path) ||
        path.startsWith('.github/') ||
        path.startsWith('android/') ||
        path.startsWith('ios/') ||
        path.startsWith('windows/') ||
        path.startsWith('web/')) {
      fullReason ??= '$path can affect every test';
      continue;
    }
    if (_isDartTest(path)) {
      reasons[path] = 'test file changed itself';
      continue;
    }
    if (path.startsWith('test/')) {
      // A shared helper/fixture can change any test's behaviour.
      fullReason ??= '$path is a shared test file, not a single test';
      continue;
    }
    if (path.startsWith('lib/') && path.endsWith('.dart')) {
      for (final candidate in conventionalTestPaths(path)) {
        if (knownFiles == null || knownFiles.contains(candidate)) {
          reasons.putIfAbsent(
            candidate,
            () => knownFiles == null
                ? 'convention for $path (existence not verified)'
                : 'convention for $path',
          );
        }
      }
      continue;
    }
    if (path.endsWith('.md') || path.startsWith('docs/')) {
      continue; // Documentation cannot break tests.
    }
    fullReason ??= '$path has no known test mapping';
  }

  // Import graph: a test that (transitively) imports a changed
  // library file is relevant even when naming convention misses it.
  if (fileContents.isNotEmpty) {
    final changedLib = changed
        .where((p) => p.startsWith('lib/') && p.endsWith('.dart'))
        .toSet();
    if (changedLib.isNotEmpty) {
      // Reverse reachability over library files: files that depend on
      // a changed file, then tests that import any of those.
      final dependsOnChanged = <String>{...changedLib};
      var grew = true;
      while (grew) {
        grew = false;
        for (final entry in fileContents.entries) {
          if (!entry.key.startsWith('lib/')) continue;
          if (dependsOnChanged.contains(entry.key)) continue;
          final imports = dartImportPaths(entry.key, entry.value);
          if (imports.any(dependsOnChanged.contains)) {
            dependsOnChanged.add(entry.key);
            grew = true;
          }
        }
      }
      for (final entry in fileContents.entries) {
        if (!_isDartTest(entry.key)) continue;
        final imports = dartImportPaths(entry.key, entry.value);
        final hit = imports.where(dependsOnChanged.contains).toList()..sort();
        if (hit.isNotEmpty) {
          reasons[entry.key] =
              'imports ${hit.first}'
              '${changedLib.contains(hit.first) ? ' (changed)' : ' (depends on a changed file)'}';
        }
      }
    }
  }

  final sorted = reasons.keys.toList()..sort();
  return TargetedTestPlan(
    changedFiles: changed,
    reasons: [
      for (final p in sorted.take(100)) TestSelectionReason(p, reasons[p]!),
    ],
    requiresFullSuite: fullReason != null,
    fullSuiteReason: fullReason,
  );
}

/// Outcome of a supervised targeted-then-gate test run.
class TargetedRunReport {
  /// Creates a targeted run report.
  const TargetedRunReport({
    required this.plan,
    required this.targeted,
    required this.gate,
  });

  /// The plan that was executed.
  final TargetedTestPlan plan;

  /// Targeted run result; null when no targeted command existed.
  final ExecResult? targeted;

  /// Full-suite gate result; null when the gate was not run (targeted
  /// failure, or caller did not request the gate).
  final ExecResult? gate;

  /// Approved only with evidence: the gate passed, or (development
  /// mode, no gate requested) the targeted run passed. A targeted
  /// pass alone is never reported as delivery-ready.
  VerificationState get state {
    final g = gate;
    if (g != null) return g.state;
    final t = targeted;
    if (t != null) return t.state;
    return VerificationState.notExecuted;
  }

  /// Honest one-line summary distinguishing targeted from gate.
  String get summary {
    final t = targeted;
    final g = gate;
    if (g != null) {
      return 'full-suite gate: ${g.state.name} (exit=${g.exitCode})'
          '${t == null ? '' : '; targeted first: ${t.state.name}'}';
    }
    if (t != null) {
      return 'targeted: ${t.state.name} (exit=${t.exitCode}); '
          'full-suite gate not run yet';
    }
    return 'nothing run: ${plan.summary}';
  }
}

/// Runs the targeted command (when one exists) through the sandbox
/// [executor], then — only when [runFinalGate] is set and targeted
/// did not fail — the full-suite gate. A targeted failure stops the
/// run: the gate would only repeat the same failure slower. Every
/// command is re-validated against the allowlist before execution;
/// the executor enforces it again downstream.
Future<TargetedRunReport> runTargetedTests({
  required SandboxExecutor executor,
  required TargetedTestPlan plan,
  bool runFinalGate = false,
  CancellationToken? token,
  Duration? timeout,
}) async {
  ExecResult? targeted;
  final command = plan.targetedCommand;
  if (command != null) {
    targeted = await executor.run(command, token: token, timeout: timeout);
    if (targeted.state != VerificationState.approved) {
      return TargetedRunReport(plan: plan, targeted: targeted, gate: null);
    }
  }
  ExecResult? gate;
  if (runFinalGate || plan.requiresFullSuite) {
    if (parseAllowedCommand(fullSuiteCommand) != null) {
      gate = await executor.run(
        fullSuiteCommand,
        token: token,
        timeout: timeout,
      );
    }
  }
  return TargetedRunReport(plan: plan, targeted: targeted, gate: gate);
}
