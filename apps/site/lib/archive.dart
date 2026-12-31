// The paper loan archive's public totals (data/archive.json, written by scripts/export.py). Pure Dart, so `dart test`
// covers it.
import 'dart:convert';

import 'schedule.dart';

const noNumbers = 'No numbers are public yet';

class ArchiveTotals {
  const ArchiveTotals({required this.loans, required this.units, this.firstYear, this.lastYear, this.items = const [], this.years = const []});

  factory ArchiveTotals.parse(String json) {
    final j = jsonDecode(json) as Map<String, dynamic>;
    return ArchiveTotals(
      loans: j['loans'] as int,
      units: j['units'] as num,
      firstYear: j['first_year'] as int?,
      lastYear: j['last_year'] as int?,
      items: [for (final i in (j['items'] as List).cast<Map<String, dynamic>>()) (i['name'] as String, i['loans'] as int)],
      years: [for (final y in (j['years'] as List).cast<Map<String, dynamic>>()) (y['year'] as int, y['loans'] as int)],
    );
  }

  final int loans;
  final num units;
  final int? firstYear, lastYear;
  final List<(String, int)> items;
  final List<(int, int)> years;

  String get summary => [
        '$loans loans',
        '$units units',
        if (firstYear != null) firstYear == lastYear ? '$firstYear' : '$firstYear–$lastYear',
      ].join(' · ');

  /// The items the picker shows: all when nothing is picked; a picked name exactly, typed text as part of a name.
  List<(String, int)> pick(List<String> wanted) {
    final known = {for (final i in items) i.$1};
    return [for (final i in items) if (matchesField([i.$1], wanted, known)) i];
  }
}
