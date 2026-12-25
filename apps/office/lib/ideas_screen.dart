// Idea hub, staff side: the idea bank (new / approved / archived), the AI's version, matches, workshop flag.
import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'logic.dart';
import 'ui.dart';

class IdeasScreen extends StatefulWidget {
  const IdeasScreen({super.key});

  @override
  State<IdeasScreen> createState() => _IdeasScreenState();
}

class _IdeasScreenState extends State<IdeasScreen> {
  String status = 'new', filter = '';
  late Future<List<Rec>> rows = ideas(status);
  Map<String, int>? counts;

  @override
  void initState() {
    super.initState();
    _loadCounts();
  }

  Future<void> _loadCounts() async {
    try {
      final c = await ideaCounts();
      if (mounted) setState(() => counts = c);
    } catch (_) {} // the buttons just show no number
  }

  String _label(String name, String key) => counts == null ? name : '$name ${counts![key]}';

  void _reload() {
    setState(() => rows = ideas(status));
    _loadCounts();
  }

  bool _hit(Rec i) {
    final q = filter.trim().toLowerCase();
    if (q.isEmpty) return true;
    return [i['ai_title'], i['body'], ...(i['ai_keywords'] as List? ?? const [])].any((x) => '${x ?? ''}'.toLowerCase().contains(q));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Ideas'), actions: [IconButton(tooltip: 'Reload', icon: const Icon(Icons.refresh), onPressed: _reload)]),
        body: PageBody(child: Column(children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: kSpace16, vertical: kSpace12),
            child: Wrap(spacing: kSpace12, runSpacing: kSpace8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              SegmentedButton<String>(
                segments: [
                  ButtonSegment(value: 'new', label: Text(_label('New', 'new'))),
                  ButtonSegment(value: 'approved', label: Text(_label('Approved', 'approved'))),
                  ButtonSegment(value: 'archived', label: Text(_label('Archived', 'archived'))),
                ],
                selected: {status},
                onSelectionChanged: (v) => setState(() {
                  status = v.first;
                  rows = ideas(status);
                }),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 260),
                child: TextField(decoration: const InputDecoration(labelText: 'Filter by keyword'), onChanged: (v) => setState(() => filter = v)),
              ),
            ]),
          ),
          Expanded(
            child: FutureBuilder(
              future: rows,
              builder: (context, snap) {
                if (snap.hasError) return Center(child: Text('Could not load: ${snap.error}'));
                final list = snap.data?.where(_hit).toList();
                if (list == null) return const Center(child: CircularProgressIndicator());
                if (list.isEmpty) return const Center(child: Text('No ideas here.'));
                return ListView(children: [
                  for (final i in list)
                    ListTile(
                      leading: Icon(i['workshop'] == true ? Icons.school : Icons.lightbulb_outline),
                      title: Text((i['ai_title'] as String?) ?? _firstWords(i['body'] as String)),
                      subtitle: Text([
                        (i['people'] as Rec)['name'],
                        dayLabel(DateTime.parse(i['created_at'] as String).toLocal()),
                        ...[((i['ai_keywords'] as List?) ?? const []).join(', ')].where((s) => s.isNotEmpty),
                      ].join(' · ')),
                      onTap: () async {
                        await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => IdeaPage(id: i['id'] as int)));
                        _reload();
                      },
                    ),
                ]);
              },
            ),
          ),
        ])),
      );
}

/// An idea the AI has not read yet has no title: its own first words stand in.
String _firstWords(String body) => body.length <= 60 ? body : '${body.substring(0, 60).trimRight()}…';

class IdeaPage extends StatefulWidget {
  const IdeaPage({super.key, required this.id});
  final int id;

  @override
  State<IdeaPage> createState() => _IdeaPageState();
}

