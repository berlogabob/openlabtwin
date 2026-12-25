// Each FigCraft frame against the screen it draws, on the same made-up rows. A changed screen changes its frame
// (docs/OPERATIONS.md, "FigCraft frames"); a spec without a line here fails.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:office/ui.dart';

import 'support/fake_db.dart';
import 'support/frame.dart';
import 'support/screens.dart';

void main() {
  setUpAll(() => startFakeDb(pictures: false));


  test('every spec has a screen here', () {
    final specs = {
      for (final f in Directory('../../design/figcraft/specs').listSync().whereType<File>())
        f.uri.pathSegments.last.replaceFirst(RegExp(r'_(light|dark)\.json$'), ''),
    };
    expect(specs, screens.keys.toSet());
  });

  for (final MapEntry(key: frame, value: (screen, steps)) in screens.entries) {
    for (final mode in Brightness.values) {
      testWidgets('$frame matches its frame, ${mode.name}', (tester) async {
        // the report's filters stand under each other only on a phone, as in its frame
        tester.view.physicalSize = Size(frame == 'movements_report' ? 824 : 1190, 2400);
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        await openScreen(tester, MaterialApp(theme: officeTheme(mode), home: screen()), steps);
        expect(compareWithFrame(tester, frame, mode), isEmpty);
        await tester.pumpWidget(const SizedBox());
      });
    }
  }
}
