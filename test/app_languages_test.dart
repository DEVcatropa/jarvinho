import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvinho/app_controller.dart';
import 'package:jarvinho/core/l10n/language_pack.dart';
import 'package:jarvinho/core/storage/settings_store.dart';
import 'package:jarvinho/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const settingsLabel = {
    'en': 'Settings',
    'pt_BR': 'Configurações',
    'es': 'Ajustes',
    'fr': 'Réglages',
    'ja': '設定',
    'zh': '设置',
  };

  for (final e in settingsLabel.entries) {
    testWidgets('app renders in ${e.key}', (tester) async {
      SharedPreferences.setMockInitialValues({'locale': e.key, 'seenWelcome': true});
      FlutterSecureStorage.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final app = AppController(SettingsStore(prefs));
      await tester.pumpWidget(JarvinhoApp(app: app));
      await tester.pumpAndSettle();
      expect(find.text(e.value), findsOneWidget);
      expect(app.languageName(tester.element(find.text(e.value))), bundledLanguageNames[e.key]);
    });
  }

  testWidgets('a downloaded pack is used, with English fallback', (tester) async {
    SharedPreferences.setMockInitialValues({'seenWelcome': true});
    FlutterSecureStorage.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final app = AppController(SettingsStore(prefs));
    await app.setLocale(
      'de',
      withPack: const LanguagePack('de', 'Deutsch', {'navSettings': 'Einstellungen'}),
    );
    await tester.pumpWidget(JarvinhoApp(app: app));
    await tester.pumpAndSettle();
    expect(find.text('Einstellungen'), findsOneWidget);
    expect(find.text('Chat'), findsWidgets); // not translated -> English
  });
}
