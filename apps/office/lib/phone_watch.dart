// The phone app's background check and its notifications (docs/decisions/0069).
import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' show ClientException;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:workmanager/workmanager.dart';

import 'data.dart';
import 'logic.dart' show alertTitle;
import 'main.dart' show supabaseUrl, supabaseKey;

/// The background check of the phone app: every 15 minutes it reads the staff
/// view `alerts` and shows a notification for what is new.
///
/// Sign-in: a refresh token works once, and supabase_flutter keeps the session
/// in memory without reading the stored one again. If the job renewed the
/// session while the app slept, the app would use a spent token and sign the
/// person out. The job runs in the app's process, in another isolate, so the
/// two talk through named ports ("doors") and only one of them uses the session:
/// a living app does the check for the job, a starting app waits for the job.
class Alert {
  Alert.fromRow(Map<String, dynamic> row)
    : key = row['key'] as String,
      area = row['area'] as String,
      level = row['level'] as String,
      title = row['title'] as String,
      detail = row['detail'] as String?,
      since = row['since'] as String?,
      n = row['n'] as int;

  final String key, area, level, title;
  final String? detail, since;
  final int n;
  String get stamp => '$n|${since ?? ''}';
}

List<Alert> newAlerts(List<Alert> now, Map<String, String> seen) => [
  for (final a in now)
    if (_isNew(a, seen[a.key])) a,
];

bool _isNew(Alert a, String? stamp) {
  if (stamp == null) return true;
  final split = stamp.indexOf('|');
  if (split < 0) return true;
  final n = int.tryParse(stamp.substring(0, split));
  // Fewer cases also move `since` (the oldest one was solved): better, not new.
  // An error's `since` is its last failed run (tv.py, the wall server), so it moves while the same error lasts.
  return n == null ||
      a.n > n ||
      a.n == n && !a.key.endsWith(':error') && stamp.substring(split + 1) != (a.since ?? '');
}

class CheckFailed implements Exception {
  CheckFailed(this.message, {this.notSwitchedOn = false, this.notStaff = false});
  final String message;
  final bool notSwitchedOn, notStaff;
  @override
  String toString() => message;
}

@visibleForTesting
bool Function() signedIn = () => db.auth.currentSession != null;

@visibleForTesting
Future<List<Map<String, dynamic>>> Function() fetchRows = () =>
    db.from('alerts').select('key,area,level,title,detail,since,n');

@visibleForTesting
Future<bool> Function() isStaff = () async => await db.rpc('is_staff') == true;

Future<List<Map<String, dynamic>>> _loadRows() async {
  if (!signedIn()) throw CheckFailed('Not signed in.');
  final rows = await fetchRows();
  // A sign-out during the query sends it as a visitor: no rows, but not "nothing wrong".
  if (!signedIn()) throw CheckFailed('Not signed in.');
  // The database answers anyone who is not staff with no rows, which must not read as "nothing wrong".
  if (rows.isEmpty && !await isStaff()) throw CheckFailed('This account is not lab staff.', notStaff: true);
  return rows;
}

@visibleForTesting
Future<List<Map<String, dynamic>>> Function() loadRows = _loadRows;
@visibleForTesting
Future<void> Function(Alert) showAlert = _showAlert;
@visibleForTesting
Future<void> Function(String) cancelAlert = _cancelAlert;

const _seen = 'phone-watch.seen';
const _checked = 'phone-watch.checked';
const _problem = 'phone-watch.problem';
const _job = 'phone-watch';

Future<SharedPreferences> _preferences() async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.reload();
  return prefs;
}

CheckFailed _failure(Object error) {
  if (error is CheckFailed) return error;
  if (error is PostgrestException &&
      const ['PGRST205', '404', '42P01'].contains(error.code)) {
    return CheckFailed('Alerts are not switched on yet.', notSwitchedOn: true);
  }
  if (error is TimeoutException ||
      error is ClientException ||
      error is AuthRetryableFetchException) {
    return CheckFailed('No answer from the server. Check the network.');
  }
  if (error is PostgrestException) return CheckFailed('The server answered with a fault. Try again later.');
  if (error is AuthException) return CheckFailed('Please sign in again.');
  return CheckFailed('Could not check alerts: $error');
}

Future<void> _saveProblem(Object error) async {
  await (await _preferences()).setString(_problem, _failure(error).message);
}

Future<List<Alert>> checkAlerts({bool notify = false}) async {
  try {
    final now = [for (final row in await loadRows()) Alert.fromRow(row)];
    final prefs = await _preferences();
    final seen = Map<String, String>.from(
      jsonDecode(prefs.getString(_seen) ?? '{}') as Map,
    );
    if (notify) {
      for (final a in newAlerts(now, seen)) {
        await showAlert(a);
      }
    }
    final keys = {for (final a in now) a.key};
    for (final key in seen.keys.where((key) => !keys.contains(key))) {
      await cancelAlert(key);
    }
    // Supabase's unawaited session write precedes these awaited writes on the same platform channel.
    await prefs.setString(
      _seen,
      jsonEncode({for (final a in now) a.key: a.stamp}),
    );
    await prefs.setString(_checked, DateTime.now().toUtc().toIso8601String());
    await prefs.remove(_problem);
    return now;
  } catch (e) {
    await _saveProblem(e);
    throw _failure(e);
  }
}

