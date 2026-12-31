// Every query the office makes. RLS lets only staff (people.is_staff, linked by auth_user_id) read or write.
import 'dart:math';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'logic.dart';
import 'models.dart';

export 'models.dart';

SupabaseClient get db => Supabase.instance.client;

/// Gives up after 20 s instead of leaving a spinner forever (lesson from UNIDCOM RIMS).
class TimeoutClient extends http.BaseClient {
  final _inner = http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      _inner.send(request).timeout(const Duration(seconds: 20));
}

/// Reference lists the pages need, loaded once per page.
class Refs {
  Refs(List<Rec> places, this.people, this.orgs, List<Rec> items, List<Rec> assets, this.me)
      : places = places as List<Place>,
        items = items as List<Item>,
        assets = assets as List<Unit>;
  final List<Place> places;
  final List<Item> items;
  final List<Unit> assets;
  final List<Rec> people, orgs;
  final int? me; // the signed-in staff member's people.id
  List<Rec> get rooms => [for (final p in places) if (p.kind == 'room') p];
  Map<int, String> get itemNames => {for (final i in items) i.id!: i.name!};
  Rec? placeByCode(String code) => places.where((p) => p.code == code).firstOrNull;
  String placeName(int? id) {
    final p = places.where((p) => p.id == id).firstOrNull;
    return p == null ? '?' : (p.code == null ? p.name! : '${p.code} · ${p.name}');
  }
}

Future<Refs> loadRefs() async {
  final r = await Future.wait([
    db.from('places').select(placeCols).order('name'),
    db.from('people').select('id,name,kind,email,student_number').order('name'),
    db.from('organizations').select('id,name').order('name'),
    db.from('items').select('id,name,kind,note,lendable').isFilter('merged_into', null).order('name'),
    db.from('assets').select('id,item_id,tag,serial,condition').order('tag'),
    db.from('people').select('id').eq('auth_user_id', db.auth.currentUser!.id).maybeSingle(),
  ]);
  return Refs(r[0] as List<Rec>, r[1] as List<Rec>, r[2] as List<Rec>, r[3] as List<Rec>, r[4] as List<Rec>, (r[5] as Rec?)?['id'] as int?);
}

Future<(List<Rec>, List<Rec>, List<Rec>)> reportSource(String from, String to) async {
  final end = DateTime.parse(to).add(const Duration(days: 1)).toIso8601String().substring(0, 10);
  final activities = await db.from('activities')
      .select('id,title,kind,status,starts_at,requester_id,requester_display')
      .eq('kind', 'equipment').gte('starts_at', from).lt('starts_at', end);
  final ids = [for (final a in activities) a['id'] as int];
  if (ids.isEmpty) return (activities, <Rec>[], <Rec>[]);
  final rows = await Future.wait([
    db.from('activity_items').select('activity_id,item_id,qty').inFilter('activity_id', ids),
    db.from('movements').select('activity_id,kind,qty,item_id').inFilter('activity_id', ids).inFilter('kind', ['issue', 'return']),
  ]);
  return (activities, rows[0], rows[1]);
}

/// Every movement in [from, to] (yyyy-mm-dd, inclusive), oldest first, plus the purpose of the
/// activities they belong to (for the course column).
Future<(List<Rec>, List<Rec>)> movementsIn(String from, String to) async {
  final end = DateTime.parse(to).add(const Duration(days: 1)).toIso8601String().substring(0, 10);
  final moves = <Rec>[];
  for (var i = 0; ; i += 1000) {
    final page = await db.from('movements')
        .select('id,at,kind,item_id,asset_id,qty,from_place,to_place,person_id,activity_id,by_staff,note,course')
        .gte('at', from).lt('at', end).order('at').range(i, i + 999);
    moves.addAll(page);
    if (page.length < 1000) break;
  }
  final ids = {for (final m in moves) if (m['activity_id'] != null) m['activity_id'] as int}.toList();
  if (ids.isEmpty) return (moves, <Rec>[]);
  final activities = await db.from('activities').select('id,purpose').inFilter('id', ids);
  return (moves, activities);
}

const placeCols = 'id,name,iade_name,kind,tier,parent_id,code,counted_at,count_every,type,structural,sort';

