// The phone app's one screen: what needs someone now, four numbers, and the way to the web office.
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'data.dart';
import 'logic.dart';
import 'phone_watch.dart';
import 'ui.dart';

/// The web office, at one part of it when [area] is named (requests, storage, tv, wall, node).
Uri officeLink([String? area]) =>
    Uri.parse('https://berlogabob.github.io/openlabtwin/office/${area == null ? '' : '?open=$area'}');

typedef LabNumbers = ({int waiting, int today, int onLoan, int late});

/// Requests without an answer, and approved bookings with a session on [now]'s day.
({int waiting, int today}) bookingNumbers(List<Activity> activities, DateTime now) => (
      waiting: activities.where((a) => a.status == 'requested').length,
      today: activities.where((a) => a.status == 'approved' && a.occurrences().any((s) => DateUtils.isSameDay(s, now))).length,
    );

Future<LabNumbers> loadNumbers() async {
  final (activities, loans, late) = await (upcoming(), onLoan(), lateLoans()).wait;
  final n = bookingNumbers(activities, DateTime.now());
  return (waiting: n.waiting, today: n.today, onLoan: loans.fold(0, (sum, r) => sum + (r['qty'] as num).toInt()), late: late.length);
}

/// "just now", "12 min ago", or the day and time.
String agoWords(DateTime at, DateTime now) {
  final minutes = now.difference(at).inMinutes;
  if (minutes < 1) return 'just now';
  if (minutes < 60) return '$minutes min ago';
  return whenWords(at.toIso8601String(), now: now);
}

class PhoneHome extends StatefulWidget {
  const PhoneHome({super.key, this.alerts = _check, this.numbers = loadNumbers, this.watch = startWatching, this.checkedAt = lastChecked, this.open = _open});
  final Future<List<Alert>> Function() alerts;
  final Future<LabNumbers> Function() numbers;
  final Future<bool> Function() watch;
  final Future<DateTime?> Function() checkedAt;
  final Future<bool> Function(Uri) open;

  static Future<List<Alert>> _check() => checkAlerts(notify: false);
  static Future<bool> _open(Uri link) => launchUrl(link, mode: LaunchMode.externalApplication);

  @override
  State<PhoneHome> createState() => _PhoneHomeState();
}

class _PhoneHomeState extends State<PhoneHome> with WidgetsBindingObserver {
  List<Alert>? alerts;
  LabNumbers? numbers;
  DateTime? checked;
  String? problem, numbersProblem;
  bool watching = true, notStaff = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_watch());
    unawaited(_load());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_load());
  }

  Future<void> _watch() async {
    var on = false;
    try {
      on = await widget.watch();
    } catch (_) {} // shown as "notifications are off"
    if (mounted) setState(() => watching = on);
  }

  Future<void> _load() => Future.wait([_loadAlerts(), _loadNumbers()]);

  Future<void> _loadAlerts() async {
    List<Alert>? found;
    String? wrong;
    var stranger = false;
    try {
      found = await widget.alerts();
    } on CheckFailed catch (e) {
      wrong = e.message;
      stranger = e.notStaff;
    } catch (e) {
      wrong = 'Could not check: $e';
    }
    final at = await widget.checkedAt();
    if (!mounted) return;
    setState(() {
      notStaff = stranger;
      alerts = stranger ? null : found ?? alerts; // the last answer stays on a failed check, with the problem above it
      problem = wrong;
      checked = at;
    });
  }

  Future<void> _loadNumbers() async {
    LabNumbers? found;
    String? wrong;
    try {
      found = await widget.numbers();
    } catch (_) {
      wrong = 'Could not load the numbers. Pull down to try again.';
    }
    if (!mounted) return;
    setState(() {
      numbers = found ?? numbers;
      numbersProblem = wrong;
    });
  }

  Future<void> _go([String? area]) async {
    var opened = false;
    try {
      opened = await widget.open(officeLink(area));
    } catch (_) {}
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not open the browser')));
    }
  }

  Future<void> _signOut() async {
    await stopWatching();
    await db.auth.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final n = notStaff ? null : numbers; // the database gives others no rows, which would read as zeros
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lab'),
        actions: [
          PopupMenuButton<void>(
            tooltip: 'More options',
            itemBuilder: (_) => [PopupMenuItem(onTap: _signOut, child: const Text('Sign out'))],
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: PageBody(
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              const SectionTitle('Needs attention'),
              if (problem != null) StatusLine(problem!, tone: Tone.neutral),
              if (alerts == null && problem == null) const LinearProgressIndicator(),
              if (alerts != null && alerts!.isEmpty && problem == null) const StatusLine('Nothing needs you now', tone: Tone.good),
              // the office has no page for the lab computer (area node)
              for (final a in alerts ?? const <Alert>[]) _AlertRow(a, onTap: a.area == 'node' ? null : () => _go(a.area)),
              const SectionTitle('Now'),
              if (numbersProblem != null) StatusLine(numbersProblem!, tone: Tone.neutral),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: kSpace16),
                child: Column(spacing: kSpace12, children: [
                  Row(spacing: kSpace12, children: [
                    _Number('Requests waiting', n?.waiting, onTap: () => _go('requests')),
                    _Number('Bookings today', n?.today, onTap: () => _go('requests')),
                  ]),
                  Row(spacing: kSpace12, children: [
                    _Number('Items on loan', n?.onLoan, onTap: () => _go('storage')),
                    _Number('Late returns', n?.late, onTap: () => _go('storage')),
                  ]),
                ]),
              ),
              if (!watching)
                StatusLine('Notifications are off', tone: Tone.warn, trailing: TextButton(onPressed: _watch, child: const Text('Turn on'))),
              Padding(
                padding: const EdgeInsets.all(kSpace16),
                child: Text(
                  checked == null ? 'Not checked yet' : 'Last checked ${agoWords(checked!, DateTime.now())}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: ActionBar(children: [
        FilledButton.icon(onPressed: _go, icon: const Icon(Icons.open_in_new), label: const Text('Open the full office')),
      ]),
    );
  }
}

class _AlertRow extends StatelessWidget {
  const _AlertRow(this.alert, {required this.onTap});
  final Alert alert;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (icon, tone) = switch (alert.level) {
      'urgent' => (Icons.error, Tone.bad),
      'warning' => (Icons.warning_amber, Tone.warn),
      _ => (Icons.info, Tone.info),
    };
    // the same words as the office's Alerts page
    final row = {'title': alert.title, 'detail': alert.detail, 'since': alert.since, 'n': alert.n};
    final below = alertLine(row);
    return ListTile(
      leading: Icon(icon, color: toneColor(context, tone)),
      title: Text(alertTitle(row)),
      subtitle: below.isEmpty ? null : Text(below),
      trailing: onTap == null ? null : const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}

/// One number as a card; a dash until it is known.
class _Number extends StatelessWidget {
  const _Number(this.label, this.value, {required this.onTap});
  final String label;
  final int? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Card.filled(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(kSpace16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: kSpace4, children: [
                Text('${value ?? '–'}', style: Theme.of(context).textTheme.headlineMedium),
                Text(label, style: Theme.of(context).textTheme.bodyMedium),
              ]),
            ),
          ),
        ),
      );
}
