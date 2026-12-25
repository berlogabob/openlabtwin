import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'download.dart';
import 'logic.dart' show dayLabel;
import 'report_logic.dart';
import 'ui.dart';

class MovementsReportScreen extends StatefulWidget {
  const MovementsReportScreen({super.key, required this.refs, this.loader, this.download});
  final Refs refs;
  final Future<(List<Rec>, List<Rec>)> Function(String from, String to)? loader;
  final void Function(String filename, String content, String mime)? download;

  @override
  State<MovementsReportScreen> createState() => _MovementsReportScreenState();
}

class _MovementsReportScreenState extends State<MovementsReportScreen> {
  // the words the item page uses; the CSV keeps the database's own
  static const kinds = {'issue': 'Handed out', 'return': 'Taken back', 'move': 'Moved', 'consume': 'Used', 'adjust': 'Counted', 'receive': 'Added'};
  late DateTime from = DateTime(DateTime.now().year, DateTime.now().month);
  late DateTime to = DateTime.now();
  late Future<(List<Rec>, List<Rec>)> data = _load();
  late final placeNames = {for (final p in widget.refs.places) p['id'] as int: widget.refs.placeName(p['id'] as int)};
  String? item, place, kind;
  String person = '', course = '';

  String _date(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  Future<(List<Rec>, List<Rec>)> _load() => (widget.loader ?? movementsIn)(_date(from), _date(to));

  /// On a phone a filter takes the whole row; beside others it is 200 wide.
  double _wide(BuildContext context) => MediaQuery.sizeOf(context).width < 600 ? double.infinity : 200;

  Widget _drop(String label, String? value, Iterable<String> options, void Function(String?) set, {Map<String, String> words = const {}}) => SizedBox(width: _wide(context), child: DropdownButtonFormField<String?>(
        isExpanded: true, initialValue: value, style: Theme.of(context).textTheme.bodyLarge, decoration: InputDecoration(labelText: label),
        items: [const DropdownMenuItem<String?>(value: null, child: Text('All')), for (final o in options) DropdownMenuItem<String?>(value: o, child: Text(words[o] ?? o, overflow: TextOverflow.ellipsis))],
        onChanged: (v) => setState(() => set(v)),
      ));

  Widget _text(String label, void Function(String) set) => SizedBox(width: _wide(context), child: TextField(decoration: InputDecoration(labelText: label), onChanged: (v) => setState(() => set(v))));

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Loans & movements report')),
        body: FutureBuilder<(List<Rec>, List<Rec>)>(
          future: data,
          builder: (context, snap) {
            if (snap.hasError) return Center(child: Text('Could not load: ${snap.error}'));
            final loaded = snap.data;
            if (loaded == null) return const Center(child: CircularProgressIndicator());
            final refs = widget.refs;
            final all = movementRows(loaded.$1, people: refs.people, placeNames: placeNames, itemNames: refs.itemNames, assets: refs.assets, activities: loaded.$2);
            final rows = filterRows(all, item: item, person: person, place: place, kind: kind, course: course);
            return SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(padding: const EdgeInsets.all(kSpace16), child: Wrap(spacing: kSpace12, runSpacing: kSpace12, crossAxisAlignment: WrapCrossAlignment.center, children: [
                ConstrainedBox(constraints: const BoxConstraints(maxWidth: 412), child: PeriodFields(from: from, to: to, onChanged: (a, b) => setState(() { from = a; to = b; data = _load(); }))),
                _drop('Item', item, {...refs.itemNames.values}.toList()..sort(), (v) => item = v),
                _text('Person', (v) => person = v),
                _drop('Place', place, {...placeNames.values}.toList()..sort(), (v) => place = v),
                _drop('Kind', kind, kinds.keys, (v) => kind = v, words: kinds),
                _text('Course', (v) => course = v),
                FilledButton.icon(
                  onPressed: () => (widget.download ?? downloadText)('movements_${_date(from)}_${_date(to)}.csv', reportCsv(rows, columns: movementColumns), 'text/csv'),
                  icon: const Icon(Icons.download), label: const Text('Download CSV'),
                ),
              ])),
              Padding(padding: const EdgeInsets.symmetric(horizontal: kSpace16), child: Text(rows.isEmpty ? 'No movements in this period' : rows.length == 1 ? '1 movement' : '${rows.length} movements')),
              if (rows.isNotEmpty) WideTable(child: DataTable(
                columns: [for (final c in movementColumns) DataColumn(label: Text(columnName(c)))],
                rows: [for (final row in rows) DataRow(cells: [for (final c in movementColumns) DataCell(Text(switch (c) { 'kind' => kinds[row[c]] ?? '${row[c]}', 'date' => dayLabel(DateTime.parse(row[c] as String)), _ => '${row[c] ?? ''}' }))])],
              )),
            ]));
          },
        ),
      );
}
