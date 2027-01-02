import 'dart:ui' show Tristate;

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvinho/app_controller.dart';
import 'package:jarvinho/core/storage/settings_store.dart';
import 'package:jarvinho/features/chat/chat_screen.dart';
import 'package:jarvinho/features/github/github_screen.dart';
import 'package:jarvinho/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _wrap(Widget child) => MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: child,
    );

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  testWidgets('chat screen icon buttons expose localized labels and toggle state', (tester) async {
    final handle = tester.ensureSemantics();
    final prefs = await SharedPreferences.getInstance();
    final app = AppController(SettingsStore(prefs));

    await tester.pumpWidget(_wrap(ChatScreen(app: app)));
    await tester.pumpAndSettle();

    // Verify speak replies toggle exposes both label and toggled state.
    final speakFinder = find.byTooltip('Read replies aloud');
    expect(speakFinder, findsOneWidget);
    final speakSemanticsOn = tester.getSemantics(speakFinder);
    expect(speakSemanticsOn.label, contains('Read replies aloud'));
    expect(speakSemanticsOn.flagsCollection.isToggled, Tristate.isTrue);

    await tester.tap(speakFinder);
    await tester.pumpAndSettle();

    final speakSemanticsOff = tester.getSemantics(speakFinder);
    expect(speakSemanticsOff.flagsCollection.isToggled, Tristate.isFalse);

    // Verify microphone and send buttons expose localized labels.
    expect(find.byTooltip('Speak'), findsOneWidget);
    expect(tester.getSemantics(find.byTooltip('Speak')).tooltip, 'Speak');

    expect(find.byTooltip('Send'), findsOneWidget);
    expect(tester.getSemantics(find.byTooltip('Send')).tooltip, 'Send');

    handle.dispose();
  });

  testWidgets('security check needs permission and a public address', (tester) async {
    final app = AppController(SettingsStore(await SharedPreferences.getInstance()));
    await tester.pumpWidget(_wrap(ChatScreen(app: app)));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Security check'));
    await tester.pumpAndSettle();

    final start = find.widgetWithText(FilledButton, 'Start');
    expect(tester.widget<FilledButton>(start).onPressed, isNull);
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(find.textContaining('Type a public website address'), findsOneWidget);

    await tester.tap(find.text('Computer'));
    await tester.pumpAndSettle();
    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(find.textContaining('Security check: Computer.'), findsOneWidget);
  });

  testWidgets('github screen refresh button exposes localized label', (tester) async {
    final handle = tester.ensureSemantics();
    final prefs = await SharedPreferences.getInstance();
    final app = AppController(SettingsStore(prefs));

    await tester.pumpWidget(_wrap(GithubScreen(app: app)));
    await tester.pumpAndSettle();

    final refreshFinder = find.byTooltip('Refresh');
    expect(refreshFinder, findsOneWidget);
    expect(tester.getSemantics(refreshFinder).tooltip, 'Refresh');

    handle.dispose();
  });
}
