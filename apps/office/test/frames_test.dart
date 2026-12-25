// Each FigCraft frame against the screen it draws, on the same made-up rows. A changed screen changes its frame
// (docs/OPERATIONS.md, "FigCraft frames"); a spec without a line here fails.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:office/bookings.dart';
import 'package:office/hours.dart';
import 'package:office/main.dart';
import 'package:office/ui.dart';

import 'support/fake_db.dart';
import 'support/frame.dart';

class _SharedParts extends StatelessWidget {
  const _SharedParts();
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Shared parts')),
        body: ListView(children: [
          const SectionTitle('StatusChip'),
          const Wrap(spacing: kSpace8, children: [
            StatusChip('approved', tone: Tone.good),
            StatusChip('requested', tone: Tone.warn),
            StatusChip('proposed', tone: Tone.info),
            StatusChip('failed', tone: Tone.bad),
            StatusChip('cancelled'),
          ]),
          const SectionTitle('StatusLine'),
          const StatusLine('Everything works', tone: Tone.good),
          const StatusLine('Needs a look', tone: Tone.warn),
          const StatusLine('Something failed', tone: Tone.bad),
          const StatusLine('For your information', tone: Tone.info),
          const StatusLine('Not reachable', tone: Tone.neutral),
          const SectionTitle('Buttons'),
          Wrap(spacing: kSpace8, children: [
            FilledButton(onPressed: () {}, child: const Text('Save')),
            FilledButton.tonal(onPressed: () {}, child: const Text('Approve')),
            OutlinedButton(onPressed: () {}, child: const Text('Reject')),
            TextButton(onPressed: () {}, child: const Text('Cancel')),
          ]),
          const SectionTitle('Field'),
          const TextField(decoration: InputDecoration(labelText: 'Staff email')),
        ]),
      );
}

void main() {
  setUpAll(startFakeDb);

  // frame -> the screen, and the tab to open first
  final frames = <String, (Widget Function(), String?)>{
    'components': (_SharedParts.new, null),
    'login': (LoginPage.new, null),
    'bookings': (() => OfficeHome(refs: fakeRefs()), 'Bookings'),
    'booking': (() => BookingForm(refs: fakeRefs(), activity: fakeBooking()), null),
    'ideas': (() => OfficeHome(refs: fakeRefs()), 'Ideas'),
    'place': (fakePlacePage, null),
    'more': (() => OfficeHome(refs: fakeRefs()), 'More'),
    'hours': (() => HoursPage(refs: fakeRefs()), null),
  };

  test('every spec has a screen here', () {
    final specs = {
      for (final f in Directory('../../design/figcraft/specs').listSync().whereType<File>())
        f.uri.pathSegments.last.replaceFirst(RegExp(r'_(light|dark)\.json$'), ''),
    };
    expect(specs, frames.keys.toSet());
  });

  for (final MapEntry(key: frame, value: (screen, tab)) in frames.entries) {
    for (final mode in Brightness.values) {
      testWidgets('$frame matches its frame, ${mode.name}', (tester) async {
        tester.view.physicalSize = const Size(1190, 2400);
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        Future<void> settle() async {
          for (var i = 0; i < 5; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 20));
            await tester.pump(const Duration(milliseconds: 300));
          }
        }

        await tester.runAsync(() async {
          await tester.pumpWidget(MaterialApp(theme: officeTheme(mode), home: screen()));
          await settle();
          if (tab != null) {
            await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(tab)));
            await settle();
          }
        });
        expect(compareWithFrame(tester, frame, mode), isEmpty);
        await tester.pumpWidget(const SizedBox());
      });
    }
  }
}
