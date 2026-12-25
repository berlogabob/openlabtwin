import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:office/data.dart';
import 'package:office/scan_screen.dart';
import 'package:office/places.dart';
import 'package:office/storage_tools.dart';

void main() {
  final refs = Refs(
    [
      {'id': 1, 'name': 'Camera shelf', 'code': 'S1'},
    ],
    [
      {'id': 2, 'name': 'Alex'},
    ],
    [],
    [
      {'id': 3, 'name': 'Camera'},
    ],
    [],
    null,
  );

  testWidgets('unknown code offers matching items and places', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: ScanPage(refs: refs, camera: false)),
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Type or scan with a USB scanner'),
      'camera',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(find.text('Not in the catalogue: camera'), findsOneWidget);
    expect(find.text('Camera'), findsOneWidget);
    expect(find.text('S1 · Camera shelf'), findsOneWidget);
    expect(find.textContaining('To add it:'), findsOneWidget);
  });

  testWidgets('asset shows who holds it', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AssetPage(
          refs: refs,
          asset: {'id': 4, 'item_id': 3, 'tag': 'A4'},
          loadPlaces: () async => [
            {'asset_id': 4, 'person_id': 2},
          ],
          loadHistory: () async => [],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Held by Alex'), findsOneWidget);
    expect(find.text('Item: Camera'), findsOneWidget);
  });
  testWidgets('a link with a code nobody knows says so', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: UnknownCodePage(what: 'place', code: 'NOPE')));
    expect(find.text('No place has the code NOPE.'), findsOneWidget);
    expect(find.text('Open the office'), findsOneWidget);
  });
  testWidgets('place keeps maintenance in overflow', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: PlacePage(
          refs: refs,
          place: refs.places.first,
          loader: () async => (<Rec>[], <Rec>[]),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Count this place'), findsOneWidget);
    expect(find.text('Record movement'), findsNothing);
    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    for (final name in ['Edit place', 'Add a place inside', 'Tag an item']) {
      expect(find.text(name), findsOneWidget);
    }
  });

  testWidgets('a rack lists its cells and what they hold; a room has no count', (tester) async {
    final rack = Refs(
      [
        {'id': 1, 'name': 'Rack', 'code': 'R1', 'type': 'rack'},
        {'id': 2, 'name': 'Rack, cell A1', 'code': 'R1-A1', 'parent_id': 1, 'type': 'cell', 'sort': 1},
        {'id': 9, 'name': 'Room', 'code': 'RM', 'type': 'room', 'structural': true},
      ],
      [],
      [],
      [
        {'id': 3, 'name': 'Camera'},
      ],
      [],
      null,
    );
    Future<(List<Rec>, List<Rec>)> loader() async => (
      <Rec>[
        {'item_id': 3, 'place_id': 2, 'qty': 4},
      ],
      <Rec>[],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: PlacePage(refs: rack, place: rack.places.first, loader: loader),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Count this rack'), findsOneWidget);
    expect(find.text('R1-A1 · Rack, cell A1'), findsOneWidget);
    expect(find.text('1 item'), findsOneWidget);
    expect(find.text('Camera'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('Nothing recorded here.'), findsNothing);

    await tester.pumpWidget(
      MaterialApp(
        home: PlacePage(key: const ValueKey('room'), refs: rack, place: rack.places.last, loader: loader),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Count this'), findsNothing);
  });

  testWidgets('late returns name the person and the kit', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: LateLoansPage(
          refs: refs,
          loader: () async => [
            {'activity_id': 5, 'person_id': 2, 'title': 'Class kit', 'n_out': 3, 'due': '2026-01-08T12:00:00'},
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Alex'), findsOneWidget);
    expect(find.textContaining('Class kit: 3 not returned, due Thu 8 Jan'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        home: LateLoansPage(key: const ValueKey('none'), refs: refs, loader: () async => []),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Nothing is late.'), findsOneWidget);
  });
}
