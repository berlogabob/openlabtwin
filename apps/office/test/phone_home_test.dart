// The phone app's screen: alerts first, a failed check never reads as "all fine", taps open the right part of the office.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:office/logic.dart';
import 'package:office/phone_home.dart';
import 'package:office/phone_watch.dart';
import 'package:office/ui.dart';

import 'support/fake_db.dart';

const _numbers = (waiting: 3, today: 2, onLoan: 14, late: 1);

Widget _phone({Future<List<Alert>> Function()? alerts, Future<LabNumbers> Function()? numbers, bool watching = true, List<Uri>? opened}) => MaterialApp(
      theme: officeTheme(Brightness.light),
      home: PhoneHome(
        alerts: alerts ?? () async => [],
        numbers: numbers ?? () async => _numbers,
        watch: () async => watching,
        checkedAt: () async => DateTime.now(),
        open: (link) async {
          opened?.add(link);
          return true;
        },
      ),
    );

void main() {
  test('waiting requests and the sessions of today are counted, repeats included', () {
    Activity at(DateTime start, String status, {DateTime? until}) =>
        Activity(start: start, end: start.add(const Duration(hours: 2)), title: 'x', kind: 'class', status: status, placeIds: [1], repeatUntil: until);
    final now = DateTime(2030, 1, 15, 9);
    final n = bookingNumbers([
      at(DateTime(2030, 1, 8, 10), 'approved', until: DateTime(2030, 1, 29)), // a week ago, repeats today
      at(DateTime(2030, 1, 15, 14), 'approved'),
      at(DateTime(2030, 1, 16, 14), 'approved'),
      at(DateTime(2030, 1, 15, 14), 'requested'),
      at(DateTime(2030, 1, 15, 14), 'cancelled'),
    ], now);
    expect(n, (waiting: 1, today: 2));
  });

  test('a check is dated in words', () {
    final now = DateTime(2030, 1, 15, 9);
    expect(agoWords(now, now), 'just now');
    expect(agoWords(DateTime(2030, 1, 15, 8, 48), now), '12 min ago');
    expect(agoWords(DateTime(2030, 1, 14, 9), now), 'Mon 14 Jan 09:00');
  });

  testWidgets('no alerts says so', (tester) async {
    await tester.pumpWidget(_phone());
    await tester.pumpAndSettle();
    expect(find.text('Nothing needs you now'), findsOneWidget);
    expect(find.text('Late returns'), findsOneWidget);
    expect(find.text('Notifications are off'), findsNothing);
  });

  testWidgets('a failed check is not "nothing", and keeps the last answer', (tester) async {
    var fail = false;
    await tester.pumpWidget(_phone(alerts: () async => fail ? throw CheckFailed('no connection') : await fakePhone().alerts()));
    await tester.pumpAndSettle();
    fail = true;
    await tester.fling(find.text('Needs attention'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(find.text('no connection'), findsOneWidget);
    expect(find.text('Wall screens are off'), findsOneWidget);
    expect(find.text('Nothing needs you now'), findsNothing);
  });

  testWidgets('someone who stopped being staff sees no old alerts and no zeros', (tester) async {
    var staff = true;
    await tester.pumpWidget(_phone(alerts: () async => staff ? await fakePhone().alerts() : throw CheckFailed('This account is not lab staff.', notStaff: true)));
    await tester.pumpAndSettle();
    staff = false;
    await tester.fling(find.text('Needs attention'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(find.text('This account is not lab staff.'), findsOneWidget);
    expect(find.text('Wall screens are off'), findsNothing);
    expect(find.text('–'), findsNWidgets(4));
  });

  testWidgets('numbers that did not load are dashes, not zeros', (tester) async {
    await tester.pumpWidget(_phone(numbers: () async => throw Exception('x')));
    await tester.pumpAndSettle();
    expect(find.text('–'), findsNWidgets(4));
    expect(find.text('0'), findsNothing);
  });

  testWidgets('an alert and a number open their part of the office', (tester) async {
    final opened = <Uri>[];
    await tester.pumpWidget(_phone(alerts: fakePhone().alerts, opened: opened));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wall screens are off'));
    await tester.tap(find.text('Items on loan'));
    await tester.tap(find.text('Open the full office'));
    await tester.pumpAndSettle();
    expect([for (final u in opened) u.queryParameters['open']], ['wall', 'storage', null]);
  });

  testWidgets('notifications that are off are offered', (tester) async {
    await tester.pumpWidget(_phone(watching: false));
    await tester.pumpAndSettle();
    expect(find.text('Notifications are off'), findsOneWidget);
    expect(find.text('Turn on'), findsOneWidget);
  });
}
