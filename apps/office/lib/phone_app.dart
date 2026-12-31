// The lab on a phone: a few numbers and the alerts; everything else opens in the web office. A second start file of the
// office, so sign-in, theme and data are the same code: flutter build apk -t lib/phone_app.dart (docs/OPERATIONS.md).
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthState;

import 'data.dart';
import 'main.dart' show LoginPage;
import 'phone_home.dart';
import 'phone_watch.dart';
import 'ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Object? problem;
  try {
    await connectPhone();
  } catch (e) {
    problem = e;
  }
  runApp(PhoneApp(problem: problem));
}

class PhoneApp extends StatelessWidget {
  const PhoneApp({super.key, this.problem});
  final Object? problem;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Lab phone',
        locale: const Locale('en', 'GB'),
        supportedLocales: const [Locale('en', 'GB')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: officeTheme(Brightness.light),
        darkTheme: officeTheme(Brightness.dark),
        home: problem != null
            ? Scaffold(body: Center(child: Text('Could not start: $problem')))
            : StreamBuilder<AuthState>(
                stream: db.auth.onAuthStateChange,
                builder: (context, _) => db.auth.currentSession == null ? const LoginPage() : const PhoneHome(),
              ),
      );
}
