// The office on made-up rows: a Supabase client whose answers come from a map of tables, so a test can open any screen.
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:office/alerts.dart';
import 'package:office/archive_screen.dart';
import 'package:office/data.dart';
import 'package:office/item_page.dart';
import 'package:office/loan_history.dart';
import 'package:office/logic.dart';
import 'package:office/movements_report_screen.dart';
import 'package:office/phone_home.dart';
import 'package:office/phone_watch.dart';
import 'package:office/places.dart';
import 'package:office/report_screen.dart';
import 'package:office/scan_screen.dart';
import 'package:office/storage_tools.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

String at(int hour, [int days = 0]) => DateTime(2030, 1, 8 + days, hour).toUtc().toIso8601String();
String _ago(int seconds) => DateTime.now().toUtc().subtract(Duration(seconds: seconds)).toIso8601String();

Map<String, List<Rec>> fakeTables() => {
  'activities': [
    for (final (i, (title, status, who, layer)) in [
      ('VR class', 'approved', 'Ana Prova', 'booking'),
      ('Consultation', 'requested', 'Rui Exemplo', 'booking'),
      ('Game jam', 'proposed', 'Clube de Jogos', 'event'),
      ('Camera workshop', 'cancelled', 'Ana Prova', 'event'),
    ].indexed)
      {
        'id': i + 1, 'title': title, 'layer': layer, 'kind': 'class', 'place_ids': [1], 'starts_at': at(10, i), 'ends_at': at(12, i),
        'status': status, 'requester_display': who,
      },
  ],
  'ideas': [
    for (final (i, title) in ['Micro robot arm', 'Sound map of the campus'].indexed)
      {
        'id': i + 1, 'body': 'A small idea', 'status': 'new', 'workshop': i == 1, 'created_at': '2030-01-08T10:00:00Z',
        'ai_title': title, 'ai_keywords': ['making', 'sensors'], 'people': {'name': 'Ana Prova', 'email': 'ana@example.org', 'student_number': 'S100'},
        'person_id': 2, 'ai_summary': 'A small arm that sorts screws', 'ai_model': 'gemma', 'ai_done_at': '2030-01-08T10:15:00Z',
      },
  ],
  'idea_matches': [
    {'idea_a': 1, 'idea_b': 3, 'kind': 'similar', 'score': 0.712, 'reason': 'similar topic: sensors', 'b': {'id': 3, 'ai_title': 'Sound map of the campus', 'people': {'name': 'Rui Exemplo'}}},
  ],
  'consultation_hours': [
    {'id': 1, 'weekday': 2, 'from_time': '14:00:00', 'to_time': '17:00:00', 'slot_minutes': 30, 'places': {'name': 'Tech Lab'}, 'people': {'name': 'Ana Prova'}},
  ],
  'tv_slides': [
    {'id': 1, 'kind': 'text', 'title': 'Open lab on Fridays', 'seconds': 10, 'position': 0},
    {'id': 2, 'kind': 'media', 'title': 'Showreel', 'media_name': 'gone.mp4', 'seconds': 20, 'position': 1},
  ],
  'tv_status': [{'built_at': _ago(5), 'playing': 'TV playlist built', 'media': 12}],
  'tv_media': [{'name': 'reel.mp4', 'kind': 'video', 'playable': true, 'seconds': 42}],
  'wall_slides': [{'id': 1, 'mode': 'videowall', 'title': 'Showreel', 'media_names': ['reel.mp4'], 'position': 0}],
  'wall_state': [{'id': 1, 'playing': true, 'blackout': true}],
  'wall_status': [
    {
      'seen_at': _ago(5), 'playing': 'Showreel', 'slides': {'1': 'failed: no such file'},
      'screens': {
        for (final column in 'abcde'.split('')) for (var row = 1; row < 5; row++)
          '$column$row': {'on': '$column$row' != 'e4', 'drift_ms': '$column$row' == 'b2' ? 240 : 3, 'temp': 51},
      },
    },
  ],
  'on_loan': [{'person_id': 2, 'item_id': 3, 'qty': 2}],
  'asset_place': [{'person_id': 2, 'asset_id': 4, 'at': '2030-01-08T10:00:00Z'}],
  'storage_issues': [{'code': 'never_counted', 'a_id': 1, 'detail': 'R15 · Shelf was never counted', 'key': 'k1'}],
  'archive_sheets': [], 
  'usage_by_item': [
    {'name': 'Camera', 'units': 42, 'source': 'archive'},
    {'name': 'Camera', 'units': 9, 'source': 'live'},
    {'name': 'Tripod', 'units': 17, 'source': 'archive'},
  ],
  'usage_by_course': [{'course': 'Project Factory', 'name': 'Camera', 'units': 20}],
  'peak_on_loan': [{'name': 'Camera', 'peak': 6, 'owned': 5}, {'name': 'Tripod', 'peak': 1, 'owned': 4}],
};

