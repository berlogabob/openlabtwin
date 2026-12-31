import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'data.dart';
import 'inventory.dart';
import 'loan_history.dart';
import 'logic.dart';
import 'pick.dart';
import 'pick_photo.dart';
import 'scan_screen.dart';
import 'ui.dart';

typedef ItemRows = (List<Rec>, List<Rec>, List<Rec>, List<Rec>);

String movementWords(Rec row, Refs refs) {
  final person =
      refs.people
          .where((p) => p['id'] == row['person_id'])
          .firstOrNull?['name'] ??
      '?';
  final from = refs.placeName(row['from_place'] as int?);
  final to = refs.placeName(row['to_place'] as int?);
  return switch (row['kind']) {
    'issue' => 'Handed out to $person from $from',
    'return' => 'Taken back from $person to $to',
    'move' => 'Moved from $from to $to',
    'adjust' => 'Counted at $to (${row['qty']})',
    'receive' => 'Added to $to',
    'consume' => 'Used from $from',
    _ => 'Movement recorded',
  };
}

Future<bool> everydayMovement(
  BuildContext context,
  Refs refs,
  Rec item,
  String action, {
  Rec? asset,
  Rec? location,
  List<Rec> stockRows = const [],
  List<Rec> loans = const [],
  List<Rec> history = const [],
  Future<void> Function(List<Rec>)? save,
}) async {
  final available =
      stockRows
          .where((s) => StockLine(s).itemId == Item(item).id && (StockLine(s).qty!) > 0)
          .toList()
        ..sort((a, b) => StockLine(b).qty!.compareTo(StockLine(a).qty!));
  int? from =
      location?['place_id'] as int? ??
      (available.firstOrNull == null ? null : StockLine(available.first).placeId);
  int? to = action == 'Take back' && asset != null
      ? (history.where((h) => h['kind'] == 'issue').firstOrNull?['from_place']
            as int?)
      : null;
  final holders = loans
      .where((l) => l['item_id'] == Item(item).id && (l['qty'] as num) > 0)
      .map((l) => l['person_id'] as int?)
      .toSet();
  // One holder means nothing to ask (user 2026-12-04).
  int? person = location?['person_id'] as int? ??
      (action == 'Take back' && holders.length == 1 ? holders.single : null);
  final qty = TextEditingController(text: '1');
  final course = TextEditingController();
  DateTime? due; // when a loan outside a booking should come back
  var saving = false;
  final result = await showDialog<bool>(
    context: context,
    builder: (dialog) => StatefulBuilder(
      builder: (dialog, set) {
        Pick<int?> placePick(
          String label,
          int? value,
          void Function(int?) change,
        ) => Pick<int?>(
          label: label,
          value: value,
          options: [
            for (final p in refs.places)
              if (action != 'Use' || available.any((s) => StockLine(s).placeId == Place(p).id))
              (Place(p).id!, refs.placeName(Place(p).id!)),
          ],
          onChanged: (v) => set(() => change(v)),
        );
        return AlertDialog(
          title: Text(action),
          content: SingleChildScrollView(
            child: Column(
              spacing: kSpace12,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (action != 'Take back' && asset == null)
                  placePick('From', from, (v) => from = v),
                if (action == 'Hand out' || action == 'Use' ||
                    (action == 'Take back' && asset == null)) ...[
                  Pick<int?>(
                    label: action == 'Take back' ? 'Holder' : 'Person',
                    value: person,
                    options: [
                      for (final p in refs.people)
                        if (action != 'Take back' ||
                            loans.any(
                              (l) =>
                                  l['item_id'] == Item(item).id &&
                                  l['person_id'] == p['id'] &&
                                  (l['qty'] as num) > 0,
                            ))
                          (p['id'] as int, '${p['name']}'),
                    ],
                    onChanged: (v) => set(() => person = v),
                  ),
                  if (action == 'Hand out')
                    TextButton(
                      onPressed: () async {
                        final name = TextEditingController(),
                            email = TextEditingController();
                        var kind = 'professor';
                        final ok = await showDialog<bool>(
                          context: dialog,
                          builder: (c) => StatefulBuilder(
                            builder: (c, update) => AlertDialog(
                              title: const Text('New person'),
                              content: Column(
                                spacing: kSpace12,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  TextField(
                                    controller: name,
                                    decoration: const InputDecoration(
                                      labelText: 'Name',
                                    ),
                                  ),
                                  TextField(
                                    controller: email,
                                    decoration: const InputDecoration(
                                      labelText: 'Email (private)',
                                    ),
                                  ),
                                  DropdownButton<String>(
                                    value: kind,
                                    isExpanded: true,
                                    items: [
                                      for (final k in const [
                                        'professor',
                                        'student',
                                        'staff',
                                        'external',
                                      ])
                                        DropdownMenuItem(
                                          value: k,
                                          child: Text(k),
                                        ),
                                    ],
                                    onChanged: (v) => update(() => kind = v!),
                                  ),
                                ],
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(c, false),
                                  child: const Text('Cancel'),
                                ),
                                FilledButton(
                                  onPressed: () => Navigator.pop(c, true),
                                  child: const Text('Add'),
                                ),
                              ],
                            ),
                          ),
                        );
                        if (ok == true && name.text.trim().isNotEmpty) {
                          try {
                            final p = await addPerson(
                              name.text,
                              kind,
                              email.text,
                            );
                            refs.people.add(p);
                            set(() => person = p['id'] as int);
                          } catch (e) {
                            if (dialog.mounted) {
                              say(dialog, 'Could not add person: $e');
                            }
                          }
                        }
                      },
                      child: const Text('Add person'),
                    ),
                ],
                if (action == 'Hand out')
                  TextField(
                    controller: course,
                    decoration: const InputDecoration(
                      labelText: 'Course (optional)',
                    ),
                  ),
                if (action == 'Hand out')
                  PickField(
                    label: 'Back by (optional)',
                    value: due == null ? '' : dayLabel(due!),
                    icon: Icons.event,
                    onClear: () => set(() => due = null),
                    onTap: () async {
                      final now = DateTime.now();
                      final day = await showDatePicker(
                        context: dialog,
                        firstDate: now,
                        lastDate: now.add(const Duration(days: 730)),
                        initialDate: due ?? now.add(const Duration(days: 7)),
                      );
                      if (day != null && dialog.mounted) set(() => due = day);
                    },
                  ),
                if (asset == null)
                  TextField(
                    controller: qty,
                    decoration: const InputDecoration(labelText: 'Quantity'),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                if (action != 'Hand out' && action != 'Use') placePick('To', to, (v) => to = v),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(dialog, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      try {
                        final row = movementRow(
                          kind: action == 'Hand out'
                              ? 'issue'
                              : action == 'Take back'
                              ? 'return'
                              : action == 'Use' ? 'consume' : 'move',
                          itemId: Item(item).id!,
                          qty: asset == null
                              ? num.tryParse(qty.text.trim()) ?? 0
                              : 1,
                          from: from,
                          to: to,
                          personId: person,
                          byStaff: refs.me,
                          assetId: (asset == null ? null : Unit(asset).id),
                        );
                        if (action == 'Hand out' && course.text.trim().isNotEmpty) {
                          row['course'] = course.text.trim();
                        }
                        if (action == 'Hand out' && due != null) row['due_on'] = isoDate(due!);
                        set(() => saving = true);
                        await (save ?? addMovements)([row]);
                        if (dialog.mounted) Navigator.pop(dialog, true);
                      } on ArgumentError catch (e) {
                        if (dialog.mounted) say(context, '${e.message}');
                      } on PostgrestException catch (e) {
                        // PGRST204: the column is not in the database yet
                        if (dialog.mounted) say(context, e.code == 'PGRST204' && due != null ? 'Back by is not switched on yet. Clear it to save.' : e.message);
                      } catch (e) {
                        if (dialog.mounted) say(context, 'Could not save: $e');
                      } finally {
                        if (dialog.mounted) set(() => saving = false);
                      }
                    },
              child: const Text('Confirm'),
            ),
          ],
        );
      },
    ),
  );
  if (result == true && context.mounted) {
    final name = (asset == null ? null : Unit(asset).tag) ?? Item(item).name;
    final who =
        refs.people.where((p) => p['id'] == person).firstOrNull?['name'] ?? '?';
    say(
      context,
      action == 'Hand out'
          ? 'Handed out $name to $who'
          : action == 'Take back'
          ? 'Took back $name'
          : action == 'Use' ? 'Used $name' : 'Moved $name',
    );
  }
  // qty is not disposed: the sheet still reads it during its closing animation.
  return result == true;
}

