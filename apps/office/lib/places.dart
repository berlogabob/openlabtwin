import 'dart:typed_data';

import 'pairing_logic.dart' show normaliseSerial;

// Places: the storage tree (rooms, cabinets, shelves, boxes), each place's contents, and the stocktake.
// A place's code is on its QR label (office/?place=CODE) and is the node name in the Godot twin: keep it once printed.
import 'package:material_ui/material_ui.dart';

import 'bookings.dart';
import 'data.dart';
import 'inventory.dart';
import 'item_page.dart';
import 'loan_history.dart';
import 'logic.dart';
import 'pick.dart';
import 'pick_photo.dart';
import 'scan_widget.dart';
import 'scan_screen.dart';
import 'ui.dart';

String _day(Object? at) => at == null
    ? 'never counted'
    : 'counted ${dayLabel(DateTime.parse(at as String).toLocal())}';

/// Add a place (parent given) or edit one. Returns the saved row.
Future<Rec?> editPlace(
  BuildContext context,
  Refs refs, {
  Rec? place,
  int? parentId,
}) async {
  final name = TextEditingController(text: (place == null ? null : Place(place).name) ?? '');
  final code = TextEditingController(text: (place == null ? null : Place(place).code) ?? '');
  var tier = (place == null ? null : Place(place).tier) ?? 'fast';
  var type = (place == null ? null : Place(place).type);
  final every = TextEditingController(
    text: '${(place == null ? null : Place(place).countEvery) ?? ''}',
  );
  int? parent = place == null ? parentId : Place(place).parentId;
  final isRoom = (place == null ? null : Place(place).kind) == 'room';
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, set) => AlertDialog(
        title: Text(place == null ? 'Add place' : 'Edit place'),
        content: SingleChildScrollView(
          child: Column(
            spacing: kSpace12,
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                decoration: const InputDecoration(
                  labelText: 'Name (e.g. Rack 1, shelf 2)',
                ),
              ),
              TextField(
                controller: code,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                  labelText: 'Code (e.g. B2-R1-S2)',
                  helperText: (place == null ? null : Place(place).code) == null
                      ? null
                      : 'Changing it breaks printed labels and the Godot link.',
                  helperMaxLines: 2,
                ),
              ),
              DropdownButtonFormField<String?>(
                style: Theme.of(context).textTheme.bodyLarge,
                initialValue: type,
                decoration: const InputDecoration(labelText: 'Type'),
                isExpanded: true,
                items: [
                  const DropdownMenuItem(value: null, child: Text('Not set')),
                  for (final t in placeTypes)
                    DropdownMenuItem(value: t, child: Text(capital(t))),
                ],
                onChanged: (v) => set(() => type = v),
              ),
              if (!isRoom)
                DropdownButtonFormField<String>(
                  style: Theme.of(context).textTheme.bodyLarge,
                  initialValue: tier,
                  decoration: const InputDecoration(labelText: 'Storage'),
                  isExpanded: true,
                  items: const [
                    DropdownMenuItem(
                      value: 'fast',
                      child: Text('fast (everyday storage)'),
                    ),
                    DropdownMenuItem(
                      value: 'long',
                      child: Text('long (-2 floor, long-term)'),
                    ),
                  ],
                  onChanged: (v) => set(() => tier = v!),
                ),
              TextField(
                controller: every,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Count every (days)',
                  helperText: 'Empty: no count plan.',
                ),
              ),
              Pick<int?>(
                label: 'Inside (none: top level)',
                value: parent,
                nullText: 'Top level',
                options: [
                  for (final (p, _) in placeTree(refs.places))
                    if (Place(p).id != (place == null ? null : Place(place).id))
                      (Place(p).id!, refs.placeName(Place(p).id!)),
                ],
                onChanged: (v) => set(() => parent = v),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save'),
          ),
        ],
      ),
    ),
  );
  if (ok != true || !context.mounted) return null;
  final c = code.text.trim().toUpperCase();
  if (name.text.trim().isEmpty) {
    say(context, 'Give the place a name.');
    return null;
  }
  if (c.isNotEmpty && !validCode(c)) {
    say(context, 'A code is capitals, digits and dashes, like B2-R1-S2.');
    return null;
  }
  final days = every.text.trim().isEmpty ? null : int.tryParse(every.text.trim());
  if (every.text.trim().isNotEmpty && (days == null || days < 1)) {
    say(context, 'Count every: type a number of days, or leave it empty.');
    return null;
  }
  try {
    final saved = await savePlace({
      'name': name.text.trim(),
      'code': c.isEmpty ? null : c,
      'parent_id': parent,
      'type': type,
      // zones and rooms only organise the tree: nothing lies on them to count. A flag set by the seed stays
      // while the type does.
      'structural': type == 'zone' || type == 'room' || ((place == null ? null : Place(place).structural) == true && type == (place == null ? null : Place(place).type)),
      'count_every': days,
      if (!isRoom) ...{'kind': 'storage', 'tier': tier},
    }, (place == null ? null : Place(place).id));
    refs.places
      ..removeWhere((p) => p.id == Place(saved).id)
      ..add(Place(saved));
    return saved;
  } catch (e) {
    if (context.mounted) say(context, 'Could not save: $e');
    return null;
  }
}

