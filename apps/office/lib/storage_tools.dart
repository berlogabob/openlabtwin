import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'data.dart';
import 'inventory.dart';
import 'logic.dart';
import 'places.dart';
import 'pairing_screen.dart';
import 'archive_screen.dart';
import 'usage_screen.dart';
import 'movements_report_screen.dart';
import 'ui.dart';

class StorageTools extends StatelessWidget {
  const StorageTools({super.key, required this.refs});
  final Refs refs;
  @override
  Widget build(BuildContext context) {
    ListTile tool(IconData icon, String title, Widget Function() page) => ListTile(
      leading: Icon(icon),
      title: Text(title),
      onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page())),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Tools')),
      body: PageBody(child: ListView(
        children: [
          const SectionTitle('Stock and loans'),
          ListTile(
            leading: const Icon(Icons.swap_horiz),
            title: const Text('Record movement'),
            onTap: () => recordMovement(context, refs),
          ),
          tool(Icons.error_outline, 'Needs attention', () => NeedsAttentionPage(refs: refs)),
          tool(Icons.schedule, 'Late returns', () => LateLoansPage(refs: refs)),
          tool(Icons.checklist, 'Count due', () => PlacesDuePage(refs: refs)),
          const SectionTitle('Set up'),
          tool(Icons.place_outlined, 'Places', () => PlacesPage(refs: refs)),
          tool(Icons.link, 'Pair boxes and consoles', () => const PairingPage()),
          const SectionTitle('Records and reports'),
          tool(Icons.folder_outlined, 'Archive', () => ArchiveScreen(refs: refs)),
          tool(Icons.bar_chart, 'Usage', () => UsageScreen(refs: refs)),
          tool(Icons.assignment_outlined, 'Loans & movements report', () => MovementsReportScreen(refs: refs)),
        ],
      )),
    );
  }
}

class NeedsAttentionPage extends StatefulWidget {
  const NeedsAttentionPage({super.key, required this.refs, this.loader});
  final Refs refs;
  final Future<List<Rec>> Function()? loader;
  @override
  State<NeedsAttentionPage> createState() => _NeedsAttentionPageState();
}

class _NeedsAttentionPageState extends State<NeedsAttentionPage> {
  late final refs = widget.refs;
  late Future<List<Rec>> data = (widget.loader ?? storageIssues)();
  void _reload() => setState(() {
    data = (widget.loader ?? storageIssues)();
  });
  Future<void> _merge(Rec issue) async {
    final a = issue['a_id'] as int, b = issue['b_id'] as int;
    final keep = await showDialog<int>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Same thing? Keep which name'),
        children: [
          for (final id in [a, b])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, id),
              child: Text(refs.itemNames[id] ?? 'item $id'),
            ),
        ],
      ),
    );
    if (keep == null) return;
    try {
      await mergeItems(keep, [keep == a ? b : a]);
      refs.items.removeWhere((i) => i['id'] == (keep == a ? b : a));
      for (final x in refs.assets) {
        if (x['item_id'] == (keep == a ? b : a)) x['item_id'] = keep;
      }
      if (mounted) say(context, 'Merged into ${refs.itemNames[keep]}.');
      _reload();
    } catch (e) {
      if (mounted) say(context, 'Could not merge: $e');
    }
  }

  Future<void> _waive(Rec issue) async {
    try {
      final key = issue['key'] as String;
      await waiveIssue(key, refs.me);
      _reload();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(issue['code'] == 'possible_duplicate' ? 'Marked as not the same.' : 'Dismissed.'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () async {
              try {
                await unwaiveIssue(key);
                _reload();
              } catch (e) {
                if (mounted) say(context, 'Could not undo: $e');
              }
            },
          ),
        ));
    } catch (e) {
      if (mounted) say(context, 'Could not dismiss: $e');
    }
  }

  Widget _issue(Rec i) {
    final code = i['code'] as String;
    final placeIssue = code == 'never_counted' || code == 'stale_count';
    return ListTile(
      dense: true,
      leading: Icon(Icons.error_outline, color: toneColor(context, Tone.warn)),
      title: Text(i['detail'] as String),
      subtitle: Text(capital(code.replaceAll('_', ' '))),
      onTap: placeIssue
          ? () async {
              final p = refs.places
                  .where((p) => p['id'] == i['a_id'])
                  .firstOrNull;
              if (p == null) return;
              await Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => PlacePage(refs: refs, place: p),
                ),
              );
              _reload();
            }
          : null,
      trailing: Wrap(
        children: [
          if (code == 'possible_duplicate')
            TextButton(onPressed: () => _merge(i), child: const Text('Merge')),
          TextButton(
            onPressed: () => _waive(i),
            child: Text(
              code == 'possible_duplicate' ? 'Not the same' : 'Dismiss',
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Needs attention')),
    body: FutureBuilder<List<Rec>>(
      future: data,
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(child: Text('Could not load: ${snap.error}'));
        }
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.data!.isEmpty) {
          return const Center(child: Text('Nothing needs attention.'));
        }
        return PageBody(child: ListView(children: [for (final i in snap.data!) _issue(i)]));
      },
    ),
  );
}

