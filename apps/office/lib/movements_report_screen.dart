import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'download.dart';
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
  static const kinds = ['issue', 'return', 'move', 'consume', 'adjust', 'receive'];
  late DateTime from = DateTime(DateTime.now().year, DateTime.now().month);
  late DateTime to = DateTime.now();
  late Future<(List<Rec>, List<Rec>)> data = _load();
  late final placeNames = {for (final p in widget.refs.places) p['id'] as int: widget.refs.placeName(p['id'] as int)};
  String? item, place, kind;
  String person = '', course = '';

  String _date(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  Future<(List<Rec>, List<Rec>)> _load() => (widget.loader ?? movementsIn)(_date(from), _date(to));

  Future<void> _pick(bool start) async {
    final selected = await showDatePicker(context: context, initialDate: start ? from : to, firstDate: DateTime(2000), lastDate: DateTime(2100));
    if (selected != null) setState(() { if (start) { from = selected; } else { to = selected; } data = _load(); });
  }

  Widget _drop(String label, String? value, Iterable<String> options, void Function(String?) set) => SizedBox(width: 180, child: DropdownButtonFormField<String?>(
        isExpanded: true, initialValue: value, decoration: InputDecoration(labelText: label),
        items: [const DropdownMenuItem<String?>(value: null, child: Text('All')), for (final o in options) DropdownMenuItem<String?>(value: o, child: Text(o))],
        onChanged: (v) => setState(() => set(v)),
      ));

  Widget _text(String label, void Function(String) set) => SizedBox(width: 180, child: TextField(decoration: InputDecoration(labelText: label), onChanged: (v) => setState(() => set(v))));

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
              Padding(padding: const EdgeInsets.all(kSpace8), child: Wrap(spacing: kSpace8, runSpacing: kSpace8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                OutlinedButton(onPressed: () => _pick(true), child: Text('From ${_date(from)}')),
                OutlinedButton(onPressed: () => _pick(false), child: Text('To ${_date(to)}')),
                _drop('Item', item, {...refs.itemNames.values}.toList()..sort(), (v) => item = v),
                _text('Person', (v) => person = v),
                _drop('Place', place, {...placeNames.values}.toList()..sort(), (v) => place = v),
                _drop('Kind', kind, kinds, (v) => kind = v),
                _text('Course', (v) => course = v),
                FilledButton.icon(
                  onPressed: () => (widget.download ?? downloadText)('movements_${_date(from)}_${_date(to)}.csv', reportCsv(rows, columns: movementColumns), 'text/csv'),
                  icon: const Icon(Icons.download), label: const Text('Download CSV'),
                ),
              ])),
              Padding(padding: const EdgeInsets.all(kSpace8), child: Text(rows.isEmpty ? 'No movements in this period' : '${rows.length} movements')),
              if (rows.isNotEmpty) SingleChildScrollView(scrollDirection: Axis.horizontal, child: DataTable(
                columns: [for (final c in movementColumns) DataColumn(label: Text(c))],
                rows: [for (final row in rows) DataRow(cells: [for (final c in movementColumns) DataCell(Text('${row[c] ?? ''}'))])],
              )),
            ]));
          },
        ),
      );
}
