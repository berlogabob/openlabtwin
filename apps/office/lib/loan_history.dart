// Every loan of one item, or of everything that left one place: the paper archive and today's movements (view loan_history).
import 'package:material_ui/material_ui.dart';

import 'alerts.dart' show notReady;
import 'data.dart';
import 'logic.dart';
import 'ui.dart';

class LoanHistoryPage extends StatefulWidget {
  const LoanHistoryPage({super.key, required this.refs, required this.title, this.itemId, this.placeIds, this.loader});
  final Refs refs;
  final String title;
  final int? itemId;
  final List<int>? placeIds;
  final Future<List<Rec>> Function()? loader;
  @override
  State<LoanHistoryPage> createState() => _LoanHistoryPageState();
}

class _LoanHistoryPageState extends State<LoanHistoryPage> {
  late final Future<List<Rec>> data = widget.loader?.call() ?? loanHistory(itemId: widget.itemId, placeIds: widget.placeIds);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('Loans: ${widget.title}')),
    body: FutureBuilder(
      future: data,
      builder: (context, snap) {
        if (snap.hasError) return ListView(children: [notReady(snap.error, 'Loans are')]);
        final rows = snap.data;
        if (rows == null) return const Center(child: CircularProgressIndicator());
        final refs = widget.refs;
        String who(Object? id) => id == null
            ? 'Name not known'
            : '${refs.people.where((p) => p['id'] == id).firstOrNull?['name'] ?? 'Someone'}';
        return PageBody(
          child: ListView.builder(
            itemCount: rows.length + 1,
            itemBuilder: (context, i) {
              if (i == 0) return ListTile(title: Text(loanTotals(rows)));
              final r = rows[i - 1];
              return ListTile(
                title: Text([
                  if (widget.itemId == null) refs.itemNames[r['item_id']] ?? '${r['item_text'] ?? 'Item'}',
                  who(r['person_id']),
                ].join(' · ')),
                subtitle: Text(loanLine(r)),
                trailing: Text('${r['qty']}'),
              );
            },
          ),
        );
      },
    ),
  );
}
