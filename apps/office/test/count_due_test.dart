// Count due (places_due) and moving found units in the same save as the count, on a database with and without p_move.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:office/data.dart';
import 'package:office/logic.dart';
import 'package:office/places.dart';
import 'package:office/storage_tools.dart';

import 'support/fake_db.dart';

/// The writes the office made, as (table or function, body).
final sent = <(String, Object?)>[];
var oldDatabase = false;

http.Response _json(Object? body, int status, http.Request request) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'}, request: request);

http.Response? _answer(http.Request request) {
  final name = request.url.pathSegments.last;
  if (name == 'places_due') return _json({'code': 'PGRST205', 'message': 'no such table'}, 404, request);
  if (request.method != 'POST' || (name != 'count_place' && name != 'movements')) return null;
  final body = jsonDecode(request.body);
  sent.add((name, body));
  if (name == 'movements') return _json([], 201, request);
  if (oldDatabase && (body as Map).containsKey('p_move')) {
    return _json({'code': 'PGRST202', 'message': 'no such function'}, 404, request);
  }
  return _json({'counted_at': '2030-01-08T10:00:00Z', 'missing': []}, 200, request);
}

final _move = {'kind': 'move', 'item_id': 3, 'qty': 1, 'from_place': 12, 'to_place': 10, 'asset_id': 4};

void main() {
  setUpAll(() => startFakeDb(answer: _answer));
  setUp(() {
    sent.clear();
    oldDatabase = false;
  });

  test('why a place is due', () {
    final now = DateTime(2030, 1, 8);
    expect(dueLine({'due_on': null}, now: now), 'never counted');
    expect(dueLine({'due_on': '2030-01-08', 'days_late': 0}, now: now), 'due Tue 8 Jan');
    expect(dueLine({'due_on': '2030-01-07', 'days_late': 1}, now: now), 'due Mon 7 Jan · 1 day late');
  });

  test('a count with nothing to move does not name p_move', () async {
    await countPlace(10, {}, [4]);
    expect(sent.single.$1, 'count_place');
    expect((sent.single.$2 as Map).containsKey('p_move'), isFalse);
  });

  test('units to move go with the count', () async {
    await countPlace(10, {}, [4], moves: [_move]);
    expect(sent.single.$1, 'count_place');
    expect((sent.single.$2 as Map)['p_move'], true);
  });

  test('a database without p_move gets the movements first, then the count', () async {
    oldDatabase = true;
    await countPlace(10, {}, [4], moves: [_move]);
    expect([for (final (name, _) in sent) name], ['count_place', 'movements', 'count_place']);
    expect((sent.last.$2 as Map).containsKey('p_move'), isFalse);
  });

  testWidgets('the list says it is not switched on yet', (tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(home: PlacesDuePage(refs: fakeRefs())));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await tester.pump();
    });
    expect(find.text('Not switched on yet: the database is waiting for an update.'), findsOneWidget);
  });

  testWidgets('a listed place opens its page', (tester) async {
    final refs = Refs([{'id': 1, 'name': 'Shelf', 'code': 'S1'}], [], [], [], [], null);
    await tester.pumpWidget(MaterialApp(
      home: PlacesDuePage(refs: refs, loader: () async => [{'place_id': 1, 'code': 'S1', 'name': 'Shelf', 'due_on': null}]),
    ));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('S1 · Shelf'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    });
    expect(find.byType(PlacePage), findsOneWidget);
  });

  testWidgets('a unit recorded elsewhere moves only when the count is saved', (tester) async {
    final refs = Refs(
      [{'id': 10, 'name': 'Rack', 'code': 'R1'}, {'id': 12, 'name': 'Box', 'code': 'B1'}],
      [],
      [],
      [{'id': 3, 'name': 'Camera'}],
      [{'id': 4, 'item_id': 3, 'tag': 'TL-0004', 'condition': 'ok'}],
      null,
    );
    await tester.pumpWidget(MaterialApp(
      home: PlacePage(refs: refs, place: refs.places.first, loader: () async => (<Rec>[], <Rec>[{'asset_id': 4, 'place_id': 12}])),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Count this place'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'tl-0004');
    await tester.tap(find.text('Found here'));
    await tester.pumpAndSettle();
    expect(find.text('Moves here when saved'), findsOneWidget);
    expect(find.text('Recorded in B1 · Box'), findsOneWidget);
    expect(sent, isEmpty);
    await tester.runAsync(() async {
      await tester.tap(find.text('Save count'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await tester.pump();
    });
    final body = sent.single.$2 as Map;
    expect(sent.single.$1, 'count_place');
    expect(body['p_move'], true);
    expect(body['p_seen'], [4]);
  });
}
