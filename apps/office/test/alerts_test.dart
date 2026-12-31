import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:office/alerts.dart';
import 'package:office/main.dart';

import 'support/fake_db.dart';
import 'support/screens.dart';

void main() {
  final failing = <String>{};
  setUpAll(() => startFakeDb(failing: failing, pictures: false, extra: {
    'alerts': [
      {'key': 'wall:screens', 'area': 'wall', 'level': 'warning', 'title': 'Wall screens are off', 'detail': 'B3', 'n': 1},
      {'key': 'ideas:new', 'area': 'requests', 'level': 'info', 'title': 'New ideas to read', 'n': 2},
    ],
  }));
  tearDown(failing.clear);

  bool onTab(WidgetTester tester, String tab) {
    final nav = tester.widget<NavigationRail>(find.byType(NavigationRail));
    return nav.selectedIndex == ['Bookings', 'Storage', 'Ideas', 'Screens', 'More'].indexOf(tab);
  }

  testWidgets('More shows how many faults there are, and a tapped one opens its page', (tester) async {
    await openScreen(tester, MaterialApp(home: OfficeHome(refs: fakeRefs())), ['More']);
    expect(find.descendant(of: find.byType(Badge), matching: find.text('1')), findsWidgets);
    await openScreen(tester, MaterialApp(key: UniqueKey(), home: OfficeHome(refs: fakeRefs())), ['More', 'Alerts', 'Wall screens are off']);
    expect(find.byType(AlertsPage), findsNothing);
    expect(onTab(tester, 'Screens'), true);
    expect(DefaultTabController.of(tester.element(find.byType(TabBar))).index, 1, reason: 'on the Video wall');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('office/?open= starts on the page of the alert', (tester) async {
    for (final (area, tab) in [('storage', 'Storage'), ('tv', 'Screens'), ('requests', 'Bookings'), ('nonsense', 'Bookings')]) {
      await openScreen(tester, MaterialApp(key: UniqueKey(), home: OfficeHome(refs: fakeRefs(), open: area)), const []);
      expect(onTab(tester, tab), true, reason: area);
    }
    await openScreen(tester, MaterialApp(key: UniqueKey(), home: OfficeHome(refs: fakeRefs(), open: 'node')), const []);
    expect(find.byType(AlertsPage), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a failed check says so instead of "nothing is wrong"', (tester) async {
    failing.add('alerts');
    await openScreen(tester, const MaterialApp(home: AlertsPage()), const []);
    expect(find.textContaining('Could not load'), findsOneWidget);
    expect(find.text('Nothing is wrong.'), findsNothing);
  });
}