/// Upcoming activities, plus repeating ones that started earlier.
Future<List<Activity>> upcoming() async {
  final since = DateTime.now().subtract(const Duration(days: 1)).toUtc().toIso8601String();
  final rows = await db.from('activities').select().or('ends_at.gte.$since,rrule.not.is.null').order('starts_at');
  return [for (final r in rows) Activity.fromRow(r)];
}

Future<int> saveActivity(Activity a) async {
  if (a.id != null) {
    await db.from('activities').update(a.toRow()).eq('id', a.id!);
    return a.id!;
  }
  return (await db.from('activities').insert(a.toRow()).select('id').single())['id'] as int;
}

/// Lessons on [day] (YYYY-MM-DD) that bear on a consultation: in the lab rooms, and of the staff member's own master
/// programme (they study there). Private: office only.
Future<List<Rec>> dayLessons(String day, List<String> roomNames) async {
  final rows = await db
      .from('lessons')
      .select('start_time,end_time,course,rooms,programmes')
      .eq('date', day)
      .or('rooms.ov.{${roomNames.map((r) => '"$r"').join(',')}},programmes.cs.{"$myProgramme"}')
      .order('start_time');
  return [for (final r in rows) r];
}

/// The programme the lab's staff member studies (the master's), as it appears in the timetable.
const myProgramme = 'Mestrado em Computação Criativa e Inteligência Artificial';

Future<List<String>> clashWarnings(Activity a, Refs refs) async {
  if (a.placeIds.isEmpty) return [...await _stationaryClashes(a, refs), ...await _demand(a, refs)];
  final names = {
    for (final r in refs.rooms)
      if (a.placeIds.contains(r['id'])) (r['iade_name'] ?? r['name']) as String
  };
  final last = a.occurrences().last;
  final lessons = await db
      .from('lessons')
      .select('date,start_time,end_time,course,rooms')
      .gte('date', isoDate(a.start))
      .lte('date', isoDate(last))
      .overlaps('rooms', names.toList());
  final others = await db.from('activities').select().eq('status', 'approved').overlaps('place_ids', a.placeIds);
  return [
    ...clashes(a, names, lessons, [for (final o in others) Activity.fromRow(o)]),
    ...await _stationaryClashes(a, refs),
    ...await _demand(a, refs),
  ];
}

/// Portable kit lines that, with overlapping approved bookings, ask for more than the lab owns.
Future<List<String>> _demand(Activity a, Refs refs) async {
  if (a.id == null) return [];
  final mine = {
    for (final k in await equipment(a.id!))
      if ((k['items'] as Rec)['kind'] != 'stationary') k['item_id'] as int: k['qty'] as num
  };
  if (mine.isEmpty) return [];
  final rows = await db
      .from('activity_items')
      .select('item_id,qty,activities!inner(*)')
      .inFilter('item_id', mine.keys.toList())
      .eq('activities.status', 'approved')
      .neq('activity_id', a.id!);
  final byActivity = <int, (Activity, Map<int, num>)>{};
  for (final r in rows) {
    final o = Activity.fromRow(r['activities'] as Rec);
    byActivity.putIfAbsent(o.id!, () => (o, <int, num>{})).$2[r['item_id'] as int] = r['qty'] as num;
  }
  final totals = <int, num>{};
  for (final s in await stock()) {
    final item = s['item_id'] as int;
    if (mine.containsKey(item)) totals[item] = (totals[item] ?? 0) + (s['qty'] as num);
  }
  return demandWarnings(a, mine, byActivity.values.toList(), totals, refs.itemNames);
}

/// The same laser cutter / printer booked by another approved activity at an overlapping time.
Future<List<String>> _stationaryClashes(Activity a, Refs refs) async {
  if (a.id == null) return [];
  final mine = {
    for (final k in await equipment(a.id!))
      if ((k['items'] as Rec)['kind'] == 'stationary') k['item_id'] as int
  };
  if (mine.isEmpty) return [];
  final rows = await db
      .from('activity_items')
      .select('item_id,activities!inner(*)')
      .inFilter('item_id', mine.toList())
      .eq('activities.status', 'approved')
      .neq('activity_id', a.id!);
  final byActivity = <int, (Activity, Set<int>)>{};
  for (final r in rows) {
    final o = Activity.fromRow(r['activities'] as Rec);
    byActivity.putIfAbsent(o.id!, () => (o, <int>{})).$2.add(r['item_id'] as int);
  }
  return equipmentClashes(a, mine, byActivity.values.toList(), refs.itemNames);
}

