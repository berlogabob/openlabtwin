// Every screen the pictures (design_test.dart) and the frames (frames_test.dart) show, on made-up rows.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:office/bookings.dart';
import 'package:office/hours.dart';
import 'package:office/ideas_screen.dart';
import 'package:office/main.dart';
import 'package:office/pairing_screen.dart';
import 'package:office/places.dart';
import 'package:office/scan_screen.dart';
import 'package:office/storage_home.dart';
import 'package:office/storage_tools.dart';
import 'package:office/ui.dart';
import 'package:office/usage_screen.dart';

import 'fake_db.dart';

class SharedParts extends StatelessWidget {
  const SharedParts({super.key});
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

/// Frame name -> the screen, and what to do first: tap a tab, a button or a text; '> code' types a code and presses Enter.
final screens = <String, (Widget Function(), List<String>)>{
  'components': (SharedParts.new, const []),
  'login': (LoginPage.new, const []),
  'bookings': (() => OfficeHome(refs: fakeRefs()), ['Bookings']),
  'booking': (() => BookingForm(refs: fakeRefs(), activity: fakeBooking()), const []),
  'ideas': (() => OfficeHome(refs: fakeRefs()), ['Ideas']),
  'idea': (() => const IdeaPage(id: 1), const []),
  'item': (fakeItemPage, const []),
  'place': (fakePlacePage, const []),
  'place_edit': (fakePlacePage, ['More options', 'Edit place']),
  'place_move': (fakePlacePage, ['More options', 'Move to another place', '> R99']),
  'storage': (() => OfficeHome(refs: fakeRefs()), ['Storage']),
  'tools': (() => StorageTools(refs: fakeRefs()), const []),
  'tv': (() => OfficeHome(refs: fakeRefs()), ['Screens']),
  'wall': (() => OfficeHome(refs: fakeRefs()), ['Screens', 'Video wall']),
  'archive': (fakeArchive, const []),
  'collection': (fakeCollection, const []),
  'sheets': (fakeSheetsToCheck, const []),
  'late': (fakeLatePage, const []),
  'count_due': (fakeDuePage, const []),
  'needs_attention': (() => NeedsAttentionPage(refs: fakeRefs()), const []),
  'places': (() => PlacesPage(refs: fakeRefs()), const []),
  'person': (() => const PersonPage(
        person: {'name': 'Ana Prova', 'kind': 'student', 'email': 'ana@example.org', 'student_number': 'S100'},
        loans: [ListTile(title: Text('Camera · TL-0004'))],
      ), const []),
  'not_found': (() => const UnknownCodePage(what: 'place', code: 'R99'), const []),
  'alerts': (fakeAlerts, const []),
  'loans': (fakeLoans, const []),
  'more': (() => OfficeHome(refs: fakeRefs()), ['More']),
  'hours': (() => HoursPage(refs: fakeRefs()), const []),
  'scan': (() => ScanPage(refs: fakeRefs()), ['> TL-0099']),
  'unit': (fakeUnitPage, const []),
  'pairing': (PairingPage.new, ['> CFI-100', '> CFI-200']),
  'pairing_result': (PairingPage.new, ['> CFI-100', '> CFI-200', '> CFI-300', 'Done with boxes', '> CFI-100', '> CFI-400', 'Done with consoles']),
  'usage': (() => UsageScreen(refs: fakeRefs()), const []),
  'movements_report': (fakeMovementsReport, const []),
  'requests_report': (fakeRequestsReport, const []),
  'sheet': (fakeSheet, const []),
  'tv_form': (() => OfficeHome(refs: fakeRefs()), ['Screens', 'Open lab on Fridays']),
  'wall_form': (() => OfficeHome(refs: fakeRefs()), ['Screens', 'Video wall', 'Add entry']),
  'phone': (fakePhone, const []),
};

/// Shows a screen and does its first steps.
Future<void> openScreen(WidgetTester tester, Widget app, List<String> steps) => tester.runAsync(() async {
      Future<void> settle() async {
        for (var i = 0; i < 5; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          await tester.pump(const Duration(milliseconds: 300));
        }
      }

      await tester.pumpWidget(app);
      await settle();
      for (final step in steps) {
        if (step.startsWith('> ')) {
          await tester.enterText(find.byType(TextField).first, step.substring(2));
          await tester.testTextInput.receiveAction(TextInputAction.done);
        } else {
          final tab = find.descendant(of: find.byWidgetPredicate((w) => w is NavigationBar || w is NavigationRail), matching: find.text(step));
          final tip = find.byTooltip(step);
          final target = tab.evaluate().isNotEmpty ? tab : tip.evaluate().isNotEmpty ? tip : find.text(step);
          if (target.hitTestable().evaluate().isEmpty) await tester.ensureVisible(target);
          await tester.tap(target);
        }
        await settle();
      }
    });
