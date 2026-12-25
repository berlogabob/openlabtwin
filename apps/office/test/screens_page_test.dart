// Screens: the TV and the video wall under one tab.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:office/main.dart';

import 'support/fake_db.dart';

void main() {
  setUpAll(() => startFakeDb(pictures: false));

  testWidgets('the TV first, the wall one tap away', (tester) async {
    tester.view.physicalSize = const Size(1200, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: ScreensPage()));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Add page'), findsOneWidget);
    expect(find.text('Add entry'), findsNothing); // the wall is not built, so it asks nothing
    await tester.tap(find.widgetWithText(Tab, 'Video wall'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.text('Add entry'), findsOneWidget);
    expect(find.text('Blackout on: turn off'), findsOneWidget);
    expect(find.text('Add page'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a mistake in a TV page keeps the form open with what was typed', (tester) async {
    tester.view.physicalSize = const Size(1200, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: ScreensPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open lab on Fridays'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Text'), 'Come in');
    await tester.enterText(find.widgetWithText(TextField, 'Seconds on screen'), '0');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.text('Come in'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Seconds on screen'), '15');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Edit page'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
