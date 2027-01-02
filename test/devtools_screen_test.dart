import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvinho/app_controller.dart';
import 'package:jarvinho/core/storage/settings_store.dart';
import 'package:jarvinho/features/devtools/devtools_screen.dart';
import 'package:jarvinho/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('dev tools screen offers analyses, runs nothing on open', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'locale': 'en'});
    final app = AppController(
      SettingsStore(await SharedPreferences.getInstance()),
    );
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: DevToolsScreen(app: app),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Smart Git'), findsOneWidget);
    expect(find.text('Targeted tests'), findsOneWidget);
    expect(find.text('Dependencies'), findsOneWidget);
    expect(find.text('Architecture'), findsOneWidget);
    expect(find.text('Documentation'), findsOneWidget);
    // No workspace entered: tapping asks for it instead of running.
    await tester.tap(find.text('Smart Git'));
    await tester.pumpAndSettle();
    expect(find.text('Enter the workspace folder first.'), findsOneWidget);
  });
}
