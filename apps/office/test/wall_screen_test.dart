// The Wall screen on made-up rows: the controls staff need in a hurry stay on screen when the connection breaks.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:office/wall_screen.dart';

import 'support/fake_db.dart';

void main() {
  final failing = <String>{};
  setUpAll(() => startFakeDb(failing: failing, pictures: false));
  setUp(failing.clear);

  Future<void> open(WidgetTester tester, Key key) async {
    tester.view.physicalSize = const Size(1200, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: WallScreen(key: key))));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
  }

  testWidgets('the wall shows its state and its controls', (tester) async {
    await open(tester, const ValueKey('ok'));
    expect(find.text('Blackout on: turn off'), findsOneWidget);
    expect(find.text('Stop'), findsOneWidget);
    expect(find.text('Emergency message…'), findsOneWidget);
    expect(find.textContaining('Could not'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a failed refresh keeps Blackout and Stop on screen', (tester) async {
    await open(tester, const ValueKey('refresh'));
    failing.addAll(['wall_state', 'wall_status', 'wall_slides']);
    await tester.pump(const Duration(seconds: 11));
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('Could not refresh'), findsOneWidget);
    expect(find.text('Blackout on: turn off'), findsOneWidget);
    expect(find.text('Stop'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a wall that never loaded says so in words', (tester) async {
    failing.addAll(['wall_state', 'wall_status', 'wall_slides', 'tv_media']);
    await open(tester, const ValueKey('never'));
    expect(find.textContaining('Could not load'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