Future<List<Rec>> equipment(int activityId) =>
    db.from('activity_items').select('item_id,qty,prepared,items(name,kind)').eq('activity_id', activityId).order('item_id');

/// What was handed over and taken back for a booking's kit, oldest first: the rows of its hand-over record.
Future<List<Rec>> kitMovements(int activityId) => db
    .from('movements')
    .select('id,kind,item_id,asset_id,qty,person_id,by_staff,at')
    .eq('activity_id', activityId)
    .inFilter('kind', ['issue', 'return'])
    .order('at')
    .order('id');

Future<void> setEquipment(int activityId, int itemId, num qty, bool prepared) => db
    .from('activity_items')
    .upsert({'activity_id': activityId, 'item_id': itemId, 'qty': qty, 'prepared': prepared});

Future<void> removeEquipment(int activityId, int itemId) =>
    db.from('activity_items').delete().eq('activity_id', activityId).eq('item_id', itemId);

Future<Rec> addPerson(String name, String kind, String email) => db
    .from('people')
    .insert({'name': name.trim(), 'kind': kind, 'email': email.trim().isEmpty ? null : email.trim().toLowerCase()})
    .select('id,name,kind,email')
    .single();

/// A new portable item can be requested on the public /kit/ list straight away; staff can switch that off.
Future<Rec> addItem(String name, String kind) => db
    .from('items')
    .insert({'name': name.trim(), 'kind': kind, 'lendable': kind == 'portable'})
    .select('id,name,kind,note,lendable')
    .single();

// ---------- inventory ----------

Future<List<Rec>> stock() => db.from('stock').select('item_id,place_id,qty');

Future<List<Rec>> onLoan() => db.from('on_loan').select('item_id,person_id,qty');

/// Movements are append-only: a mistake is corrected with an 'adjust' row, never edited.
Future<void> addMovements(List<Rec> rows) => db.from('movements').insert(rows);

// ---------- smart storage ----------

/// Where each tagged item is now (its latest movement): place_id, or person_id while on loan.
Future<List<Rec>> assetPlaces() => db.from('asset_place').select('asset_id,place_id,person_id,at');

Future<List<Rec>> assetHistory(int assetId) => db.from('movements')
    .select('kind,at,from_place,to_place,person_id,note')
    .eq('asset_id', assetId).order('at', ascending: false).limit(50);

/// The item's last 30 movements, newest first (item page history).
Future<List<Rec>> itemHistory(int itemId) => db.from('movements')
    .select('kind,at,from_place,to_place,person_id,qty,asset_id,note').eq('item_id', itemId).order('at', ascending: false).limit(30);

/// Everything in Needs attention (view storage_issues), waived ones already left out.
Future<List<Rec>> storageIssues() => db.from('storage_issues').select('code,a_id,b_id,detail,key').order('code').order('detail');

Future<Rec> savePlace(Rec row, int? id) => id == null
    ? db.from('places').insert(row).select(placeCols).single()
    : db.from('places').update(row).eq('id', id).select(placeCols).single();

Future<List<Rec>> loadPlaces() => db.from('places').select(placeCols).order('name');

/// Adds the cells of a shelf or cabinet as places (add_cells): letter = column from the left, number = row from the top.
/// Cells that exist stay as they are. Answers how many were added.
Future<int> addCells(String code, int cols, int rows) async =>
    await db.rpc('add_cells', params: {'p_parent': code, 'p_cols': cols, 'p_rows': rows}) as int;