class PlacesPage extends StatefulWidget {
  const PlacesPage({super.key, required this.refs});
  final Refs refs;

  @override
  State<PlacesPage> createState() => _PlacesPageState();
}

class _PlacesPageState extends State<PlacesPage> {
  late final refs = widget.refs;
  late Future<List<Rec>> data = stock();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Places')),
    floatingActionButton: FloatingActionButton.extended(
      heroTag: null, // the office keeps several pages alive, each with its own button
      onPressed: () async {
        if (await editPlace(context, refs) != null) {
          setState(() {
            data = stock();
          });
        }
      },
      icon: const Icon(Icons.add),
      label: const Text('Add place'),
    ),
    body: FutureBuilder(
      future: data,
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(child: Text('Could not load: ${snap.error}'));
        }
        final rows = snap.data;
        if (rows == null) {
          return const Center(child: CircularProgressIndicator());
        }
        return PageBody(child: ListView(
          padding: const EdgeInsets.only(bottom: 88), // the last row clears the Add button
          children: [
            for (final (p, depth) in placeTree(refs.places))
              ListTile(
                contentPadding: EdgeInsets.only(
                  left: 16.0 + 20 * depth,
                  right: kSpace16,
                ),
                title: Text(refs.placeName(Place(p).id!)),
                subtitle: Text(placeListLine(p, rows.where((s) => StockLine(s).placeId == Place(p).id && StockLine(s).qty != 0).length)),
                onTap: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => PlacePage(refs: refs, place: p),
                    ),
                  );
                  setState(() {
                    data = stock();
                  });
                },
              ),
          ],
        ));
      },
    ),
  );
}

/// One place: what should be here, the stocktake, and movements from here.
class PlacePage extends StatefulWidget {
  const PlacePage({
    super.key,
    required this.refs,
    required this.place,
    this.loader,
  });
  final Refs refs;
  final Rec place;
  final Future<(List<Rec>, List<Rec>)> Function()? loader;

  @override
  State<PlacePage> createState() => _PlacePageState();
}

class _PlacePageState extends State<PlacePage> {
  late final refs = widget.refs;
  late Rec place = widget.place;
  late Future<(List<Rec>, List<Rec>)> data = _load();
  bool counting = false;
  final counts = <int, TextEditingController>{};
  final seen = <int>{};
  final found = TextEditingController();
  // tagged units seen here but recorded elsewhere or with a person: id -> the movement that brings it here on save
  final moving = <int, Rec>{};
  var _untagged = <int, num>{}; // last computed, for tagging

  int get id => Place(place).id!;

  Future<(List<Rec>, List<Rec>)> _load() async => widget.loader == null
      ? (await stock(), await assetPlaces())
      : widget.loader!();

