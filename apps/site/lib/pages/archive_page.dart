// Public totals of the paper loan archive (/archive/): reads data/archive.json, which exists only while the lab has
// switched the numbers on. No page links here.
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import '../archive.dart';
import '../pick.dart';

@client
class ArchivePage extends StatefulComponent {
  const ArchivePage({super.key});

  @override
  State<ArchivePage> createState() => ArchivePageState();
}

class ArchivePageState extends State<ArchivePage> {
  ArchiveTotals? totals;
  String? message;
  final picked = <String>[];
  String draft = '';

  @override
  void initState() {
    super.initState();
    if (kIsWeb) _load();
  }

  Future<void> _load() async {
    try {
      final r = await http.get(Uri.parse('data/archive.json'), headers: {'Cache-Control': 'no-cache'});
      if (r.statusCode == 404) return setState(() => message = noNumbers);
      if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
      final t = ArchiveTotals.parse(utf8.decode(r.bodyBytes));
      setState(() => totals = t);
    } catch (_) {
      setState(() => message = 'Could not load the numbers.');
    }
  }

  @override
  Component build(BuildContext context) {
    final t = totals;
    return div(classes: 'book', [
      header([
        h1([a(href: 'archive/', [.text('Loan archive')])]),
        nav([a(href: './', [.text('Schedule')])]),
      ]),
      main_([
        if (t == null)
          p(classes: 'status', [.text(message ?? 'Loading…')])
        else ...[
          p([.text('Totals from the lab’s old paper loan sheets.')]),
          p(classes: 'status', [.text(t.summary)]),
          if (t.items.isNotEmpty) ...[
            h2([.text('Lent most')]),
            div(classes: 'form', [
              ChipPicker(
                id: 'item',
                caption: 'Item',
                options: [for (final i in t.items) i.$1],
                picked: picked,
                draft: draft,
                onDraft: (v) => setState(() => draft = v),
                onAdd: (v) => setState(() {
                  if (!picked.contains(v)) picked.add(v);
                  draft = '';
                }),
                onRemove: (v) => setState(() => picked.remove(v)),
              ),
            ]),
            ul([for (final i in t.pick([...picked, if (draft.isNotEmpty) draft])) li([.text('${i.$1}: ${i.$2} loans')])]),
          ],
          if (t.years.isNotEmpty) ...[
            h2([.text('Loans per year')]),
            ul([for (final y in t.years) li([.text('${y.$1}: ${y.$2}')])]),
          ],
        ],
      ]),
    ]);
  }
}
