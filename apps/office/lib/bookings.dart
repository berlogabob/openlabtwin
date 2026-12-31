// Bookings list and the booking form (requester, rooms, repeat, equipment, clash warnings, approval).
import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'logic.dart';
import 'pick.dart';
import 'ui.dart';

// anything else (rejected, cancelled, done) is over: neutral
const statusTones = {'requested': Tone.warn, 'proposed': Tone.info, 'approved': Tone.good};

class BookingsPage extends StatefulWidget {
  const BookingsPage({super.key, this.refs});
  final Refs? refs;

  @override
  State<BookingsPage> createState() => _BookingsPageState();
}

class _BookingsPageState extends State<BookingsPage> {
  late Future<(Refs, List<Activity>)> data = _load();

  Future<(Refs, List<Activity>)> _load() async => (widget.refs ?? await loadRefs(), await upcoming());

  Future<void> _open(Refs refs, Activity? a) async {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day + 1, 10);
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => BookingForm(
        refs: refs,
        activity: a ?? Activity(start: start, end: start.add(const Duration(hours: 2)), ownerStaffId: refs.me),
      ),
    ));
    setState(() { data = _load(); });
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: data,
        builder: (context, snap) {
          final loaded = snap.data;
          return Scaffold(
            appBar: AppBar(title: const Text('Lab bookings'), actions: [
              IconButton(tooltip: 'Reload', icon: const Icon(Icons.refresh), onPressed: () => setState(() { data = _load(); })),
            ]),
            floatingActionButton: loaded == null
                ? null
                : FloatingActionButton.extended(
                    heroTag: null, // the office keeps several pages alive, each with its own button
                    onPressed: () => _open(loaded.$1, null), icon: const Icon(Icons.add), label: const Text('New booking')),
            body: snap.hasError
                ? Center(child: Text('Could not load: ${snap.error}'))
                : loaded == null
                    ? const Center(child: CircularProgressIndicator())
                    : loaded.$2.isEmpty
                        ? const Center(child: Text('No upcoming bookings.'))
                        : PageBody(child: ListView(padding: const EdgeInsets.only(bottom: 88), children: [
                            for (final a in loaded.$2)
                              ListTile(
                                title: Text(a.title),
                                subtitle: Text([
                                  a.when(),
                                  _rooms(loaded.$1, a),
                                  a.requesterDisplay,
                                ].where((s) => s.isNotEmpty).join(' · ')),
                                trailing: StatusChip(a.status, tone: statusTones[a.status] ?? Tone.neutral),
                                onTap: () => _open(loaded.$1, a),
                              ),
                          ])),
          );
        },
      );
}

String _rooms(Refs refs, Activity a) => [
      for (final r in refs.rooms)
        if (a.placeIds.contains(r['id'])) r['name'] as String,
      if (a.locationText.isNotEmpty) a.locationText,
    ].join(', ');

class BookingForm extends StatefulWidget {
  const BookingForm({super.key, required this.refs, required this.activity});
  final Refs refs;
  final Activity activity;

  @override
  State<BookingForm> createState() => _BookingFormState();
}

