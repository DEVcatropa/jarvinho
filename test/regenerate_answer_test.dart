import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jarvinho/app_controller.dart';
import 'package:jarvinho/core/storage/settings_store.dart';
import 'package:jarvinho/features/chat/chat_screen.dart';
import 'package:jarvinho/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Each entry is one provider reply; null makes that request fail.
Future<List<List<Map<String, dynamic>>>> openChat(WidgetTester tester, List<String?> replies) async {
  SharedPreferences.setMockInitialValues({'provider': 'compatible'});
  FlutterSecureStorage.setMockInitialValues({});
  final requests = <List<Map<String, dynamic>>>[];
  final queue = replies.iterator;
  final app = AppController(
    SettingsStore(await SharedPreferences.getInstance()),
    inner: MockClient((request) async {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      requests.add((body['messages'] as List).cast<Map<String, dynamic>>());
      expect(queue.moveNext(), isTrue);
      if (queue.current == null) return http.Response('{}', 503);
      return http.Response.bytes(
        utf8.encode(
          jsonEncode({
            'choices': [
              {
                'message': {'content': queue.current},
              },
            ],
          }),
        ),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }),
  );
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: ChatScreen(app: app),
    ),
  );
  return requests;
}

Future<void> send(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tester.tap(find.byTooltip('Send'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('regenerate re-asks the last question and replaces only its answer', (tester) async {
    final requests = await openChat(tester, ['First answer', 'Second answer', 'Regenerated answer']);
    await send(tester, 'One');
    expect(find.byTooltip('Regenerate answer'), findsOneWidget);
    await send(tester, 'Two');
    // Only the newest assistant message can be regenerated; both keep copy.
    expect(find.byTooltip('Regenerate answer'), findsOneWidget);
    expect(find.byTooltip('Copy answer'), findsNWidgets(2));
    await tester.tap(find.byTooltip('Regenerate answer'));
    await tester.pumpAndSettle();
    expect(find.text('Regenerated answer'), findsOneWidget);
    expect(find.text('Second answer'), findsNothing);
    expect(find.text('First answer'), findsOneWidget);
    expect(find.text('One'), findsOneWidget);
    expect(find.text('Two'), findsOneWidget);
    // The re-ask sends the history up to the last question, without the
    // replaced answer and without duplicating the question.
    final resent = requests.last.where((m) => m['role'] != 'system').toList();
    expect(resent, [
      {'role': 'user', 'content': 'One'},
      {'role': 'assistant', 'content': 'First answer'},
      {'role': 'user', 'content': 'Two'},
    ]);
    // The regenerated answer can itself be regenerated.
    expect(find.byTooltip('Regenerate answer'), findsOneWidget);
  });

  testWidgets('a failed regeneration replaces the answer with the error and offers no retry button', (tester) async {
    await openChat(tester, ['First answer', null]);
    await send(tester, 'One');
    await tester.tap(find.byTooltip('Regenerate answer'));
    await tester.pumpAndSettle();
    expect(find.text('First answer'), findsNothing);
    expect(find.textContaining('503'), findsOneWidget);
    expect(find.byTooltip('Regenerate answer'), findsNothing);
    expect(find.byTooltip('Copy answer'), findsNothing);
  });
}