Activity fakeBooking() => Activity(id: 2, start: DateTime(2030, 1, 8, 10), end: DateTime(2030, 1, 8, 12), title: 'VR class', kind: 'class', status: 'requested', placeIds: [1]);

/// A rack with two shelves: stock on the rack itself, stock inside, one tagged unit.
PlacePage fakePlacePage() {
  final rack = {'id': 10, 'name': 'Rack 1', 'code': 'R15-L', 'kind': 'storage', 'type': 'rack', 'parent_id': 1, 'counted_at': '2030-01-08T10:00:00Z'};
  final refs = Refs(
    [
      {'id': 1, 'name': 'Tech Lab', 'code': 'R15', 'kind': 'room', 'structural': true},
      rack,
      {'id': 11, 'name': 'Shelf 1', 'code': 'R15-L-S1', 'kind': 'storage', 'type': 'shelf', 'parent_id': 10},
      {'id': 12, 'name': 'Shelf 2', 'code': 'R15-L-S2', 'kind': 'storage', 'type': 'shelf', 'parent_id': 10},
    ],
    [], [],
    [{'id': 3, 'name': 'Camera', 'kind': 'portable'}, {'id': 5, 'name': 'HDMI cable', 'kind': 'portable'}],
    [{'id': 4, 'item_id': 3, 'tag': 'TL-0004', 'serial': 'SER4', 'condition': 'ok'}],
    2,
  );
  return PlacePage(refs: refs, place: rack, loader: () async => (
    [{'item_id': 3, 'place_id': 10, 'qty': 2}, {'item_id': 5, 'place_id': 11, 'qty': 6}],
    [{'asset_id': 4, 'place_id': 10}],
  ));
}

Refs _cameraRefs() => Refs(
  [{'id': 10, 'name': 'Rack 1', 'code': 'R15-L', 'kind': 'storage', 'type': 'rack'}],
  [{'id': 2, 'name': 'Ana Prova'}],
  [],
  [{'id': 3, 'name': 'Camera', 'kind': 'portable'}],
  [{'id': 4, 'item_id': 3, 'tag': 'TL-0004', 'serial': 'SER4', 'condition': 'ok'}],
  2,
);

/// A camera: two on the rack, one with a person.
ItemPage fakeItemPage() {
  final refs = _cameraRefs();
  return ItemPage(refs: refs, item: refs.items.first, loader: () async => (
    [{'item_id': 3, 'place_id': 10, 'qty': 2}],
    [{'item_id': 3, 'person_id': 2, 'qty': 1}],
    [{'asset_id': 4, 'person_id': 2, 'at': at(10)}],
    [{'kind': 'issue', 'item_id': 3, 'qty': 1, 'from_place': 10, 'person_id': 2, 'at': at(10)}],
  ));
}

Future<List<Rec>> _fakeSheets() async => [
  {'id': 1, 'file_name': 'form-012.jpg', 'status': 'extracted', 'error': null, 'photo_at': '2019-03-01T12:00:00Z', 'extracted': {'name': 'Ana Prova', 'lines': ['Camera', 'HDMI cable']}},
  {'id': 2, 'file_name': 'form-013.jpg', 'status': 'new', 'error': null},
];

ArchiveScreen fakeArchive() => ArchiveScreen(
  refs: fakeRefs(),
  sheets: _fakeSheets,
  collections: () async => [
    {'collection': 'Loan forms 2019', 'sheets': 38, 'reviewed': 30, 'lines': 112, 'first_on': '2019-03-01', 'last_on': '2023-06-30'},
  ],
);

