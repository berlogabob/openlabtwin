import 'models.dart';

// Booking logic with no Flutter in it, so `flutter test` covers it.
// Times are the browser's local wall clock. ponytail: staff and lab are in Lisbon; store UTC, show local.

const kinds = ['class', 'consultation', 'club', 'workshop', 'equipment', 'maintenance', 'external'];

String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
/// "Tue 8 Jan", with the year when it is not this one.
String dayLabel(DateTime d, {DateTime? now}) {
  const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${days[d.weekday - 1]} ${d.day} ${months[d.month - 1]}${d.year == (now ?? DateTime.now()).year ? '' : ' ${d.year}'}';
}

/// Where one item is: the shelves that hold it, the people who have it, and the sum of both.
({List<Map<String, dynamic>> shelves, List<Map<String, dynamic>> held, num total}) itemStock(
  List<Map<String, dynamic>> stock,
  List<Map<String, dynamic>> loans,
  Object? itemId,
) {
  final shelves = [for (final s in stock) if (StockLine(s).itemId == itemId && StockLine(s).qty != 0) s];
  final held = [for (final l in loans) if (l['item_id'] == itemId && (l['qty'] as num) > 0) l];
  return (shelves: shelves, held: held, total: [...shelves, ...held].fold<num>(0, (n, r) => n + (r['qty'] as num)));
}

/// A stored moment in words, in the reader's own time: "Tue 8 Jan 10:05"; empty when there is none.
String whenWords(String? at, {DateTime? now}) {
  final d = at == null ? null : DateTime.tryParse(at)?.toLocal();
  return d == null ? '' : '${dayLabel(d, now: now)} ${hhmm(d)}';
}

String hhmm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
String? _blank(String s) => s.trim().isEmpty ? null : s.trim();

/// Weekly repeat until a date (inclusive), in the local form the export's dateutil expects (no Z).
String? weeklyRrule(DateTime? until) =>
    until == null ? null : 'FREQ=WEEKLY;UNTIL=${isoDate(until).replaceAll('-', '')}T235959';