  void _reload() => setState(() {
    data = _load();
    counting = false;
  });

  /// Items here: total, and untagged = total minus the tagged ones that are here.
  (Map<int, num>, Map<int, num>, List<Rec>) _here(
    List<Rec> stockRows,
    List<Rec> where,
  ) {
    final total = {
      for (final s in stockRows)
        if (StockLine(s).placeId == id && StockLine(s).qty != 0)
          StockLine(s).itemId!: StockLine(s).qty!,
    };
    final hereIds = {
      for (final w in where)
        if (w['place_id'] == id) w['asset_id'],
    };
    final tagged = [
      for (final a in refs.assets)
        if (hereIds.contains(Unit(a).id)) a,
    ];
    final untagged = {
      for (final e in total.entries)
        e.key: e.value - tagged.where((a) => Unit(a).itemId == e.key).length,
    };
    return (total, untagged, tagged);
  }

  void _startCount(Map<int, num> untagged) => setState(() {
    counting = true;
    seen.clear();
    moving.clear();
    counts
      ..clear()
      ..addAll({
        for (final e in untagged.entries)
          e.key: TextEditingController(text: '${e.value}'),
      });
  });

  Future<void> _saveCount(List<Rec> tagged) async {
    final counted = <int, num>{};
    for (final e in counts.entries) {
      final n = num.tryParse(e.value.text.trim());
      if (n == null || n < 0) {
        return say(
          context,
          'Type a count (0 or more) for ${refs.itemNames[e.key]}.',
        );
      }
      counted[e.key] = n;
    }
    try {
      final result = await countPlace(id, counted, seen, moves: moving.values.toList());
      final missing = {...(result['missing'] as List? ?? const [])};
      for (final a in [...tagged, ...refs.assets.where((a) => moving.containsKey(Unit(a).id))]) {
        if (missing.contains(Unit(a).id)) {
          a['condition'] = 'missing';
        } else if (Unit(a).condition == 'missing') {
          a['condition'] = 'ok';
        }
      }
      place = {...place, 'counted_at': result['counted_at']};
      refs.places
        ..removeWhere((p) => p.id == id)
        ..add(Place(place));
      if (mounted) {
        say(
          context,
          [
            'Counted.',
            if (moving.isNotEmpty) '${moving.length} tagged moved here.',
            if (missing.isNotEmpty)
              '${missing.length} tagged not found, marked missing.',
            if (result['next_count'] != null)
              'Next count: ${result['next_count']}.',
          ].join(' '),
        );
      }
      _reload();
    } catch (e) {
      if (mounted) say(context, 'Could not save the count: $e');
    }
  }

  Future<void> _condition(Rec a) async {
    await changeCondition(context, a);
    if (mounted) setState(() {});
  }

