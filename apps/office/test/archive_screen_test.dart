// The paper archive in the office: collections to look at, and a clear state while the database has no collections yet.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:office/archive_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'support/fake_db.dart';

void main() {
  setUpAll(startFakeDb);

  final sheets = [
    {'id': 1, 'file_name': 'a.jpg', 'status': 'extracted', 'error': null},
    {'id': 2, 'file_name': 'b.jpg', 'status': 'reviewed', 'error': null},
  ];

  testWidgets('collections with their numbers; a collection opens as searchable text', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: ArchiveScreen(
        refs: fakeRefs(),
        sheets: () async => sheets,
        collections: () async => [
          {'collection': 'Loan forms 2019', 'sheets': 38, 'reviewed': 30, 'lines': 112, 'first_on': '2019-03-01', 'last_on': '2023-06-30'},
        ],
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('1 sheet to check'), findsOneWidget);
    expect(find.text('Loan forms 2019'), findsOneWidget);
    expect(find.text('38 sheets, 30 checked · 112 lines · 2019 to 2023'), findsOneWidget);

    await tester.pumpWidget(MaterialApp(
      home: CollectionPage(
        refs: fakeRefs(),
        collection: 'Loan forms 2019',
        loader: () async => [
          {'id': 1, 'item_id': 3, 'item_text': 'camara', 'qty': 2, 'out_on': '2019-03-01', 'course': 'Project Factory', 'person_id': 2},
          {'id': 2, 'item_id': null, 'item_text': 'HDMI cable', 'qty': 1, 'out_on': '2021-05-20', 'course': null, 'person_id': null},
        ],
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('2 lines'), findsOneWidget);
    expect(find.text('2 × Camera'), findsOneWidget);
    expect(find.text('1 Mar 2019 · Project Factory · Ana Prova'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'hdmi 2021');
    await tester.pump();
    expect(find.text('1 of 2 lines'), findsOneWidget);
    expect(find.text('2 × Camera'), findsNothing);
    expect(find.text('1 × HDMI cable'), findsOneWidget);
  });

  testWidgets('a database without the collections says so and keeps the check list', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: ArchiveScreen(
        key: const ValueKey('old'),
        refs: fakeRefs(),
        sheets: () async => sheets,
        collections: () async => throw const PostgrestException(message: 'no view', code: 'PGRST205'),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('1 sheet to check'), findsOneWidget);
    expect(find.textContaining('not switched on yet'), findsOneWidget);
    expect(find.textContaining('Could not load'), findsNothing);
  });
}
