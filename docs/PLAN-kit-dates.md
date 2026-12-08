# Plan: /kit/ equipment form ignores date and time changes (found 2026-12-04, not started)

## Context
On https://berlogabob.github.io/openlabtwin/kit/ nobody can request anything. Cause, confirmed in code:
Jaspr 0.23.4 (`jaspr/lib/src/dom/events.dart:66-69`) hands `onInput` of `type=date`/`time` inputs a `DateTime`, not a String.
`kit_page.dart` `_field` uses `input<String>(onInput: ...)`, so every date/time edit fails the cast and is dropped.
Result: Day/From/To stay at their defaults (tomorrow 10:00-12:00), and "Bring back on" stays empty, so **Take home always fails with "Pick the date and times."**; class/lab work can only be sent for tomorrow 10-12.
Not the database: live check found 0 open equipment requests (caps 3/30 not hit), and `equipment_catalogue` answers.
The book page already works around this (`book_page.dart:104-111`, comment "Jaspr hands date/time inputs a DateTime..."). `schedule_page.dart:255,259` (date-range filter) has the same bug.

## Change
1. `apps/site/lib/pages/kit_page.dart`: import `package:universal_web/web.dart' as web`; in `_field`, replace `onInput: (v) => setState(() => set(v))` with the book page's pattern:
   `events: {'input': (e) => setState(() => set((e.target as web.HTMLInputElement).value))}`. Works for text/email too, so one helper covers all fields.
2. `apps/site/lib/pages/schedule_page.dart:255,259`: same raw-value `events` pattern for the two date filters.

## Verification
- `cd apps/site && dart test` (logic_test.dart) and `dart analyze`.
- `jaspr serve` locally, open /kit/, pick Take home, set both dates, check the error no longer says "Pick the date and times." (stop before Send, or send one and reject it in the office).
- Schedule page: set From/To filter, list changes.
- Commit, push; `sync.yml` rebuilds Pages; retest live /kit/.
