import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:office/data.dart';
import 'package:office/logic.dart' show dayLabel;
import 'package:office/movements_report_screen.dart';

void main() {
  testWidgets('filters movements and downloads csv', (tester) async {
    tester.view.physicalSize = const Size(3000, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final refs = Refs([
      {'id': 1, 'name': 'Store'}, {'id': 2, 'name': 'Lab'},
    ], [
      {'id': 1, 'name': 'Ana Silva', 'email': 'ana@example.org', 'student_number': 'S100'},
    ], [], [
      {'id': 8, 'name': 'Camera'},
    ], [], null);
    Future<(List<Rec>, List<Rec>)> loader(String from, String to) async => (
      [
        {'id': 1, 'at': '${from}T10:00:00Z', 'kind': 'issue', 'item_id': 8, 'qty': 1, 'from_place': 1, 'person_id': 1, 'course': 'Film 101'},
        {'id': 2, 'at': '${from}T11:00:00Z', 'kind': 'return', 'item_id': 8, 'qty': 1, 'to_place': 1, 'person_id': 1},
        {'id': 3, 'at': '${from}T12:00:00Z', 'kind': 'move', 'item_id': 8, 'qty': 1, 'from_place': 1, 'to_place': 2},
      ],
      <Rec>[],
    );
    final now = DateTime.now();
    final day = dayLabel(DateTime(now.year, now.month));
    String? name, content;
    await tester.pumpWidget(MaterialApp(home: MovementsReportScreen(refs: refs, loader: loader, download: (f, c, m) { name = f; content = c; })));
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byType(DataTable), matching: find.text(day)), findsNWidgets(3));
    expect(find.text('3 movements'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Course'), 'film');
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byType(DataTable), matching: find.text(day)), findsNWidgets(1));
    await tester.enterText(find.widgetWithText(TextField, 'Course'), '');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Kind').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Taken back').last);
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byType(DataTable), matching: find.text(day)), findsNWidgets(1));

    await tester.tap(find.text('Download CSV'));
    expect(name, matches(r'^movements_\d{4}-\d{2}-\d{2}_\d{4}-\d{2}-\d{2}\.csv$'));
    expect(content!.split('\n').first, startsWith('date,kind,item,tag,qty,from,to,student_number,person'));
  });
}