/// A whole count in one database step (count_place): adjust rows for untagged differences, tagged units found or missing,
/// the count date. counted: item id -> untagged quantity; seen: ids of the tagged units ticked.
/// moves: the movements (foundRows) that bring here the ticked units recorded elsewhere; the database makes them itself
/// (p_move) in the same step. A database without p_move yet gets them written first, then the count.
/// Answers counted_at, adjusted, found, missing, moved, unexpected (ids) and next_count (a date, or null).
Future<Rec> countPlace(int placeId, Map<int, num> counted, Iterable<int> seen, {List<Rec> moves = const []}) async {
  final params = <String, dynamic>{
    'p_place': placeId,
    'p_counts': {for (final e in counted.entries) '${e.key}': e.value},
    'p_seen': seen.toList(),
  };
  Future<Rec> call(Rec p) async => Map<String, dynamic>.from(await db.rpc('count_place', params: p) as Map);
  if (moves.isEmpty) return call(params);
  try {
    return await call({...params, 'p_move': true});
  } on PostgrestException catch (e) {
    if (e.code != 'PGRST202') rethrow; // PostgREST: no function with these arguments
    await addMovements(moves);
    return call(params);
  }
}

/// Places to count (places_due): never counted first, then the longest overdue.
Future<List<Rec>> placesDue() => db
    .from('places_due')
    .select('place_id,code,name,due_on,days_late')
    .order('days_late', ascending: false, nullsFirst: true)
    .order('name');

Future<Rec> addAsset(int itemId, String tag, String serial) => db
    .from('assets')
    .insert({'item_id': itemId, if (tag.trim().isNotEmpty) 'tag': tag.trim(), 'serial': serial.trim().isEmpty ? null : serial.trim()})
    .select('id,item_id,tag,serial,condition')
    .single();

Future<void> setItemKind(int id, String kind) => db.from('items').update({'kind': kind}).eq('id', id);

String thumbPath(String path) => path.replaceFirst(RegExp(r'\.jpg$'), '.thumb.jpg');

final _photoUrls = <String, (String, DateTime)>{};

/// The item's photos, newest first, with signed URLs reused during the session.
Future<List<Rec>> itemPhotos(int itemId) async {
  final rows = await db.from('item_photos').select().eq('item_id', itemId).order('taken_at', ascending: false);
  final now = DateTime.now();
  final paths = {for (final r in rows) ...[r['path'] as String, thumbPath(r['path'] as String)]};
  final missing = [for (final path in paths) if (_photoUrls[path] == null || now.difference(_photoUrls[path]!.$2) >= const Duration(hours: 12)) path];
  if (missing.isNotEmpty) {
    final urls = await db.storage.from('item-photos').createSignedUrlsResult(missing, 86400);
    for (final path in missing) { _photoUrls.remove(path); }
    for (final u in urls.whereType<SignedUrlSuccess>()) { _photoUrls[u.path] = (u.signedUrl, now); }
  }
  return [for (final r in rows) {...r, 'url': _photoUrls[r['path']]?.$1, 'thumb': _photoUrls[thumbPath(r['path'] as String)]?.$1}];
}

Future<void> addItemPhoto({required int itemId, int? assetId, required Uint8List bytes, Uint8List? thumb, required String state, String? note}) async {
  final suffix = Random.secure().nextInt(65536).toRadixString(16).padLeft(4, '0');
  final path = 'items/$itemId/${DateTime.now().millisecondsSinceEpoch}-$suffix.jpg';
  final bucket = db.storage.from('item-photos');
  final uploaded = <String>[];
  try {
    await bucket.uploadBinary(path, bytes, fileOptions: const FileOptions(contentType: 'image/jpeg', cacheControl: '31536000'));
    uploaded.add(path);
    if (thumb != null) {
      final thumbnail = thumbPath(path);
      await bucket.uploadBinary(thumbnail, thumb, fileOptions: const FileOptions(contentType: 'image/jpeg', cacheControl: '31536000'));
      uploaded.add(thumbnail);
    }
    await db.from('item_photos').insert({'item_id': itemId, 'asset_id': assetId, 'path': path, 'state': state, 'note': note});
  } catch (_) {
    if (uploaded.isNotEmpty) {
      try { await bucket.remove(uploaded); } catch (_) {}
    }
    rethrow;
  }
}

/// Whether the public /kit/ list offers this item.
Future<void> setLendable(int itemId, bool lendable) => db.from('items').update({'lendable': lendable}).eq('id', itemId);

Future<void> updateAssets(List<int> ids, Rec change) => db.from('assets').update(change).inFilter('id', ids);