  Future<void> _tag() async {
    int? itemId;
    final tag = TextEditingController(), serial = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, set) => AlertDialog(
          title: const Text('Tag an item here'),
          content: Column(
            spacing: kSpace12,
            mainAxisSize: MainAxisSize.min,
            children: [
              Pick<int?>(
                label: 'Item',
                value: itemId,
                options: [
                  for (final i in refs.items)
                    (Item(i).id!, Item(i).name!),
                ],
                onChanged: (v) => set(() => itemId = v),
              ),
              TextField(
                controller: tag,
                decoration: const InputDecoration(
                  labelText: 'Tag (empty: next TL number)',
                ),
              ),
              TextField(
                controller: serial,
                decoration: const InputDecoration(
                  labelText: 'Serial number (optional)',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Tag it'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || itemId == null) return;
    try {
      final a = await addAsset(itemId!, tag.text.toUpperCase(), serial.text);
      await addMovements(
        tagRows(
          itemId!,
          Unit(a).id!,
          id,
          _untagged[itemId] ?? 0,
          byStaff: refs.me,
        ),
      );
      refs.assets.add(Unit(a));
      if (mounted) {
        say(
          context,
          'Tagged ${Unit(a).tag}. Print its label with scripts/labels.py --assets.',
        );
      }
      _reload();
    } catch (e) {
      if (mounted) say(context, 'Could not tag: $e');
    }
  }

  /// Count mode: a tagged unit that is here but recorded elsewhere or on loan is ticked and moves here when the count is
  /// saved; one recorded nowhere is received here at once.
  Future<void> _found(List<Rec> where, [String? code]) async {
    final typed = (code ?? found.text).trim();
    final a = refs.assets
        .where(
          (a) =>
              Unit(a).tag == typed.toUpperCase() ||
              (Unit(a).serial != null &&
                  normaliseSerial(typed).isNotEmpty &&
                  normaliseSerial(Unit(a).serial!) ==
                      normaliseSerial(typed)),
        )
        .firstOrNull;
    if (a == null) {
      return say(
        context,
        'No tagged item "$typed". Tag it first (More options → Tag an item).',
      );
    }
    final rows = foundRows(
      a,
      where.where((w) => w['asset_id'] == Unit(a).id).firstOrNull,
      id,
      byStaff: refs.me,
    );
    final kind = rows.firstOrNull?['kind'];
    try {
      if (kind == 'receive') await addMovements(rows);
      if (!mounted) return;
      found.clear();
      setState(() {
        seen.add(Unit(a).id!);
        if (kind == 'receive') data = _load();
        if (kind == 'move' || kind == 'return') moving[Unit(a).id!] = rows.single;
      });
      say(context, switch (kind) {
        null => '${Unit(a).tag} is listed here: ticked.',
        'receive' => '${Unit(a).tag} recorded as here (receive), ticked.',
        _ => '${Unit(a).tag} is ${_from(rows.single)}. It moves here when you save the count.',
      });
    } catch (e) {
      if (mounted) say(context, 'Could not record: $e');
    }
  }

  /// Where a unit that is to be moved here is recorded now.
  String _from(Rec move) => move['kind'] == 'move'
      ? 'recorded in ${refs.placeName(move['from_place'] as int)}'
      : 'with ${refs.people.where((p) => p['id'] == move['person_id']).firstOrNull?['name'] ?? 'someone'}';

  static String _items(int n) => switch (n) {
    0 => 'empty',
    1 => '1 item',
    _ => '$n items',
  };

  /// Cells of this shelf or cabinet: columns are letters from the left, rows are numbers from the top.
  Future<void> _addCells() async {
    final cols = TextEditingController();
    final rows = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add cells'),
        content: Column(
          spacing: kSpace12,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Cells get the codes ${Place(place).code}-A1, ${Place(place).code}-B1 and so on: '
              'letter = column from the left, number = row from the top. Cells that exist stay.',
            ),
            TextField(
              controller: cols,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Columns (1 to 26)'),
            ),
            TextField(
              controller: rows,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Rows (1 to 99)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Add cells'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final c = int.tryParse(cols.text.trim());
    final r = int.tryParse(rows.text.trim());
    if (c == null || r == null || c < 1 || c > 26 || r < 1 || r > 99) {
      return say(context, 'Type 1 to 26 columns and 1 to 99 rows.');
    }
    try {
      final added = await addCells(Place(place).code!, c, r);
      final fresh = await loadPlaces();
      refs.places
        ..clear()
        ..addAll(fresh.cast<Place>());
      if (mounted) {
        say(context, added == 0 ? 'These cells exist already.' : 'Added $added cells.');
        setState(() {});
      }
    } catch (e) {
      if (mounted) say(context, 'Could not add cells: $e');
    }
  }

  /// A box, with everything in it, goes into another place: one scan of that place's label. Only the parent
  /// changes; the stock stays on this place and its code stays, so its label and its node in the twin still fit.
  Future<void> _move() async {
    String? problem;
    final target = await showModalBottomSheet<Rec>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, set) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(kSpace16),
            child: Column(
              spacing: kSpace8,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Scan or type the code of the place this goes into. '
                  'Everything in it moves with it.',
                ),
                CodeCapture(
                  onCode: (raw) {
                    final code = scannedPlaceCode(raw);
                    final to = code == null ? null : refs.placeByCode(code);
                    final why = moveProblem(refs.places, id, to);
                    if (why == null) {
                      Navigator.pop(sheetContext, to);
                    } else {
                      set(() => problem = why);
                    }
                  },
                ),
                if (problem != null) StatusLine(problem!, tone: Tone.bad),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.pop(sheetContext),
                    child: const Text('Cancel'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (target == null || !mounted) return;
    try {
      final saved = await savePlace({'parent_id': Place(target).id}, id);
      refs.places
        ..removeWhere((p) => p.id == id)
        ..add(Place(saved));
      if (mounted) {
        setState(() => place = saved);
        say(context, 'Moved into ${refs.placeName(Place(target).id!)}.');
      }
    } catch (e) {
      if (mounted) say(context, 'Could not move: $e');
    }
  }

  void _scanFound(List<Rec> where) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(kSpace16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CodeCapture(onCode: (code) => _found(where, code)),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.pop(sheetContext),
                child: const Text('Done'),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final parent = Place(place).parentId == null
        ? null
        : refs.placeName(Place(place).parentId!);
    return Scaffold(
      appBar: AppBar(
        // opened from a QR label: nothing to go back to, so offer the office instead
        leading: Navigator.of(context).canPop()
            ? null
            : IconButton(
                tooltip: 'Office',
                icon: const Icon(Icons.home_outlined),
                onPressed: () => Navigator.of(context).pushReplacement(
                  MaterialPageRoute<void>(builder: (_) => const BookingsPage()),
                ),
              ),
        title: Text(refs.placeName(id)),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'More options',
            onSelected: (value) async {
              if (value == 'edit') {
                final saved = await editPlace(context, refs, place: place);
                if (saved != null) setState(() => place = saved);
              } else if (value == 'add') {
                await editPlace(context, refs, parentId: id);
                if (mounted) setState(() {});
              } else if (value == 'cells') {
                await _addCells();
              } else if (value == 'move') {
                await _move();
              } else {
                await _tag();
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'edit', child: Text('Edit place')),
              const PopupMenuItem(
                value: 'add',
                child: Text('Add a place inside'),
              ),
              if (Place(place).code != null)
                const PopupMenuItem(value: 'cells', child: Text('Add cells')),
              if (Place(place).kind != 'room')
                const PopupMenuItem(
                  value: 'move',
                  child: Text('Move to another place'),
                ),
              const PopupMenuItem(value: 'tag', child: Text('Tag an item')),
            ],
          ),
        ],
      ),
      body: FutureBuilder(
        future: data,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(child: Text('Could not load: ${snap.error}'));
          }
          final loaded = snap.data;
          if (loaded == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final (total, untagged, tagged) = _here(loaded.$1, loaded.$2);
          _untagged = untagged;
          final inside = placesInside(refs.places, id);
          final insideStock = stockInside(refs.places, loaded.$1, id);
          return PageBody(child: ListView(
            padding: const EdgeInsets.only(bottom: 80),
            children: [
              // a room or a zone only organises the tree: nothing lies on it to count
              if (!counting && Place(place).structural != true)
                Padding(
                  padding: const EdgeInsets.all(kSpace16),
                  child: FilledButton(
                    onPressed: () => _startCount(untagged),
                    child: Text('Count this ${Place(place).type ?? 'place'}'),
                  ),
                ),
              ListTile(
                title: Text(
                  [
                    if (parent != null) 'in $parent',
                    Place(place).type ?? Place(place).tier ?? Place(place).kind,
                    _day(Place(place).countedAt),
                  ].join(' · '),
                ),
                subtitle: counting
                    ? Wrap(
                        spacing: kSpace8,
                        children: [
                          TextButton(
                            onPressed: () => setState(() => counting = false),
                            child: const Text('Cancel'),
                          ),
                          FilledButton(
                            onPressed: () => _saveCount(tagged),
                            child: const Text('Save count'),
                          ),
                        ],
                      )
                    : null,
              ),
              if (counting)
                const ListTile(
                  dense: true,
                  title: Text(
                    'Type what is really here. Tick each tagged item you see; unticked ones are marked missing.',
                  ),
                ),
              if (counting)
                ListTile(
                  title: TextField(
                    controller: found,
                    decoration: const InputDecoration(
                      labelText: 'Found a tagged item that is not listed? Its tag or serial',
                    ),
                    onSubmitted: (_) => _found(loaded.$2),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextButton(
                        onPressed: () => _found(loaded.$2),
                        child: const Text('Found here'),
                      ),
                      IconButton(
                        tooltip: 'Scan tagged items',
                        onPressed: () => _scanFound(loaded.$2),
                        icon: const Icon(Icons.qr_code_scanner),
                      ),
                    ],
                  ),
                ),
              if (total.isEmpty && insideStock.isEmpty && !counting)
                const ListTile(title: Text('Nothing recorded here.')),
              if (inside.isNotEmpty && !counting) ...[
                const SectionTitle('Inside'),
                for (final child in inside)
                  ListTile(
                    title: Text(refs.placeName(Place(child).id!)),
                    subtitle: Text(_items(itemsAt(refs.places, loaded.$1, Place(child).id))),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => PlacePage(refs: refs, place: child),
                        ),
                      );
                      _reload();
                    },
                  ),
                if (insideStock.isNotEmpty) const SectionTitle('In the places inside'),
                for (final e in insideStock.entries)
                  ListTile(
                    title: Text(refs.itemNames[e.key] ?? 'item ${e.key}'),
                    trailing: Text(
                      '${e.value}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                if (total.isNotEmpty) const SectionTitle('Directly here'),
              ],
              for (final e in (counting ? untagged : total).entries)
                ListTile(
                  title: Text(refs.itemNames[e.key] ?? 'item ${e.key}'),
                  subtitle: counting || untagged[e.key] == e.value
                      ? null
                      : Text('${untagged[e.key]} untagged'),
                  trailing: counting
                      ? SizedBox(
                          width: 80,
                          child: Semantics(
                            label:
                                'Count of ${refs.itemNames[e.key] ?? 'item ${e.key}'}',
                            child: TextField(
                              controller: counts[e.key],
                              textAlign: TextAlign.end,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                            ),
                          ),
                        )
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${e.value}',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            TextButton(
                              onPressed: () async {
                                final item = refs.items
                                    .where((i) => Item(i).id == e.key)
                                    .firstOrNull;
                                if (item != null &&
                                    await everydayMovement(
                                      context,
                                      refs,
                                      item,
                                      'Move',
                                      location: {'place_id': id},
                                      stockRows: loaded.$1,
                                    )) {
                                  _reload();
                                }
                              },
                              child: const Text('Move'),
                            ),
                          ],
                        ),
                ),
              if (counting && moving.isNotEmpty) ...[
                const SectionTitle('Moves here when saved'),
                for (final a in refs.assets.where((a) => moving.containsKey(Unit(a).id)))
                  CheckboxListTile(
                    value: true,
                    onChanged: (_) => setState(() {
                      moving.remove(Unit(a).id);
                      seen.remove(Unit(a).id);
                    }),
                    title: Text('${Unit(a).tag} · ${refs.itemNames[Unit(a).itemId]}'),
                    subtitle: Text(capital(_from(moving[Unit(a).id]!))),
                  ),
              ],
              if (tagged.isNotEmpty)
                const SectionTitle('Tagged'),
              for (final a in tagged)
                counting
                    ? CheckboxListTile(
                        value: seen.contains(Unit(a).id),
                        onChanged: (v) => setState(
                          () => v!
                              ? seen.add(Unit(a).id!)
                              : seen.remove(Unit(a).id),
                        ),
                        title: Text(
                          '${Unit(a).tag} · ${refs.itemNames[Unit(a).itemId]}',
                        ),
                        subtitle: Unit(a).serial == null
                            ? null
                            : Text('${Unit(a).serial}'),
                      )
                    : ListTile(
                        title: Text(
                          '${Unit(a).tag} · ${refs.itemNames[Unit(a).itemId]}',
                        ),
                        subtitle: Text(
                          [
                            if (Unit(a).serial != null) Unit(a).serial,
                            capital(Unit(a).condition!),
                          ].join(' · '),
                        ),
                        trailing: TextButton(
                          onPressed: () => _condition(a),
                          child: const Text('Condition'),
                        ),
                        onTap: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => AssetPage(refs: refs, asset: a),
                            ),
                          );
                          if (mounted) _reload();
                        },
                      ),
              if (!counting)
                ListTile(
                  title: const Text('Loan history'),
                  subtitle: const Text('What was lent from here, and from the places inside'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(context, MaterialPageRoute<void>(
                    builder: (_) => LoanHistoryPage(
                      refs: refs,
                      title: '${Place(place).code ?? Place(place).name}',
                      placeIds: [id, ...placesUnder(refs.places, id).cast<int>()],
                    ),
                  )),
                ),
            ],
          ));
        },
      ),
    );
  }
}

