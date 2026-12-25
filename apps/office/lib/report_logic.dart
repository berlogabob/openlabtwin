const List<String> reportColumns = [
  'id',
  'date',
  'title',
  'requester',
  'email',
  'status',
  'items',
  'issued',
  'returned',
  'outstanding',
  'state',
];

String _num(num n) {
  final d = n.toDouble();
  if (d.isFinite && d == d.roundToDouble()) {
    return d.round().toString();
  }
  return n.toString();
}

List<Map<String, dynamic>> bookingReport({
  required List<Map<String, dynamic>> activities,
  required List<Map<String, dynamic>> lines,
  required List<Map<String, dynamic>> movements,
  required List<Map<String, dynamic>> people,
  required Map<int, String> itemNames,
  required String from,
  required String to,
}) {
  final peopleById = {for (final p in people) p['id']: p};

  final linesByActivity = <int, List<Map<String, dynamic>>>{};
  for (final l in lines) {
    (linesByActivity[l['activity_id']] ??= []).add(l);
  }
  for (final group in linesByActivity.values) {
    group.sort((a, b) => (a['item_id'] as int).compareTo(b['item_id'] as int));
  }

  final issuedByActivity = <int, num>{};
  final returnedByActivity = <int, num>{};
  for (final m in movements) {
    final aid = m['activity_id'] as int;
    if (m['kind'] == 'issue') {
      issuedByActivity[aid] = (issuedByActivity[aid] ?? 0) + (m['qty'] as num);
    } else if (m['kind'] == 'return') {
      returnedByActivity[aid] =
          (returnedByActivity[aid] ?? 0) + (m['qty'] as num);
    }
  }

  final rows = <Map<String, dynamic>>[];
  for (final a in activities) {
    if (a['kind'] != 'equipment') continue;
    final date = (a['starts_at'] as String).substring(0, 10);
    if (date.compareTo(from) < 0 || date.compareTo(to) > 0) continue;
    rows.add(a);
  }
  rows.sort((a, b) {
    final byStart = (a['starts_at'] as String).compareTo(
      b['starts_at'] as String,
    );
    if (byStart != 0) return byStart;
    return (a['id'] as int).compareTo(b['id'] as int);
  });

  final out = <Map<String, dynamic>>[];
  for (final a in rows) {
    final id = a['id'] as int;
    final requesterId = a['requester_id'] as int?;
    final person = requesterId != null ? peopleById[requesterId] : null;
    final requester =
        (person?['name'] as String? ?? a['requester_display'] as String? ?? '')
            .toString();
    final email = person?['email'] as String? ?? '';

    final group = linesByActivity[id] ?? <Map<String, dynamic>>[];
    final items = [
      for (final l in group)
        '${itemNames[l['item_id']] ?? 'item ${l['item_id']}'} x${_num(l['qty'] as num)}',
    ].join('; ');

    final issued = issuedByActivity[id] ?? 0;
    final returned = returnedByActivity[id] ?? 0;
    final outstanding = (issued - returned) < 0 ? 0 : issued - returned;
    final state = issued == 0
        ? 'not issued'
        : (outstanding == 0 ? 'returned' : 'outstanding');

    out.add({
      'id': id,
      'date': (a['starts_at'] as String).substring(0, 10),
      'title': a['title'] as String,
      'requester': requester,
      'email': email,
      'status': a['status'] as String,
      'items': items,
      'issued': issued,
      'returned': returned,
      'outstanding': outstanding,
      'state': state,
    });
  }
  return out;
}

const List<String> movementColumns = [
  'date', 'kind', 'item', 'tag', 'qty', 'from', 'to',
  'student_number', 'person', 'course', 'staff', 'note',
];

/// A column's heading on the screen: 'student_number' is "Student number".
String columnName(String column) => '${column[0].toUpperCase()}${column.substring(1).replaceAll('_', ' ')}';

String? courseOf(String? purpose) {
  if (purpose == null || purpose.isEmpty) return null;
  for (final line in purpose.split('\n')) {
    final trimmed = line.trim();
    if (trimmed.startsWith('For a class:')) {
      final course = trimmed.substring('For a class:'.length).trim();
      return course.isEmpty ? null : course;
    }
  }
  return null;
}

List<Map<String, dynamic>> movementRows(
  List<Map<String, dynamic>> movements, {
  required List<Map<String, dynamic>> people,
  required Map<int, String> placeNames,
  required Map<int, String> itemNames,
  required List<Map<String, dynamic>> assets,
  required List<Map<String, dynamic>> activities,
}) {
  final peopleById = {for (final p in people) p['id']: p};
  final places = placeNames;
  final items = itemNames;
  final assetsById = {for (final a in assets) a['id']: a};
  final activitiesById = {for (final a in activities) a['id']: a};
  return [
    for (final move in movements)
      () {
        final personId = move['person_id'];
        final person = personId == null ? null : peopleById[personId];
        final staffId = move['by_staff'];
        final staff = staffId == null ? null : peopleById[staffId];
        final assetId = move['asset_id'];
        final asset = assetId == null ? null : assetsById[assetId];
        final activityId = move['activity_id'];
        final activity = activityId == null ? null : activitiesById[activityId];
        final moveCourse = move['course'];
        final course = moveCourse is String && moveCourse.isNotEmpty
            ? moveCourse
            : courseOf(activity?['purpose'] as String?);
        return <String, dynamic>{
          'date': (move['at'] as String).substring(0, 10),
          'kind': move['kind'] ?? '',
          'item': items[move['item_id']] ?? '?',
          'tag': asset?['tag'] ?? '',
          'qty': _num(move['qty'] as num),
          'from': places[move['from_place']] ?? '',
          'to': places[move['to_place']] ?? '',
          'student_number': personId == null ? '' : (person?['student_number'] ?? ''),
          'person': personId == null ? '' : (person?['name'] ?? '?'),
          'course': course ?? '',
          'staff': staff?['name'] ?? '',
          'note': move['note'] ?? '',
        };
      }(),
  ];
}

List<Map<String, dynamic>> filterRows(
  List<Map<String, dynamic>> rows, {
  String? item,
  String? person,
  String? place,
  String? kind,
  String? course,
}) {
  final courseFilter = course?.trim();
  return rows.where((row) {
    if (item != null && item.isNotEmpty && row['item'] != item) return false;
    if (person != null && person.isNotEmpty &&
        row['person'] != person && row['student_number'] != person) {
      return false;
    }
    if (place != null && place.isNotEmpty &&
        row['from'] != place && row['to'] != place) {
      return false;
    }
    if (kind != null && kind.isNotEmpty && row['kind'] != kind) return false;
    if (courseFilter != null && courseFilter.isNotEmpty &&
        !(row['course'] as String? ?? '').toLowerCase().contains(courseFilter.toLowerCase())) {
      return false;
    }
    return true;
  }).toList();
}

String reportCsv(List<Map<String, dynamic>> rows, {List<String> columns = reportColumns}) {
  String field(dynamic v) {
    final s = v == null ? '' : v.toString();
    if (s.contains(',') ||
        s.contains('"') ||
        s.contains('\n') ||
        s.contains('\r')) {
      return '"${s.replaceAll('"', '""')}"';
    }
    return s;
  }

  final buffer = StringBuffer();
  buffer.write(columns.join(','));
  buffer.write('\n');
  for (final row in rows) {
    buffer.write([for (final c in columns) field(row[c])].join(','));
    buffer.write('\n');
  }
  return buffer.toString();
}
