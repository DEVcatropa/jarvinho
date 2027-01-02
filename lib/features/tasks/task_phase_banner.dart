import 'package:material_ui/material_ui.dart';

import 'task_ui_state.dart';

/// Honest task-state banner (backlog #43), shared by the supervised
/// task screen and the robot-team screen so both speak the same
/// [TaskUiPhase] language. A progress spinner appears only while work
/// is actually happening; waiting for authorization is shown as
/// waiting (not as progress), and only a verified completion gets a
/// check — an unverified finish gets a warning, never a check.
class TaskPhaseBanner extends StatelessWidget {
  const TaskPhaseBanner({super.key, required this.phase, this.detail});
  final TaskUiPhase phase;

  /// Optional extra line, e.g. the cost report summary or evidence.
  final String? detail;

  IconData get _icon => switch (phase) {
    TaskUiPhase.idle => Icons.smart_toy_outlined,
    TaskUiPhase.planning => Icons.account_tree_outlined,
    TaskUiPhase.awaitingAuthorization => Icons.hourglass_top_outlined,
    TaskUiPhase.executing => Icons.precision_manufacturing_outlined,
    TaskUiPhase.verifying => Icons.fact_check_outlined,
    TaskUiPhase.correcting => Icons.build_outlined,
    TaskUiPhase.completed => Icons.verified_outlined,
    TaskUiPhase.completedUnverified => Icons.warning_amber_outlined,
    TaskUiPhase.failed => Icons.error_outline,
    TaskUiPhase.cancelled => Icons.cancel_outlined,
    TaskUiPhase.inconclusive => Icons.help_outline,
    TaskUiPhase.notExecuted => Icons.block_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final pt = Localizations.localeOf(context).languageCode == 'pt';
    final label = phase.label(pt: pt);
    final scheme = Theme.of(context).colorScheme;
    final color = switch (phase) {
      TaskUiPhase.completed => scheme.primary,
      TaskUiPhase.completedUnverified || TaskUiPhase.failed => scheme.error,
      TaskUiPhase.awaitingAuthorization => scheme.tertiary,
      _ => scheme.onSurfaceVariant,
    };
    return Semantics(
      liveRegion: true,
      label: label,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(_icon, color: color),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      label,
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              if (phase.isActive) ...[
                const SizedBox(height: 8),
                const LinearProgressIndicator(),
              ],
              if (detail != null && detail!.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(detail!),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