/// The screen a QR label opens (office/?place=CODE), once refs are loaded.
class PlaceLinkPage extends StatelessWidget {
  const PlaceLinkPage({super.key, required this.code});
  final String code;

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: loadRefs(),
    builder: (context, snap) {
      if (snap.hasError) {
        return Scaffold(
          body: Center(child: Text('Could not load: ${snap.error}')),
        );
      }
      final refs = snap.data;
      if (refs == null) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      final p = refs.placeByCode(code.toUpperCase());
      return p == null ? UnknownCodePage(what: 'place', code: code.toUpperCase()) : PlacePage(refs: refs, place: p);
    },
  );
}

/// What a link with a code nobody knows opens: it says so, and offers the way into the office.
class UnknownCodePage extends StatelessWidget {
  const UnknownCodePage({super.key, required this.what, required this.code});
  final String what, code; // what: 'place' or 'tagged unit'

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Not found')),
        body: PageBody(
          child: ListView(
            padding: const EdgeInsets.all(kSpace16),
            children: [
              StatusLine('No $what has the code $code.', tone: Tone.warn),
              const SizedBox(height: kSpace8),
              const Text('The label may be old, or the link was typed by hand. Nothing was changed.'),
              const SizedBox(height: kSpace16),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => const BookingsPage())),
                  child: const Text('Open the office'),
                ),
              ),
            ],
          ),
        ),
      );
}

