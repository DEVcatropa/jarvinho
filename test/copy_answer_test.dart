import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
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

const first = 'First answer\n  line two: こんにちは 👋';
const second = 'Second answer';

Future<void> openChat(WidgetTester tester, {bool providerError = false}) async {
  SharedPreferences.setMockInitialValues({'provider': 'compatible'});
  FlutterSecureStorage.setMockInitialValues({});
  final replies = [first, second].iterator;
  final app = AppController(
    SettingsStore(await SharedPreferences.getInstance()),
    inner: MockClient((_) async {
      if (providerError) return http.Response('{}', 503);
      expect(replies.moveNext(), isTrue);
      return http.Response.bytes(
        utf8.encode(
          jsonEncode({
            'choices': [
              {
                'message': {'content': replies.current},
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
}

Future<void> send(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tester.tap(find.byTooltip('Send'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('copies the selected assistant reply verbatim and briefly confirms it', (tester) async {
    final writes = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') writes.add(call.arguments['text'] as String);
      return null;
    });
    await openChat(tester);
    await send(tester, 'One');
    await send(tester, 'Two');
    final buttons = find.byTooltip('Copy answer');
    expect(buttons, findsNWidgets(2)); // Two answers, not the two user messages.
    expect(tester.getSemantics(buttons.first).tooltip, 'Copy answer');
    expect(writes, isEmpty);
    await tester.tap(buttons.first);
    await tester.pumpAndSettle();
    expect(writes, [first]);
    expect(find.text('Copied'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Copied'), findsNothing);
    await tester.tap(buttons.last);
    await tester.pumpAndSettle();
    expect(writes, [first, second]);
  });

  testWidgets('user messages and provider errors have no copy answer action', (tester) async {
    await openChat(tester, providerError: true);
    await send(tester, 'Try it');
    expect(find.text('Try it'), findsOneWidget);
    expect(find.textContaining('503'), findsOneWidget);
    expect(find.byTooltip('Copy answer'), findsNothing);
  });

  testWidgets('a late clipboard failure does not replace a newer confirmation', (tester) async {
    final pending = Completer<void>();
    var writes = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData' && ++writes == 1) {
        await pending.future;
        throw PlatformException(code: 'denied');
      }
      return null;
    });
    await openChat(tester);
    await send(tester, 'One');
    await send(tester, 'Two');
    final buttons = find.byTooltip('Copy answer');
    await tester.tap(buttons.first);
    await tester.pump();
    expect(find.text('Copied'), findsNothing);
    await tester.tap(buttons.last);
    await tester.pumpAndSettle();
    expect(find.text('Copied'), findsOneWidget);
    pending.complete();
    await tester.pumpAndSettle();
    expect(find.text('Could not copy answer'), findsNothing);
    expect(find.text('Copied'), findsOneWidget);
  });

  testWidgets('a denied clipboard write never reports success', (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') throw PlatformException(code: 'denied');
      return null;
    });
    await openChat(tester);
    await send(tester, 'One');
    await tester.tap(find.byTooltip('Copy answer'));
    await tester.pumpAndSettle();
    expect(find.text('Could not copy answer'), findsOneWidget);
    expect(find.text('Copied'), findsNothing);
  });
}