SheetPage fakeSheet() => SheetPage(refs: fakeRefs(), sheet: {
  'id': 1, 'file_name': 'form-012.jpg', 'status': 'extracted', 'raw_text': 'Ana Prova, Camera',
  'extracted': {'name': 'Ana Prova', 'course': 'Project Factory', 'out_on': '2019-03-01', 'back_on': '2019-03-08', 'lines': ['Camera']},
});

/// One tagged camera on its rack, with a hand out and a return behind it.
AssetPage fakeUnitPage() {
  final refs = _cameraRefs();
  return AssetPage(
    refs: refs,
    asset: refs.assets.first,
    loadPlaces: () async => [{'asset_id': 4, 'place_id': 10}],
    loadHistory: () async => [
      {'kind': 'return', 'item_id': 3, 'qty': 1, 'to_place': 10, 'person_id': 2, 'at': at(12)},
      {'kind': 'issue', 'item_id': 3, 'qty': 1, 'from_place': 10, 'person_id': 2, 'at': at(10)},
    ],
  );
}

MovementsReportScreen fakeMovementsReport() => MovementsReportScreen(
  refs: _cameraRefs(),
  loader: (_, _) async => (
    [{'id': 1, 'at': at(10), 'kind': 'issue', 'item_id': 3, 'qty': 1, 'from_place': 10, 'person_id': 2, 'course': 'Project Factory'}],
    <Rec>[],
  ),
);

ReportScreen fakeRequestsReport() => ReportScreen(
  refs: _cameraRefs(),
  loader: (from, _) async => (
    [{'id': 2, 'title': 'Camera for class', 'kind': 'equipment', 'status': 'approved', 'starts_at': '${from}T10:00:00Z', 'requester_id': 2, 'requester_display': null}],
    [{'activity_id': 2, 'item_id': 3, 'qty': 1}],
    [{'activity_id': 2, 'kind': 'issue', 'qty': 1, 'item_id': 3}],
  ),
);

ArchiveReviewPage fakeSheetsToCheck() => ArchiveReviewPage(refs: fakeRefs(), loader: _fakeSheets);

CollectionPage fakeCollection() => CollectionPage(
  refs: fakeRefs(),
  collection: 'Loan forms 2019',
  loader: () async => [
    {'id': 1, 'item_id': 3, 'item_text': 'camera', 'qty': 2, 'out_on': '2019-03-01', 'course': 'Project Factory', 'person_id': 2},
    {'id': 2, 'item_id': null, 'item_text': 'HDMI cable', 'qty': 1, 'out_on': '2021-05-20', 'course': null, 'person_id': null},
  ],
);

/// One of each level.
AlertsPage fakeAlerts() => AlertsPage(
  onOpen: (_) {},
  loader: () async => [
    {'key': 'requests:waiting', 'area': 'requests', 'level': 'info', 'title': 'Requests wait for an answer', 'since': at(10), 'n': 3},
    {'key': 'wall:screens', 'area': 'wall', 'level': 'warning', 'title': 'Wall screens are off', 'detail': 'B3, C1', 'n': 2},
    {'key': 'node:silent', 'area': 'node', 'level': 'urgent', 'title': 'The lab computer does not answer', 'detail': 'TV, publishing and backups have stopped', 'since': at(9), 'n': 1},
  ],
);

/// A camera lent now and on a paper form.
LoanHistoryPage fakeLoans() => LoanHistoryPage(
  refs: _cameraRefs(),
  title: 'Camera',
  itemId: 3,
  loader: () async => [
    {'source': 'live', 'item_id': 3, 'person_id': 2, 'qty': 1, 'out_on': '2030-01-08', 'course': 'Project Factory'},
    {'source': 'archive', 'item_id': 3, 'person_id': null, 'qty': 2, 'out_on': '2019-03-01', 'back_on': '2019-03-08', 'item_text': 'camera'},
  ],
);

/// Two places to count.
PlacesDuePage fakeDuePage() => PlacesDuePage(
  refs: fakeRefs(),
  loader: () async => [
    {'place_id': 11, 'code': 'R15-L-S1', 'name': 'Shelf 1', 'due_on': null, 'days_late': null},
    {'place_id': 10, 'code': 'R15-L', 'name': 'Rack 1', 'due_on': '2030-01-04', 'days_late': 4},
  ],
);

