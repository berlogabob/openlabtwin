// What is wrong now (view `alerts`): the lab computer and its jobs, the TV, the video wall, late kits, open requests.
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'data.dart';
import 'logic.dart';
import 'ui.dart';

/// The list itself, urgent first; [onOpen] gets the area of the row that was tapped, and is not asked for the lab computer.
class AlertList extends StatelessWidget {
  const AlertList({super.key, required this.rows, this.onOpen});
  final List<Rec> rows;
  final void Function(String area)? onOpen;

  @override
  Widget build(BuildContext context) => ListView(
    children: [
      if (rows.isEmpty) const StatusLine('Nothing is wrong.', tone: Tone.good),
      for (final r in sortAlerts(rows))
        ListTile(
          leading: Icon(
            switch (r['level']) {
              'urgent' => Icons.error,
              'warning' => Icons.warning_amber,
              _ => Icons.info,
            },
            color: toneColor(context, switch (r['level']) {
              'urgent' => Tone.bad,
              'warning' => Tone.warn,
              _ => Tone.info,
            }),
          ),
          title: Text(alertTitle(r)),
          subtitle: alertLine(r).isEmpty ? null : Text(alertLine(r)),
          trailing: r['area'] == 'node' || onOpen == null ? null : const Icon(Icons.chevron_right),
          onTap: r['area'] == 'node' || onOpen == null ? null : () => onOpen!('${r['area']}'),
        ),
    ],
  );
}

class AlertsPage extends StatefulWidget {
  const AlertsPage({super.key, this.onOpen, this.loader});
  final void Function(String area)? onOpen;
  final Future<List<Rec>> Function()? loader;
  @override
  State<AlertsPage> createState() => _AlertsPageState();
}

class _AlertsPageState extends State<AlertsPage> {
  late Future<List<Rec>> data = (widget.loader ?? alertRows)();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Alerts'),
      actions: [
        IconButton(
          tooltip: 'Check again',
          icon: const Icon(Icons.refresh),
          onPressed: () => setState(() => data = (widget.loader ?? alertRows)()),
        ),
      ],
    ),
    body: FutureBuilder(
      future: data,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        return PageBody(
          child: snap.hasError
              ? ListView(children: [notReady(snap.error, 'Alerts are')])
              : AlertList(rows: snap.data!, onOpen: widget.onOpen),
        );
      },
    ),
  );
}

/// What to say when a page could not load: its view may not be in the database yet (PostgREST: no such table).
Widget notReady(Object? e, String what) => ListTile(
  title: Text(
    e is PostgrestException && (e.code == 'PGRST205' || e.code == '42P01')
        ? '$what not switched on yet: the database is waiting for an update.'
        : 'Could not load: $e',
  ),
);
