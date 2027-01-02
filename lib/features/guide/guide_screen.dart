import 'package:material_ui/material_ui.dart';

import '../../app_controller.dart';
import '../../l10n/app_localizations.dart';

/// Beginner guide: shown as the welcome on first run, and any time
/// after from the help button, Settings, or "abre o guia" / "open
/// guide". Plain language throughout: what the app does, each tab and
/// feature, what AI/provider/API key mean, the voice commands, and a
/// small glossary.
class GuideScreen extends StatelessWidget {
  const GuideScreen({super.key, required this.app, this.onDone});

  final AppController app;

  /// Set on first run: finishing the welcome marks it as seen and
  /// reveals the tabs. Null when opened later (normal back button).
  final VoidCallback? onDone;

  Widget _section(BuildContext context, String title, IconData icon, String body) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon),
              const SizedBox(width: 8),
              Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
            ],
          ),
          const SizedBox(height: 8),
          Text(body),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final welcome = onDone != null;
    return Scaffold(
      appBar: AppBar(title: Text(welcome ? t.guideWelcomeTitle : t.guideTitle)),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          if (welcome) ...[
            Text(t.guideWelcomeBody, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
          ],
          _section(context, t.guideWhatTitle, Icons.smart_toy_outlined, t.guideWhatBody),
          _section(context, t.guideTabsTitle, Icons.tab_outlined, t.guideTabsBody),
          _section(context, t.guideFeaturesTitle, Icons.auto_awesome_outlined, t.guideFeaturesBody),
          _section(context, t.guideAiTitle, Icons.key_outlined, t.guideAiBody),
          _section(context, t.guidePlainTitle, Icons.translate_outlined, t.guidePlainBody),
          _section(context, t.guideVoiceTitle, Icons.mic_outlined, t.guideVoiceBody),
          _section(
            context,
            t.guideGlossaryTitle,
            Icons.menu_book_outlined,
            [
              t.guideGlossaryPr,
              t.guideGlossaryBuild,
              t.guideGlossaryCi,
              t.guideGlossaryToken,
              t.guideGlossaryRepo,
            ].join('\n\n'),
          ),
          if (welcome)
            FilledButton.icon(
              onPressed: onDone,
              icon: const Icon(Icons.play_arrow),
              label: Text(t.guideStart),
            ),
        ],
      ),
    );
  }
}