/// Two late kits.
LateLoansPage fakeLatePage() => LateLoansPage(
  refs: Refs([], [{'id': 2, 'name': 'Ana Prova'}, {'id': 6, 'name': 'Rui Exemplo'}], [], [], [], 2),
  loader: () async => [
    {'person_id': 2, 'title': 'Take-home kit', 'n_out': 2, 'due': at(12, -1)},
    {'person_id': 6, 'title': 'Camera kit', 'n_out': 1, 'due': at(12, -4)},
  ],
);

/// The phone app with one alert of each level.
PhoneHome fakePhone() => PhoneHome(
  alerts: () async => [
    for (final (key, area, level, title, detail, n) in [
      ('wall:screens', 'wall', 'urgent', 'Wall screens are off', 'B3', 1),
      ('loans:late', 'storage', 'warning', 'Loans are late', null, 2),
      ('requests:waiting', 'requests', 'info', 'Requests wait for an answer', null, 3),
    ])
      Alert.fromRow({'key': key, 'area': area, 'level': level, 'title': title, 'detail': detail, 'since': null, 'n': n}),
  ],
  numbers: () async => (waiting: 3, today: 5, onLoan: 14, late: 2),
  watch: () async => true,
  checkedAt: () async => DateTime.now(),
  open: (_) async => true,
);

Refs fakeRefs() => Refs(
  [{'id': 1, 'name': 'Tech Lab', 'code': 'R15', 'kind': 'room'}],
  [{'id': 2, 'name': 'Ana Prova', 'kind': 'student'}],
  [],
  [{'id': 3, 'name': 'Camera', 'kind': 'portable'}],
  [{'id': 4, 'item_id': 3, 'tag': 'TAG4', 'serial': 'SER4'}],
  2,
);

/// Call once per test file, in setUpAll. [extra] adds or replaces tables; a table named in [failing] answers with an error
/// (a test fills and empties that set to break and mend the connection). Without [pictures] no signed link is given,
/// for a screen that would load the picture.
/// [answer] may take over a request before the tables answer it.
Future<void> startFakeDb({Map<String, List<Rec>> extra = const {}, Set<String>? failing, bool pictures = true,
    http.Response? Function(http.Request)? answer}) async {
  final messenger = TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/shared_preferences'), (_) async => <String, Object>{});
  // a computer without a camera: the scanner says so
  const scanner = 'dev.steenbakker.mobile_scanner/scanner';
  messenger.setMockMethodCallHandler(const MethodChannel('$scanner/method'), (call) async => call.method == 'state' ? 2 : null);
  messenger.setMockMethodCallHandler(const MethodChannel('$scanner/event'), (_) async => null);
  messenger.setMockMethodCallHandler(const MethodChannel('$scanner/deviceOrientation'), (_) async => null);
  final tables = {...fakeTables(), ...extra};
  await Supabase.initialize(
    url: 'http://fake.local',
    publishableKey: 'fake',
    authOptions: const FlutterAuthClientOptions(persistSession: false, detectSessionInUri: false, autoRefreshToken: false),
    httpClient: MockClient((request) async {
      final own = answer?.call(request);
      if (own != null) return own;
      final path = request.url.pathSegments;
      if (failing != null && failing.contains(path.last)) {
        return http.Response(jsonEncode({'message': 'no connection', 'code': 'TEST'}), 400, headers: {'content-type': 'application/json'}, request: request);
      }
      if (!pictures && path.contains('storage')) return http.Response('{"message":"none"}', 404, headers: {'content-type': 'application/json'}, request: request);
      final rows = path.contains('rest') ? tables[path.last] ?? [] : null;
      final status = request.url.queryParameters['status'];
      final found = status == null || rows == null ? rows : [for (final r in rows) if (!status.startsWith('eq.') || r['status'] == status.substring(3)) r];
      final one = request.headers['accept']?.contains('pgrst.object') ?? false;
      return http.Response(jsonEncode(rows == null ? {'signedURL': '/none'} : one ? found!.first : found), 200,
          headers: {'content-type': 'application/json; charset=utf-8'}, request: request);
    }),
  );
}
