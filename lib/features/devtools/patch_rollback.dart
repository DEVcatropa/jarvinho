import '../tasks/task_runner.dart';

/// Automatic rollback (backlog item 30): snapshot before a patch,
/// selective restore when verification fails.
///
/// The rule that makes this safe: a file is only restored when its
/// current content is exactly what the patch applied. If the user (or
/// another task) changed the file after the patch, rollback refuses
/// to touch it and reports the conflict instead of overwriting their
/// work. Restores are verified by re-reading; nothing is reported as
/// rolled back without that evidence.

/// Outcome of one file's rollback attempt.
enum RollbackOutcome {
  /// Snapshot content restored and verified by re-reading.
  restored,

  /// File already held the snapshot content; nothing written.
  alreadyOriginal,

  /// File changed after the patch was applied (pre-existing or later
  /// user work). Left untouched on purpose.
  conflictUntouched,

  /// The patch created the file and the workspace cannot delete, so
  /// the created file remains. Reported honestly, never as restored.
  createdFileRemains,

  /// Restore was attempted but could not be verified.
  failed,

  /// Path is not a safe workspace-relative path; nothing touched.
  unsafePath,
}

/// Per-file rollback evidence.
class RollbackEntry {
  /// Creates a rollback entry.
  const RollbackEntry(this.path, this.outcome, this.evidence);

  /// Workspace-relative path.
  final String path;

  /// What happened to this file.
  final RollbackOutcome outcome;

  /// Verifiable detail (hashes), never file content.
  final String evidence;
}

/// Result of rolling back a whole snapshot.
class RollbackReport {
  /// Creates a rollback report.
  const RollbackReport(this.entries, this.reason);

  /// Per-file outcomes.
  final List<RollbackEntry> entries;

  /// Why rollback ran (e.g. verification failure), for the audit trail.
  final String reason;

  /// True only when every file is back to its snapshot content,
  /// verified by re-reading.
  bool get fullyRestored => entries.every(
    (e) =>
        e.outcome == RollbackOutcome.restored ||
        e.outcome == RollbackOutcome.alreadyOriginal,
  );

  /// One-line, evidence-based summary.
  String get summary =>
      'rollback ($reason): '
      '${entries.map((e) => '${e.path}=${e.outcome.name}').join(', ')}';
}

/// A workspace that can also delete files. Deletion is a separate,
/// narrower capability than writing: rollback uses it only to remove
/// a file the approved patch itself created, and only while its
/// content is still exactly what the patch wrote.
abstract class DeletableWorkspace extends TaskWorkspace {
  /// Deletes [path] inside the workspace root. Returns false when the
  /// path is unsafe, missing, or deletion is not possible.
  Future<bool> deleteFile(String path);
}

/// Pre-patch snapshot of file contents. A null value means the file
/// did not exist (or was unreadable) when the snapshot was taken.
class PatchSnapshot {
  PatchSnapshot._(this.contents);

  /// Path -> content before the patch (null = absent).
  final Map<String, String?> contents;

  /// Captures the current content of [paths]. Unsafe paths are
  /// recorded as absent and refused later at restore time.
  static Future<PatchSnapshot> capture(
    TaskWorkspace workspace,
    Iterable<String> paths,
  ) async {
    final contents = <String, String?>{};
    for (final path in paths) {
      if (contents.length >= 200) break;
      contents[path] = isSafeRelativePath(path)
          ? await workspace.readFile(path)
          : null;
    }
    return PatchSnapshot._(Map.unmodifiable(contents));
  }

  /// Snapshot built from patches about to be applied: each patch's
  /// `before` is the content the approver saw. Prefer [capture] when
  /// the workspace can be read, so absence is known exactly.
  factory PatchSnapshot.fromPatches(List<FilePatch> patches) => PatchSnapshot._(
    Map.unmodifiable({for (final p in patches) p.path: p.before}),
  );
}

/// Rolls [patches] back to [snapshot] in [workspace], selectively:
/// a file is restored only while it still holds exactly the patched
/// content. Files the user changed in the meantime are left alone.
Future<RollbackReport> rollbackPatches({
  required TaskWorkspace workspace,
  required PatchSnapshot snapshot,
  required List<FilePatch> patches,
  required String reason,
}) async {
  final entries = <RollbackEntry>[];
  for (final patch in patches) {
    entries.add(await _rollbackOne(workspace, snapshot, patch));
  }
  return RollbackReport(entries, reason);
}

Future<RollbackEntry> _rollbackOne(
  TaskWorkspace workspace,
  PatchSnapshot snapshot,
  FilePatch patch,
) async {
  final path = patch.path;
  if (!isSafeRelativePath(path)) {
    return RollbackEntry(path, RollbackOutcome.unsafePath, 'unsafe path');
  }
  final original = snapshot.contents[path] ?? patch.before;
  final wasAbsent =
      snapshot.contents.containsKey(path) && snapshot.contents[path] == null;
  final current = await workspace.readFile(path);
  if (current == original && !wasAbsent) {
    return RollbackEntry(
      path,
      RollbackOutcome.alreadyOriginal,
      'hash=${contentHash(original)} (unchanged)',
    );
  }
  if (wasAbsent && current == null) {
    return RollbackEntry(
      path,
      RollbackOutcome.alreadyOriginal,
      'absent, as before the patch',
    );
  }
  if (current != patch.after) {
    // Someone else's work sits on top of (or instead of) the patch.
    // Respecting pre-existing changes beats completing the rollback.
    return RollbackEntry(
      path,
      RollbackOutcome.conflictUntouched,
      'current hash=${current == null ? 'absent' : contentHash(current)} '
      'is neither snapshot nor patched content; left untouched',
    );
  }
  if (wasAbsent) {
    final ws = workspace;
    if (ws is DeletableWorkspace && await ws.deleteFile(path)) {
      final after = await workspace.readFile(path);
      if (after == null) {
        return RollbackEntry(
          path,
          RollbackOutcome.restored,
          'created file removed; verified absent',
        );
      }
    }
    return RollbackEntry(
      path,
      RollbackOutcome.createdFileRemains,
      'patch created this file and the workspace cannot delete it; '
      'content left as patched (hash=${contentHash(patch.after)})',
    );
  }
  final written = await workspace.writeFile(path, original);
  final verified = written ? await workspace.readFile(path) : null;
  if (verified == original) {
    return RollbackEntry(
      path,
      RollbackOutcome.restored,
      'hash=${contentHash(original)} verified by re-read',
    );
  }
  return RollbackEntry(
    path,
    RollbackOutcome.failed,
    'restore not verified (write=$written, '
    're-read hash=${verified == null ? 'absent' : contentHash(verified)})',
  );
}

/// In-memory workspace with deletion, for tests and proposal flows.
/// Same path confinement as [InMemoryWorkspace].
class InMemoryDeletableWorkspace extends InMemoryWorkspace
    implements DeletableWorkspace {
  /// Creates an in-memory deletable workspace, optionally seeded.
  InMemoryDeletableWorkspace([super.files]);

  @override
  Future<bool> deleteFile(String path) async {
    if (!isSafeRelativePath(path)) return false;
    return files.remove(path) != null;
  }
}
