import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:office/phone_watch.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Map<String, dynamic> row({
  String key = 'test-shelf',
  int n = 2,
  String? since,
}) => {
  'key': key,
  'area': 'Test room',
  'level': 'warning',
  'title': 'Test shelf needs attention',
  'detail': null,
  'since': since,
  'n': n,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final defaultLoader = loadRows;
  final defaultSignedIn = signedIn;
  final defaultShow = showAlert;
  final defaultCancel = cancelAlert;
  late List<Map<String, dynamic>> rows;
  late List<String> shown, cancelled;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    rows = [row()];
    shown = [];
    cancelled = [];
    loadRows = () async => rows;
    showAlert = (a) async {
      shown.add(a.key);
    };
    cancelAlert = (key) async {
      cancelled.add(key);
    };
  });

  tearDown(() {
    loadRows = defaultLoader;
    signedIn = defaultSignedIn;
    showAlert = defaultShow;
    cancelAlert = defaultCancel;
  });

  test('fromRow keeps fields and nulls', () {
    final a = Alert.fromRow(row());
    expect(
      [a.key, a.area, a.level, a.title],
      ['test-shelf', 'Test room', 'warning', 'Test shelf needs attention'],
    );
    expect(a.detail, isNull);
    expect(a.since, isNull);
    expect(a.n, 2);
    expect(a.stamp, '2|');
  });

  test('new alerts: unknown, changed since, higher n, unreadable stamp', () {
    final a = Alert.fromRow(row(since: '2026-01-01T10:00:00Z'));
    for (final seen in <Map<String, String>>[
      {},
      {a.key: '2|'},
      {a.key: '1|${a.since}'},
      {a.key: 'broken'},
      {a.key: 'bad|${a.since}'},
    ]) {
      expect(newAlerts([a], seen), [a]);
    }
    expect(newAlerts([a], {a.key: a.stamp}), isEmpty);
    expect(newAlerts([a], {a.key: '3|${a.since}'}), isEmpty);
    // The oldest case was solved: fewer, with a later start.
    expect(newAlerts([a], {a.key: '3|2026-01-01'}), isEmpty);
    final withoutSince = Alert.fromRow(row());
    expect(newAlerts([withoutSince], {withoutSince.key: '2|'}), isEmpty);
    expect(newAlerts([], {}), isEmpty);
  });

  test('notify shows once and solved keys are removed', () async {
    final answer = await checkAlerts(notify: true);
    expect(answer.single.key, 'test-shelf');
    expect(shown, ['test-shelf']);
    expect(await lastChecked(), isNotNull);
    expect(await lastProblem(), isNull);
    await checkAlerts(notify: true);
    expect(shown, ['test-shelf']);
    rows = [];
    await checkAlerts();
    expect(cancelled, ['test-shelf']);
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    expect(jsonDecode(prefs.getString('phone-watch.seen')!), {});
  });

  test('notify false still remembers alerts and removes solved keys', () async {
    await checkAlerts();
    await checkAlerts(notify: true);
    expect(shown, isEmpty);
    rows = [];
    await checkAlerts(notify: true);
    expect(cancelled, ['test-shelf']);
  });

  test('failure keeps good time and seen; recovery clears problem', () async {
    await checkAlerts();
    final time = await lastChecked();
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final seen = prefs.getString('phone-watch.seen');
    loadRows = () async => throw Exception('Test connection lost');
    await expectLater(checkAlerts(notify: true), throwsA(isA<CheckFailed>()));
    expect(await lastChecked(), time);
    expect(await lastProblem(), contains('Test connection lost'));
    await prefs.reload();
    expect(prefs.getString('phone-watch.seen'), seen);
    expect(shown, isEmpty);
    expect(cancelled, isEmpty);
    loadRows = () async => rows;
    await checkAlerts(notify: true);
    expect(await lastProblem(), isNull);
    expect(shown, isEmpty);
  });

  test('missing alerts view has a clear problem', () async {
    for (final code in ['PGRST205', '404', '42P01']) {
      loadRows = () async =>
          throw PostgrestException(message: 'Test missing view', code: code);
      await expectLater(
        checkAlerts(),
        throwsA(
          isA<CheckFailed>()
              .having((e) => e.notSwitchedOn, 'notSwitchedOn', true)
              .having(
                (e) => e.toString(),
                'message',
                'Alerts are not switched on yet.',
              ),
        ),
      );
      expect(await lastProblem(), 'Alerts are not switched on yet.');
    }
  });

  test(
    'default loader rejects signed out before touching the database',
    () async {
      loadRows = defaultLoader;
      signedIn = () => false;
      await expectLater(
        checkAlerts(),
        throwsA(
          isA<CheckFailed>().having(
            (e) => e.message,
            'message',
            'Not signed in.',
          ),
        ),
      );
      expect(await lastChecked(), isNull);
      expect(await lastProblem(), 'Not signed in.');
      expect(shown, isEmpty);
      expect(cancelled, isEmpty);
    },
  );

  test('signed out during the query is a failure, not an empty list', () async {
    var answers = [true, false];
    final defaultFetch = fetchRows;
    addTearDown(() => fetchRows = defaultFetch);
    loadRows = defaultLoader;
    signedIn = () => answers.removeAt(0);
    fetchRows = () async => [];
    await expectLater(checkAlerts(notify: true), throwsA(isA<CheckFailed>()));
    expect(await lastChecked(), isNull);
  });

  test('no rows for someone who is not staff is a failure', () async {
    final defaultFetch = fetchRows, defaultStaff = isStaff;
    addTearDown(() {
      fetchRows = defaultFetch;
      isStaff = defaultStaff;
    });
    loadRows = defaultLoader;
    signedIn = () => true;
    fetchRows = () async => [];
    isStaff = () async => false;
    await expectLater(checkAlerts(notify: true), throwsA(isA<CheckFailed>()));
    expect(await lastChecked(), isNull);
    isStaff = () async => true;
    expect(await checkAlerts(notify: true), isEmpty);
  });

  test('an error that repeats on every run is told once', () {
    final again = Alert.fromRow(row(key: 'tv:error', n: 1, since: '2026-01-01T10:15:00Z'));
    expect(newAlerts([again], {'tv:error': '1|2026-01-01T10:00:00Z'}), isEmpty);
    expect(newAlerts([again], {}), [again]);
  });

  test('a fault of the server is told in plain words', () async {
    loadRows = () async => throw const PostgrestException(message: 'x', code: '57014');
    await expectLater(checkAlerts(), throwsA(isA<CheckFailed>()));
    expect(await lastProblem(), 'The server answered with a fault. Try again later.');
  });

  test('no network says so in plain words', () async {
    loadRows = () async => throw TimeoutException('Test');
    await expectLater(checkAlerts(), throwsA(isA<CheckFailed>()));
    expect(
      await lastProblem(),
      'No answer from the server. Check the network.',
    );
  });

  test('door with nobody there returns false', () async {
    expect(await askDoor('test-absent'), false);
  });

  test('dead door returns false', () async {
    final port = ReceivePort();
    IsolateNameServer.registerPortWithName(port.sendPort, 'test-dead');
    port.close();
    try {
      expect(await askDoor('test-dead'), false);
    } finally {
      IsolateNameServer.removePortNameMapping('test-dead');
    }
  });

  test('door replies here and done', () async {
    var worked = false;
    final close = openDoor('test-live', () async {
      worked = true;
    });
    try {
      expect(await askDoor('test-live'), true);
      expect(worked, true);
    } finally {
      close();
    }
    expect(await askDoor('test-live'), false);
  });

  test('throwing work still replies done', () async {
    final close = openDoor('test-throw', () async {
      throw StateError('Test failure');
    });
    final replies = ReceivePort();
    try {
      IsolateNameServer.lookupPortByName('test-throw')!.send(replies.sendPort);
      expect(
        await replies.take(2).toList().timeout(const Duration(seconds: 2)),
        ['here', 'done'],
      );
    } finally {
      replies.close();
      close();
    }
  });

  test('onHere runs before done and can release the work', () async {
    final free = Completer<void>();
    var finished = false;
    final close = openDoor('test-gate', () async {
      await free.future;
      finished = true;
    });
    try {
      expect(
        await askDoor(
          'test-gate',
          onHere: () {
            expect(finished, false);
            free.complete();
          },
        ),
        true,
      );
      expect(finished, true);
    } finally {
      close();
    }
  });

  test('acknowledged door returns true when work times out', () async {
    final free = Completer<void>();
    final close = openDoor('test-slow', () => free.future);
    try {
      expect(await askDoor('test-slow', wait: Duration.zero), true);
    } finally {
      free.complete();
      close();
    }
  });

  test('closing an old door preserves its replacement', () async {
    final old = openDoor('test-replace', () async {});
    final replacement = openDoor('test-replace', () async {});
    old();
    try {
      expect(await askDoor('test-replace'), true);
    } finally {
      replacement();
    }
  });
}