Future<void> waiveIssue(String key, int? staffId) => db.from('issue_waivers').insert({'key': key, 'by_staff': staffId});

/// Undo of a dismissal: the issue is back in Needs attention.
Future<void> unwaiveIssue(String key) => db.from('issue_waivers').delete().eq('key', key);

/// Soft merge (merge_items): the losers' stock, tagged items and kit lines move to the survivor; the losers stay, hidden.
Future<void> mergeItems(int survivor, List<int> losers) => db.rpc('merge_items', params: {'p_survivor': survivor, 'p_losers': losers});

// ---------- paper loan archive ----------

Future<List<Rec>> archiveSheets() => db
    .from('archive_sheets')
    .select('id,file_name,image_path,photo_at,raw_text,extracted,status,error,created_at')
    .order('id');

/// The digitised collections: sheets, checked sheets, loan lines and the dates they cover.
Future<List<Rec>> archiveCollections() => db.from('archive_collections').select().order('collection');

/// The checked lines of one collection, oldest first.
Future<List<Rec>> archiveLines(String collection) => db
    .from('archive_lines')
    .select('id,sheet_id,item_id,item_text,qty,out_on,back_on,course,person_id')
    .eq('collection', collection)
    .order('out_on')
    .order('id');

Future<String> archiveImageUrl(String path) => db.storage.from('archive').createSignedUrl(path, 3600);

Future<List<Rec>> matchItem(String text) async => [for (final r in await db.rpc('match_item', params: {'p_text': text}) as List) r as Rec];

Future<void> approveSheet(int id, List<Rec> loans) => db.rpc('approve_sheet', params: {'p_sheet': id, 'p_loans': loans});

Future<void> setStudentNumber(int personId, String number) => db.from('people').update({'student_number': number}).eq('id', personId);

Future<void> rejectSheet(int id) => db.from('archive_sheets').update({'status': 'rejected'}).eq('id', id);

Future<List<Rec>> usageByItem() => db.from('usage_by_item').select();
Future<List<Rec>> usageByCourse() => db.from('usage_by_course').select();
Future<List<Rec>> peakOnLoan() => db.from('peak_on_loan').select();

// ---------- book me ----------

Future<List<Rec>> consultationHours() =>
    db.from('consultation_hours').select('id,weekday,from_time,to_time,slot_minutes,places(name),people(name)').order('weekday').order('from_time');

Future<void> addConsultationHours(int staffId, int placeId, int weekday, String from, String to, int slotMinutes) => db
    .from('consultation_hours')
    .insert({'staff_id': staffId, 'place_id': placeId, 'weekday': weekday, 'from_time': from, 'to_time': to, 'slot_minutes': slotMinutes});

Future<void> removeConsultationHours(int id) => db.from('consultation_hours').delete().eq('id', id);

/// Everything a person asked for before: their lab history, newest first.
/// Kits, and loans with a return date, still out a day after they were due (late_loans), oldest first. personId: only that person's.
Future<List<Rec>> lateLoans({int? personId}) {
  final q = db.from('late_loans').select('activity_id,person_id,title,n_out,due');
  return (personId == null ? q : q.eq('person_id', personId)).order('due');
}

Future<List<Rec>> history(int personId) => db
    .from('activities')
    .select('id,title,kind,status,starts_at,purpose,contact_link')
    .eq('requester_id', personId)
    .order('starts_at', ascending: false)
    .limit(50);

// ---------- idea hub ----------

Future<List<Rec>> ideas(String status) => db
    .from('ideas')
    .select('id,body,status,workshop,created_at,ai_title,ai_keywords,people(name)')
    .eq('status', status)
    .order('created_at', ascending: false);

/// Idea counts per status; 0 when a status has none.
Map<String, int> countByStatus(Iterable<Rec> rows) => {
      for (final s in const ['new', 'approved', 'archived']) s: rows.where((r) => r['status'] == s).length,
    };

Future<Map<String, int>> ideaCounts() async => countByStatus(await db.from('ideas').select('status'));

Future<Rec> idea1(int id) => db
    .from('ideas')
    .select('id,person_id,body,link,can_bring,looking_for,status,workshop,created_at,ai_title,ai_summary,ai_keywords,ai_model,ai_done_at,'
        'people(name,email,student_number)')
    .eq('id', id)
    .single();

