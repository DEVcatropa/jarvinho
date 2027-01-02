import '../security.dart';

/// Backlog #36 (controlled autonomy): the published matrix of what
/// Jarvinho may conclude alone versus what needs a human, per operation
/// class. A standing grant (the user enabled the operation for this
/// execution) is pre-approval for low-risk classes only; delete and
/// irreversible/external actions always need approval for that call,
/// and nothing runs without a grant. Applied by the MCP tool loop;
/// documented for users in docs/AUTONOMY.md.
enum AutonomyLevel {
  /// May run alone, silently.
  autonomous,

  /// May run alone under the standing grant, but the run is reported.
  notify,

  /// Needs explicit human approval for this specific call.
  approvalRequired,
}

class AutonomyDecision {
  const AutonomyDecision(this.level, this.reason);
  final AutonomyLevel level;
  final String reason;
  bool get canProceedWithoutApproval => level != AutonomyLevel.approvalRequired;
}

/// The matrix, in words, per operation (granted column). Kept next to
/// the code so docs and behavior cannot drift apart silently; a test
/// asserts every operation is present.
const autonomyMatrix = <Operation, String>{
  Operation.read: 'autonomous when granted; approval when not granted',
  Operation.network:
      'runs under grant and is reported (notify); approval when not granted',
  Operation.write:
      'runs under grant and is reported (notify); irreversible writes '
      'need per-call approval',
  Operation.delete: 'always per-call human approval, even when granted',
  Operation.execute:
      'runs under grant and is reported (notify); irreversible or '
      'external execution needs per-call approval',
};

AutonomyDecision decideAutonomy(
  Operation operation, {
  required bool granted,
  bool irreversible = false,
  bool external = false,
}) {
  if (!granted) {
    return AutonomyDecision(
      AutonomyLevel.approvalRequired,
      '${operation.name} was not granted for this execution',
    );
  }
  return switch (operation) {
    Operation.read => const AutonomyDecision(
      AutonomyLevel.autonomous,
      'read under grant',
    ),
    Operation.network => const AutonomyDecision(
      AutonomyLevel.notify,
      'network under grant, reported',
    ),
    Operation.write =>
      irreversible
          ? const AutonomyDecision(
              AutonomyLevel.approvalRequired,
              'irreversible write needs per-call approval',
            )
          : const AutonomyDecision(
              AutonomyLevel.notify,
              'write under grant, reported',
            ),
    Operation.delete => const AutonomyDecision(
      AutonomyLevel.approvalRequired,
      'delete always needs per-call approval',
    ),
    Operation.execute =>
      (irreversible || external)
          ? const AutonomyDecision(
              AutonomyLevel.approvalRequired,
              'irreversible/external execution needs per-call approval',
            )
          : const AutonomyDecision(
              AutonomyLevel.notify,
              'execution under grant, reported',
            ),
  };
}

/// Heuristic flags for a tool call: name/argument-key tokens that
/// smell irreversible (force/drop/purge/clear/replace) or
/// external-facing (send/publish/upload/payment/export). Token-based
/// like the classifier, so `payload` is not `pay` and a destructive
/// verb cannot hide inside a compound name. These flags only ever
/// add approval requirements; they never remove one.
({bool irreversible, bool external}) autonomyFlagsForTool(
  String toolName,
  Map<String, dynamic> args,
) {
  final tokens = <String>{
    ...toolNameTokens(toolName),
    for (final key in args.keys) ...toolNameTokens(key),
  };
  bool has(Set<String> words) => tokens.any(words.contains);
  return (
    irreversible: has(const {
      'force',
      'forced',
      'drop',
      'purge',
      'permanent',
      'permanently',
      'destroy',
      'wipe',
      'truncate',
      'clear',
      'erase',
      'delete',
      'remove',
      'replace',
      'overwrite',
      'reset',
      'restore',
      'format',
      'revoke',
      'uninstall',
      'irreversible',
      'hard',
    }),
    external: has(const {
      'send',
      'publish',
      'upload',
      'post',
      'payment',
      'pay',
      'transfer',
      'email',
      'message',
      'share',
      'invite',
      'notify',
      'webhook',
      'deploy',
      'release',
      'export',
      'report',
    }),
  );
}
