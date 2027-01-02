import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvinho/app_controller.dart';
import 'package:jarvinho/core/storage/settings_store.dart';
import 'package:jarvinho/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('beginner mode is plain by default and round-trips', () async {
    SharedPreferences.setMockInitialValues({});
    final store = SettingsStore(await SharedPreferences.getInstance());
    expect(store.load().beginnerMode, isTrue);
    expect(store.load().seenWelcome, isFalse);
    await store.save(const AppSettings(beginnerMode: false, seenWelcome: true));
    final reopened = SettingsStore(await SharedPreferences.getInstance());
    expect(reopened.load().beginnerMode, isFalse);
    expect(reopened.load().seenWelcome, isTrue);
  });

  testWidgets('first run shows the welcome guide, then the tabs', (tester) async {
    SharedPreferences.setMockInitialValues({'locale': 'en'});
    FlutterSecureStorage.setMockInitialValues({});
    final app = AppController(SettingsStore(await SharedPreferences.getInstance()));
    await tester.pumpWidget(JarvinhoApp(app: app));
    await tester.pumpAndSettle();
    expect(find.text('Welcome to Jarvinho'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Start using Jarvinho'), 200);
    await tester.ensureVisible(find.text('Start using Jarvinho'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start using Jarvinho'));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);
    expect(app.settings.seenWelcome, isTrue);
  });
}
