import 'package:material_ui/material_ui.dart';
import '../../app_controller.dart';
import '../../core/brand/jarvinho_wordmark.dart';
import '../../l10n/app_localizations.dart';
import '../compare/compare_screen.dart';
import '../guide/guide_screen.dart';
import '../orchestrator/orchestrator_screen.dart';
import '../prompts/prompt_library_screen.dart';
import '../setup/provider_setup_screen.dart';
import '../mcp/mcp_screen.dart';
import '../devtools/devtools_screen.dart';
import '../tasks/task_execution_screen.dart';
import '../sentinel/sentinel_screen.dart';

/// Menu window shown when Jarvinho opens: everything it can do, one tap each.
class HomeMenuScreen extends StatelessWidget {
  const HomeMenuScreen({super.key, required this.app, required this.onOpenTab});
  final AppController app;
  final void Function(int tab) onOpenTab;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    void push(Widget screen) => Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    final items = <(IconData, String, VoidCallback)>[
      (Icons.chat_bubble_outline, t.navChat, () => onOpenTab(0)),
      (Icons.bug_report_outlined, t.plainCodeExplain, () => onOpenTab(0)),
      (Icons.hub_outlined, t.navGithub, () => onOpenTab(2)),
      (Icons.compare_arrows, t.compareModels, () => push(CompareScreen(app: app))),
      (Icons.library_books_outlined, t.promptLibrary, () => push(PromptLibraryScreen(app: app))),
      (Icons.record_voice_over_outlined, t.navInterview, () => onOpenTab(1)),
      (Icons.photo_camera_outlined, t.cameraCode, () => onOpenTab(0)),
      (Icons.smart_toy_outlined, t.orchestrator, () => push(OrchestratorScreen(app: app))),
      (Icons.science_outlined, t.navLab, () => onOpenTab(3)),
      (Icons.school_outlined, t.guideTitle, () => push(GuideScreen(app: app))),
      (Icons.auto_awesome, t.setupTitle, () => push(ProviderSetupScreen(app: app))),
      (Icons.extension_outlined, t.mcpTitle, () => push(McpScreen(app: app))),
      (Icons.task_alt_outlined, 'Task execution', () => push(TaskExecutionScreen(app: app))),
      (Icons.shield_outlined, 'Sentinel', () => push(SentinelScreen(app: app))),
      (Icons.handyman_outlined, 'Dev tools', () => push(DevToolsScreen(app: app))),
      (Icons.settings_outlined, t.navSettings, () => onOpenTab(4)),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(t.menuTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Center(child: JarvinhoWordmark(height: 76)),
          const SizedBox(height: 16),
          Text(t.menuSubtitle, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 1.4),
            itemCount: items.length,
            itemBuilder: (_, i) => Card(
              child: InkWell(
                onTap: items[i].$3,
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(items[i].$1, size: 32),
                  const SizedBox(height: 8),
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(items[i].$2, textAlign: TextAlign.center)),
                ]),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Created by A.Catropa',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.outline,
                ),
          ),
        ],
      ),
    );
  }
}
