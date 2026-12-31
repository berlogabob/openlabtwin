import 'package:flutter_test/flutter_test.dart';

import 'package:office/models.dart';

void main() {
  test('Place getters share the row and allow partial selects', () {
    final row = <String, dynamic>{
      'id': 7,
      'name': 'Example',
      'code': 'Example',
      'kind': 'Example',
      'tier': 'Example',
      'parent_id': 7,
      'iade_name': 'Example',
      'counted_at': 'Example',
      'count_every': 7,
      'type': 'Example',
      'structural': true,
      'sort': 7,
    };
    final model = Place(row);
    Rec asRow = model;
    expect(identical(asRow, row), isTrue);
    expect(model.id, 7);
    expect(model.name, 'Example');
    expect(model.code, 'Example');
    expect(model.kind, 'Example');
    expect(model.tier, 'Example');
    expect(model.parentId, 7);
    expect(model.iadeName, 'Example');
    expect(model.countedAt, 'Example');
    expect(model.countEvery, 7);
    expect(model.type, 'Example');
    expect(model.structural, true);
    expect(model.sort, 7);
    row.updateAll((_, _) => null);
    expect(model.id, isNull);
    expect(model.name, isNull);
    expect(model.code, isNull);
    expect(model.kind, isNull);
    expect(model.tier, isNull);
    expect(model.parentId, isNull);
    expect(model.iadeName, isNull);
    expect(model.countedAt, isNull);
    expect(model.countEvery, isNull);
    expect(model.type, isNull);
    expect(model.structural, isNull);
    expect(model.sort, isNull);
    row.clear();
    expect(model.id, isNull);
    expect(model.name, isNull);
    expect(model.code, isNull);
    expect(model.kind, isNull);
    expect(model.tier, isNull);
    expect(model.parentId, isNull);
    expect(model.iadeName, isNull);
    expect(model.countedAt, isNull);
    expect(model.countEvery, isNull);
    expect(model.type, isNull);
    expect(model.structural, isNull);
    expect(model.sort, isNull);
  });

  test('Place accepts whole-number doubles', () {
    final model = Place({
      'id': 7.0,
      'parent_id': 7.0,
      'count_every': 7.0,
      'sort': 7.0,
    });
    expect(model.id, 7);
    expect(model.parentId, 7);
    expect(model.countEvery, 7);
    expect(model.sort, 7);
  });

  test('Item getters share the row and allow partial selects', () {
    final row = <String, dynamic>{
      'id': 7,
      'name': 'Example',
      'kind': 'Example',
      'note': 'Example',
      'lendable': true,
    };
    final model = Item(row);
    Rec asRow = model;
    expect(identical(asRow, row), isTrue);
    expect(model.id, 7);
    expect(model.name, 'Example');
    expect(model.kind, 'Example');
    expect(model.note, 'Example');
    expect(model.lendable, true);
    row.updateAll((_, _) => null);
    expect(model.id, isNull);
    expect(model.name, isNull);
    expect(model.kind, isNull);
    expect(model.note, isNull);
    expect(model.lendable, isNull);
    row.clear();
    expect(model.id, isNull);
    expect(model.name, isNull);
    expect(model.kind, isNull);
    expect(model.note, isNull);
    expect(model.lendable, isNull);
  });

  test('Item accepts whole-number doubles', () {
    final model = Item({
      'id': 7.0,
    });
    expect(model.id, 7);
  });

  test('Unit getters share the row and allow partial selects', () {
    final row = <String, dynamic>{
      'id': 7,
      'item_id': 7,
      'tag': 'Example',
      'serial': 'Example',
      'condition': 'Example',
    };
    final model = Unit(row);
    Rec asRow = model;
    expect(identical(asRow, row), isTrue);
    expect(model.id, 7);
    expect(model.itemId, 7);
    expect(model.tag, 'Example');
    expect(model.serial, 'Example');
    expect(model.condition, 'Example');
    row.updateAll((_, _) => null);
    expect(model.id, isNull);
    expect(model.itemId, isNull);
    expect(model.tag, isNull);
    expect(model.serial, isNull);
    expect(model.condition, isNull);
    row.clear();
    expect(model.id, isNull);
    expect(model.itemId, isNull);
    expect(model.tag, isNull);
    expect(model.serial, isNull);
    expect(model.condition, isNull);
  });

  test('Unit accepts whole-number doubles', () {
    final model = Unit({
      'id': 7.0,
      'item_id': 7.0,
    });
    expect(model.id, 7);
    expect(model.itemId, 7);
  });

  test('StockLine getters share the row and allow partial selects', () {
    final row = <String, dynamic>{
      'item_id': 7,
      'place_id': 7,
      'qty': 2.5,
    };
    final model = StockLine(row);
    Rec asRow = model;
    expect(identical(asRow, row), isTrue);
    expect(model.itemId, 7);
    expect(model.placeId, 7);
    expect(model.qty, 2.5);
    row.updateAll((_, _) => null);
    expect(model.itemId, isNull);
    expect(model.placeId, isNull);
    expect(model.qty, isNull);
    row.clear();
    expect(model.itemId, isNull);
    expect(model.placeId, isNull);
    expect(model.qty, isNull);
  });

  test('StockLine accepts whole-number doubles', () {
    final model = StockLine({
      'item_id': 7.0,
      'place_id': 7.0,
      'qty': 7.0,
    });
    expect(model.itemId, 7);
    expect(model.placeId, 7);
    expect(model.qty, 7);
  });

}
