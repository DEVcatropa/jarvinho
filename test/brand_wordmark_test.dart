import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:jarvinho/core/brand/jarvinho_wordmark.dart';

void main() {
  testWidgets('wordmark renders lettering with semantics', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: JarvinhoWordmark(height: 38))),
      ),
    );
    expect(find.text('jarvinho'), findsOneWidget);
    expect(find.bySemanticsLabel('Jarvinho'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