Future<DateTime?> lastChecked() async {
  final value = (await _preferences()).getString(_checked);
  return value == null ? null : DateTime.tryParse(value);
}

Future<String?> lastProblem() async =>
    (await _preferences()).getString(_problem);

final _notifications = FlutterLocalNotificationsPlugin();
Future<void>? _notificationSetup;
Future<void> _prepareNotifications() => _notificationSetup ??= () async {
  await _notifications.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('ic_stat_lab'),
    ),
  );
}();

Future<void> _showAlert(Alert a) async {
  await _prepareNotifications();
  final urgent = a.level == 'urgent';
  await _notifications.show(
    id: 0,
    title: alertTitle({'title': a.title, 'n': a.n}),
    body: a.detail,
    notificationDetails: NotificationDetails(
      android: AndroidNotificationDetails(
        urgent ? 'urgent' : 'other',
        urgent ? 'Urgent alerts' : 'Other alerts',
        importance: urgent ? Importance.high : Importance.defaultImportance,
        icon: 'ic_stat_lab',
        visibility: NotificationVisibility.private,
        tag: a.key,
      ),
    ),
  );
}

Future<void> _cancelAlert(String key) async {
  await _prepareNotifications();
  await _notifications.cancel(id: 0, tag: key);
}

Future<bool> startWatching() async {
  await _prepareNotifications();
  final allowed =
      await _notifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission() ??
      false;
  await Workmanager().initialize(watchDispatcher);
  await Workmanager().registerPeriodicTask(
    _job,
    _job,
    frequency: const Duration(minutes: 15),
    constraints: Constraints(networkType: NetworkType.connected),
    existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
  );
  return allowed;
}

Future<void> stopWatching() async {
  await Workmanager().cancelByUniqueName(_job);
  await _prepareNotifications();
  await _notifications.cancelAll();
  final prefs = await _preferences();
  for (final key in [_seen, _checked, _problem]) {
    await prefs.remove(key);
  }
}

@visibleForTesting
void Function() openDoor(String name, Future<void> Function() work) {
  final port = ReceivePort();
  IsolateNameServer.removePortNameMapping(name);
  IsolateNameServer.registerPortWithName(port.sendPort, name);
  port.listen((message) async {
    if (message is! SendPort) return;
    message.send('here');
    try {
      await work();
    } catch (_) {
      // The caller needs completion even when the work fails.
    } finally {
      message.send('done');
    }
  });
  return () {
    if (IsolateNameServer.lookupPortByName(name) == port.sendPort) {
      IsolateNameServer.removePortNameMapping(name);
    }
    port.close();
  };
}

@visibleForTesting
Future<bool> askDoor(
  String name, {
  Duration wait = const Duration(seconds: 60),
  void Function()? onHere,
}) async {
  final door = IsolateNameServer.lookupPortByName(name);
  if (door == null) return false;
  final port = ReceivePort();
  final here = Completer<void>();
  final done = Completer<void>();
  port.listen((message) {
    if (message == 'here' && !here.isCompleted) {
      onHere?.call();
      here.complete();
    } else if (message == 'done' && !done.isCompleted) {
      done.complete();
    }
  });
  try {
    door.send(port.sendPort);
    try {
      await here.future.timeout(const Duration(seconds: 5));
    } on TimeoutException {
      return false;
    }
    await done.future.timeout(wait, onTimeout: () {});
    return true;
  } finally {
    port.close();
  }
}

Future<void>? _connecting;
void Function()? _closeAppDoor;

/// The app calls this instead of `Supabase.initialize`, and again after a failure.
Future<void> connectPhone() => _connecting ??= _connectPhone();

Future<void> _connectPhone() async {
  final ready = Completer<bool>();
  _closeAppDoor?.call();
  _closeAppDoor = openDoor('phone-app', () async {
    if (!await ready.future) return;
    try {
      await checkAlerts(notify: true);
    } on CheckFailed catch (_) {}
  });
  try {
    await askDoor('phone-watch-job', wait: const Duration(seconds: 30));
    await Supabase.initialize(
      url: supabaseUrl,
      publishableKey: supabaseKey,
      httpClient: TimeoutClient(),
    );
    ready.complete(true);
  } catch (_) {
    ready.complete(false);
    try {
      await Supabase.instance.dispose();
    } catch (_) {}
    _connecting = null;
    rethrow;
  }
}

@pragma('vm:entry-point')
void watchDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    final free = Completer<void>();
    void release() {
      if (!free.isCompleted) free.complete();
    }

    final close = openDoor('phone-watch-job', () => free.future);
    var ownsSession = false;
    try {
      if (!await askDoor('phone-app', onHere: release)) {
        ownsSession = true;
        await Supabase.initialize(
          url: supabaseUrl,
          publishableKey: supabaseKey,
          httpClient: TimeoutClient(),
          authOptions: const FlutterAuthClientOptions(
            detectSessionInUri: false,
          ),
        );
        await checkAlerts(notify: true);
      }
    } catch (e) {
      try {
        await _saveProblem(e);
      } catch (_) {}
    } finally {
      try {
        if (ownsSession) await Supabase.instance.dispose();
      } catch (_) {
      } finally {
        release();
        close();
      }
    }
    return true;
  });
}
