// Paper loan archive: the digitised collections to look at (lines as checked text, with a search), and the sheets the
// node's reader has read, checked one by one against their photo, then approved as loans.
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'data.dart';
import 'inventory.dart';
import 'logic.dart';
import 'pick.dart';
import 'ui.dart';

/// The archive's front page: sheets waiting for a check, then the collections.
class ArchiveScreen extends StatefulWidget {
  const ArchiveScreen({super.key, required this.refs, this.sheets = archiveSheets, this.collections = archiveCollections});
  final Refs refs;
  final Future<List<Rec>> Function() sheets, collections;

  @override
  State<ArchiveScreen> createState() => _ArchiveScreenState();
}

class _ArchiveScreenState extends State<ArchiveScreen> {
  late Future<(List<Rec>, List<Rec>?)> data = _load();

  // the collections come from a newer view: until the database has it, the page still shows what waits for a check
  Future<(List<Rec>, List<Rec>?)> _load() async {
    final sheets = await widget.sheets();
    try {
      return (sheets, await widget.collections());
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST205' || e.code == '42P01') return (sheets, null);
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Paper archive'), actions: [IconButton(tooltip: 'Reload', icon: const Icon(Icons.refresh), onPressed: () => setState(() { data = _load(); }))]),
        body: FutureBuilder<(List<Rec>, List<Rec>?)>(
          future: data,
          builder: (context, snap) {
            if (snap.hasError) return Center(child: Text('Could not load: ${snap.error}'));
            if (snap.data == null) return const Center(child: CircularProgressIndicator());
            final (sheets, collections) = snap.data!;
            final toCheck = sheets.where((r) => r['status'] == 'extracted').length;
            return PageBody(
              child: ListView(children: [
                ListTile(
                  leading: const Icon(Icons.fact_check_outlined),
                  title: Text(toCheck == 0 ? 'Nothing to check' : toCheck == 1 ? '1 sheet to check' : '$toCheck sheets to check'),
                  subtitle: const Text('Sheets the reader has read, waiting for a person'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    await Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => ArchiveReviewPage(refs: widget.refs, loader: widget.sheets)));
                    setState(() { data = _load(); });
                  },
                ),
                const SectionTitle('Collections'),
                if (collections == null)
                  const ListTile(title: Text('Collections are not switched on yet: the database is waiting for an update.'))
                else if (collections.isEmpty)
                  const ListTile(title: Text('No collection yet. Checked scans appear here after they are sent from the archive.')),
                for (final c in collections ?? const <Rec>[])
                  ListTile(
                    leading: const Icon(Icons.folder_outlined),
                    title: Text(c['collection'] as String),
                    subtitle: Text(collectionLine(c)),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => CollectionPage(refs: widget.refs, collection: c['collection'] as String))),
                  ),
              ]),
            );
          },
        ),
      );
}

/// One collection as checked text: every loan line, with a search by item, course, year or person.
class CollectionPage extends StatefulWidget {
  const CollectionPage({super.key, required this.refs, required this.collection, this.loader});
  final Refs refs;
  final String collection;
  final Future<List<Rec>> Function()? loader; // for tests

  @override
  State<CollectionPage> createState() => _CollectionPageState();
}

class _CollectionPageState extends State<CollectionPage> {
  late final Future<List<Rec>> data = (widget.loader ?? () => archiveLines(widget.collection))();
  String query = '';

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.collection)),
        body: FutureBuilder<List<Rec>>(
          future: data,
          builder: (context, snap) {
            if (snap.hasError) return Center(child: Text('Could not load: ${snap.error}'));
            final all = snap.data;
            if (all == null) return const Center(child: CircularProgressIndicator());
            final items = widget.refs.itemNames;
            final people = {for (final p in widget.refs.people) p['id'] as int: p['name'] as String};
            final found = searchArchive(all, query, items, people);
            return PageBody(
              child: Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(kSpace16, kSpace8, kSpace16, kSpace8),
                  child: TextField(
                    decoration: const InputDecoration(labelText: 'Search by item, course, year or person', prefixIcon: Icon(Icons.search)),
                    onChanged: (v) => setState(() => query = v),
                  ),
                ),
                ListTile(dense: true, title: Text(query.trim().isEmpty ? '${all.length} lines' : '${found.length} of ${all.length} lines')),
                Expanded(
                  child: ListView.builder(
                    itemCount: found.length,
                    itemBuilder: (context, i) {
                      final w = archiveLineWords(found[i], items, people);
                      return ListTile(title: Text(w.title), subtitle: Text(w.detail));
                    },
                  ),
                ),
              ]),
            );
          },
        ),
      );
}

/// The sheets waiting for a check.
class ArchiveReviewPage extends StatefulWidget {
  const ArchiveReviewPage({super.key, required this.refs, this.loader = archiveSheets});
  final Refs refs;
  final Future<List<Rec>> Function() loader;

