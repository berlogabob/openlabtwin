import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'download.dart';
import 'logic.dart' show dayLabel;
import 'report_logic.dart';
import 'ui.dart';

typedef ReportLoader = Future<(List<Rec>, List<Rec>, List<Rec>)> Function(String from, String to);

class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key, required this.refs, this.loader = reportSource});
  final Refs refs;
  final ReportLoader loader;

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  late DateTime from = DateTime(DateTime.now().year, DateTime.now().month);
  late DateTime to = DateTime.now();
  late Future<(List<Rec>, List<Rec>, List<Rec>)> data = _load();

  String _date(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  Future<(List<Rec>, List<Rec>, List<Rec>)> _load() => widget.loader(_date(from), _date(to));

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Equipment requests report'), actions: [IconButton(tooltip: 'Reload', icon: const Icon(Icons.refresh), onPressed: () => setState(() { data = _load(); }))]),
        body: FutureBuilder<(List<Rec>, List<Rec>, List<Rec>)>(
          future: data,
          builder: (context, snap) {
            if (snap.hasError) return Center(child: Text('Could not load: ${snap.error}'));
            final loaded = snap.data;
            if (loaded == null) return const Center(child: CircularProgressIndicator());
            final (activities, lines, movements) = loaded;
            final rows = bookingReport(activities: activities, lines: lines, movements: movements, people: widget.refs.people, itemNames: widget.refs.itemNames, from: _date(from), to: _date(to));
            final outstanding = rows.fold<num>(0, (sum, row) => sum + (row['outstanding'] as num));
            const columns = ['date', 'title', 'requester', 'items', 'status', 'issued', 'returned', 'outstanding', 'state'];
            return Column(children: [
              Padding(padding: const EdgeInsets.all(kSpace16), child: Align(alignment: Alignment.centerLeft, child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 412),
                child: PeriodFields(from: from, to: to, onChanged: (a, b) => setState(() { from = a; to = b; data = _load(); })),
              ))),
              Padding(padding: const EdgeInsets.symmetric(horizontal: kSpace16), child: Align(alignment: Alignment.centerLeft, child: Text('${rows.length == 1 ? '1 request' : '${rows.length} requests'}, $outstanding outstanding'))),
              Expanded(child: WideTable(child: SingleChildScrollView(child: DataTable(
                columns: [for (final c in columns) DataColumn(label: Text(columnName(c)))],
                rows: [for (final row in rows) DataRow(cells: [for (final c in columns) DataCell(Text(switch (c) { 'date' => dayLabel(DateTime.parse(row[c] as String)), 'status' || 'state' => capital(row[c] as String), _ => '${row[c] ?? ''}' }))])],
              )))),
              ActionBar(children: [FilledButton.icon(
                onPressed: () => downloadText('equipment-requests-${_date(from)}-${_date(to)}.csv', reportCsv(rows), 'text/csv'),
                icon: const Icon(Icons.download), label: const Text('Download CSV'),
              )]),
            ]);
          },
        ),
      );
}
