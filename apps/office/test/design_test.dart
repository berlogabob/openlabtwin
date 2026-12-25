// The look comes from the design tokens: no literals in lib/, the palette is made from the seeds, and
// every main screen fits a phone in light and dark. SHOTS=<folder> flutter test test/design_test.dart saves pictures.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:office/bookings.dart';
import 'package:office/hours.dart';
import 'package:office/ideas_screen.dart';
import 'package:office/main.dart';
import 'package:office/storage_home.dart';
import 'package:office/storage_tools.dart';
import 'package:office/ui.dart';
import 'package:office/wall_screen.dart';

import '../tool/palette.dart';
import 'support/fake_db.dart';

final shots = Platform.environment['SHOTS'];

Future<void> _loadFonts() async {
  final fonts = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
  Future<ByteData> read(String name) async => ByteData.sublistView(await File('$fonts/$name').readAsBytes());
  final roboto = FontLoader('Roboto');
  for (final w in ['Regular', 'Medium', 'Bold']) {
    roboto.addFont(read('Roboto-$w.ttf'));
  }
  await roboto.load();
  await (FontLoader('MaterialIcons')..addFont(read('MaterialIcons-Regular.otf'))).load();
}

void main() {
  setUpAll(() async {
    await startFakeDb();
    await _loadFonts(); // the test font is wider than Roboto: rows would not fit
  });

  test('no colour, text size or radius is written by hand', () {
    final literal = RegExp(r'\bColors\.(?!transparent)|\bColor\(0x|fontSize:|(BorderRadius|Radius)\.circular\(\d');
    final found = [
      for (final f in Directory('lib').listSync().whereType<File>())
        if (!f.path.endsWith('tokens.g.dart'))
          for (final (i, line) in f.readAsLinesSync().indexed)
            if (literal.hasMatch(line)) '${f.path}:${i + 1}: ${line.trim()}',
    ];
    expect(found, isEmpty, reason: 'use the theme or lib/ui.dart');
  });

  test('the palette is what the seeds give', () {
    final tokens = jsonDecode(File('../../design/tokens/tokens.json').readAsStringSync()) as Map;
    final seeds = (tokens['seeds'] as Map).cast<String, String>();
    expect(tokens['palette'], palette(seeds), reason: 'run dart run tool/palette.dart, then scripts/design_tokens.py');
  });

  final screens = <String, Widget Function()>{
    'login': LoginPage.new,
    'bookings': () => BookingsPage(refs: fakeRefs()),
    'booking': () => BookingForm(refs: fakeRefs(), activity: fakeBooking()),
    'home': () => OfficeHome(refs: fakeRefs()),
    'item': fakeItemPage,
    'place': fakePlacePage,
    'archive': fakeArchive,
    'collection': fakeCollection,
    'sheets': fakeSheetsToCheck,
    'late': fakeLatePage,
    'tools': () => StorageTools(refs: fakeRefs()),
    'storage': () => StorageHome(refs: fakeRefs()),
    'ideas': IdeasScreen.new,
    'hours': () => HoursPage(refs: fakeRefs()),
    'tv': ScreensPage.new,
    'wall': WallScreen.new,
  };
  for (final MapEntry(key: name, value: screen) in screens.entries) {
    for (final (device, size, mode) in [
      ('phone', const Size(720, 1600), Brightness.light),
      ('phone', const Size(720, 1600), Brightness.dark),
      ('desktop', const Size(2560, 1600), Brightness.light),
    ]) {
      testWidgets('$name fits a $device, ${mode.name}', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        final key = GlobalKey();
        debugDisableShadows = shots == null; // a picture with the real shadows, not black rings
        await tester.runAsync(() async {
          await tester.pumpWidget(RepaintBoundary(
            key: key,
            child: MaterialApp(debugShowCheckedModeBanner: false, theme: officeTheme(mode), home: screen()),
          ));
          for (var i = 0; i < 5; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 20));
            await tester.pump(const Duration(milliseconds: 300));
          }
        });
        // the wall's preview picture is the one thing the made-up database can't serve
        expect(tester.takeException(), anyOf(isNull, isA<NetworkImageLoadException>()));
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(find.textContaining('Could not load'), findsNothing);
        if (shots != null) {
          await tester.runAsync(() async {
            final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
            final png = await image.toByteData(format: ui.ImageByteFormat.png);
            File('$shots/${name}_${device == 'phone' ? mode.name : device}.png')..createSync(recursive: true)..writeAsBytesSync(png!.buffer.asUint8List());
          });
        }
        await tester.pumpWidget(const SizedBox());
        debugDisableShadows = true;
      });
    }
  }
}