  @override
  State<ArchiveReviewPage> createState() => _ArchiveReviewPageState();
}

class _ArchiveReviewPageState extends State<ArchiveReviewPage> {
  late Future<List<Rec>> data = widget.loader();

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Sheets to check'), actions: [IconButton(tooltip: 'Reload', icon: const Icon(Icons.refresh), onPressed: () => setState(() { data = widget.loader(); }))]),
        body: FutureBuilder<List<Rec>>(
          future: data,
          builder: (context, snap) {
            if (snap.hasError) return Center(child: Text('Could not load: ${snap.error}'));
            final rows = snap.data;
            if (rows == null) return const Center(child: CircularProgressIndicator());
            final extracted = rows.where((r) => r['status'] == 'extracted').toList().reversed.toList();
            final waiting = rows.where((r) => r['status'] == 'new').length;
            final errors = rows.where((r) => r['error'] != null).length;
            return PageBody(
              child: ListView(children: [
                ListTile(title: Text('$waiting waiting for the reader · $errors with errors')),
                if (extracted.isEmpty) const ListTile(title: Text('Nothing to check.')),
                for (final sheet in extracted)
                  ListTile(
                    leading: const Icon(Icons.description_outlined),
                    title: Text(_extractedName(sheet)),
                    subtitle: Text('${_photoDate(sheet['photo_at'])} · ${_lines(sheet).length == 1 ? '1 line' : '${_lines(sheet).length} lines'} · ${sheet['file_name']}'),
                    onTap: () async {
                      if (await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => SheetPage(refs: widget.refs, sheet: sheet))) == true) {
                        setState(() { data = widget.loader(); });
                      }
                    },
                  ),
              ]),
            );
          },
        ),
      );
}

String _photoDate(Object? value) => value == null ? 'No photo date' : 'Photo of ${dayLabel(DateTime.parse(value as String).toLocal())}';
Map _extracted(Rec sheet) => (sheet['extracted'] as Map?) ?? {};
String _extractedName(Rec sheet) => _extracted(sheet)['name']?.toString() ?? 'Unknown student';
List<Rec> _lines(Rec sheet) => [for (final l in (_extracted(sheet)['lines'] as List?) ?? []) {'item_text': l is Map ? l['text'] : l, 'qty': l is Map ? l['qty'] : 1}];

class SheetPage extends StatefulWidget {
  const SheetPage({super.key, required this.refs, required this.sheet});
  final Refs refs;
  final Rec sheet;

  @override
  State<SheetPage> createState() => _SheetPageState();
}

class _SheetPageState extends State<SheetPage> {
  late final course = TextEditingController(text: _extracted(widget.sheet)['course']?.toString() ?? '');
  late final outOn = TextEditingController(text: _extracted(widget.sheet)['out_on']?.toString() ?? '');
  late final backOn = TextEditingController(text: _extracted(widget.sheet)['back_on']?.toString() ?? '');
  late final lines = _lines(widget.sheet);
  late int? personId = personFor(_extracted(widget.sheet), widget.refs.people.where((p) => p['kind'] == 'student').toList());
  late Future<String?> image = _image();
  bool saving = false;

  Future<String?> _image() async => widget.sheet['image_path'] == null ? null : archiveImageUrl(widget.sheet['image_path'] as String);

  Future<void> _newStudent() async {
    final n = TextEditingController(), number = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('New student'),
        content: Column(mainAxisSize: MainAxisSize.min, spacing: kSpace12, children: [
          TextField(controller: n, decoration: const InputDecoration(labelText: 'Student name')),
          TextField(controller: number, decoration: const InputDecoration(labelText: 'Student number')),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Add'))],
      ),
    );
    if (ok != true || n.text.trim().isEmpty) return;
    try {
      final p = await addPerson(n.text, 'student', '');
      if (number.text.trim().isNotEmpty) await setStudentNumber(p['id'] as int, number.text.trim());
      widget.refs.people.add({...p, if (number.text.trim().isNotEmpty) 'student_number': number.text.trim()});
      setState(() => personId = p['id'] as int);
    } catch (e) {
      if (mounted) say(context, 'Could not add student: $e');
    }
  }

  Future<void> _reject() async {
    if (await confirm(context, 'Reject this sheet?', action: 'Reject', cancel: 'Keep it', detail: 'None of its lines go into the archive.')) await _save(false);
  }

  Future<void> _save(bool approve) async {
    try {
      final loans = sheetLoans(personId: personId, course: course.text, outOn: outOn.text, backOn: backOn.text, lines: lines);
      setState(() => saving = true);
      if (approve) {
        await approveSheet(widget.sheet['id'] as int, loans);
      } else {
        await rejectSheet(widget.sheet['id'] as int);
      }
      if (mounted) Navigator.pop(context, true);
    } on ArgumentError catch (e) {
      if (mounted) say(context, e.message as String);
      setState(() => saving = false);
    } catch (e) {
      if (mounted) say(context, 'Could not save: $e');
      setState(() => saving = false);
    }
  }