DateTime? untilOf(String? rrule) {
  final m = RegExp(r'UNTIL=(\d{4})(\d{2})(\d{2})').firstMatch(rrule ?? '');
  return m == null ? null : DateTime(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
}

class Activity {
  Activity({
    this.id,
    this.title = '',
    this.layer = 'booking',
    this.kind = 'class',
    List<int>? placeIds,
    this.locationText = '',
    required this.start,
    required this.end,
    this.repeatUntil,
    List<String>? exdates,
    this.status = 'requested',
    this.requesterId,
    this.requesterDisplay = '',
    this.ownerStaffId,
    this.organizationId,
    this.attendees,
    this.purpose = '',
    this.publicNote = '',
    this.contactLink = '',
    this.proposedStart,
    this.proposedEnd,
  })  : placeIds = placeIds ?? [],
        exdates = exdates ?? [];

  factory Activity.fromRow(Map<String, dynamic> r) => Activity(
        id: r['id'] as int?,
        title: r['title'] as String,
        layer: r['layer'] as String,
        kind: r['kind'] as String,
        placeIds: [for (final p in r['place_ids'] as List) p as int],
        locationText: r['location_text'] as String? ?? '',
        start: DateTime.parse(r['starts_at'] as String).toLocal(),
        end: DateTime.parse(r['ends_at'] as String).toLocal(),
        repeatUntil: untilOf(r['rrule'] as String?),
        exdates: [for (final d in (r['exdates'] as List? ?? const [])) d as String],
        status: r['status'] as String,
        requesterId: r['requester_id'] as int?,
        requesterDisplay: r['requester_display'] as String? ?? '',
        ownerStaffId: r['owner_staff_id'] as int?,
        organizationId: r['organization_id'] as int?,
        attendees: r['attendees'] as int?,
        purpose: r['purpose'] as String? ?? '',
        publicNote: r['public_note'] as String? ?? '',
        contactLink: r['contact_link'] as String? ?? '',
        proposedStart: _local(r['proposed_starts_at']),
        proposedEnd: _local(r['proposed_ends_at']),
      );

  int? id, requesterId, ownerStaffId, organizationId, attendees;
  String title, layer, kind, locationText, status, requesterDisplay, purpose, publicNote;
  final String contactLink; // from the "Book me" form; read-only here, so toRow() leaves it alone
  List<int> placeIds;
  List<String> exdates;
  DateTime start, end;
  DateTime? repeatUntil; // null = one-off
  DateTime? proposedStart, proposedEnd; // a time staff propose; the student answers on the private link

  Map<String, dynamic> toRow() => {
        'title': title.trim(),
        'layer': layer,
        'kind': kind,
        'place_ids': placeIds,
        'location_text': _blank(locationText),
        'starts_at': start.toUtc().toIso8601String(),
        'ends_at': end.toUtc().toIso8601String(),
        'rrule': weeklyRrule(repeatUntil),
        'exdates': exdates,
        'status': status,
        'requester_id': requesterId,
        'requester_display': _blank(requesterDisplay),
        'owner_staff_id': ownerStaffId,
        'organization_id': organizationId,
        'attendees': attendees,
        'purpose': _blank(purpose),
        'public_note': _blank(publicNote),
        'proposed_starts_at': status == 'proposed' ? proposedStart?.toUtc().toIso8601String() : null,
        'proposed_ends_at': status == 'proposed' ? proposedEnd?.toUtc().toIso8601String() : null,
      };

  /// Start of every occurrence: weekly until repeatUntil, minus the skipped dates.
  List<DateTime> occurrences() => repeatUntil == null
      ? [start]
      : [
          for (var d = start;
              !_day(d).isAfter(repeatUntil!);
              d = DateTime(d.year, d.month, d.day + 7, d.hour, d.minute))
            if (!exdates.contains(isoDate(d))) d
        ];

  String when() {
    final repeat = repeatUntil == null ? '' : ' · weekly until ${dayLabel(repeatUntil!)}';
    return '${dayLabel(start)}, ${hhmm(start)}–${hhmm(end)}$repeat';
  }
}

DateTime? _local(Object? v) => v == null ? null : DateTime.parse(v as String).toLocal();

int _min(String t) => int.parse(t.substring(0, 2)) * 60 + int.parse(t.substring(3, 5));

/// Clash warnings for every occurrence of [a]: lessons in the same rooms (rows from `lessons`) and other
/// approved activities sharing a room. Warnings, not blocks: staff decide.
List<String> clashes(Activity a, Set<String> roomNames, List<Map<String, dynamic>> lessons, List<Activity> others) {
  final out = <String>[];
  final length = a.end.difference(a.start);
  for (final s in a.occurrences()) {
    final day = isoDate(s), from = _min(hhmm(s)), to = _min(hhmm(s.add(length)));
    for (final l in lessons) {
      final rooms = [for (final r in l['rooms'] as List) r as String].where(roomNames.contains);
      if (l['date'] == day && rooms.isNotEmpty && _min(l['start_time'] as String) < to && from < _min(l['end_time'] as String)) {
        out.add('$day ${(l['start_time'] as String).substring(0, 5)}–${(l['end_time'] as String).substring(0, 5)} '
            'lesson: ${l['course']} (${rooms.join(', ')})');
      }
    }
    for (final o in others) {
      if (o.id == a.id || !o.placeIds.any(a.placeIds.contains)) continue;
      final oLength = o.end.difference(o.start);
      for (final os in o.occurrences()) {
        if (isoDate(os) == day && _min(hhmm(os)) < to && from < _min(hhmm(os.add(oLength)))) {
          out.add('$day ${hhmm(os)}–${hhmm(os.add(oLength))} booking: ${o.title}');
        }
      }
    }
  }
  return out;
}

// ---------- inventory ----------

const movementKinds = ['receive', 'move', 'issue', 'return', 'consume', 'adjust'];

/// What a movement kind is called in the office, the same words as the buttons on the item page.
const movementKindWords = {
  'receive': 'Add stock',
  'move': 'Move',
  'issue': 'Hand out',
  'return': 'Take back',
  'consume': 'Use up',
  'adjust': 'Correct the count',
};

/// A place in the list of places, in words: what it is, how much it holds, when it was counted.
/// A room or a zone holds no stock itself and is never counted, so it says only what it is.
String placeListLine(Map<String, dynamic> p, int items, {DateTime? now}) {
  final type = Place(p).type ?? (Place(p).kind == 'room' ? 'room' : null);
  final what = switch (Place(p).tier) { 'fast' => 'quick reach', 'deep' => 'deep storage', _ => null };
  final counted = Place(p).countedAt == null ? 'never counted' : 'counted ${dayLabel(DateTime.parse(Place(p).countedAt!).toLocal(), now: now)}';
  final structural = Place(p).structural == true || Place(p).kind == 'room';
  return [
    if (type != null) type[0].toUpperCase() + type.substring(1),
    ?what,
    if (!structural || items > 0) items == 0 ? 'empty' : items == 1 ? '1 item' : '$items items',
    if (!structural) counted,
  ].join(' · ');
}


/// A `movements` row, checked against the same shape rule the database enforces (movement_shape).
/// Fields a kind doesn't use are sent as null, so the check constraint never trips on leftovers.
Map<String, dynamic> movementRow({
  required String kind,
  required int itemId,
  required num qty,
  int? from,
  int? to,
  int? personId,
  int? activityId,
  int? byStaff,
  int? assetId,
  String? note,
}) {
  var problem = switch (kind) {
    'receive' => to == null ? 'Pick where it goes.' : null,
    'move' => from == null || to == null ? 'Pick both places.' : (from == to ? 'From and to must differ.' : null),
    'issue' => from == null || personId == null ? 'Pick the place and the person.' : null,
    'return' => to == null || personId == null ? 'Pick the person and where it goes back.' : null,
    'consume' => from == null ? 'Pick where it was used from.' : null,
    'adjust' => to == null ? 'Pick the place to correct.' : null,
    _ => 'Unknown kind: $kind',
  };
  if (problem == null && kind == 'adjust' && qty == 0) problem = 'A correction of 0 changes nothing.';
  if (problem == null && kind != 'adjust' && qty <= 0) problem = 'Quantity must be more than 0.';
  if (problem == null && assetId != null && qty.abs() != 1) problem = 'A tagged item moves one at a time (quantity 1).';
  if (problem != null) throw ArgumentError(problem);
  return {
    'kind': kind,
    'item_id': itemId,
    'qty': qty,
    'from_place': const {'move', 'issue', 'consume'}.contains(kind) ? from : null,
    'to_place': const {'receive', 'move', 'return', 'adjust'}.contains(kind) ? to : null,
    'person_id': const {'issue', 'return', 'consume'}.contains(kind) ? personId : null,
    'activity_id': activityId,
    'by_staff': byStaff,
    'asset_id': assetId,
    'note': note,
  };
}

/// Kit lines (item_id, qty) the place can't cover, as readable warnings. Stock rows: item_id, place_id, qty.
List<String> shortages(List<Map<String, dynamic>> kit, int placeId, List<Map<String, dynamic>> stock, Map<int, String> names) {
  num have(int item) => stock.where((s) => s['item_id'] == item && s['place_id'] == placeId).fold<num>(0, (t, s) => t + (s['qty'] as num));
  return [
    for (final k in kit)
      if (have(k['item_id'] as int) < (k['qty'] as num))
        '${names[k['item_id']] ?? 'item ${k['item_id']}'}: need ${k['qty']}, have ${have(k['item_id'] as int)}'
  ];
}

/// Stationary items (laser cutter, 3D printer…) that another approved activity has at an overlapping time.
List<String> equipmentClashes(Activity a, Set<int> mine, List<(Activity, Set<int>)> others, Map<int, String> names) {
  final out = <String>[];
  final length = a.end.difference(a.start);
  for (final s in a.occurrences()) {
    final day = isoDate(s), from = _min(hhmm(s)), to = _min(hhmm(s.add(length)));
    for (final (o, theirs) in others) {
      final shared = mine.intersection(theirs);
      if (o.id == a.id || shared.isEmpty) continue;
      final oLength = o.end.difference(o.start);
      for (final os in o.occurrences()) {
        if (isoDate(os) == day && _min(hhmm(os)) < to && from < _min(hhmm(os.add(oLength)))) {
          out.add('$day ${hhmm(os)}–${hhmm(os.add(oLength))} ${[for (final i in shared) names[i] ?? '$i'].join(', ')} '
              'also booked for ${o.title}');
        }
      }
    }
  }
  return out;
}

/// A TV carousel slide (tv_slides). The node applies the same date rule when it builds the playlist.
/// The schedule rules every screen shares (the TV and the video wall): the first thing to fix, or null.
String? scheduleProblem(
  String screen, {
  int? seconds,
  int? every,
  bool takeover = false,
  int? activityId,
  DateTime? startsOn,
  DateTime? endsOn,
  String? fromTime,
  String? toTime,
}) {
  if (every != null && every <= (seconds ?? 0)) {
    return 'Show every: the gap must be longer than the seconds (a whole video needs its seconds set).';
  }
  if (takeover && activityId == null && endsOn == null && toTime == null) {
    return 'A takeover needs an end: set "Until" (a date or a time), or it takes over the $screen for good.';
  }
  if (fromTime != null && toTime != null && toTime.compareTo(fromTime) <= 0) return 'The end time is before the start time.';
  if (startsOn != null && endsOn != null && endsOn.isBefore(startsOn)) return 'The end date is before the start date.';
  return null;
}

/// The schedule of a page or entry in words, the same on every screen: its dates, hours, event, takeover and repeat.
List<String> scheduleWords({
  required bool active,
  DateTime? startsOn,
  DateTime? endsOn,
  String? fromTime,
  String? toTime,
  String? event,
  bool takeover = false,
  int? every,
  DateTime? now,
}) => [
      if (startsOn != null || endsOn != null) '${startsOn == null ? '…' : isoDate(startsOn)} – ${endsOn == null ? '…' : isoDate(endsOn)}',
      if (fromTime != null || toTime != null) '${fromTime ?? '…'}–${toTime ?? '…'}',
      if (event != null) 'during $event',
      if (takeover) 'takeover',
      if (every != null) 'announcement every $every s',
      if (!scheduledOn(now ?? DateTime.now(), active: active, startsOn: startsOn, endsOn: endsOn)) 'not showing today',
    ];

/// Whether a page or entry is on that day: switched on, and inside its dates.
bool scheduledOn(DateTime day, {required bool active, DateTime? startsOn, DateTime? endsOn}) {
  final d = isoDate(day);
  return active && (startsOn == null || isoDate(startsOn).compareTo(d) <= 0) && (endsOn == null || isoDate(endsOn).compareTo(d) >= 0);
}

class TvSlide {
  TvSlide({
    this.id,
    this.kind = 'media',
    this.title = '',
    this.body = '',
    this.mediaName,
    this.url = '',
    this.seconds = 10,
    this.position = 0,
    this.startsOn,
    this.endsOn,
    this.active = true,
    this.fromTime,
    this.toTime,
    this.fullscreen = false,
    this.takeover = false,
    this.every,
    this.activityId,
  });

  factory TvSlide.fromRow(Map<String, dynamic> r) => TvSlide(
        id: r['id'] as int?,
        kind: r['kind'] as String,
        title: r['title'] as String? ?? '',
        body: r['body'] as String? ?? '',
        mediaName: r['media_name'] as String?,
        url: r['url'] as String? ?? '',
        seconds: r['seconds'] as int?,
        position: r['position'] as int? ?? 0,
        startsOn: r['starts_on'] == null ? null : DateTime.parse(r['starts_on'] as String),
        endsOn: r['ends_on'] == null ? null : DateTime.parse(r['ends_on'] as String),
        active: r['active'] as bool? ?? true,
        fromTime: (r['from_time'] as String?)?.substring(0, 5),
        toTime: (r['to_time'] as String?)?.substring(0, 5),
        fullscreen: r['fullscreen'] as bool? ?? false,
        takeover: r['takeover'] as bool? ?? false,
        every: r['every_seconds'] as int?,
        activityId: r['activity_id'] as int?,
      );

  int? id;
  String kind, title, body, url;
  String? fromTime, toTime; // HH:MM, times of day the page plays; null: all day
  bool fullscreen, takeover; // takeover: while on, the TV plays only takeover pages
  int? every; // announcement: out of the loop, shown every this many seconds for its own seconds
  int? activityId; // linked schedule event: the page plays in its time slot, its own dates and times are ignored
  String? mediaName;
  int? seconds; // null: play the video to its end
  int position;
  DateTime? startsOn, endsOn;
  bool active;

  Map<String, dynamic> toRow() => {
        'kind': kind,
        'title': _blank(title),
        'body': _blank(body),
        'media_name': mediaName,
        'url': _blank(url),
        'seconds': seconds,
        'position': position,
        'starts_on': startsOn == null ? null : isoDate(startsOn!),
        'ends_on': endsOn == null ? null : isoDate(endsOn!),
        'active': active,
        'from_time': fromTime,
        'to_time': toTime,
        'fullscreen': fullscreen,
        'takeover': takeover,
        'every_seconds': every,
        'activity_id': activityId,
      };

  bool showsOn(DateTime day) => scheduledOn(day, active: active, startsOn: startsOn, endsOn: endsOn);

  /// The first thing to fix before saving, or null.
  String? problem() {
    if (kind == 'media' && mediaName == null) return 'Pick a file.';
    if ((kind == 'bio' || kind == 'text') && title.trim().isEmpty) {
      return kind == 'bio' ? 'Add a name.' : 'Add a title.';
    }
    if (kind == 'qr' && !RegExp(r'^https?://\S+$').hasMatch(url.trim())) {
      return 'The link must start with http:// or https://.';
    }
    if (seconds != null && seconds! < 1) return 'Seconds must be at least 1.';
    return scheduleProblem('TV', seconds: seconds, every: every, takeover: takeover, activityId: activityId, startsOn: startsOn, endsOn: endsOn, fromTime: fromTime, toTime: toTime);
  }
}

/// The office's line about the TV, from the node's heartbeat (tv_status): what it plays, or why it is stale.
/// ok is false when the last build is more than 5 minutes old, never happened, or the last run failed.
({String text, bool ok}) tvStatusLine(Map<String, dynamic>? r, DateTime now) {
  String hm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  final built = r?['built_at'] == null ? null : DateTime.parse(r!['built_at'] as String).toLocal();
  final errorAt = r?['error_at'] == null ? null : DateTime.parse(r!['error_at'] as String).toLocal();
  if (built == null) return (text: 'TV: the lab node has not built a playlist yet.${r?['error'] == null ? '' : ' ${r!['error']}'}', ok: false);
  final failing = errorAt != null && errorAt.isAfter(built);
  if (failing || now.difference(built).inMinutes >= 5) {
    return (text: 'TV not updating since ${hm(built)}${failing ? ': ${r!['error']}' : ': is the lab node on?'}', ok: false);
  }
  return (
    text: '${r!['playing'] ?? 'TV playlist built'} · built ${hm(built)} · ${r['media']} files',
    ok: true,
  );
}

/// Warnings per slide id, for the office list: takeover pages whose dates and times overlap, and pages that use the same file.
/// (Drafted by a local model, Qwen3-Coder on Unsloth Studio, then corrected.)
Map<int, String> tvWarnings(List<TvSlide> slides) {
  final on = [for (final s in slides) if (s.active && s.id != null) s];
  String name(TvSlide s) => s.title.isNotEmpty ? s.title : s.mediaName ?? s.kind;
  String day(DateTime? d, String open) => d == null ? open : isoDate(d);
  bool overlap(TvSlide a, TvSlide b) =>
      a.takeover &&
      b.takeover &&
      day(a.startsOn, '0000-01-01').compareTo(day(b.endsOn, '9999-12-31')) <= 0 &&
      day(b.startsOn, '0000-01-01').compareTo(day(a.endsOn, '9999-12-31')) <= 0 &&
      (a.fromTime ?? '00:00').compareTo(b.toTime ?? '24:00') < 0 &&
      (b.fromTime ?? '00:00').compareTo(a.toTime ?? '24:00') < 0;
  return {
    for (final s in on)
      if ([
        for (final o in on) if (o != s && overlap(s, o)) 'overlaps takeover "${name(o)}"',
        for (final o in on) if (o != s && s.mediaName != null && o.mediaName == s.mediaName) 'same file as "${name(o)}"',
      ] case final m when m.isNotEmpty)
        s.id!: m.join('; '),
  };
}

// ---------- smart storage ----------

final _code = RegExp(r'^[A-Z0-9]+(-[A-Z0-9]+)*$');

/// Place codes are capitals, digits and dashes (R15-L-S3): the database's check, before the round trip.
bool validCode(String code) => _code.hasMatch(code);

/// Places parents first, each with its depth; siblings by code, then name. A place whose parent is missing is a root.
List<(Map<String, dynamic>, int)> placeTree(List<Map<String, dynamic>> places) {
  final ids = {for (final p in places) Place(p).id};
  final kids = <Object?, List<Map<String, dynamic>>>{};
  for (final p in places) {
    kids.putIfAbsent(ids.contains(Place(p).parentId) ? Place(p).parentId : null, () => []).add(p);
  }
  String key(Map<String, dynamic> p) => '${Place(p).code ?? '~'} ${Place(p).name}';
  final out = <(Map<String, dynamic>, int)>[];
  final seen = <Object?>{};
  void walk(Object? parent, int depth) {
    for (final p in (kids[parent] ?? <Map<String, dynamic>>[])..sort((a, b) => key(a).compareTo(key(b)))) {
      if (!seen.add(Place(p).id)) continue;
      out.add((p, depth));
      walk(Place(p).id, depth + 1);
    }
  }

  walk(null, 0);
  // a parent loop: show those places at the top rather than lose them
  out.addAll([for (final p in places) if (!seen.contains(Place(p).id)) (p, 0)]);
  return out;
}

/// The hand-over record of a booking's kit, one line per hand-over or return (the rows written in the same minute, to the
/// same person, by the same staff member), oldest first:
/// "Tue 8 Jan 10:05 · handed to Ana by Rui: 2 × PS4 controller, Meta Quest 3 (OLT-0001)".
List<String> handoverLines(
  List<Map<String, dynamic>> rows, {
  required Map<int, String> items,
  required Map<int, String> tags,
  required Map<int, String> people,
  DateTime? now,
}) {
  final groups = <String, List<Map<String, dynamic>>>{};
  for (final r in rows) {
    final at = DateTime.parse(r['at'] as String).toLocal();
    final minute = DateTime(at.year, at.month, at.day, at.hour, at.minute);
    groups.putIfAbsent('${minute.toIso8601String()}|${r['kind']}|${r['person_id']}|${r['by_staff']}', () => []).add(r);
  }
  return [
    for (final g in groups.values)
      () {
        final first = g.first;
        final at = DateTime.parse(first['at'] as String).toLocal();
        final who = people[first['person_id']] ?? 'someone';
        final staff = people[first['by_staff']];
        final things = [
          for (final r in g)
            r['asset_id'] != null
                ? '${items[r['item_id']] ?? 'item ${r['item_id']}'} (${tags[r['asset_id']] ?? 'tagged'})'
                : '${r['qty']} × ${items[r['item_id']] ?? 'item ${r['item_id']}'}',
        ].join(', ');
        return '${dayLabel(at, now: now)} ${hhmm(at)} · ${first['kind'] == 'issue' ? 'handed to' : 'taken back from'} $who'
            '${staff == null ? '' : ' by $staff'}: $things';
      }(),
  ];
}

/// A collection of the paper archive in words: "38 sheets, 30 checked · 112 lines · 2019 to 2023".
String collectionLine(Map<String, dynamic> c) {
  String? year(Object? d) => d == null ? null : '$d'.substring(0, 4);
  final from = year(c['first_on']), to = year(c['last_on']);
  return [
    '${c['sheets']} sheets, ${c['reviewed']} checked',
    '${c['lines']} lines',
    if (from != null) from == to ? from : '$from to $to',
  ].join(' · ');
}

/// One checked line of the archive in words: "2 × Tripod" and "1 Mar 2019 · Project Factory · Ana Prova".
({String title, String detail}) archiveLineWords(Map<String, dynamic> l, Map<int, String> items, Map<int, String> people) {
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final out = l['out_on'] == null ? null : DateTime.tryParse(l['out_on'] as String);
  final qty = l['qty'] as num? ?? 1;
  return (
    title: '${qty == qty.roundToDouble() ? qty.round() : qty} × ${items[l['item_id']] ?? l['item_text']}',
    detail: [
      out == null ? 'no date' : '${out.day} ${months[out.month - 1]} ${out.year}',
      if (l['course'] != null) '${l['course']}',
      if (people[l['person_id']] != null) people[l['person_id']]!,
    ].join(' · '),
  );
}

/// The archive lines that hold every word of the search, in the item (as written or as matched), the course, the
/// year or the person; all of them when the search is empty.
List<Map<String, dynamic>> searchArchive(List<Map<String, dynamic>> lines, String query, Map<int, String> items, Map<int, String> people) {
  final words = query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return lines;
  return [
    for (final l in lines)
      if (() {
        final text = [l['item_text'], items[l['item_id']], l['course'], people[l['person_id']], '${l['out_on'] ?? ''}'.split('-').first]
            .whereType<String>()
            .join(' ')
            .toLowerCase();
        return words.every(text.contains);
      }())
        l,
  ];
}

/// One late kit in words: "Take-home kit: 2 not returned, due Tue 8 Jan".
String lateLine(Map<String, dynamic> r, {DateTime? now}) =>
    '${r['title']}: ${r['n_out']} not returned, due ${dayLabel(DateTime.parse(r['due'] as String).toLocal(), now: now)}';

/// Why a place is on the Count due list (a places_due row).
String dueLine(Map<String, dynamic> r, {DateTime? now}) {
  if (r['due_on'] == null) return 'never counted';
  final late = r['days_late'] as int;
  return 'due ${dayLabel(DateTime.parse(r['due_on'] as String), now: now)}'
      '${late <= 0 ? '' : ' · $late ${late == 1 ? 'day' : 'days'} late'}';
}

/// What a place can be (places.type), from the biggest to the smallest.
const placeTypes = ['zone', 'room', 'cabinet', 'door', 'rack', 'shelf', 'cell', 'box'];

/// The places directly inside a place: by their sort order (cells in reading order), then by code and name.
List<Map<String, dynamic>> placesInside(List<Map<String, dynamic>> places, Object? id) {
  String key(Map<String, dynamic> p) => '${Place(p).code ?? '~'} ${Place(p).name}';
  int order(Map<String, dynamic> p) => (Place(p).sort) ?? 1 << 30;
  return [
    for (final p in places)
      if (Place(p).parentId == id) p
  ]..sort((a, b) => order(a) != order(b) ? order(a).compareTo(order(b)) : key(a).compareTo(key(b)));
}

/// Ids of every place under a place, not the place itself. A parent loop ends where it started.
Set<Object?> placesUnder(List<Map<String, dynamic>> places, Object? id) {
  final out = <Object?>{};
  var edge = <Object?>[id];
  while (edge.isNotEmpty) {
    edge = [
      for (final p in places)
        if (edge.contains(Place(p).parentId) && Place(p).id != id && out.add(Place(p).id)) Place(p).id
    ];
  }
  return out;
}

/// A place code out of what a scan gives: the code itself, or a label's link (…?place=CODE). In capitals; null when empty.
String? scannedPlaceCode(String raw) {
  final text = raw.trim();
  final link = RegExp(r'[?&]place=([^&#\s]+)').firstMatch(text);
  final code = (link == null ? text : Uri.decodeComponent(link.group(1)!)).toUpperCase();
  return code.isEmpty ? null : code;
}

/// Why a place can't go inside another; null when it can. Not inside itself, and not inside a place that is inside it.
String? moveProblem(List<Map<String, dynamic>> places, Object? id, Map<String, dynamic>? target) {
  if (target == null) return 'No place has that code.';
  if (Place(target).id == id) return 'That is this place.';
  if (placesUnder(places, id).contains(Place(target).id)) return 'That place is inside this one.';
  return null;
}

/// What the places under a place hold, per item (stock rows: item_id, place_id, qty). Items that sum to 0 are left out.
Map<int, num> stockInside(List<Map<String, dynamic>> places, List<Map<String, dynamic>> stockRows, Object? id) {
  final under = placesUnder(places, id);
  final out = <int, num>{};
  for (final s in stockRows) {
    if (under.contains(StockLine(s).placeId)) out[StockLine(s).itemId!] = (out[StockLine(s).itemId!] ?? 0) + (StockLine(s).qty!);
  }
  return out..removeWhere((_, qty) => qty == 0);
}

/// How many different items a place holds, with everything inside it.
int itemsAt(List<Map<String, dynamic>> places, List<Map<String, dynamic>> stockRows, Object? id) {
  final here = {...placesUnder(places, id), id};
  return {
    for (final s in stockRows)
      if (here.contains(StockLine(s).placeId) && StockLine(s).qty != 0) StockLine(s).itemId
  }.length;
}

/// Tagging one unit here: the tag's receive, plus an untagged −1 only when an untagged one was recorded here.
/// Otherwise the unit was never recorded, and the receive alone adds it.
List<Map<String, dynamic>> tagRows(int itemId, int assetId, int placeId, num untaggedHere, {int? byStaff}) => [
      movementRow(kind: 'receive', itemId: itemId, qty: 1, to: placeId, assetId: assetId, byStaff: byStaff, note: 'tagged'),
      if (untaggedHere > 0) movementRow(kind: 'adjust', itemId: itemId, qty: -1, to: placeId, byStaff: byStaff, note: 'tagged'),
    ];

/// A booking's kit, tagged units first: an issue takes the tags on that shelf, a return brings back the tags the person holds;
/// untagged units make up the rest. assets: id, item_id, tag. where (asset_place): asset_id, place_id, person_id.
/// Returns the rows and the picked tags, to show before anything is written.
(List<Map<String, dynamic>>, List<String>) kitRows(String kind, List<Map<String, dynamic>> kit, int? placeId, int? personId,
    List<Map<String, dynamic>> assets, List<Map<String, dynamic>> where,
    {int? activityId, int? byStaff}) {
  final pool = {
    for (final w in where)
      if (kind == 'issue' ? placeId != null && w['place_id'] == placeId : personId != null && w['person_id'] == personId) w['asset_id']
  };
  final rows = <Map<String, dynamic>>[];
  final picked = <String>[];
  for (final k in kit) {
    final item = k['item_id'] as int;
    var left = k['qty'] as num;
    for (final a in assets) {
      if (left < 1) break;
      if (Unit(a).itemId != item || !pool.remove(Unit(a).id)) continue;
      left -= 1;
      picked.add(Unit(a).tag!);
      rows.add(movementRow(
          kind: kind, itemId: item, qty: 1, from: placeId, to: placeId, personId: personId, activityId: activityId, byStaff: byStaff, assetId: Unit(a).id!));
    }
    if (left > 0) {
      rows.add(movementRow(kind: kind, itemId: item, qty: left, from: placeId, to: placeId, personId: personId, activityId: activityId, byStaff: byStaff));
    }
  }
  return (rows, picked);
}

/// Stocktake "found here": a tagged unit seen here but recorded elsewhere comes here. A move from its place, a return from whoever
/// holds it, or a receive if it was nowhere. Nothing when it is already here. where: its asset_place row, or null.
List<Map<String, dynamic>> foundRows(Map<String, dynamic> asset, Map<String, dynamic>? where, int placeId, {int? byStaff}) {
  final from = where?['place_id'] as int?, person = where?['person_id'] as int?;
  if (from == placeId) return [];
  return [
    movementRow(
        kind: from != null ? 'move' : (person != null ? 'return' : 'receive'),
        itemId: Unit(asset).itemId!,
        qty: 1,
        from: from,
        to: placeId,
        personId: person,
        assetId: Unit(asset).id!,
        byStaff: byStaff,
        note: 'stocktake')
  ];
}

/// Portable equipment asked for more than the lab owns: at each session of this booking, its kit plus every overlapping
/// approved booking's kit, against the lab's total stock. others: (booking, item id -> qty). totals: item id -> units owned.
List<String> demandWarnings(
    Activity a, Map<int, num> mine, List<(Activity, Map<int, num>)> others, Map<int, num> totals, Map<int, String> names) {
  final out = <String>[];
  final length = a.end.difference(a.start);
  for (final s in a.occurrences()) {
    final e = s.add(length);
    for (final item in mine.keys) {
      var need = mine[item]!;
      final who = <String>[];
      for (final (o, kit) in others) {
        final q = kit[item];
        if (q == null || o.id == a.id) continue;
        final oLength = o.end.difference(o.start);
        if (o.occurrences().any((os) => os.isBefore(e) && s.isBefore(os.add(oLength)))) {
          need += q;
          who.add('${o.title} $q');
        }
      }
      final have = totals[item] ?? 0;
      if (who.isNotEmpty && need > have) {
        out.add('${isoDate(s)} ${hhmm(s)}: ${names[item] ?? 'item $item'} needed $need (this ${mine[item]}, ${who.join(', ')}), '
            'the lab has $have');
      }
    }
  }
  return out;
}

/// Matches an extracted student number first, then the extracted name.
int? personFor(Map extracted, List<Map<String, dynamic>> people) {
  final number = extracted['student_number']?.toString().trim();
  if (number != null && number.isNotEmpty) {
    for (final p in people) {
      if (p['student_number']?.toString() == number) return p['id'] as int;
    }
  }
  final name = extracted['name']?.toString().trim().toLowerCase();
  if (name == null || name.isEmpty) return null;
  for (final p in people) {
    if (p['name']?.toString().trim().toLowerCase() == name) return p['id'] as int;
  }
  return null;
}

/// Converts edited sheet lines to the JSON shape accepted by approve_sheet.
List<Map<String, dynamic>> sheetLoans({required int? personId, String? course, String? outOn, String? backOn, required List<Map<String, dynamic>> lines}) {
  final out = _archiveDate(outOn, 'Out on');
  final back = _archiveDate(backOn, 'Back on');
  if (out != null && back != null && back.compareTo(out) < 0) throw ArgumentError('Back on must not be before out on.');
  return [
    for (final line in lines)
      if (line['item_text']?.toString().trim().isNotEmpty == true)
        {
          'person_id': personId,
          'course': course?.trim(),
          'item_id': line['item_id'],
          'item_text': line['item_text'].toString().trim(),
          'qty': _quantity(line['qty']),
          'out_on': out,
          'back_on': back,
        },
  ];
}

num _quantity(Object? value) {
  final n = value is num ? value : num.tryParse('$value') ?? 1;
  return n < 1 ? 1 : n;
}

String? _archiveDate(String? value, String label) {
  final s = value?.trim() ?? '';
  if (s.isEmpty) return null;
  final parsed = DateTime.tryParse(s);
  if (parsed == null || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(s) || isoDate(parsed) != s) {
    throw ArgumentError('$label must be a real date in YYYY-MM-DD format.');
  }
  return s;
}

/// Totals usage by item, retaining archive and live units separately.
List<({String name, num units, num archive, num live})> topItems(List<Map<String, dynamic>> usageRows, {int n = 10}) {
  final totals = <String, ({num units, num archive, num live})>{};
  for (final row in usageRows) {
    final name = row['name'].toString(), units = row['units'] as num;
    final old = totals[name] ?? (units: 0, archive: 0, live: 0);
    totals[name] = (units: old.units + units, archive: old.archive + (row['source'] == 'archive' ? units : 0), live: old.live + (row['source'] == 'live' ? units : 0));
  }
  final rows = [for (final e in totals.entries) (name: e.key, units: e.value.units, archive: e.value.archive, live: e.value.live)];
  rows.sort((a, b) => b.units == a.units ? a.name.compareTo(b.name) : b.units.compareTo(a.units));
  return rows.take(n < 0 ? 0 : n).toList();
}

/// Returns items whose recorded peak reached the current owned quantity.
List<Map<String, dynamic>> buyList(List<Map<String, dynamic>> peaks) => [...peaks.where((r) => (r['peak'] as num) >= (r['owned'] as num))]
  ..sort((a, b) {
    final left = (a['peak'] as num) - (a['owned'] as num);
    final right = (b['peak'] as num) - (b['owned'] as num);
    return right == left ? a['name'].toString().compareTo(b['name'].toString()) : right.compareTo(left);
  });

/// A video wall playlist entry (wall_slides). Same schedule fields as TvSlide; the wall server applies the TV's rules.
class WallSlide {
  WallSlide({
    this.id,
    this.mode = 'videowall',
    this.title = '',
    List<String>? mediaNames,
    this.seconds,
    this.cycleSeconds,
    this.fit = 'fit',
    this.showTitle = false,
    this.credits = '',
    this.logo = false,
    this.matte = 0,
    this.position = 0,
    this.active = true,
    this.startsOn,
    this.endsOn,
    this.fromTime,
    this.toTime,
    this.takeover = false,
    this.every,
    this.activityId,
    this.preset = false,
  }) : mediaNames = mediaNames ?? [];

  factory WallSlide.fromRow(Map<String, dynamic> r) => WallSlide(
        id: r['id'] as int?,
        mode: r['mode'] as String,
        title: r['title'] as String? ?? '',
        mediaNames: [for (final n in (r['media_names'] as List? ?? const [])) n as String],
        seconds: r['seconds'] as int?,
        cycleSeconds: r['cycle_seconds'] as int?,
        fit: r['fit'] as String? ?? 'fit',
        showTitle: r['show_title'] as bool? ?? false,
        credits: r['credits'] as String? ?? '',
        logo: r['logo'] as bool? ?? false,
        matte: r['matte'] as int? ?? 0,
        position: r['position'] as int? ?? 0,
        active: r['active'] as bool? ?? true,
        startsOn: r['starts_on'] == null ? null : DateTime.parse(r['starts_on'] as String),
        endsOn: r['ends_on'] == null ? null : DateTime.parse(r['ends_on'] as String),
        fromTime: (r['from_time'] as String?)?.substring(0, 5),
        toTime: (r['to_time'] as String?)?.substring(0, 5),
        takeover: r['takeover'] as bool? ?? false,
        every: r['every_seconds'] as int?,
        activityId: r['activity_id'] as int?,
        preset: r['preset'] as bool? ?? false,
      );

  int? id;
  String mode; // 'mosaic' (one file per screen) or 'videowall' (one picture over all screens)
  String title, fit, credits; // fit: fit (bars), fill (cut), center (no scaling)
  List<String> mediaNames; // videowall: exactly one; mosaic: empty = every file in the folder
  int? seconds, cycleSeconds, every, activityId;
  bool showTitle, logo, active, takeover, preset;
  int matte, position;
  DateTime? startsOn, endsOn;
  String? fromTime, toTime;

  Map<String, dynamic> toRow() => {
        'mode': mode,
        'title': _blank(title),
        'media_names': mediaNames,
        'seconds': seconds,
        'cycle_seconds': mode == 'mosaic' ? cycleSeconds : null,
        'fit': fit,
        'show_title': showTitle,
        'credits': _blank(credits),
        'logo': logo,
        'matte': matte,
        'position': position,
        'active': active,
        'starts_on': startsOn == null ? null : isoDate(startsOn!),
        'ends_on': endsOn == null ? null : isoDate(endsOn!),
        'from_time': fromTime,
        'to_time': toTime,
        'takeover': takeover,
        'every_seconds': every,
        'activity_id': activityId,
        'preset': preset,
      };

  /// The first thing to fix before saving, or null.
  String? problem() {
    if (mode == 'videowall' && mediaNames.length != 1) return 'Pick one file for the videowall.';
    if (seconds != null && seconds! < 1) return 'Seconds must be at least 1.';
    if (cycleSeconds != null && cycleSeconds! < 1) return 'Cycle seconds must be at least 1.';
    if (matte < 0 || matte > 400) return 'Matte is 0 to 400 px.';
    return scheduleProblem('wall', seconds: seconds, every: every, takeover: takeover, activityId: activityId, startsOn: startsOn, endsOn: endsOn, fromTime: fromTime, toTime: toTime);
  }
}

/// The office's line about the wall, from the server's heartbeat (wall_status). ok is false when the server has not
/// reported for 60 s (its heartbeat is every 10 s), never reported, or its last Supabase call failed.
({String text, bool ok}) wallStatusLine(Map<String, dynamic>? r, DateTime now) {
  String hm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  final seen = r?['seen_at'] == null ? null : DateTime.parse(r!['seen_at'] as String).toLocal();
  if (seen == null) return (text: 'Wall: the wall server has not reported yet.', ok: false);
  if (now.difference(seen).inSeconds >= 60) return (text: 'Wall not reporting since ${hm(seen)}: is the wall server running?', ok: false);
  final screens = (r!['screens'] as Map?) ?? const {};
  final on = screens.values.where((s) => (s as Map)['on'] == true).length;
  final errorAt = r['error_at'] == null ? null : DateTime.parse(r['error_at'] as String).toLocal();
  final failing = errorAt != null && !errorAt.isBefore(seen);
  return (
    text: '${r['playing'] ?? 'Wall'} · $on/${screens.length} screens on${failing ? ' · ${r['error']}' : ''}',
    ok: !failing,
  );
}

/// A calm operator message when the wall server has stopped reporting.
String? wallStaleLine(Map? status, DateTime now) {
  String hm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  final seen = status?['seen_at'] == null ? null : DateTime.parse(status!['seen_at'] as String).toLocal();
  if (seen == null) return 'Wall server has not reported yet';
  if (now.difference(seen).inSeconds <= 60) return null;
  final screens = (status!['screens'] as Map?) ?? const {};
  final on = screens.values.where((s) => (s as Map)['on'] == true).length;
  return 'Wall off or server down since ${hm(seen)} · last $on/${screens.length} screens on';
}

/// Screen codes as rows of the wall: letter = column, number = row (a1 top left). The server owns the grid size;
/// the office only lays out the codes it reports.
List<List<String>> wallGrid(Iterable<String> codes) {
  final rows = <int, List<String>>{};
  for (final c in codes) {
    final row = int.tryParse(c.substring(1));
    if (row != null) (rows[row] ??= []).add(c);
  }
  return [for (final r in (rows.keys.toList()..sort())) rows[r]!..sort()];
}

/// A Pi's power and heat from `vcgencmd get_throttled` (hex). Low bits: happening now; bits 16-19: since boot.
/// null when everything is clean or unknown.
String? piPower(String? throttled) {
  final v = int.tryParse((throttled ?? '').replaceFirst('0x', ''), radix: 16);
  if (v == null || v == 0) return null;
  final parts = [
    if (v & 0x1 != 0) 'under-voltage now',
    if (v & 0x1 == 0 && v & 0x10000 != 0) 'under-voltage since boot',
    if (v & 0x4 != 0) 'throttled now',
    if (v & 0x8 != 0) 'too hot now',
    if (v & 0x8 == 0 && v & 0x80000 != 0) 'hit heat limit since boot',
  ];
  return parts.isEmpty ? 'throttled since boot' : parts.join(', ');
}

/// What the wall server says about preparing a file ('queued', 'rendering 40%', 'failed: ffmpeg exit 1'), in words.
String renderWords(String job) => switch (job) {
  'queued' => 'waiting to be prepared',
  'failed: disk' => "could not be prepared: the wall server's disk is full",
  _ when job.startsWith('rendering') => job.replaceFirst('rendering', 'preparing'),
  _ when job.startsWith('failed') => 'could not be prepared: check the file or upload it again',
  _ => job,
};

/// Why two ideas match: the AI's reason and how close they are.
String matchWords(Map<String, dynamic> m) => '${m['reason']} · ${((m['score'] as num) * 100).round()} % match';

const _levels = ['urgent', 'warning', 'info'];

/// Urgent first; inside a level as the database sent them.
List<Map<String, dynamic>> sortAlerts(List<Map<String, dynamic>> rows) => [
  for (final level in _levels) ...rows.where((r) => r['level'] == level),
];

/// "Wall screens are off (3)"; a single fault needs no number.
String alertTitle(Map<String, dynamic> r) => (r['n'] as num? ?? 1) > 1 ? '${r['title']} (${r['n']})' : '${r['title']}';

String alertLine(Map<String, dynamic> r, {DateTime? now}) => [
  if (r['detail'] != null) '${r['detail']}',
  if (r['since'] != null) 'since ${whenWords('${r['since']}', now: now)}',
].join(' · ');

/// The faults that deserve a number on the More tab: open requests have their own page.
int alertCount(List<Map<String, dynamic>> rows) => rows.where((r) => r['level'] != 'info').length;

String _dayWords(Object? day, {DateTime? now}) => dayLabel(DateTime.parse('$day'), now: now);

/// "Fri 1 Mar 2019 to Fri 8 Mar 2019 · Project Factory · paper form". A paper form without a return date is not "still out".
String loanLine(Map<String, dynamic> r, {DateTime? now}) {
  final paper = r['source'] == 'archive';
  return [
    [
      r['out_on'] == null ? 'No date' : _dayWords(r['out_on'], now: now),
      if (r['back_on'] != null) 'to ${_dayWords(r['back_on'], now: now)}' else if (!paper) '(still out)',
    ].join(' '),
    if (r['course'] != null) '${r['course']}',
    if (paper) 'paper form',
  ].join(' · ');
}

const loanLimit = 500;

/// "14 loans, 22 units".
String loanTotals(List<Map<String, dynamic>> rows) {
  if (rows.isEmpty) return 'Never lent.';
  final units = rows.fold<num>(0, (sum, r) => sum + (r['qty'] as num));
  return '${rows.length >= loanLimit ? 'The newest ${rows.length}' : rows.length} loan${rows.length == 1 ? '' : 's'}, $units unit${units == 1 ? '' : 's'}';
}
