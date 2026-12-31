// Lab office: staff sign in with an email link, then log, approve and equip bookings.
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'bookings.dart';
import 'data.dart';
import 'places.dart';
import 'scan_screen.dart';
import 'storage_home.dart';
import 'hours.dart';
import 'ideas_screen.dart';
import 'tv_screen.dart';
import 'wall_screen.dart';
import 'ui.dart';

const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabaseKey = String.fromEnvironment(
  'SUPABASE_ANON_KEY',
); // public by design: anon has no grants, RLS decides

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // browser tests read the semantics tree; build with --dart-define=E2E=true (off in production)
  if (const bool.fromEnvironment('E2E')) {
    SemanticsBinding.instance.ensureSemantics();
  }
  try {
    await Supabase.initialize(
      url: supabaseUrl,
      publishableKey: supabaseKey,
      httpClient: TimeoutClient(),
    );
  } catch (e) {
    // a bad key or no network at boot must not leave a blank white page (lesson from UNIDCOM RIMS)
    runApp(
      MaterialApp(
        theme: officeTheme(Brightness.light),
        darkTheme: officeTheme(Brightness.dark),
        home: Scaffold(
          body: Center(child: Text('Could not start the office: $e')),
        ),
      ),
    );
    return;
  }
  runApp(const OfficeApp());
}

class OfficeApp extends StatelessWidget {
  const OfficeApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Lab office',
    // British English: dates read "Sat 26 Dec" and weeks start on Monday, in the date pickers too
    locale: const Locale('en', 'GB'),
    supportedLocales: const [Locale('en', 'GB')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: officeTheme(Brightness.light),
    darkTheme: officeTheme(Brightness.dark),
    // 24-hour clock everywhere, time pickers included, whatever the phone's locale says
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
      child: child!,
    ),
    home: StreamBuilder<AuthState>(
      stream: db.auth.onAuthStateChange,
      // QR links are kept through sign-in.
      builder: (context, _) => db.auth.currentSession == null
          ? const LoginPage()
          : Uri.base.queryParameters['place'] != null
          ? PlaceLinkPage(code: Uri.base.queryParameters['place']!)
          : Uri.base.queryParameters['asset'] != null
          ? AssetLinkPage(tag: Uri.base.queryParameters['asset']!)
          : const OfficeHome(),
    ),
  );
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final email = TextEditingController();
  String? message, problem;

  Future<void> _send() async {
    if (!email.text.contains('@')) return setState(() => problem = 'Type your staff email.');
    setState(() {
      message = 'Sending…';
      problem = null;
    });
    try {
      await db.auth.signInWithOtp(
        email: email.text.trim().toLowerCase(),
        shouldCreateUser: false, // staff accounts are created by an admin; nobody signs up here
        // Keep a scanned place or asset link through sign-in.
        emailRedirectTo: !kIsWeb ? 'org.openlabtwin.phone://login' : Uri.base
            .replace(
              queryParameters: {
                for (final key in ['place', 'asset'])
                  if (Uri.base.queryParameters[key] != null)
                    key: Uri.base.queryParameters[key]!,
              },
              fragment: '',
            )
            .toString()
            .replaceAll(RegExp(r'[?#]+$'), ''),
      );
      setState(
        () => message =
            'Check your inbox: the link signs you in on this ${kIsWeb ? 'browser' : 'phone'}.',
      );
    } on AuthException catch (e) {
      setState(() {
        message = null;
        problem = e.message.contains('not allowed') || e.statusCode == '422'
            ? 'This email is not a lab staff account.'
            : e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(kSpace24),
          children: [
            Text(
              'Lab office',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: kSpace16),
            TextField(
              controller: email,
              decoration: InputDecoration(
                labelText: 'Staff email',
                helperText: 'We email you a link that signs you in. No password.',
                helperMaxLines: 2,
                errorText: problem,
                errorMaxLines: 3,
              ),
              keyboardType: TextInputType.emailAddress,
              onSubmitted: (_) => _send(),
            ),
            const SizedBox(height: kSpace12),
            FilledButton(
              onPressed: _send,
              child: const Text('Send sign-in link'),
            ),
            if (message != null)
              Padding(
                padding: const EdgeInsets.only(top: kSpace12),
                child: Text(message!),
              ),
          ],
        ),
      ),
    ),
  );
}

class OfficeHome extends StatefulWidget {
  const OfficeHome({super.key, this.refs});
  final Refs? refs; // for tests; loaded when null
  @override
  State<OfficeHome> createState() => _OfficeHomeState();
}

class _OfficeHomeState extends State<OfficeHome> {
  late final Future<Refs> refs = widget.refs == null ? loadRefs() : Future.value(widget.refs);
  int selected = 0;
  @override
  Widget build(BuildContext context) => FutureBuilder<Refs>(
    future: refs,
    builder: (context, snap) {
      if (snap.hasError) {
        return Scaffold(
          body: Center(child: Text('Could not load: ${snap.error}')),
        );
      }
      if (!snap.hasData) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      final r = snap.data!;
      final wide = MediaQuery.sizeOf(context).width >= 600;
      final pages = IndexedStack(
          index: selected,
          children: [
            BookingsPage(refs: r),
            StorageHome(refs: r),
            selected == 2 ? const IdeasScreen() : const SizedBox.shrink(),
            selected == 3 ? const ScreensPage() : const SizedBox.shrink(),
            MorePage(refs: r),
          ],
      );
      return Scaffold(
        body: !wide
            ? pages
            : Row(children: [
                NavigationRail(
                  selectedIndex: selected,
                  onDestinationSelected: (v) => setState(() => selected = v),
                  labelType: NavigationRailLabelType.all,
                  destinations: [for (final (icon, label) in _tabs) NavigationRailDestination(icon: Icon(icon), label: Text(label))],
                ),
                Expanded(child: pages),
              ]),
        bottomNavigationBar: wide ? null : NavigationBar(
          selectedIndex: selected,
          onDestinationSelected: (v) => setState(() => selected = v),
          destinations: [for (final (icon, label) in _tabs) NavigationDestination(icon: Icon(icon), label: label)],
        ),
      );
    },
  );
}

const _tabs = [
  (Icons.calendar_today, 'Bookings'),
  (Icons.inventory_2_outlined, 'Storage'),
  (Icons.lightbulb_outline, 'Ideas'),
  (Icons.tv, 'Screens'),
  (Icons.more_horiz, 'More'),
];

/// The lab's screens as one part: the TV and the video wall side by side, one tap apart. Only the one in front is
/// built, so only that one asks the database.
class ScreensPage extends StatelessWidget {
  const ScreensPage({super.key});

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Screens'),
            bottom: const TabBar(tabs: [Tab(text: 'TV'), Tab(text: 'Video wall')]),
          ),
          body: const TabBarView(
            physics: NeverScrollableScrollPhysics(), // the lists inside drag sideways to reorder and to scroll the timeline
            children: [TvScreen(), WallScreen()],
          ),
        ),
      );
}

class MorePage extends StatelessWidget {
  const MorePage({super.key, required this.refs});
  final Refs refs;

  @override
  Widget build(BuildContext context) {
    void open(Widget page) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));
    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: PageBody(child: ListView(
        children: [
          ListTile(leading: const Icon(Icons.schedule), title: const Text('Consultation hours'), onTap: () => open(HoursPage(refs: refs))),
          const Divider(),
          ListTile(leading: const Icon(Icons.logout), title: const Text('Sign out'), onTap: () => db.auth.signOut()),
        ],
      )),
    );
  }
}
