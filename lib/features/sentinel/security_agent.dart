import '../../core/security.dart';
import 'sentinel.dart';
import 'threat_intel.dart';

/// The single shared [Operation] enum lives in core/security.dart
/// (also used by the task runner and MCP tool loop); re-exported here
/// so Security-agent callers keep one import.
export '../../core/security.dart' show Operation;

/// Wiring between the backlog's **Security** agent and Sentinel.
///
/// Sentinel is not a sixth agent and not a duplicate of Security: it is
/// the specialized supply-chain engine the Security agent runs
/// (docs/BACKLOG_40.md, "Arquitetura dos 5 agentes": Security audits
/// code, dependencies and permissions, read-only, no exploitation).
/// This module stays independent: it depends only on the Sentinel core
/// (`sentinel.dart`, `threat_intel.dart`), the shared core [Operation]
/// enum, and on nothing in MCP, chat or the UI, so the engine can be
/// tested and reused on its own.
///
/// Permissions are per operation (backlog item 2): read, write,
/// delete, execute and network are separate grants — holding one never
/// implies another. The Security agent's engine holds read + network
/// (lockfile inventory, advisory lookup) and never write, delete or
/// execute: Sentinel proposes proven fixes, a human authorizes, and
/// applying happens outside Sentinel. Nothing in external content
/// (lockfiles, advisories, MCP tool results) can grant an operation or
/// supply an authorization; grants only come from the user through
/// app code constructing [OperationPermissions].

/// Immutable per-operation grant set. Granting is an explicit,
/// user-side act: [grant] returns a new set and is only reachable
/// from app code, never from parsed external content.
class OperationPermissions {
  const OperationPermissions(this.granted);
  final Set<Operation> granted;

  static const none = OperationPermissions({});
  static const readOnly = OperationPermissions({Operation.read});

  /// What the Security agent's Sentinel engine holds by default:
  /// inventory/analysis (read) and advisory lookup (network).
  static const securityEngine = OperationPermissions({
    Operation.read,
    Operation.network,
  });

  bool allows(Operation operation) => granted.contains(operation);

  void require(Operation operation) {
    if (!allows(operation)) {
      throw StateError(
        'operation ${operation.name} not permitted '
        '(granted: ${granted.map((o) => o.name).join(', ')})',
      );
    }
  }

  OperationPermissions grant(Operation operation) =>
      OperationPermissions({...granted, operation});

  OperationPermissions revoke(Operation operation) =>
      OperationPermissions({...granted}..remove(operation));
}

/// The Security agent running its Sentinel engine, gated per
/// operation. Every entry point checks its operation first, so a
/// read-only grant cannot be stretched into a network call, and no
/// grant this engine holds can write, delete or execute.
class SecurityAgentEngine {
  const SecurityAgentEngine({
    this.permissions = OperationPermissions.securityEngine,
  });

  final OperationPermissions permissions;

  /// Backlog agent this engine belongs to; Sentinel is its engine,
  /// not a separate agent.
  static const agentName = 'Security';
  static const engineName = 'Sentinel';

  /// Phase 1: parse a lockfile/manifest into an inventory. Read only;
  /// manifest content is untrusted data (sanitized in the parser).
  Inventory inventory(String filename, String text) {
    permissions.require(Operation.read);
    return parseManifest(filename, text);
  }

  /// Phase 2: advisory lookup. Needs network *and* read; a read grant
  /// alone never authorizes leaving the device.
  Future<Map<String, List<Vulnerability>>> lookupIntel(
    Inventory inventory,
    ThreatIntel intel,
  ) {
    permissions.require(Operation.read);
    permissions.require(Operation.network);
    return intel.queryOsv(inventory);
  }

  /// Phase 2 with explicit completeness: unreadable/truncated intel,
  /// unchecked ecosystems and an incomplete inventory all surface as
  /// issues, so an empty result is UNKNOWN, never clean. Verdict
  /// surfaces must use this, not [lookupIntel].
  Future<OsvResult> lookupIntelDetailed(
    Inventory inventory,
    ThreatIntel intel,
  ) async {
    permissions.require(Operation.read);
    permissions.require(Operation.network);
    final result = await intel.queryOsvDetailed(inventory);
    return OsvResult(result.vulns, [...inventory.issues, ...result.issues]);
  }

  /// Phase 3: exploitability-ranked findings. Read only.
  List<Finding> findings(
    Inventory inventory,
    Map<String, List<Vulnerability>> vulnsByComponentKey, {
    String codeText = '',
  }) {
    permissions.require(Operation.read);
    return prioritizeAll(inventory, vulnsByComponentKey, codeText: codeText);
  }

  /// Phase 4: a proven-fix *proposal*. Read only — building a
  /// proposal changes nothing, whatever the advisory text says.
  FixProposal proposal(Finding finding) {
    permissions.require(Operation.read);
    return proposeFix(finding);
  }

  /// A proposal becomes an approved plan only with explicit human
  /// authorization naming it. External content cannot construct the
  /// [Authorization] the user gives here.
  ApprovedFix approve(FixProposal proposal, Authorization authorization) {
    permissions.require(Operation.read);
    return ApprovedFix(proposal, authorization);
  }

  /// Applying an approved fix is write + execute, which the Security
  /// engine does not hold: this always refuses under the default
  /// grants, so application stays with the human / supervised task
  /// runner under its own approval. Kept as an explicit gate so the
  /// boundary is tested, not just documented.
  void requireApplyPermission() {
    permissions.require(Operation.write);
    permissions.require(Operation.execute);
  }
}
