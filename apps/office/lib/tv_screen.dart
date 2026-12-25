// TV showcase: the slides the lab TV plays beside the schedule (docs/STAFF-GUIDE.md, "The TV").
import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'inventory.dart' show say;
import 'logic.dart';
import 'ui.dart';

const tvAddress = 'http://192.168.1.131/tv/';
const tvFolder = 'smb://192.168.1.131/tv';
const slideKinds = {
  'media': 'Video or photo',
  'bio': 'Bio',
  'qr': 'QR code',
  'text': 'Text',
  'events': 'Upcoming events (automatic)',
  'ideas': '3 random student ideas (automatic)',
};

/// 389.6 -> '6:30'
String mmss(num s) => '${s ~/ 60}:${(s.round() % 60).toString().padLeft(2, '0')}';

String mediaLabel(Rec m) => '${m['name']}${m['playable'] == true ? '' : " (won't play on the TV)"}';

class TvScreen extends StatefulWidget {
  const TvScreen({super.key});

  @override
  State<TvScreen> createState() => _TvScreenState();
}

class _TvScreenState extends State<TvScreen> {
  List<TvSlide>? slides;
  List<Rec> media = [];
  Rec? status;
  List<Rec> events = [];
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Future.wait([tvSlides(), tvMedia(), tvStatus(), tvEvents()]);
      setState(() {
        slides = r[0] as List<TvSlide>;
        media = r[1] as List<Rec>;
        status = r[2] as Rec?;
        events = r[3] as List<Rec>;
        error = null;
      });
    } catch (e) {
      setState(() => error = '$e');
    }
  }

  Future<void> _run(Future<void> Function() f) async {
    try {
      await f();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
    await _load();
  }

  Future<void> _reorder(int from, int to) async {
    final list = [...slides!];
    list.insert(to, list.removeAt(from));
    setState(() => slides = list);
    await _run(() => reorderTvSlides([for (final s in list) s.id!]));
  }

  String _subtitle(TvSlide s) => [
    slideKinds[s.kind]!,
    if (s.mediaName != null) s.mediaName!,
    if (s.mediaName != null && _file(s.mediaName) == null) 'FILE MISSING: skipped until it is back in the folder',
    s.seconds == null ? 'whole video' : '${s.seconds} s',
    if (s.fullscreen) 'full screen',
    ...scheduleWords(
      active: s.active, startsOn: s.startsOn, endsOn: s.endsOn, fromTime: s.fromTime, toTime: s.toTime,
      event: s.activityId == null ? null : _eventLabel(s.activityId), takeover: s.takeover, every: s.every,
    ),
  ].join(' · ');

  Rec? _file(String? name) => media.where((m) => m['name'] == name).firstOrNull;
  bool _video(String kind, String? name) => kind == 'media' && _file(name)?['kind'] == 'video';
  String _length(String? name) =>
      _file(name)?['seconds'] == null ? 'full length' : mmss(_file(name)!['seconds'] as num);

  String _eventLabel(int? id) {
    final e = events.where((e) => e['id'] == id).firstOrNull;
    if (e == null) return 'an event that is over';
    final start = DateTime.parse(e['starts_at'] as String).toLocal(),
        end = DateTime.parse(e['ends_at'] as String).toLocal();
    String hm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    return '${e['title']} · ${isoDate(start)} ${hm(start)}–${hm(end)}';
  }

  Future<void> _edit(TvSlide s) async {
    final title = TextEditingController(text: s.title), body = TextEditingController(text: s.body);
    final url = TextEditingController(text: s.url), seconds = TextEditingController(text: '${s.seconds ?? 10}');
    var whole = s.seconds == null;
    var kind = s.kind;
    String? mediaName = s.mediaName;
    DateTime? from = s.startsOn, to = s.endsOn;
    String? fromTime = s.fromTime, toTime = s.toTime;
    var fullscreen = s.fullscreen, takeover = s.takeover;
    final every = TextEditingController(text: s.every?.toString() ?? '');
    int? activityId = events.any((e) => e['id'] == s.activityId) ? s.activityId : null;
    TvSlide entry() => TvSlide(
      id: s.id,
      kind: kind,
      title: kind == 'events' || kind == 'ideas' ? slideKinds[kind]! : title.text,
      body: kind == 'bio' || kind == 'text' ? body.text : '',
      mediaName: kind == 'media' || kind == 'bio' ? mediaName : null,
      url: kind == 'qr' ? url.text.trim() : '',
      seconds: _video(kind, mediaName) && whole ? null : int.tryParse(seconds.text.trim()) ?? 0,
      position: s.position,
      startsOn: from,
      endsOn: to,
      active: s.active,
      fromTime: fromTime,
      toTime: toTime,
      fullscreen: fullscreen,
      takeover: takeover,
      every: int.tryParse(every.text.trim()),
      activityId: activityId,
    );
    final action = await Navigator.of(context).push<String>(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (context) => StatefulBuilder(
        builder: (context, set) => FormPage(
          title: s.id == null ? 'Add page' : 'Edit page',
          onDelete: s.id == null
              ? null
              : () async {
                  if (await confirm(context, 'Delete this page?', action: 'Delete', detail: 'The switch in the list hides it instead.') && context.mounted) Navigator.pop(context, 'delete');
                },
          // a mistake keeps the form open, with what was typed
          onSave: () {
            final problem = entry().problem();
            problem == null ? Navigator.pop(context, 'save') : say(context, problem);
          },
          children: [
            DropdownButtonFormField<String>(
              style: Theme.of(context).textTheme.bodyLarge,
              isExpanded: true,
              initialValue: kind,
              decoration: const InputDecoration(labelText: 'Kind'),
              items: [for (final e in slideKinds.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
              onChanged: (v) => set(() => kind = v!),
            ),
            if (kind == 'events' || kind == 'ideas')
              Padding(
                padding: const EdgeInsets.only(top: kSpace8),
                child: Text(
                  kind == 'events' ? 'Plays each approved event of the next 14 days here, one page each.' : "Plays 3 random approved ideas here, in the AI's version, with no names. A new pick every loop.",
                ),
              )
            else
              TextField(
                controller: title,
                decoration: InputDecoration(
                  labelText: kind == 'bio'
                      ? 'Name'
                      : kind == 'media'
                      ? 'Caption (optional)'
                      : 'Title',
                ),
              ),
            if (kind == 'bio' || kind == 'text')
              TextField(
                controller: body,
                minLines: 2,
                maxLines: 6,
                decoration: InputDecoration(labelText: kind == 'bio' ? 'Role and short bio' : 'Text'),
              ),
            if (kind == 'media' || kind == 'bio')
              DropdownButtonFormField<String?>(
                style: Theme.of(context).textTheme.bodyLarge,
                key: ValueKey(kind),
                initialValue: media.any((m) => m['name'] == mediaName) ? mediaName : null,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: kind == 'bio' ? 'Photo (optional)' : 'File from the TV folder',
                ),
                items: [
                  if (kind == 'bio') const DropdownMenuItem<String?>(value: null, child: Text('No photo')),
                  for (final m in media)
                    if (kind == 'media' || m['kind'] == 'photo')
                      DropdownMenuItem<String?>(
                        value: m['name'] as String,
                        child: Text(mediaLabel(m), overflow: TextOverflow.ellipsis),
                      ),
                ],
                onChanged: (v) => set(() => mediaName = v),
              ),
            if (kind == 'qr')
              TextField(
                controller: url,
                decoration: const InputDecoration(labelText: 'Link (https://…)'),
              ),
            if (_video(kind, mediaName))
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Play the whole video (${_length(mediaName)})'),
                subtitle: whole ? null : const Text('Off: cut it after the seconds below'),
                value: whole,
                onChanged: (v) => set(() => whole = v),
              ),
            if (!_video(kind, mediaName) || !whole)
              TextField(
                controller: seconds,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: kind == 'events' || kind == 'ideas' ? 'Seconds per page' : 'Seconds on screen',
                ),
              ),
            DropdownButtonFormField<int?>(
              style: Theme.of(context).textTheme.bodyLarge,
              initialValue: activityId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Play during a schedule event (optional)'),
              items: [
                const DropdownMenuItem<int?>(value: null, child: Text('No: use the dates and times below')),
                for (final e in events)
                  DropdownMenuItem<int?>(
                    value: e['id'] as int,
                    child: Text(_eventLabel(e['id'] as int), overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => set(() => activityId = v),
            ),
            if (activityId != null)
              const Padding(
                padding: EdgeInsets.only(top: kSpace8),
                child: Text(
                  'Plays exactly in the event\'s time slot; if the event moves or is cancelled, the page follows.',
                ),
              )
            else
              PlayWindowFields(
                value: (from: from, to: to, fromTime: fromTime, toTime: toTime),
                onChanged: (w) => set(() {
                  from = w.from;
                  to = w.to;
                  fromTime = w.fromTime;
                  toTime = w.toTime;
                }),
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Full screen'),
              subtitle: const Text('The page fills the TV; the schedule hides while it plays'),
              value: fullscreen,
              onChanged: (v) => set(() => fullscreen = v),
            ),
            TextField(
              controller: every,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Announcement: show every … seconds',
                helperText: 'Empty: plays in the loop. 30: interrupts every 30 s for the seconds above',
                helperMaxLines: 3,
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Takeover'),
              subtitle: const Text('During its dates and times the TV plays only takeover pages, in a loop'),
              value: takeover,
              onChanged: (v) => set(() => takeover = v),
            ),
          ],
        ),
      ),
    ));
    if (action == 'delete') return _run(() => deleteTvSlide(s.id!));
    if (action == 'save') await _run(() => saveTvSlide(entry()));
  }

  @override
  Widget build(BuildContext context) {
    final list = slides;
    final warnings = tvWarnings(list ?? []);
    final reload = IconButton(tooltip: 'Reload', icon: const Icon(Icons.refresh), onPressed: _load);
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null, // the office keeps several pages alive, each with its own button
        onPressed: list == null ? null : () => _edit(TvSlide(position: list.length)),
        icon: const Icon(Icons.add),
        label: const Text('Add page'),
      ),
      body: error != null
          ? Align(alignment: Alignment.topCenter, child: StatusLine(error!, tone: Tone.bad, trailing: reload))
          : list == null
          ? const Center(child: CircularProgressIndicator())
          : PageBody(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Builder(
                  builder: (context) {
                    final st = tvStatusLine(status, DateTime.now());
                    return StatusLine(st.text, tone: st.ok ? Tone.good : Tone.bad, trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      const HelpButton(title: 'How the TV works', paragraphs: [
                        'The TV plays these pages in this order, then starts again.',
                        'Drag a page to reorder, tap it to edit, use the switch to hide it.',
                        'The TV page: $tvAddress (lab network only). Without a room in the address it shows the Tech Lab.',
                        'Files: $tvFolder (lab network only).',
                      ]),
                      reload,
                    ]));
                  },
                ),
                Expanded(
                  child: list.isEmpty
                      ? const Center(child: Text('No pages yet.'))
                      : ReorderableListView(
                          padding: const EdgeInsets.only(bottom: 88),
                          onReorderItem: _reorder,
                          children: [
                            for (final s in list)
                              ListTile(
                                key: ValueKey(s.id),
                                contentPadding: const EdgeInsets.only(left: kSpace16, right: 56), // the drag handle
                                leading: Switch(
                                  value: s.active,
                                  onChanged: (v) => _run(() => saveTvSlide(s..active = v)),
                                ),
                                title: Text(s.title.isNotEmpty ? s.title : s.mediaName ?? slideKinds[s.kind]!),
                                subtitle: Text.rich(
                                  TextSpan(
                                    text: _subtitle(s),
                                    children: [
                                      if (warnings[s.id] != null)
                                        TextSpan(
                                          text: '\n⚠ ${warnings[s.id]}',
                                          style: TextStyle(color: toneColor(context, Tone.bad)),
                                        ),
                                    ],
                                  ),
                                ),
                                onTap: () => _edit(s),
                              ),
                          ],
                        ),
                ),
              ],
            )),
    );
  }
}