/// Kits still out a day after they were due, oldest first: who to ask.
class LateLoansPage extends StatefulWidget {
  const LateLoansPage({super.key, required this.refs, this.loader});
  final Refs refs;
  final Future<List<Rec>> Function()? loader;
  @override
  State<LateLoansPage> createState() => _LateLoansPageState();
}

class _LateLoansPageState extends State<LateLoansPage> {
  late final Future<List<Rec>> data = widget.loader == null
      ? lateLoans()
      : widget.loader!();

  String _name(Object? id) =>
      widget.refs.people.where((p) => p['id'] == id).firstOrNull?['name']
          as String? ??
      'Someone';

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Late returns')),
    body: FutureBuilder(
      future: data,
      builder: (context, snap) {
        if (snap.hasError) {
          final e = snap.error;
          // the list's view is not in the database yet (PostgREST: no such table)
          final waiting =
              e is PostgrestException &&
              (e.code == 'PGRST205' || e.code == '42P01');
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(kSpace16),
              child: Text(
                waiting
                    ? 'Late returns are not switched on yet: the database is waiting for an update.'
                    : 'Could not load: $e',
              ),
            ),
          );
        }
        final rows = snap.data;
        if (rows == null) {
          return const Center(child: CircularProgressIndicator());
        }
        return PageBody(child: ListView(
          children: [
            if (rows.isEmpty) const ListTile(title: Text('Nothing is late.')),
            for (final r in rows)
              ListTile(
                title: Text(_name(r['person_id'])),
                subtitle: Text(lateLine(r)),
              ),
          ],
        ));
      },
    ),
  );
}

/// Places whose count is due, never counted ones first: tap one to count it.
class PlacesDuePage extends StatefulWidget {
  const PlacesDuePage({super.key, required this.refs, this.loader});
  final Refs refs;
  final Future<List<Rec>> Function()? loader;
  @override
  State<PlacesDuePage> createState() => _PlacesDuePageState();
}

class _PlacesDuePageState extends State<PlacesDuePage> {
  late Future<List<Rec>> data = (widget.loader ?? placesDue)();

  Future<void> _open(Object? id) async {
    final place = widget.refs.places.where((p) => p['id'] == id).firstOrNull;
    if (place == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => PlacePage(refs: widget.refs, place: place)),
    );
    if (mounted) {
      setState(() {
        data = (widget.loader ?? placesDue)();
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Count due')),
    body: FutureBuilder(
      future: data,
      builder: (context, snap) {
        if (snap.hasError) {
          final e = snap.error;
          // the list's view is not in the database yet (PostgREST: no such table)
          final waiting =
              e is PostgrestException &&
              (e.code == 'PGRST205' || e.code == '42P01');
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(kSpace16),
              child: Text(
                waiting
                    ? 'Not switched on yet: the database is waiting for an update.'
                    : 'Could not load: $e',
              ),
            ),
          );
        }
        final rows = snap.data;
        if (rows == null) {
          return const Center(child: CircularProgressIndicator());
        }
        return PageBody(child: ListView(
          children: [
            if (rows.isEmpty) const ListTile(title: Text('Nothing is due for a count.')),
            for (final r in rows)
              ListTile(
                title: Text(r['code'] == null ? '${r['name']}' : '${r['code']} · ${r['name']}'),
                subtitle: Text(dueLine(r)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _open(r['place_id']),
              ),
          ],
        ));
      },
    ),
  );
}