Future<void> changeCondition(BuildContext context, Rec asset, {
  Future<void> Function(List<int>, Rec)? update,
  Future<({Uint8List full, Uint8List thumb})?> Function()? pick,
  Future<void> Function({required int itemId, int? assetId, required Uint8List bytes, Uint8List? thumb, required String state, String? note})? savePhoto,
}) async {
  final condition = await showDialog<String>(context: context, builder: (c) => SimpleDialog(
    title: Text('${Unit(asset).tag} is…'),
    children: [for (final value in const ['ok', 'broken', 'missing', 'disassembled'])
      SimpleDialogOption(onPressed: () => Navigator.pop(c, value), child: Text(value))],
  ));
  if (condition == null || !context.mounted) return;
  try {
    await (update ?? updateAssets)([Unit(asset).id!], {'condition': condition});
    asset['condition'] = condition;
    if (!context.mounted || (condition != 'broken' && condition != 'disassembled')) return;
    final take = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      title: const Text('Add a photo of its state?'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Skip')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Take photo')),
      ],
    ));
    if (take == true) {
      final picked = await (pick ?? pickPhoto)();
      if (picked != null) await (savePhoto ?? addItemPhoto)(itemId: Unit(asset).itemId!, assetId: Unit(asset).id!, bytes: picked.full, thumb: picked.thumb, state: condition);
    }
  } catch (e) {
    if (context.mounted) say(context, 'Could not save: $e');
  }
}