class _IdeaPageState extends State<IdeaPage> {
  Rec? idea;
  List<Rec> matches = [], past = [];
  final title = TextEditingController(), summary = TextEditingController(), keywords = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final i = await idea1(widget.id);
    final m = await ideaMatches(widget.id);
    final p = await personIdeas(i['person_id'] as int);
    setState(() {
      idea = i;
      matches = m;
      past = [for (final x in p) if (x['id'] != widget.id) x];
      title.text = (i['ai_title'] as String?) ?? '';
      summary.text = (i['ai_summary'] as String?) ?? '';
      keywords.text = ((i['ai_keywords'] as List?) ?? const []).join(', ');
    });
  }

  Future<void> _set(Rec change, String said) async {
    try {
      await updateIdea(widget.id, change);
      await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(said)));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final i = idea;
    if (i == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final person = i['people'] as Rec;
    return Scaffold(
      appBar: AppBar(title: Text((i['ai_title'] as String?) ?? 'Idea'), actions: [
        PopupMenuButton<VoidCallback>(
          tooltip: 'More',
          onSelected: (run) => run(),
          itemBuilder: (_) => [
            PopupMenuItem(value: () => _set({'ai_done_at': null}, 'The AI reads it again on its next run.'), child: const Text('Let the AI read it again')),
            if (i['status'] != 'archived') PopupMenuItem(value: () => _set({'status': 'archived'}, 'Archived.'), child: const Text('Archive')),
          ],
        ),
      ]),
      body: PageBody(child: ListView(padding: const EdgeInsets.all(kSpace16), children: [
        SelectionArea(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('From: ${person['name']}'),
          if (person['email'] != null) Text('Email: ${person['email']}'),
          if (person['student_number'] != null) Text('Student number: ${person['student_number']}'),
        ])),
        Text('Status: ${i['status']}${i['workshop'] == true ? ', in the workshop bank' : ''}'),
        const SizedBox(height: kSpace12),
        const SectionTitle('What they wrote', indent: 0),
        SelectionArea(child: Text(i['body'] as String)),
        if (i['can_bring'] != null) Text('Can bring: ${i['can_bring']}'),
        if (i['looking_for'] != null) Text('Looking for: ${i['looking_for']}'),
        if (i['link'] != null) SelectionArea(child: Text('Link: ${i['link']}')),
        const Divider(height: 32),
        Text(i['ai_done_at'] == null ? 'The AI has not read it yet (the lab PC runs it every 15 minutes).' : 'AI version (${i['ai_model']}), editable',
            style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: kSpace12),
        TextField(controller: title, decoration: const InputDecoration(labelText: 'Title')),
        const SizedBox(height: kSpace12),
        TextField(controller: summary, decoration: const InputDecoration(labelText: 'Summary'), maxLines: 3),
        const SizedBox(height: kSpace12),
        TextField(controller: keywords, decoration: const InputDecoration(labelText: 'Keywords, comma-separated')),
        const SizedBox(height: kSpace12),
        Wrap(spacing: kSpace8, runSpacing: kSpace8, children: [
          FilledButton(
            onPressed: () => _set({
              'ai_title': title.text.trim(),
              'ai_summary': summary.text.trim(),
              'ai_keywords': [for (final k in keywords.text.split(',')) if (k.trim().isNotEmpty) k.trim().toLowerCase()],
            }, 'Saved.'),
            child: const Text('Save'),
          ),
          if (i['status'] != 'approved')
            FilledButton.tonal(onPressed: () => _set({'status': 'approved'}, 'Approved: it is matched on the next AI run.'), child: const Text('Approve')),
          TextButton(
            onPressed: () => _set({'workshop': !(i['workshop'] as bool)}, i['workshop'] == true ? 'Removed from the workshop bank.' : 'Added to the workshop bank.'),
            child: Text(i['workshop'] == true ? 'Remove from workshops' : 'Add to workshops'),
          ),
        ]),
        const Divider(height: 32),
        SectionTitle('Matches (${matches.length})', indent: 0),
        if (matches.isEmpty) const Text('None yet. Matches are made between approved ideas on each AI run.'),
        for (final m in matches)
          Builder(builder: (context) {
            final other = (m['idea_a'] == widget.id ? m['b'] : m['a']) as Rec;
            return ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('${other['ai_title'] ?? 'An idea'} · ${(other['people'] as Rec)['name']}'),
              subtitle: Text('${matchWords(m)}'
                  '${m['a_connect'] == true && m['b_connect'] == true ? ' · connected' : ''}'),
            );
          }),
        if (past.isNotEmpty) ...[
          const Divider(height: 32),
          SectionTitle('Their other ideas (${past.length})', indent: 0),
          for (final x in past) Text('${dayLabel(DateTime.parse(x['created_at'] as String).toLocal())} · ${capital(x['status'] as String)} · ${x['ai_title'] ?? x['body']}'),
        ],
      ])),
    );
  }
}