class ItemPage extends StatefulWidget {
  const ItemPage({
    super.key,
    required this.refs,
    required this.item,
    this.loader,
    this.save,
    this.saveKind,
    this.loadPhotos,
    this.pickPhoto,
    this.savePhoto,
  });
  final Refs refs;
  final Rec item;
  final Future<void> Function(int, String)? saveKind;
  final Future<List<Rec>> Function(int)? loadPhotos;
  final Future<({Uint8List full, Uint8List thumb})?> Function()? pickPhoto;
  final Future<void> Function({required int itemId, int? assetId, required Uint8List bytes, Uint8List? thumb, required String state, String? note})? savePhoto;
  final Future<ItemRows> Function()? loader;
  final Future<void> Function(List<Rec>)? save;
  @override
  State<ItemPage> createState() => _ItemPageState();
}

class _ItemPageState extends State<ItemPage> {
  late Future<ItemRows> data = load();
  late Future<List<Rec>> photos = loadPhotos();
  Future<List<Rec>> loadPhotos() => widget.loadPhotos != null ? widget.loadPhotos!(Item(widget.item).id!) : widget.loader != null ? Future.value([]) : itemPhotos(Item(widget.item).id!);
  Future<ItemRows> load() async => widget.loader == null
      ? (
          await stock(),
          await onLoan(),
          await assetPlaces(),
          await itemHistory(Item(widget.item).id!),
        )
      : widget.loader!();
  void reload() => setState(() {
    data = load();
    photos = loadPhotos();
  });
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('${Item(widget.item).name}')),
    body: FutureBuilder<ItemRows>(
      future: data,
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(child: Text('Could not load: ${snap.error}'));
        }
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final (stocks, loans, locations, history) = snap.data!;
        final item = widget.item, refs = widget.refs;
        final (:shelves, :held, :total) = itemStock(stocks, loans, Item(item).id);
        final units = refs.assets
            .where((a) => Unit(a).itemId == Item(item).id)
            .toList();
        String person(Object? id) =>
            '${refs.people.where((p) => p['id'] == id).firstOrNull?['name'] ?? '?'}';
        return PageBody(child: ListView(
          padding: const EdgeInsets.all(kSpace16),
          children: [
            FutureBuilder<List<Rec>>(
              future: photos,
              builder: (context, photoSnap) {
                if (photoSnap.hasError) return Text('Could not load photos: ${photoSnap.error}');
                if (!photoSnap.hasData) return const CircularProgressIndicator();
                final rows = photoSnap.data!;
                final reference = rows.where((p) => p['state'] == 'reference').firstOrNull;
                return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (reference != null) PhotoView(photo: reference, large: true),
                  SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
                    for (final photo in rows) PhotoView(photo: photo),
                  ])),
                  OutlinedButton.icon(icon: const Icon(Icons.add_a_photo_outlined), onPressed: () async {
                    try {
                      final picked = await (widget.pickPhoto ?? pickPhoto)();
                      if (picked != null) {
                        await (widget.savePhoto ?? addItemPhoto)(itemId: Item(item).id!, bytes: picked.full, thumb: picked.thumb, state: 'reference');
                        if (mounted) reload();
                      }
                    } catch (e) {
                      if (context.mounted) say(context, 'Could not add photo: $e');
                    }
                  }, label: const Text('Add photo')),
                  const SizedBox(height: kSpace16),
                ]);
              },
            ),
            Text('${capital(Item(item).kind ?? '')} · Total $total'),
            SwitchListTile(
              title: const Text('Consumable'),
              value: Item(item).kind == 'consumable',
              onChanged: (v) async {
                final kind = v
                    ? 'consumable'
                    : await showDialog<String>(
                        context: context,
                        builder: (context) => SimpleDialog(
                          title: const Text('Not consumable. Which kind?'),
                          children: [
                            SimpleDialogOption(
                              onPressed: () => Navigator.pop(context, 'portable'),
                              child: const Text('Portable'),
                            ),
                            SimpleDialogOption(
                              onPressed: () => Navigator.pop(context, 'stationary'),
                              child: const Text('Stationary'),
                            ),
                          ],
                        ),
                      );
                if (kind == null) return;
                try {
                  await (widget.saveKind ?? setItemKind)(Item(item).id!, kind);
                  item['kind'] = kind;
                  if (mounted) reload();
                } catch (e) {
                  if (context.mounted) say(context, 'Could not save: $e');
                }
              },
            ),
            Wrap(
              spacing: kSpace8,
              children: [
                for (final action in [
                  if (Item(item).kind == 'consumable') 'Use' else 'Hand out',
                  if (Item(item).kind != 'consumable' && (held.isNotEmpty ||
                      locations.any(
                        (l) =>
                            l['person_id'] != null &&
                            units.any((a) => Unit(a).id == l['asset_id']),
                      )))
                    'Take back',
                  'Move',
                ].indexed)
                  () {
                    Future<void> go() async {
                      if (await everydayMovement(context, refs, item, action.$2, stockRows: stocks, loans: loans, save: widget.save)) reload();
                    }

                    // one main action (Hand out or Use); the others are quieter
                    return action.$1 == 0
                        ? FilledButton(onPressed: go, child: Text(action.$2))
                        : OutlinedButton(onPressed: go, child: Text(action.$2));
                  }(),
              ],
            ),
            const SectionTitle('Where', indent: 0),
            for (final s in shelves)
              ListTile(
                title: Text(refs.placeName(StockLine(s).placeId)),
                trailing: Text('${StockLine(s).qty} here'),
              ),
            const SectionTitle('Out with', indent: 0),
            for (final l in held)
              ListTile(
                title: Text(person(l['person_id'])),
                trailing: Text('${l['qty']} out'),
              ),
            for (final a in units)
              if (locations.any(
                (l) => l['asset_id'] == Unit(a).id && l['person_id'] != null,
              ))
                ListTile(
                  title: Text(
                    '${Unit(a).tag} · ${person(locations.firstWhere((l) => l['asset_id'] == Unit(a).id)['person_id'])}',
                  ),
                ),
            const SectionTitle('Units', indent: 0),
            for (final a in units)
              ListTile(
                title: Text('${Unit(a).tag}'),
                subtitle: Text(
                  '${Unit(a).serial ?? '—'} · ${Unit(a).condition ?? '—'} · ${() {
                    final l = locations.where((l) => l['asset_id'] == Unit(a).id).firstOrNull;
                    return l?['person_id'] != null ? person(l!['person_id']) : refs.placeName(l?['place_id'] as int?);
                  }()}',
                ),
                onTap: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => AssetPage(refs: refs, asset: a, loadPhotos: () => photos),
                    ),
                  );
                  if (mounted) reload();
                },
              ),
            ListTile(
              title: const Text('Loan history'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(context, MaterialPageRoute<void>(
                builder: (_) => LoanHistoryPage(refs: refs, title: '${Item(item).name}', itemId: Item(item).id!),
              )),
            ),
            const SectionTitle('History', indent: 0),
            if (history.isEmpty)
              const ListTile(title: Text('No movements recorded.')),
            for (final h in history)
              ListTile(
                title: Text(movementWords(h, refs)),
                subtitle: Text(whenWords(h['at'] as String?)),
              ),
            if (Item(item).note != null) ListTile(title: Text('${Item(item).note}')),
            SwitchListTile(
              title: const Text('Can be requested (public equipment list)'),
              value: Item(item).lendable == true,
              onChanged: (v) async {
                try {
                  await setLendable(Item(item).id!, v);
                  setState(() => item['lendable'] = v);
                } catch (e) {
                  if (context.mounted) say(context, 'Could not save: $e');
                }
              },
            ),
          ],
        ));
      },
    ),
  );
}

/// One photo row from itemPhotos(); its signed 'url' is already there, so building it costs no request.
class PhotoView extends StatelessWidget {
  const PhotoView({super.key, required this.photo, this.large = false});
  final Rec photo;
  final bool large;
  @override
  Widget build(BuildContext context) {
    final url = photo['url'] as String?;
    return Column(children: [
      if (url == null) const Icon(Icons.broken_image) else GestureDetector(
        onTap: () => showDialog<void>(context: context, builder: (c) => Dialog(child: InteractiveViewer(child: Image.network(url)))),
        child: Image.network((photo['thumb'] as String?) ?? url, width: large ? 240 : 80, height: large ? 180 : 80, fit: BoxFit.cover, errorBuilder: (_, _, _) => const Icon(Icons.broken_image)),
      ),
      if (!large) Text([capital('${photo['state']}'), if (photo['taken_at'] != null) dayLabel(DateTime.parse('${photo['taken_at']}').toLocal())].join(' · ')),
    ]);
  }
}
