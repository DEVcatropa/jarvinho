import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_controller.dart';
import 'core/storage/settings_store.dart';
import 'features/chat/chat_screen.dart';
import 'features/defense_lab/defense_lab_screen.dart';
import 'features/guide/guide_screen.dart';
import 'features/github/github_screen.dart';
import 'features/home/home_menu_screen.dart';
import 'features/interview/interview_screen.dart';
import 'features/settings/settings_screen.dart';
import 'l10n/app_localizations.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final app = AppController(SettingsStore(prefs));
  await app.init();
  runApp(JarvinhoApp(app: app));
}

class JarvinhoApp extends StatelessWidget {
  const JarvinhoApp({super.key, required this.app});
  final AppController app;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final pack = app.pack;
        return MaterialApp(
          onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
          debugShowCheckedModeBanner: false,
          // Own identity: teal/indigo, nothing borrowed from any film franchise.
          theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
          darkTheme: ThemeData(colorSchemeSeed: Colors.teal, brightness: Brightness.dark, useMaterial3: true),
          locale: app.locale,
          supportedLocales: [
            ...AppLocalizations.supportedLocales,
            if (pack != null) app.locale ?? Locale(pack.locale),
          ],
          localizationsDelegates: [
            JarvinhoLocalizationsDelegate(pack),
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: HomeScreen(app: app),
        );
      },
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.app});
  final AppController app;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;
  bool _menu = true;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    // First run: the welcome/guide comes before the tabs, once.
    if (!widget.app.settings.seenWelcome) {
      return GuideScreen(
        app: widget.app,
        onDone: () => widget.app.saveSettings(
          widget.app.settings.copyWith(seenWelcome: true),
        ),
      );
    }
    if (_menu) {
      return HomeMenuScreen(
        app: widget.app,
        onOpenTab: (tab) => setState(() { _tab = tab; _menu = false; }),
      );
    }
    return Scaffold(
      floatingActionButton: FloatingActionButton(
        tooltip: t.menuTitle,
        onPressed: () => setState(() => _menu = true),
        child: const Icon(Icons.menu),
      ),
      body: IndexedStack(
        index: _tab,
        children: [
          ChatScreen(app: widget.app, onOpenTab: (tab) => setState(() => _tab = tab), onOpenMenu: () => setState(() => _menu = true)),
          InterviewScreen(app: widget.app),
          // Rebuilt when shown so it picks up new repos from Settings.
          _tab == 2 ? GithubScreen(key: UniqueKey(), app: widget.app) : const SizedBox(),
          DefenseLabScreen(app: widget.app),
          SettingsScreen(app: widget.app),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          NavigationDestination(icon: const Icon(Icons.chat_bubble_outline), label: t.navChat),
          NavigationDestination(icon: const Icon(Icons.record_voice_over_outlined), label: t.navInterview),
          NavigationDestination(icon: const Icon(Icons.hub_outlined), label: t.navGithub),
          NavigationDestination(icon: const Icon(Icons.science_outlined), label: t.navLab),
          NavigationDestination(icon: const Icon(Icons.settings_outlined), label: t.navSettings),
        ],
      ),
    );
  }
}
