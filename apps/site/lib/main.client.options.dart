// dart format off
// ignore_for_file: type=lint

// GENERATED FILE, DO NOT MODIFY
// Generated with jaspr_builder

import 'package:jaspr/client.dart';

import 'package:site/pages/archive_page.dart' deferred as _archive_page;
import 'package:site/pages/book_page.dart' deferred as _book_page;
import 'package:site/pages/idea_status_page.dart' deferred as _idea_status_page;
import 'package:site/pages/ideas_page.dart' deferred as _ideas_page;
import 'package:site/pages/kit_page.dart' deferred as _kit_page;
import 'package:site/pages/kit_status_page.dart' deferred as _kit_status_page;
import 'package:site/pages/schedule_page.dart' deferred as _schedule_page;
import 'package:site/pages/status_page.dart' deferred as _status_page;

/// Default [ClientOptions] for use with your Jaspr project.
///
/// Use this to initialize Jaspr **before** calling [runApp].
///
/// Example:
/// ```dart
/// import 'main.client.options.dart';
///
/// void main() {
///   Jaspr.initializeApp(
///     options: defaultClientOptions,
///   );
///
///   runApp(...);
/// }
/// ```
ClientOptions get defaultClientOptions => ClientOptions(
  clients: {
    'archive_page': ClientLoader(
      (p) => _archive_page.ArchivePage(),
      loader: _archive_page.loadLibrary,
    ),
    'book_page': ClientLoader(
      (p) => _book_page.BookPage(),
      loader: _book_page.loadLibrary,
    ),
    'idea_status_page': ClientLoader(
      (p) => _idea_status_page.IdeaStatusPage(),
      loader: _idea_status_page.loadLibrary,
    ),
    'ideas_page': ClientLoader(
      (p) => _ideas_page.IdeasPage(),
      loader: _ideas_page.loadLibrary,
    ),
    'kit_page': ClientLoader(
      (p) => _kit_page.KitPage(),
      loader: _kit_page.loadLibrary,
    ),
    'kit_status_page': ClientLoader(
      (p) => _kit_status_page.KitStatusPage(),
      loader: _kit_status_page.loadLibrary,
    ),
    'schedule_page': ClientLoader(
      (p) => _schedule_page.SchedulePage(),
      loader: _schedule_page.loadLibrary,
    ),
    'status_page': ClientLoader(
      (p) => _status_page.StatusPage(),
      loader: _status_page.loadLibrary,
    ),
  },
);