  Widget _form(BuildContext context) => ListView(
        padding: const EdgeInsets.all(kSpace16),
        children: [
          Row(children: [
            Expanded(
              child: Pick<int?>(
                label: 'Student',
                value: personId,
                options: [for (final p in widget.refs.people.where((p) => p['kind'] == 'student')) (p['id'] as int, p['name'] as String)],
                onChanged: (v) => setState(() => personId = v),
              ),
            ),
            TextButton(onPressed: _newStudent, child: const Text('New student')),
          ]),
          const SizedBox(height: kSpace12),
          TextField(controller: course, decoration: const InputDecoration(labelText: 'Course')),
          const SizedBox(height: kSpace12),
          _date('Out on', outOn),
          const SizedBox(height: kSpace12),
          _date('Back on', backOn),
          const SizedBox(height: kSpace12),
          for (var i = 0; i < lines.length; i++) _line(i),
          OutlinedButton.icon(onPressed: () => setState(() => lines.add({'item_text': '', 'qty': 1})), icon: const Icon(Icons.add), label: const Text('Add line')),
          ExpansionTile(title: const Text('Transcription'), children: [ListTile(title: Text(widget.sheet['raw_text'] as String? ?? ''))]),
        ],
      );

  /// The date as the reader wrote it; one it could not read stays as it is until a day is picked.
  Widget _date(String label, TextEditingController c) {
    final day = DateTime.tryParse(c.text.trim());
    return PickField(
      label: label,
      value: day == null ? c.text : dayLabel(day),
      icon: Icons.event,
      onClear: () => setState(c.clear),
      onTap: () async {
        final d = await showDatePicker(context: context, initialDate: day ?? DateTime.now(), firstDate: DateTime(2015), lastDate: DateTime(2035));
        if (d != null) setState(() => c.text = isoDate(d));
      },
    );
  }

  Widget _line(int index) {
    final line = lines[index];
    // kept on the line, so a redraw neither asks the database again nor resets what was typed
    final text = line['_text'] ??= TextEditingController(text: line['item_text']?.toString() ?? '');
    final qty = line['_qty'] ??= TextEditingController(text: '${line['qty'] ?? 1}');
    return FutureBuilder<List<Rec>>(
      future: line['_matches'] ??= matchItem(line['item_text']?.toString() ?? ''),
      builder: (context, snap) {
        final matches = snap.data ?? [];
        if (line['item_id'] == null && line['item_chosen'] != true && matches.isNotEmpty && (matches.first['score'] as num) >= .5) line['item_id'] = matches.first['id'];
        final values = [for (final m in matches) m['id'] as int];
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(kSpace8),
            child: Column(spacing: kSpace12, children: [
              Row(spacing: kSpace8, children: [
                Expanded(child: TextField(controller: text, decoration: const InputDecoration(labelText: 'Item text'), onChanged: (v) => line['item_text'] = v)),
                SizedBox(width: 72, child: TextField(controller: qty, decoration: const InputDecoration(labelText: 'Qty'), keyboardType: TextInputType.number, onChanged: (v) => line['qty'] = num.tryParse(v) ?? 1)),
                IconButton(tooltip: 'Remove line', icon: const Icon(Icons.delete_outline), onPressed: () => setState(() => lines.removeAt(index))),
              ]),
              Pick<int?>(
                label: 'Item',
                value: values.contains(line['item_id']) ? line['item_id'] as int : null,
                nullText: 'No item (keep the text)',
                options: [for (final m in matches) (m['id'] as int, m['name'] as String)],
                onChanged: (v) => setState(() {
                  line['item_chosen'] = true;
                  line['item_id'] = v;
                }),
              ),
            ]),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(_extractedName(widget.sheet))),
        bottomNavigationBar: ActionBar(children: [
          OutlinedButton(onPressed: saving ? null : _reject, child: const Text('Reject')),
          FilledButton(onPressed: saving ? null : () => _save(true), child: const Text('Approve')),
        ]),
        body: LayoutBuilder(builder: (context, box) {
          final form = _form(context);
          final picture = FutureBuilder<String?>(future: image, builder: (context, snap) => snap.data == null ? const Center(child: Text('No image')) : InteractiveViewer(child: Image.network(snap.data!, fit: BoxFit.contain)));
          if (widget.sheet['image_path'] == null) return PageBody(child: form);
          return box.maxWidth >= 700 ? Row(children: [Expanded(child: picture), Expanded(child: form)]) : Column(children: [Expanded(child: picture), Expanded(child: form)]);
        }),
      );
}
