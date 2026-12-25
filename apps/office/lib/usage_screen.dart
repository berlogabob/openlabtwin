// Usage for the thesis and for buying: the archive and live loans together (views usage_by_item, usage_by_course, peak_on_loan).
import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'logic.dart';
import 'report_screen.dart';
import 'ui.dart';

class UsageScreen extends StatefulWidget {
  const UsageScreen({super.key, required this.refs});
  final Refs refs;

  @override
  State<UsageScreen> createState() => _UsageScreenState();
}

class _UsageScreenState extends State<UsageScreen> {
  late Future<(List<Rec>, List<Rec>, List<Rec>)> data = _load();
  Future<(List<Rec>, List<Rec>, List<Rec>)> _load() async => (await usageByItem(), await usageByCourse(), await peakOnLoan());

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Usage'), actions: [IconButton(tooltip: 'Equipment requests report', icon: const Icon(Icons.assignment_outlined), onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ReportScreen(refs: widget.refs)))), IconButton(tooltip: 'Reload', icon: const Icon(Icons.refresh), onPressed: () => setState(() { data = _load(); }))]),
        body: FutureBuilder<(List<Rec>, List<Rec>, List<Rec>)>(
          future: data,
          builder: (context, snap) {
            if (snap.hasError) return Center(child: Text('Could not load: ${snap.error}'));
            final loaded = snap.data;
            if (loaded == null) return const Center(child: CircularProgressIndicator());
            final (items, courses, peaks) = loaded;
            return PageBody(child: ListView(padding: const EdgeInsets.only(bottom: kSpace16), children: [
              const SectionTitle('Used most'),
              if (items.isEmpty) const ListTile(title: Text('No loans yet.')),
              for (final r in topItems(items)) ListTile(title: Text(r.name), trailing: Text('${r.units} lent'), subtitle: Text('${r.archive} on paper forms, ${r.live} in the office')),
              const SectionTitle('Ran out: buy more?'),
              if (buyList(peaks).isEmpty) const ListTile(title: Text('Nothing ran out.')),
              for (final r in buyList(peaks)) ListTile(title: Text(r['name'] as String), subtitle: Text('Most out at once: ${r['peak']}'), trailing: Text('Owned ${r['owned']}')),
              const SectionTitle('By course'),
              if (courses.isEmpty) const ListTile(title: Text('No loans for a course yet.')),
              for (final r in ([...courses]..sort((a, b) => (b['units'] as num).compareTo(a['units'] as num))).take(20))
                ListTile(title: Text('${r['course']} · ${r['name']}'), trailing: Text('${r['units']} lent')),
            ]));
          },
        ),
      );
}