class _BookingFormState extends State<BookingForm> {
  late final a = widget.activity;
  late final refs = widget.refs;
  late final title = TextEditingController(text: a.title);
  late final location = TextEditingController(text: a.locationText);
  late final display = TextEditingController(text: a.requesterDisplay);
  late final attendees = TextEditingController(text: a.attendees?.toString() ?? '');
  late final purpose = TextEditingController(text: a.purpose);
  late final note = TextEditingController(text: a.publicNote);
  late final skip = TextEditingController(text: a.exdates.join(', '));
  List<Rec> kit = [];
  List<Rec> handover = []; // what was handed over and taken back (movements of this booking)
  List<Rec> past = []; // the requester's lab history
  List<Rec> overdue = []; // kits the requester has not brought back (late_loans)
  List<String>? warnings;
  String? titleError, roomError;
  bool busy = false;
  final scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    if (a.id != null) _loadKit();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    if (a.requesterId == null) {
      return setState(() {
        past = [];
        overdue = [];
      });
    }
    final rows = await history(a.requesterId!);
    var lateRows = <Rec>[];
    try {
      lateRows = await lateLoans(personId: a.requesterId);
    } catch (_) {
      // the warning is extra: the form works without it
    }
    setState(() {
      past = [for (final r in rows) if (r['id'] != a.id) r];
      overdue = lateRows;
    });
  }

  Future<void> _loadKit() async {
    final rows = await equipment(a.id!);
    var moves = <Rec>[];
    try {
      moves = await kitMovements(a.id!);
    } catch (_) {
      // the record is extra: the kit list works without it
    }
    setState(() {
      kit = rows;
      handover = moves;
    });
  }

  void _collect() {
    a
      ..title = title.text
      ..locationText = location.text
      ..requesterDisplay = display.text
      ..attendees = int.tryParse(attendees.text.trim())
      ..purpose = purpose.text
      ..publicNote = note.text
      ..exdates = [for (final s in skip.text.split(',')) if (s.trim().isNotEmpty) s.trim()];
  }

  Future<void> _save([String? status]) async {
    _collect();
    setState(() {
      titleError = a.title.trim().isEmpty ? 'Give the booking a title.' : null;
      roomError = a.placeIds.isEmpty && a.locationText.trim().isEmpty ? 'Pick a room or type a location.' : null;
    });
    if (titleError != null || roomError != null) {
      if (scroll.hasClients) scroll.jumpTo(0); // both fields are at the top and say what is wrong themselves
      return;
    }
    if (!a.end.isAfter(a.start)) return _say('The end time must be after the start.');
    setState(() => busy = true);
    final before = a.status;
    try {
      if (status != null) a.status = status;
      a.id = await saveActivity(a);
      final w = await clashWarnings(a, refs);
      if (mounted) setState(() => warnings = w);
      _say(a.status == 'approved'
          ? 'Saved and approved. The public site shows it within about 15 minutes.'
          : 'Saved (${a.status}).');
    } catch (e) {
      a.status = before;
      _say('Could not save: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  /// The requester sees both of these on their link, so they ask first.
  Future<void> _refuse(String status) async {
    final cancel = status == 'cancelled';
    if (await confirm(
      context,
      cancel ? 'Cancel this booking?' : 'Reject this booking?',
      action: cancel ? 'Cancel booking' : 'Reject',
      cancel: 'Keep it',
      detail: 'The requester sees it on their status link.',
    )) {
      await _save(status);
    }
  }

  Future<void> _done() async {
    await _save('done');
    if (!mounted || a.status != 'done') return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
        content: const Text('Marked done.'),
        action: SnackBarAction(label: 'Undo', onPressed: () => _save('approved')),
      ));
  }

  void _say(String text) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  /// Staff propose another time: pick a date and start, keep the length; the student accepts or declines on their link.
  Future<void> _propose() async {
    final d = await showDatePicker(
        context: context, initialDate: a.start, firstDate: DateTime.now(), lastDate: DateTime(2030));
    if (d == null || !mounted) return;
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(a.start));
    if (t == null) return;
    a
      ..proposedStart = DateTime(d.year, d.month, d.day, t.hour, t.minute)
      ..proposedEnd = DateTime(d.year, d.month, d.day, t.hour, t.minute).add(a.end.difference(a.start));
    await _save('proposed');
    _say('Proposed ${dayLabel(a.proposedStart!)}, ${hhmm(a.proposedStart!)}. Send the student their status link; they accept or decline there.');
  }

  /// Lessons of the lab rooms and of the master programme on the day asked for (and the day proposed), to judge a time.
  Widget _dayPanel(DateTime day, String label) => FutureBuilder<List<Rec>>(
        future: dayLessons(isoDate(day), [
          for (final r in refs.rooms)
            if (a.placeIds.contains(r['id'])) (r['iade_name'] ?? r['name']) as String
        ]),
        builder: (context, snap) {
          final rows = snap.data;
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('$label ${dayLabel(day)}: lessons that day', style: Theme.of(context).textTheme.labelLarge),
            if (rows == null) const Text('Loading…') else if (rows.isEmpty) const Text('None in the lab rooms or in your master.'),
            for (final r in rows ?? const <Rec>[])
              Text(
                '${(r['start_time'] as String).substring(0, 5)}–${(r['end_time'] as String).substring(0, 5)} · ${r['course']} · '
                '${[if ((r['rooms'] as List).any((x) => refs.rooms.any((p) => (p['iade_name'] ?? p['name']) == x && a.placeIds.contains(p['id'])))) 'lab room', if ((r['programmes'] as List).contains(myProgramme)) 'my class'].join(' + ')}',
              ),
          ]);
        },
      );

  Future<void> _pickDate() async {
    final d = await showDatePicker(
        context: context, initialDate: a.start, firstDate: DateTime(2025), lastDate: DateTime(2030));
    if (d == null) return;
    setState(() {
      a.start = DateTime(d.year, d.month, d.day, a.start.hour, a.start.minute);
      a.end = DateTime(d.year, d.month, d.day, a.end.hour, a.end.minute);
    });
  }

  Future<void> _pickTime(bool isStart) async {
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(isStart ? a.start : a.end));
    if (t == null) return;
    setState(() {
      final base = a.start;
      final v = DateTime(base.year, base.month, base.day, t.hour, t.minute);
      if (isStart) {
        final length = a.end.difference(a.start);
        a
          ..start = v
          ..end = v.add(length);
      } else {
        a.end = v;
      }
    });
  }

  Future<void> _pickUntil() async {
    final d = await showDatePicker(
        context: context, initialDate: a.repeatUntil ?? a.start.add(const Duration(days: 91)), firstDate: a.start, lastDate: DateTime(2030));
    if (d != null) setState(() => a.repeatUntil = d);
  }

  Future<void> _newPerson() async {
    final name = TextEditingController(), email = TextEditingController();
    var kind = 'professor';
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, set) => AlertDialog(
          title: const Text('New person'),
          content: Column(mainAxisSize: MainAxisSize.min, spacing: kSpace12, children: [
            TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
            TextField(controller: email, decoration: const InputDecoration(labelText: 'Email (private)')),
            DropdownButtonFormField<String>(
              style: Theme.of(context).textTheme.bodyLarge,
              initialValue: kind,
              decoration: const InputDecoration(labelText: 'Kind'),
              isExpanded: true,
              items: [for (final k in const ['professor', 'student', 'staff', 'external']) DropdownMenuItem(value: k, child: Text(capital(k)))],
              onChanged: (v) => set(() => kind = v!),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Add')),
          ],
        ),
      ),
    );
    if (ok != true || name.text.trim().isEmpty) return;
    final p = await addPerson(name.text, kind, email.text);
    setState(() {
      refs.people.add(p);
      _setRequester(p);
    });
  }

  void _setRequester(Rec p) {
    a.requesterId = p['id'] as int;
    _loadHistory();
    if (display.text.trim().isEmpty) display.text = p['kind'] == 'professor' ? 'Prof. ${p['name']}' : p['name'] as String;
  }

  Future<void> _addKit() async {
    Rec? item;
    final qty = TextEditingController(text: '1');
    final newName = TextEditingController();
    var newKind = 'portable';
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, set) => AlertDialog(
          title: const Text('Add equipment'),
          content: Column(mainAxisSize: MainAxisSize.min, spacing: kSpace12, children: [
            Pick<Rec?>(
              label: 'Existing item, or type a new one below',
              value: item,
              options: [for (final i in refs.items) (i, '${i['name']} (${i['kind']})')],
              onChanged: (v) => set(() => item = v),
            ),
            TextField(controller: newName, decoration: const InputDecoration(labelText: 'New item name')),
            DropdownButtonFormField<String>(
              style: Theme.of(context).textTheme.bodyLarge,
              initialValue: newKind,
              decoration: const InputDecoration(labelText: 'Kind of the new item'),
              isExpanded: true,
              items: [for (final k in const ['portable', 'consumable', 'stationary']) DropdownMenuItem(value: k, child: Text(capital(k)))],
              onChanged: (v) => set(() => newKind = v!),
            ),
            TextField(controller: qty, decoration: const InputDecoration(labelText: 'Quantity'), keyboardType: TextInputType.number),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Add')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    if (item == null && newName.text.trim().isNotEmpty) {
      item = await addItem(newName.text, newKind);
      refs.items.add(Item(item!));
    }
    if (item == null) return;
    await setEquipment(a.id!, item!['id'] as int, num.tryParse(qty.text) ?? 1, false);
    await _loadKit();
  }

  /// Issue or return the whole equipment list in one go, as movements linked to this booking.
  Future<void> _kit(String kind) async {
    int? placeId = refs.placeByCode('R15')?['id'] as int? ?? [for (final p in refs.places) if (p['tier'] == 'fast') p['id'] as int].firstOrNull;
    int? personId = a.requesterId;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, set) => AlertDialog(
          title: Text(kind == 'issue' ? 'Issue kit' : 'Return kit'),
          content: Column(mainAxisSize: MainAxisSize.min, spacing: kSpace12, children: [
            Pick<int?>(
              label: kind == 'issue' ? 'From' : 'Back to',
              value: placeId,
              options: [for (final (p, _) in placeTree(refs.places)) (p['id'] as int, refs.placeName(p['id'] as int))],
              onChanged: (v) => set(() => placeId = v),
            ),
            Pick<int?>(
              label: kind == 'issue' ? 'Given to' : 'Returned by',
              value: personId,
              options: [for (final p in refs.people) (p['id'] as int, p['name'] as String)],
              onChanged: (v) => set(() => personId = v),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(kind == 'issue' ? 'Issue' : 'Return')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      // tagged units first (the ones on that shelf, or the ones this person holds), untagged for the rest
      final (rows, tags) = kitRows(kind, kit, placeId, personId, refs.assets, await assetPlaces(), activityId: a.id, byStaff: refs.me);
      if (tags.isNotEmpty && mounted) {
        final go = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(kind == 'issue' ? 'These tagged units go out' : 'These tagged units come back'),
            content: Text(tags.join(', ')),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
              FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('OK')),
            ],
          ),
        );
        if (go != true) return;
      }
      if (kind == 'issue') {
        final short = shortages(kit, placeId!, await stock(), refs.itemNames);
        if (short.isNotEmpty && mounted) {
          final go = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Not enough in stock there'),
              content: Text('${short.join('\n')}\n\nIssue anyway? Stock will go negative until you record a receive or move.'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Issue anyway')),
              ],
            ),
          );
          if (go != true) return;
        }
      }
      await addMovements(rows);
      await _loadKit(); // the hand-over record gains this line
      _say('${kind == 'issue' ? 'Issued' : 'Returned'} ${rows.length} line(s).');
    } on ArgumentError catch (e) {
      _say(e.message as String);
    } catch (e) {
      _say('Could not record: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = a.start;
    return PopScope(
      // a message about this booking doesn't follow staff to the next one
      onPopInvokedWithResult: (_, _) => ScaffoldMessenger.of(context).clearSnackBars(),
      child: Scaffold(
      appBar: AppBar(title: Text(a.id == null ? 'New booking' : 'Booking'), actions: [
        if (busy) const Padding(padding: EdgeInsets.all(kSpace16), child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator())),
      ]),
      // always in reach, however long the form is
      bottomNavigationBar: ActionBar(children: [
        if (a.id != null && (a.status == 'requested' || a.status == 'proposed')) TextButton(onPressed: busy ? null : () => _refuse('rejected'), child: const Text('Reject')),
        if (a.status == 'approved') TextButton(onPressed: busy ? null : () => _refuse('cancelled'), child: const Text('Cancel booking')),
        if (a.status == 'approved') TextButton(onPressed: busy ? null : _done, child: const Text('Mark done')),
        if (a.status != 'approved') FilledButton.tonal(onPressed: busy ? null : () => _save('approved'), child: const Text('Approve')),
        FilledButton(onPressed: busy ? null : () => _save(), child: const Text('Save')),
      ]),
      body: PageBody(child: ListView(controller: scroll, padding: const EdgeInsets.all(kSpace16), children: [
        Row(children: [
          Text('Status', style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(width: kSpace8),
          StatusChip(a.status, tone: statusTones[a.status] ?? Tone.neutral),
        ]),
        const SizedBox(height: kSpace16),
        SegmentedButton<String>(
          segments: const [ButtonSegment(value: 'booking', label: Text('Booking')), ButtonSegment(value: 'event', label: Text('Event'))],
          selected: {a.layer},
          onSelectionChanged: (v) => setState(() => a.layer = v.first),
        ),
        const SizedBox(height: kSpace16),
        TextField(
          controller: title,
          decoration: InputDecoration(labelText: 'Title (public)', errorText: titleError),
          onChanged: (_) => titleError == null ? null : setState(() => titleError = null),
        ),
        const SizedBox(height: kSpace12),
        DropdownButtonFormField<String>(
          style: Theme.of(context).textTheme.bodyLarge,
          isExpanded: true,
          initialValue: a.kind,
          decoration: const InputDecoration(labelText: 'Kind'),
          items: [for (final k in kinds) DropdownMenuItem(value: k, child: Text(capital(k)))],
          onChanged: (v) => a.kind = v!,
        ),
        const SectionTitle('Rooms', indent: 0),
        Wrap(spacing: kSpace8, children: [
          for (final r in refs.rooms)
            FilterChip(
              label: Text(r['name'] as String),
              selected: a.placeIds.contains(r['id']),
              onSelected: (on) => setState(() => on ? a.placeIds.add(r['id'] as int) : a.placeIds.remove(r['id'])),
            ),
        ]),
        const SizedBox(height: kSpace12),
        TextField(controller: location, decoration: InputDecoration(labelText: 'Or off-site location (events)', errorText: roomError)),
        const SizedBox(height: kSpace12),
        PickField(label: 'Day', value: dayLabel(s), icon: Icons.event, onTap: _pickDate),
        const SizedBox(height: kSpace12),
        Row(spacing: kSpace12, children: [
          Expanded(child: PickField(label: 'From', value: hhmm(a.start), icon: Icons.schedule, onTap: () => _pickTime(true))),
          Expanded(child: PickField(label: 'To', value: hhmm(a.end), icon: Icons.schedule, onTap: () => _pickTime(false))),
        ]),
        if (a.kind == 'consultation') const SizedBox(height: kSpace12),
        if (a.kind == 'consultation') ...[
          _dayPanel(a.start, 'Asked for'),
          if (a.proposedStart != null && a.status == 'proposed') ...[
            const SizedBox(height: kSpace8),
            Text('Proposed: ${dayLabel(a.proposedStart!)}, ${hhmm(a.proposedStart!)} (waiting for the student)'),
            _dayPanel(a.proposedStart!, 'Proposed'),
          ],
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
                onPressed: busy ? null : _propose, icon: const Icon(Icons.schedule_send), label: const Text('Propose another time')),
          ),
        ],
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Repeats weekly'),
          value: a.repeatUntil != null,
          onChanged: (on) => setState(() => a.repeatUntil = on ? s.add(const Duration(days: 91)) : null),
        ),
        if (a.repeatUntil != null) ...[
          PickField(label: 'Until', value: dayLabel(a.repeatUntil!), icon: Icons.event, onTap: _pickUntil),
          const SizedBox(height: kSpace12),
          TextField(controller: skip, decoration: const InputDecoration(labelText: 'Skip dates (YYYY-MM-DD, comma-separated)')),
        ],
        const SizedBox(height: kSpace12),
        Row(children: [
          Expanded(
            child: Pick<int?>(
              label: 'Requested by',
              value: a.requesterId,
              options: [for (final p in refs.people) (p['id'] as int, '${p['name']} (${p['kind']})')],
              onChanged: (v) => setState(() {
                if (v == null) {
                  a.requesterId = null;
                } else {
                  _setRequester(refs.people.firstWhere((p) => p['id'] == v));
                }
              }),
            ),
          ),
          IconButton(tooltip: 'New person', icon: const Icon(Icons.person_add), onPressed: _newPerson),
        ]),
        const SizedBox(height: kSpace12),
        TextField(controller: display, decoration: const InputDecoration(labelText: 'Shown on the site as (e.g. Prof. Cláudia)')),
        if (a.contactLink.isNotEmpty) Padding(padding: const EdgeInsets.only(top: kSpace8), child: SelectionArea(child: Text('Their link: ${a.contactLink}'))),
        for (final l in overdue)
          Padding(padding: const EdgeInsets.only(top: kSpace8), child: StatusLine('Late: ${lateLine(l)}', tone: Tone.warn)),
        if (past.isNotEmpty)
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text('Their history (${past.length})'),
            children: [
              for (final h in past)
                ListTile(
                  dense: true,
                  title: Text('${dayLabel(DateTime.parse(h['starts_at'] as String).toLocal())} · ${capital(h['kind'] as String)} · ${capital(h['status'] as String)}'),
                  subtitle: Text([h['title'], h['purpose'] ?? ''].where((x) => '$x'.isNotEmpty).join(' — ')),
                ),
            ],
          ),
        const SizedBox(height: kSpace12),
        Pick<int?>(
          label: 'Club / course / project (optional)',
          value: a.organizationId,
          nullText: '—',
          options: [for (final o in refs.orgs) (o['id'] as int, o['name'] as String)],
          onChanged: (v) => setState(() => a.organizationId = v),
        ),
        const SizedBox(height: kSpace12),
        TextField(controller: attendees, decoration: const InputDecoration(labelText: 'People attending'), keyboardType: TextInputType.number),
        const SizedBox(height: kSpace12),
        TextField(controller: purpose, decoration: const InputDecoration(labelText: 'Purpose and notes (private)'), maxLines: 3),
        const SizedBox(height: kSpace12),
        TextField(controller: note, decoration: const InputDecoration(labelText: 'Public note (shown on the site)')),
        if (warnings != null) ...[
          const SizedBox(height: kSpace16),
          SectionTitle(warnings!.isEmpty ? 'No clashes' : 'Clashes (${warnings!.length})', indent: 0),
          for (final w in warnings!.take(20)) Text('• $w', style: TextStyle(color: toneColor(context, Tone.warn))),
        ],
        const Divider(height: 32),
        const SectionTitle('Equipment to prepare', indent: 0),
        if (a.id == null) const Text('Save the booking first, then add equipment.'),
        for (final k in kit)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: k['prepared'] as bool,
            title: Text('${k['qty']} × ${(k['items'] as Rec)['name']}'),
            secondary: IconButton(
              tooltip: 'Remove from the list',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                await removeEquipment(a.id!, k['item_id'] as int);
                await _loadKit();
              },
            ),
            onChanged: (v) async {
              await setEquipment(a.id!, k['item_id'] as int, k['qty'] as num, v ?? false);
              await _loadKit();
            },
          ),
        if (a.id != null)
          Wrap(spacing: kSpace8, children: [
            TextButton.icon(onPressed: _addKit, icon: const Icon(Icons.add), label: const Text('Add equipment')),
            if (kit.isNotEmpty) TextButton.icon(onPressed: () => _kit('issue'), icon: const Icon(Icons.outbox), label: const Text('Issue kit')),
            if (kit.isNotEmpty) TextButton.icon(onPressed: () => _kit('return'), icon: const Icon(Icons.move_to_inbox), label: const Text('Return kit')),
          ]),
        if (handover.isNotEmpty)
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text('Hand-over record'),
            children: [
              for (final line in handoverLines(
                handover,
                items: refs.itemNames,
                tags: {for (final x in refs.assets) x['id'] as int: x['tag'] as String},
                people: {for (final x in refs.people) x['id'] as int: x['name'] as String},
              ))
                ListTile(dense: true, title: SelectionArea(child: Text(line))),
            ],
          ),
      ])),
    ));
  }
}
