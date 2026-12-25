// The booking form on made-up rows: what it tells staff about the kit and the requester.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:office/bookings.dart';
import 'package:office/logic.dart';

import 'support/fake_db.dart';

void main() {
  setUpAll(() => startFakeDb(extra: {
        'movements': [
          {'id': 1, 'kind': 'issue', 'item_id': 3, 'asset_id': 4, 'qty': 1, 'person_id': 2, 'by_staff': 2, 'at': at(10)},
          {'id': 2, 'kind': 'return', 'item_id': 3, 'asset_id': 4, 'qty': 1, 'person_id': 2, 'by_staff': null, 'at': at(16)},
        ],
        'late_loans': [
          {'activity_id': 9, 'person_id': 2, 'title': 'Take-home kit', 'n_out': 2, 'due': at(12, -3)},
        ],
      }));

  Activity booking({int? requester}) => Activity(
      id: 2, start: DateTime(2030, 1, 8, 10), end: DateTime(2030, 1, 8, 12), title: 'VR class', kind: 'class', status: 'requested', placeIds: [1], requesterId: requester);

  testWidgets('a booking with a kit shows who got what and when', (tester) async {
    await tester.pumpWidget(MaterialApp(home: BookingForm(refs: fakeRefs(), activity: booking())));
    await tester.pumpAndSettle();
    final record = find.text('Hand-over record');
    await tester.scrollUntilVisible(record, 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(record);
    await tester.pumpAndSettle();
    expect(find.textContaining('handed to Ana Prova by Ana Prova: Camera (TAG4)'), findsOneWidget);
    expect(find.textContaining('taken back from Ana Prova: Camera (TAG4)'), findsOneWidget);
  });

  testWidgets('a requester who holds a late kit is flagged to staff', (tester) async {
    await tester.pumpWidget(MaterialApp(home: BookingForm(key: const ValueKey('late'), refs: fakeRefs(), activity: booking(requester: 2))));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.textContaining('Late: Take-home kit'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.textContaining('Late: Take-home kit'), findsOneWidget);
  });

  testWidgets('no requester, no warning', (tester) async {
    await tester.pumpWidget(MaterialApp(home: BookingForm(key: const ValueKey('none'), refs: fakeRefs(), activity: booking())));
    await tester.pumpAndSettle();
    expect(find.textContaining('Late:'), findsNothing);
  });

  testWidgets('an empty title is said once, at the field', (tester) async {
    await tester.pumpWidget(MaterialApp(home: BookingForm(key: const ValueKey('empty'), refs: fakeRefs(), activity: booking()..title = '')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Give the booking a title.'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('Reject asks first', (tester) async {
    final a = booking();
    await tester.pumpWidget(MaterialApp(home: BookingForm(key: const ValueKey('reject'), refs: fakeRefs(), activity: a)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reject'));
    await tester.pumpAndSettle();
    expect(find.text('Reject this booking?'), findsOneWidget);
    await tester.tap(find.text('Keep it'));
    await tester.pumpAndSettle();
    expect(a.status, 'requested');
  });
}