Future<void> updateIdea(int id, Rec change) => db.from('ideas').update(change).eq('id', id);

Future<List<Rec>> ideaMatches(int id) => db
    .from('idea_matches')
    .select('idea_a,idea_b,kind,score,reason,a_connect,b_connect,'
        'a:ideas!idea_matches_idea_a_fkey(id,ai_title,people(name)),b:ideas!idea_matches_idea_b_fkey(id,ai_title,people(name))')
    .or('idea_a.eq.$id,idea_b.eq.$id')
    .order('score', ascending: false);

Future<List<Rec>> personIdeas(int personId) =>
    db.from('ideas').select('id,status,created_at,ai_title,body').eq('person_id', personId).order('created_at', ascending: false);

Future<List<TvSlide>> tvSlides() async =>
    [for (final r in await db.from('tv_slides').select().order('position').order('id')) TvSlide.fromRow(r)];

/// Approved events and bookings from yesterday on, to link TV pages to.
Future<List<Rec>> tvEvents() async => await db
    .from('activities')
    .select('id,title,layer,starts_at,ends_at')
    .eq('status', 'approved')
    .gte('ends_at', DateTime.now().subtract(const Duration(days: 1)).toUtc().toIso8601String())
    .order('starts_at')
    .limit(100);

/// The edge node's heartbeat for the TV (one row), or null before its first run.
Future<Rec?> tvStatus() async => await db.from('tv_status').select().maybeSingle();

/// The files the edge node reported from its shared TV folder.
Future<List<Rec>> tvMedia() async => await db.from('tv_media').select('name,kind,playable,seconds').order('name');

Future<void> saveTvSlide(TvSlide s) async {
  if (s.id == null) {
    await db.from('tv_slides').insert(s.toRow());
  } else {
    await db.from('tv_slides').update(s.toRow()).eq('id', s.id!);
  }
}

Future<void> deleteTvSlide(int id) async => await db.from('tv_slides').delete().eq('id', id);

Future<void> reorderTvSlides(List<int> ids) async =>
    await Future.wait([for (var i = 0; i < ids.length; i++) db.from('tv_slides').update({'position': i}).eq('id', ids[i])]);

Future<List<WallSlide>> wallSlides() async =>
    [for (final r in await db.from('wall_slides').select().order('position').order('id')) WallSlide.fromRow(r)];

/// The office's controls for the wall (one row): blackout, playing, sleep window, "show now".
Future<Rec?> wallState() async => await db.from('wall_state').select().maybeSingle();

/// The wall server's heartbeat (one row), or null before its first report.
Future<Rec?> wallStatus() async => await db.from('wall_status').select().maybeSingle();

Future<String> wallPreviewUrl() => db.storage.from('wall-preview').createSignedUrl('current.jpg', 60);

Future<void> setWallState(Rec fields) async => await db.from('wall_state').update(fields).eq('id', 1);

Future<void> saveWallSlide(WallSlide s) async {
  if (s.id == null) {
    await db.from('wall_slides').insert(s.toRow());
  } else {
    await db.from('wall_slides').update(s.toRow()).eq('id', s.id!);
  }
}

Future<void> deleteWallSlide(int id) async => await db.from('wall_slides').delete().eq('id', id);

Future<void> reorderWallSlides(List<int> ids) async =>
    await Future.wait([for (var i = 0; i < ids.length; i++) db.from('wall_slides').update({'position': i}).eq('id', ids[i])]);

/// What is wrong now, one row per fault (view alerts): key, area, level, title, detail, since, n. No names in it.
Future<List<Rec>> alertRows() => db.from('alerts').select('key,area,level,title,detail,since,n');

/// The loans of an item, or of what left these places, newest first: movements and the checked paper forms.
Future<List<Rec>> loanHistory({int? itemId, List<int>? placeIds}) {
  final q = db.from('loan_history').select('source,item_id,asset_id,person_id,qty,course,item_text,out_on,back_on');
  return (itemId != null ? q.eq('item_id', itemId) : q.inFilter('place_id', placeIds ?? const []))
      .order('out_on', ascending: false).limit(loanLimit);
}
