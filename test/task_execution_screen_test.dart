import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvinho/app_controller.dart';
import 'package:jarvinho/core/storage/settings_store.dart';
import 'package:jarvinho/features/tasks/task_execution_screen.dart';
import 'package:jarvinho/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('write/execute unchecked, auto-rollback on, cancel disabled', (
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
        home: TaskExecutionScreen(app: app),
      ),
    );
    await tester.pumpAndSettle();
    final boxes = tester
        .widgetList<CheckboxListTile>(find.byType(CheckboxListTile))
        .toList();
    expect(boxes, hasLength(3));
    // Write and execute start unchecked; auto-rollback (item 30)
    // starts on because it only restores the approved patch's
    // snapshot and never overwrites later user changes.
    expect(boxes[0].value, isFalse);
    expect(boxes[1].value, isFalse);
    expect(boxes[2].value, isTrue);
    expect(find.text('Allow running allowlisted commands'), findsOneWidget);
    final cancel = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'Cancel'),
    );
    expect(cancel.onPressed, isNull);
  });
}
