/// A database row, including partial selects.
typedef Rec = Map<String, dynamic>;

/// Typed reads over a place row; the underlying map is shared.
extension type Place(Rec row) implements Rec {
  int? get id => (row['id'] as num?)?.toInt();
  String? get name => row['name'] as String?;
  String? get code => row['code'] as String?;
  String? get kind => row['kind'] as String?;
  String? get tier => row['tier'] as String?;
  int? get parentId => (row['parent_id'] as num?)?.toInt();
  String? get iadeName => row['iade_name'] as String?;
  String? get countedAt => row['counted_at'] as String?;
  int? get countEvery => (row['count_every'] as num?)?.toInt();
  String? get type => row['type'] as String?;
  bool? get structural => row['structural'] as bool?;
  int? get sort => (row['sort'] as num?)?.toInt();
}

/// Typed reads over an item row; the underlying map is shared.
extension type Item(Rec row) implements Rec {
  int? get id => (row['id'] as num?)?.toInt();
  String? get name => row['name'] as String?;
  String? get kind => row['kind'] as String?;
  String? get note => row['note'] as String?;
  bool? get lendable => row['lendable'] as bool?;
}

/// Typed reads over a unit row; the underlying map is shared.
extension type Unit(Rec row) implements Rec {
  int? get id => (row['id'] as num?)?.toInt();
  int? get itemId => (row['item_id'] as num?)?.toInt();
  String? get tag => row['tag'] as String?;
  String? get serial => row['serial'] as String?;
  String? get condition => row['condition'] as String?;
}

/// Typed reads over a stock view row; the underlying map is shared.
extension type StockLine(Rec row) implements Rec {
  int? get itemId => (row['item_id'] as num?)?.toInt();
  int? get placeId => (row['place_id'] as num?)?.toInt();
  num? get qty => row['qty'] as num?;
}
