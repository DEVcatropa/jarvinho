import 'package:material_ui/material_ui.dart';

import 'task_state.dart';

/// Honest task-state banner (backlog #43). A progress spinner appears
/// only while work is actually happening; waiting for authorization is
/// shown as waiting (not as progress), and only a verified completion
/// gets a check — an unverified finish gets a warning, never a check.
class TaskPhaseBanner extends StatelessWidget {
  const TaskPhaseBanner({super.key, required this.phase, this.detail});
  final TaskPhase phase;

  /// Optional extra line, e.g. the cost report summary.
  final String? detail;

  IconData get _icon => switch (phase) {
    TaskPhase.idle => Icons.smart_toy_outlined,
    TaskPhase.planning => Icons.account_tree_outlined,
    TaskPhase.awaitingAuthorization => Icons.hourglass_top_outlined,
    TaskPhase.executing => Icons.precision_manufacturing_outlined,
    TaskPhase.verifying => Icons.fact_check_outlined,
    TaskPhase.correcting => Icons.build_outlined,
    TaskPhase.completedVerified => Icons.verified_outlined,
    TaskPhase.completedUnverified => Icons.warning_amber_outlined,
    TaskPhase.failed => Icons.error_outline,
    TaskPhase.cancelled => Icons.cancel_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final pt = Localizations.localeOf(context).languageCode == 'pt';
    final label = phase.label(pt: pt);
    final scheme = Theme.of(context).colorScheme;
    final color = switch (phase) {
      TaskPhase.completedVerified => scheme.primary,
      TaskPhase.completedUnverified => scheme.error,
      TaskPhase.failed => scheme.error,
      TaskPhase.awaitingAuthorization => scheme.tertiary,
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
