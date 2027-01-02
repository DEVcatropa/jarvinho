import 'task_runner.dart';

/// A workspace that can also delete a file it created, needed to roll
/// back a patch that created a new file. Deletion stays confined and
/// symlink-refusing in implementations, like writes.
abstract class DeletableWorkspace implements TaskWorkspace {
  /// Deletes [path]; false when refused or unsupported.
  Future<bool> deleteFile(String path);
}

/// Pre-patch snapshot of one file (backlog #30). [before] is null when
/// the file did not exist before our patch; [after] is exactly what
/// our patch wrote. Rollback only touches a file whose current
/// content is still exactly [after] — anything else means the user
/// (or someone else) changed it after us, and their change wins.
class FileSnapshot {
  /// Creates a snapshot for [path].
  const FileSnapshot(this.path, {required this.before, required this.after});

  /// Workspace-relative path.
  final String path;

  /// Content before our patch, or null if the file did not exist.
  final String? before;

  /// Content our patch wrote.
  final String after;

  /// Snapshot from an applied [FilePatch]; an empty [FilePatch.before]
  /// is treated as "existed empty" unless [existedBefore] says no.
  factory FileSnapshot.ofPatch(FilePatch patch, {bool existedBefore = true}) =>
      FileSnapshot(
        patch.path,
        before: existedBefore ? patch.before : null,
        after: patch.after,
      );
}

/// What rollback did with one file.
enum RollbackOutcome {
  /// Restored to the pre-patch content (or deleted if we created it).
  restored,

  /// Already back at the pre-patch content; nothing to do.
  alreadyRestored,

  /// Current content differs from both before and after: a change
  /// that is not ours (pre-existing or made after us). Untouched.
  skippedForeignChange,

  /// Restoration was needed but the workspace refused/failed.
  failed,
}

/// Result of rolling back one [FileSnapshot].
class RollbackEntry {
  /// Creates a rollback entry.
  const RollbackEntry(this.path, this.outcome, this.detail);

  /// Workspace-relative path.
  final String path;

  /// What happened.
  final RollbackOutcome outcome;

  /// Evidence: hashes involved, never file content.
  final String detail;
}

/// Outcome of a whole selective rollback.
class RollbackReport {
  /// Creates a rollback report.
  const RollbackReport(this.entries);

  /// One entry per snapshot, in rollback (reverse) order.
  final List<RollbackEntry> entries;

  /// True when every file is back to its pre-patch state or was
  /// deliberately left alone because it carries a foreign change.
  bool get clean => entries.every((e) => e.outcome != RollbackOutcome.failed);

  /// Paths left untouched because they carry a change that is not ours.
  List<String> get skippedForeign => [
    for (final e in entries)
      if (e.outcome == RollbackOutcome.skippedForeignChange) e.path,
  ];

  /// One-line evidence summary for reports/audit.
  String get summary =>
      'rollback: ${entries.map((e) => '${e.path}=${e.outcome.name}').join(', ')}';
}

/// Selective rollback (backlog #30): restores [snapshots] in reverse
/// order, but only files still holding exactly the content our patch
/// wrote. A file the user had already changed before the patch is
/// never in a snapshot with foreign content — the patch flow refuses
/// a changed base — and a file changed after our patch is skipped,
/// never overwritten. Verification re-reads after restoring.
Future<RollbackReport> rollbackSnapshots(
  TaskWorkspace workspace,
  List<FileSnapshot> snapshots,
) async {
  final entries = <RollbackEntry>[];
  for (final snap in snapshots.reversed) {
    if (!isSafeRelativePath(snap.path)) {
      entries.add(
        RollbackEntry(snap.path, RollbackOutcome.failed, 'unsafe path'),
      );
      continue;
    }
    final current = await workspace.readFile(snap.path);
    if (current == snap.before) {
      entries.add(
        RollbackEntry(
          snap.path,
          RollbackOutcome.alreadyRestored,
          'already at pre-patch state',
        ),
      );
      continue;
    }
    if (current != snap.after) {
      entries.add(
        RollbackEntry(
          snap.path,
          RollbackOutcome.skippedForeignChange,
          'current hash=${current == null ? 'absent' : contentHash(current)} '
          'is neither our patch (${contentHash(snap.after)}) nor the '
          'original; left untouched',
        ),
      );
      continue;
    }
    final bool ok;
    if (snap.before == null) {
      ok = workspace is DeletableWorkspace
          ? await workspace.deleteFile(snap.path)
          : false;
    } else {
      ok = await workspace.writeFile(snap.path, snap.before!);
    }
    final verify = await workspace.readFile(snap.path);
    entries.add(
      RollbackEntry(
        snap.path,
        ok && verify == snap.before
            ? RollbackOutcome.restored
            : RollbackOutcome.failed,
        ok && verify == snap.before
            ? 'restored and verified by re-read'
            : 'restore not verified (write ok=$ok)',
      ),
    );
  }
  return RollbackReport(entries);
}
