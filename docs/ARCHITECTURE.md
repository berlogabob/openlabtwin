# Architecture

How OpenLabTwin fits together, and why. For day-to-day procedures see [OPERATIONS.md](OPERATIONS.md).

## The parts

```
IADE timetable site ──scrape──► scripts/timetable.py ──┐
                                                       ▼
Staff ──email link──► apps/office (Flutter web) ──► Supabase (Postgres + RLS)  ◄── single source of truth
                                                       │
                              scripts/export.py ◄──────┘   (service key; explicit columns; key allowlist)
                                     │
                     apps/site/web/data/all.json + calendar/lab.ics   (committed to git)
                                     │
                 GitHub Actions: build apps/site (Jaspr) + apps/office + apps/tv with the tv-public branch → GitHub Pages
                                     │
                    schedule page · lab TV · lab.ics · office (all static files)
```

| Part | What it is | Talks to |
|---|---|---|
| Supabase project `openlabtwin` (ref `ukelqvkanfimiafnomex`, eu-central-1) | Postgres with row-level security, email sign-in | everything |
| `scripts/timetable.py` | Scrapes every IADE class page and upserts `lessons` from this Monday on. Older lessons stay as history. | IADE site, Supabase REST |
| `scripts/export.py` | Writes the public `all.json` and `lab.ics` from lessons and **approved** activities | Supabase REST |
| `apps/site` | Jaspr static site: schedule page with multi-select filters, Book me, idea hub, equipment requests (`/tv/` is `apps/tv`, copied in by the deploy) | its own `data/all.json`; Supabase public functions |
| `apps/tv` | Showcase TV page (plain HTML/JS, no build), served by the edge node's nginx: schedule column plus slide carousel. It applies page times and takeovers on its own clock, and picks a video copy (480p/720p/1080p) by the device and its dropped frames | `tv.json` and `all.json` on the node |
| `scripts/tv.py` | Runs on the edge node every 5 minutes: probes the shared TV folder (only changed files), syncs `tv_media`, writes the day's public `tv.json` (explicit columns, key allowlist, ideas as AI title and summary only), writes the `tv_status` heartbeat, and makes the lighter video copies | Supabase REST, local files, ffmpeg |
| `apps/office` | Flutter web app for staff: bookings, equipment, inventory (places, stocktake, tagged items, Needs attention), TV slides. A QR label opens `office/?place=CODE` (a tagged item's `?asset=TAG`); Scan (camera via mobile_scanner, or typed/USB scanner) opens places and items, counts by scanning, pairs PlayStation boxes with consoles, and reports equipment requests (also `scripts/booking_report.py`) | Supabase directly, as the signed-in staff member |
| `scripts/import_inventory.py` | One-off import of the previous team's spreadsheet; every place starts uncounted | Supabase REST |
| `design/tokens/tokens.json`, `scripts/design_tokens.py` | Every colour, type size, spacing and radius, and the script that writes them into the office (`lib/tokens.g.dart`), the site and the TV page ([0062](decisions/0062-one-token-file-for-every-face-material-3-with-our-red-and-paper.md)) | local files |
| `scripts/labels.py` | Printable QR labels for places and tagged items (run on the Mac; staff-only data never goes to the site) | Supabase REST |
| `scripts/mirror.py` | Runs on the edge node nightly: loads the newest backup into a local, read-only Postgres (`openlabtwin`) | local files, `psql` |
| `sync.yml` | Scrape → export → commit data → build both apps → deploy to Pages | GitHub, Supabase |
| `scripts/publish.sh` | Runs on the lab edge node: export (and scrape) and push when the data changed | GitHub, Supabase |

## Data model

The tables are in `supabase/migrations/20260923120000_core_schema.sql`.

- **places:** rooms and storage (`tier` fast or long), a tree through `parent_id` (room → cabinet → shelf → box). `iade_name` ties a room to the timetable's room name, and `public` decides whether it is ever exported. `code` (`R15-L-S3`: capitals, digits, dashes) is printed on the place's QR label and is the node name in the Godot twin, so it stays fixed once printed. `counted_at` is the last stocktake; empty means never counted.
- **item_photos** stores staff-only item and unit photo metadata; JPEGs are in the private `item-photos` bucket. The office loads them only on item and unit pages.
- **items** (consumable, portable, stationary), and **movements**, which is append-only: receive, move, issue, return, consume, adjust; tagged units cannot be issued twice without a return, and `tylog:` notes are unique.
- **stock** (view): the sum of movements per item and place. It is never stored.
- **on_loan** (view): issued minus returned, per item and person.
- **assets:** tagged items, one row each: legacy tags kept (`GS-031`, `LV-01`, `PF-136`), new ones `TL-0001` from a sequence; `serial`, `condition` (ok, broken, missing), `seen_at` (last ticked in a stocktake). A movement may name an asset (`movements.asset_id`, quantity 1, same item through a composite foreign key); **asset_place** (view) is each asset's latest movement, so where it is or who holds it. `movements.note` keeps provenance (`import: …`, `stocktake`, `tagged`).
- **place types and cells:** a place has an optional `type` (zone, room, cabinet, door, rack, shelf, cell, box), a `structural` flag (zones, rooms and cabinets organise the tree) and a `sort` order inside its parent. `add_cells(code, columns, rows)` adds the cells of a shelf or cabinet as places: letter = column from the left, number = row from the top, code = the parent's code and the cell (`ARM1-L-S2-A2`), which is its QR label and its node name in the twin. `place_ancestors` (view) lists every place with the places above it, and `stock_under` (view) is what a place holds with everything inside it, so a rack shows what its shelves and cells hold.
- **storage_issues** (view) is Needs attention, every rule in one place as in UNIDCOM RIMS: negative stock, places never counted or not counted for 180 days, possible duplicate items (trigram similarity of `items.name_norm` above 0.5), broken or missing tagged items. **issue_waivers** hides an issue by its key. **merge_items()** folds duplicates into one item (stock, tagged items and kit lines move; the duplicate stays, marked `merged_into`).
- **people** (staff, professors, students, external), and **organizations** (clubs, courses, projects).
- **activities:** bookings and events in one table, with a `layer` column. An event whose `public_note` starts with `Semana 8` is highlighted on the TV (`scripts/semana8.py` loads the week; decision 0052). Weekly repeats are stored as an `rrule` plus `exdates`. The status runs requested → approved / rejected / cancelled / done.
- **activity_items:** the equipment to prepare for an activity, including booked stationary machines.
- **lessons:** the scraped timetable.
- **ideas / idea_matches / idea_skills:** the idea hub. Each idea belongs to a student (`people`), has the AI's English title, summary, keywords and summary vector, and a private token. `idea_skills` holds one vector per "brings" or "needs" phrase. `idea_matches` pairs two ideas as similar or complementary, with each side's connect flag.
- **consultation_hours:** weekly bookable hours per staff member and room. Book me no longer shows slots: the first row only sets the default owner and room of a request.
- **tv_media / tv_slides / tv_status:** the TV showcase. `tv_media` is the edge node's list of files in its shared TV folder (written by the node only). `tv_slides` is every page the TV plays, in order: media, bio, QR, text, plus the automatic `events` and `ideas` pages; each has seconds (empty: a video plays to its end), dates, times of day, full screen, takeover and `every_seconds` (an announcement: out of the loop, it interrupts every that many seconds for its own seconds). `media_name` is a plain file name, so a page survives its file being briefly missing. `tv_status` is the node's one-row heartbeat (last build, what plays now, last error), read by the office.
- **wall_slides / wall_state / wall_status:** the video wall ([videowall](https://github.com/berlogabob/videowall)). `wall_slides` is the wall's playlist with the TV's schedule columns (dates, times of day, takeover, `every_seconds`, `activity_id`) plus the wall's own: `mode` (mosaic or videowall), `media_names` (files from the TV folder), `fit`, title, credits, logo, matte, and `preset` (show as a one-tap office button). `wall_state` is one row of controls (blackout, playing, sleep window, "show now" as a slide-shaped jsonb with its start time, emergency `text` for a persistent wall message, and one-shot client restart or Pi reboot commands by screen code). Sleep is an optional `{"from":"20:00","to":"08:00"}` local-time window. `wall_status` is the wall server's heartbeat (every 10 s: what plays, each screen's state, render progress per slide, last error, preview timestamp); `timeline` holds the next 12 hours of schedule rows for the office's Today block. On item changes the node uploads `wall-preview/current.jpg`; the office displays it through a signed URL. This private bucket is staff-readable. The wall server reads the first two every 2 s with the service key and writes only the third. Audited: `wall_slides`, `wall_state`.
- **wall media:** never in Supabase. Files go onto the node (`~/tv-media`) through the wall server's LAN page (Upload) or the shared folder; the former `wall-upload` bucket was dropped 2026-10-10 (it was never emptied and filled the Storage quota). Only the small `wall-preview` image is stored.
- **item_photos:** staff-only reference or condition photos for items and optionally individual assets; asset-linked photos follow the asset during item merges. JPEGs are stored in the private `item-photos` bucket. Asset conditions include `disassembled`.
- **archive_sheets / archive_loans:** the paper loan archive. A sheet is one photo of an old A4 loan sheet (sha256, the private copy in the `archive` storage bucket, the model's transcription and extracted fields, status new → extracted → reviewed / rejected). Its reviewed lines are `archive_loans` (person, course, item or only the written text, quantity, out and back dates), kept apart from `movements` so history never changes today's stock. `match_item()` suggests items by name similarity; `approve_sheet()` writes a sheet's lines in one step. **usage_events / usage_by_item / usage_by_course / peak_on_loan** (views) put archive and live loans in one shape for the thesis: what was used most, by which course, and which items ran out (peak out at once ≥ owned).
- **audit_log:** a trigger records every write to the tables above (and `assets`, `issue_waivers`, the archive tables), except `lessons`, `tv_media` and `tv_status`, which scripts rewrite constantly (lessons every 6 hours); git history of `all.json` covers them.

Thesis link: timetable + bookings with headcount and equipment give *known demand*, and `movements` gives *actual use*. The milestone 5 forecast is a query over these tables and needs no new schema.

## Privacy: layers, and why all of them

This follows UNIDCOM RIMS, which learned the hard way that row-level security has no column dimension.

1. **Grants.** The `anon` role has no privileges on any table or view (`20260923120100_access.sql`, including default privileges for future tables). The anon key ships in the office's JavaScript, so this layer is what makes that safe.
2. **RLS.** Every table allows reads and writes only when `is_staff()` is true, meaning a `people` row with `is_staff` linked to the signed-in `auth_user_id`. `movements` can't be updated or deleted by staff, `lessons`, `tv_media` and `tv_status` can't be written by staff, and `audit_log` is read-only. The one exception for staff is `merge_items()` (security definer, checks `is_staff()` itself), which re-points movements from a duplicate item to the one kept.
3. **Public functions.** The only exception to layer 1: `anon` may execute `request_consultation`, `consultation_status` and `answer_proposal` (Book me; `free_slots` is unused), plus `submit_idea`, `idea_status` and `idea_connect` (idea hub), plus `equipment_catalogue` (lendable item names only), `request_equipment` and `equipment_status` (equipment requests). All share the `check_contact` / `file_student` helpers. They run as `security definer`, so they bypass RLS, and each one validates its own input and returns only what the student may see.
4. **The TV is public.** The node's playlist is public data (`assert_public` in `tv.py`), and its copy with the TV's files goes to GitHub Pages: nothing staff put on the TV is private.
5. **Export allowlist.** `export.py` runs with the service key, which bypasses RLS. So it selects explicit columns only and fails if a record carries a key outside `KEYS`. Emails, `purpose`, equipment lists, stock and loans never reach the public files, and an approved equipment booking with no room (a class kit, a take-home kit) isn't exported at all (`private_kit`). Storage data (places, tagged items, stock) is never exported at all: QR labels are printed from the Mac, and the node's mirror listens on localhost only.

## Decisions and why

| Decision | Why |
|---|---|
| One Supabase database for the lab system and the thesis | A single record of rooms, bookings and stock. The thesis measures the same data the lab uses.  ([0003](decisions/0003-one-supabase-database-for-the-lab-system-and-the-thesis.md)) |
| Public site is static, generated from the database | Fast on a Raspberry Pi TV, keeps working when Supabase is down, and never holds a key.  ([0009](decisions/0009-public-site-is-static-generated-from-the-database.md)) |
| Jaspr for the site, Flutter for the office | Jaspr outputs real HTML, which is light on the TV. Flutter reuses the UNIDCOM RIMS patterns for a signed-in app.  ([0008](decisions/0008-jaspr-for-the-site-flutter-for-the-office.md)) |
| All database work over HTTPS (PostgREST, Management API) | The IADE network blocks outgoing Postgres ports 5432 and 6543, and Docker is not used. See [OPERATIONS → Network](OPERATIONS.md#network).  ([0006](decisions/0006-all-database-work-over-https-postgrest-management-api.md)) |
| `urllib` instead of the `supabase` Python package | About seven REST calls didn't justify ~55 packages; a live export was byte-identical afterwards.  ([0016](decisions/0016-urllib-instead-of-the-supabase-python-package.md)) |
| Staff accounts made by an admin; sign-ups disabled | Anyone could otherwise create an auth user. Staff are few.  ([0011](decisions/0011-staff-accounts-made-by-an-admin-sign-ups-disabled.md)) |
| Stock is a view over append-only movements | Every change is history (needed by the thesis). Corrections are `adjust` rows.  ([0027](decisions/0027-stock-is-a-view-over-append-only-movements.md)) |
| Clash checks warn, never block | Staff decide; real life has exceptions.  ([0024](decisions/0024-clash-checks-warn-never-block.md)) |
| Bookings reach the site by periodic export, not a database webhook | No GitHub token stored in Supabase. GitHub's own 10-minute cron never fired, so the lab edge node runs the export ([edge-node.md](edge-node.md)).  ([0001](decisions/0001-bookings-reach-the-site-by-periodic-export-not-a-database-webhook.md)) |
| Student records kept identifiable, indefinitely, with no consent tick (user, 2026-09-24) | Each student's history is a logbook for monthly reports, faster help, the lab's ethnographic research and course design. Students consented through their IADE agreements; forms show a one-line notice. Staff-only access (RLS).  ([0012](decisions/0012-student-records-kept-identifiable-indefinitely-with-no-consent-tick-user-2026-09-24.md)) |
| Idea AI runs in the lab: chat on Unsloth Studio (the big PC's GPU), embeddings on the node's Ollama | Student ideas stay in the lab. Chat on the GPU takes seconds instead of a minute on the node's CPU; the 768-number `nomic-embed-text` vectors and thresholds stay as measured.  ([0007](decisions/0007-idea-ai-runs-in-the-lab-chat-on-unsloth-studio-the-big-pc-s-gpu-embeddings-on-the-node-s-ollama.md)) |
| The showcase TV is served by the edge node, on the lab network | Videos and photos live on the node (no cloud storage limits), and browsers block `http://` media inside an `https://` page. GitHub Pages keeps a lighter TV in the same layout.  ([0015](decisions/0015-the-showcase-tv-is-served-by-the-edge-node-on-the-lab-network.md)) |
| The TV applies page times and takeovers on its own clock | An event takes over at 17:00:00, not after the node's next minute and the TV's next reload. The node sends the day's pages with their times.  ([0013](decisions/0013-the-tv-applies-page-times-and-takeovers-on-its-own-clock.md)) |
| A TV page can be linked to a schedule activity (`tv_slides.activity_id`) | The event is entered once, in the schedule; its page plays in its slot and follows it when it moves or is cancelled (`link_events` in `tv.py`).  ([0005](decisions/0005-a-tv-page-can-be-linked-to-a-schedule-activity-tv-slides-activity-id.md)) |
| Several TVs stay in sync by the clock, with no server | Each screen computes the page from the time (the loop runs from the epoch), picks ideas from a seed shared by the loop number, reloads at second 20 of each minute (after the node's rebuild), and keeps a video within 1.5 s of the clock. Needs correct clocks on the TV computers.  ([0010](decisions/0010-several-tvs-stay-in-sync-by-the-clock-with-no-server.md)) |
| The node makes lighter video copies; the TV picks one by dropped frames | A slow TV computer (Pi 3) can't play 10 Mbit/s 1080p; the copies also make iPhone HEVC videos playable.  ([0014](decisions/0014-the-node-makes-lighter-video-copies-the-tv-picks-one-by-dropped-frames.md)) |
| Skills matched phrase by phrase, not as whole lists | Measured: whole lists blur ("electronics, soil sensors" against "electronics, esp32" scored 0.55); phrase against phrase gives 1.0 for the same skill and about 0.4 for unrelated ones.  ([0004](decisions/0004-skills-matched-phrase-by-phrase-not-as-whole-lists.md)) |
| Place codes are the link to the Godot twin (smart storage, 2026-09-26) | The scene names each storage node after its `places.code`; the twin reads `stock` and `asset_place` and highlights those nodes. The layout lives in Godot, not in the database, so moving a shelf in the scene needs no data change.  ([0026](decisions/0026-place-codes-are-the-link-to-the-godot-twin-smart-storage-2026-09-26.md)) |
| The Godot twin is its own repository; cells are child nodes | The 3D project lives in [olt-twin](https://github.com/berlogabob/olt-twin) (Godot 4.8, Git LFS). A node is a place when its name, or its parent place's code plus a dash plus its name, is a place code: cabinet `ARM1` with a child `A2` is `ARM1-A2`. The twin reads `twin.json` (places, stock, tagged units, loans; no people), which the node will write from its mirror on change and serve on the lab network only.  ([0061](decisions/0061-the-godot-twin-is-its-own-repository-cells-are-child-nodes.md)) |
| One picker for every long list in the office too (`apps/office/lib/pick.dart`, a searchable `DropdownMenu` with ×) | Items, places and people are too many to scroll; the office behaves like the site's picker: type, pick, × to clear.  ([0031](decisions/0031-one-picker-for-every-long-list-in-the-office-too-apps-office-lib-pick-dart-a-searchable-dropdownmenu-with.md)) |
| One picker for every list on the public site (`apps/site/lib/pick.dart`) | The schedule filters' behaviour everywhere: picked values as chips with ×, a search field whose dropdown lists the known values (a `<datalist>`), Enter for free text where allowed. Used by the schedule filters, the equipment request (courses from the timetable, the lab's items with a quantity each) and the idea form's skills.  ([0030](decisions/0030-one-picker-for-every-list-on-the-public-site-apps-site-lib-pick-dart.md)) |
| The student number is required on every public form (user, 2026-09-27) | It is the lab's local ID for a person, the key of their history; staff give their staff number. Enforced once, in `check_contact()`.  ([0032](decisions/0032-the-student-number-is-required-on-every-public-form-user-2026-09-27.md)) |
| Links on the site resolve from the `<base href>` (the site root) | So a page links `kit/` or fetches `data/all.json`, never `../…`, whatever its own path.  ([0002](decisions/0002-links-on-the-site-resolve-from-the-base-href-the-site-root.md)) |
| Kits and movements pick tagged units automatically | An issue takes the tags on that shelf, a return the tags the person holds, untagged units make up the rest, and staff see the tags before anything is written. So stock and each tag's place never disagree, without making staff pick tags one by one. A tag not found at a count stays in stock, marked missing: reversible, and it shows in Needs attention.  ([0025](decisions/0025-kits-and-movements-pick-tagged-units-automatically.md)) |
| The spreadsheet import leaves every place uncounted | The previous team's list isn't trusted. Needs attention shows each stocked place as never counted until someone counts it; the counts replace the spreadsheet's numbers as `adjust` rows.  ([0028](decisions/0028-the-spreadsheet-import-leaves-every-place-uncounted.md)) |
| A read-only mirror on the edge node, not a second writer | Supabase stays the single source of truth. The node loads its nightly backup into local Postgres for LAN queries and a tested restore; no sync conflicts.  ([0023](decisions/0023-a-read-only-mirror-on-the-edge-node-not-a-second-writer.md)) |
| Weekly repeats as `rrule` with the local UNTIL (no Z) | `export.py` expands them on Lisbon wall-clock time, so 17:00 stays 17:00 across the DST change.  ([0029](decisions/0029-weekly-repeats-as-rrule-with-the-local-until-no-z.md)) |

## Status

| Milestone | State |
|---|---|
| 1 Core database, timetable sync, export | live |
| 2 Public site, multi-select filters, lab TV, lab.ics | live |
| 3 Back office: bookings, approval, equipment, clash warnings | live |
| 4 Inventory: movements, stock, loans, kit issue/return, stationary clashes | live |
| Paper loan archive: shared folder on the node, sheets read by a vision model on Studio, staff review in the office, usage and buy-list views, CSV export | live since 2026-09-27 (share, reader and office); the real archive is request forms read by tylog-form-ocr on the Studio PC and brought in with `scripts/import_form_ocr.py` (0054); 105 forms imported 2026-12-14; from 0055 scans and review move to the TyLog Digitisation extension and only reviewed text rows arrive here |
| Equipment requests: public /kit/ form (class, lab work, take home), kits filled in, demand warnings, overdue kits in Needs attention | live since 2026-09-27 (112 portable items requestable) |
| Smart storage: place codes and QR labels, tagged items, stocktake, Needs attention with merge, spreadsheet import, read-only mirror on the node (Postgres 17, nightly) | live since 2026-09-27: spreadsheet imported (140 items, 83 tagged, 28 coded places, 808 units, every place uncounted); first stocktake next ([ROADMAP](ROADMAP.md)) |
| Book me: consultation requests for any time by QR, staff proposals answered on the private status link, consultation hours, student history | live |
| Idea hub: QR form, local AI normalising and matching, connect by mutual consent, office idea bank | live |
| Edge node (TechLAB-01): 10-minute publishing, 6-hourly scrape, 15-minute idea AI (chat on Unsloth Studio, embeddings local), nightly backup | live since 2026-09-24 |
| TV showcase: node-served TV (schedule column plus carousel), office TV list (every page, event takeovers, announcements, warnings, heartbeat), lighter video copies, shared folder | live since 2026-09-25 (announcements 2026-09-29); the Pi kiosk runs since 2026-09-29, its last checks are next ([ROADMAP](ROADMAP.md)) |
| Tailscale: Mac, node and Studio PC on one tailnet (Studio and the node reachable from home) | live since 2026-09-25 |
| 5 Thesis layer: demand forecast, Godot view | Godot view started 2026-12-25: project skeleton in olt-twin with a demo cabinet and made-up data; the node's `twin.json` and the real models are open. Forecast not started |

What's next is in [ROADMAP.md](ROADMAP.md). Deferred on purpose: RFID, procurement, professor and student sign-in, consultation self-booking, and local-first sync.

The office home shares reference lists across Bookings and Storage tabs; Ideas and TV are their own tabs, built only while open; More links to Video wall, Consultation hours and sign-out. Storage searches the catalogue and shows current loans and attention issues, with maintenance actions under Tools. Item and tagged-unit pages offer hand-out, take-back and move forms; place pages put counting first. Tagged loans sort by the asset-location timestamp; untagged loans have no timestamp and follow by item name.
