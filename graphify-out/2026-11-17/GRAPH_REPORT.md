# Graph Report - openlabtwin  (2026-11-17)

## Corpus Check
- 245 files · ~260,952 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 21 file(s) not represented in the graph (top: (none) 8, .typ 4, .lock 3)

## Summary
- 1862 nodes · 2884 edges · 93 communities (80 shown, 13 thin omitted)
- Extraction: 98% EXTRACTED · 2% INFERRED · 0% AMBIGUOUS · INFERRED: 62 edges (avg confidence: 0.77)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `5502ec30`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- logic / active
- data / activities
- OPERATIONS.md runbook
- tv / export
- item_page_test / storage_home_test
- Decision records index
- wall_screen / WallScreen
- json / archive_ocr
- bookings / BookingForm
- ideas_ai.py AI job / IdeasPage (/ideas/)
- pairing_logic / 
- timetable_parse / timetable
- sys / pathlib
- schedule_page / dart:async
- calendar / a
- places / PlacePage
- schedule / Filters
- package:material_ui/material / inventory
- storage_home / MaterialPageRoute
- tv_screen / TvScreen
- item_page / ItemPage
- ideas / b
- e2e_jobs / e2e_storage
- archive_screen / int?
- State / StatefulWidget
- main / LoginPage
- scan_screen / StatelessWidget
- re
- ideas_ai / main()
- kit_page / build
- kit_status_page.dart
- export.py
- book / dart:convert
- booking_report / usage_export
- main.server.options / main.client.options
- report_logic / return
- ideas_page / IdeasPage
- office/lib/pick / Pick
- storage_tools / inventory
- kit / ../schedule
- report_screen / Refs
- scan_widget / CodeCapture
- List / site/lib/pick
- request_consultation functio / free_slots function
- idea_status_page / IdeaStatusPage
- book_page / DateTime? get
- scripts/export.py (KEYS allowlist, build, render)
- movements append-only ledger / Migration 20260926130000_loa
- assets table (tagged items,  / asset_place view
- status_page.dart
- hours / Future
- pairing_screen / PairingPage
- sync.yml workflow (Sync and deploy)
- DateTime / storage_snapshot
- Showcase TV page (apps/tv/index.html)
- Edge node (lab always-on mac / TV showcase (nginx, Samba, f
- scripts/ideas_ai.py (AI norm / ideas and idea_matches table
- ADR 0019: Server renders with FFmpeg, Pis play with mpv
- manifest.json / background_color
- ADR 0015: Showcase TV served by edge node
- pick_photo_web.dart
- check_tv_page / Quiet
- BookingForm
- import_pairing / main()
- tv.json playlist shape / TV showcase design spec
- request_consultation() funct / activity_items (known demand
- labels / main()
- site/test/logic_test / at
- BookingsPage
- WallScreen
- BookPage (/book/) / Site App router (Jaspr)
- BookingsPage and BookingForm / Office data.dart queries
- Place codes (QR label, Godot / apps/office/lib/places.dart 
- package:jaspr/dom / main.server
- download_web / anchor
- ADR 0045: Mosaic tiles 900x7 / ADR 0038: Synchronize playba
- scripts/tv.py (media_row, in / scripts/export.py (approved 
- _Cells / HTMLParser
- Book me design spec / Book me Implementation Plan
- free_slots() function / scripts/timetable.py (IADE s
- Master's thesis inventory pr / Paper loan archive digitisat
- Migration 20260924200000_tv_ / tv_media and tv_slides table
- Supabase core database (sour / OpenLabTwin core design spec
- BookingReportTest / .rows()
- Idea hub Implementation Plan / Docs, browser test, deploy t
- Smart storage Implementation / Local pi on Unsloth Studio (
- Equipment requests and paper / Equipment requests and loan 
- tv-pi-setup.sh / tv-pi-setup.sh script
- TimeoutClient / http.BaseClient
- download_stub / downloadText
- openlabtwin-scripts

## God Nodes (most connected - your core abstractions)
1. `Decision records index` - 47 edges
2. `select()` - 26 edges
3. `connect()` - 25 edges
4. `request()` - 18 edges
5. `Project LOG.md` - 17 edges
6. `main()` - 16 edges
7. `OPERATIONS.md runbook` - 15 edges
8. `Edge node (lab always-on machine)` - 15 edges
9. `main()` - 14 edges
10. `Refs` - 12 edges

## Surprising Connections (you probably didn't know these)
- `Media store (derived copies by sha256, 30-day retention)` --semantically_similar_to--> `TV video quality tier adaptation (judge by dropped frames)`  [INFERRED] [semantically similar]
  docs/PLAN-screens.md → apps/tv/index.html
- `test_channels_never_carry_note_text()` --calls--> `summarize()`  [INFERRED]
  tests/test_storage_snapshot.py → scripts/storage_snapshot.py
- `test_summarize_storage_rows()` --calls--> `summarize()`  [INFERRED]
  tests/test_storage_snapshot.py → scripts/storage_snapshot.py
- `AGENTS.md agent notes` --references--> `scripts/mirror.py (read-only Postgres mirror)`  [EXTRACTED]
  AGENTS.md → docs/ARCHITECTURE.md
- `test.yml workflow (CI tests)` --calls--> `apps/office (Flutter web back office)`  [EXTRACTED]
  .github/workflows/test.yml → apps/office/pubspec.yaml

## Import Cycles
- None detected.

## Hyperedges (group relationships)
- **Nightly backup to mirror pipeline** — scripts_backup, docs_superpowers_plans_2026_09_26_smart_storage_mirror_py, docs_superpowers_plans_2026_09_26_smart_storage_edge_setup_sh [EXTRACTED 0.95]
- **Three guarded public functions open to anon** — docs_superpowers_plans_2026_09_24_book_me_free_slots, docs_superpowers_plans_2026_09_24_book_me_request_consultation, docs_superpowers_plans_2026_09_24_book_me_consultation_status [EXTRACTED 0.95]
- **Student booking flow: slots, request, status link** — docs_superpowers_plans_2026_09_24_book_me_book_page, docs_superpowers_plans_2026_09_24_book_me_rpc_postgrest, docs_superpowers_plans_2026_09_24_book_me_status_page, docs_superpowers_plans_2026_09_24_book_me_status_token [EXTRACTED 0.95]
- **Guarded anonymous write path (consultation, idea, equipment)** — docs_superpowers_specs_2026_09_24_book_me_design_request_consultation, docs_superpowers_specs_2026_09_24_idea_hub_design_submit_idea, docs_superpowers_specs_2026_09_26_equipment_and_archive_design_request_equipment [EXTRACTED 0.95]
- **Idea hub AI matching pipeline** — docs_superpowers_plans_2026_09_24_idea_hub_ideas_ai_job, docs_superpowers_plans_2026_09_24_idea_hub_ornith_model, docs_superpowers_plans_2026_09_24_idea_hub_nomic_embed, docs_superpowers_plans_2026_09_24_idea_hub_pick_matches, docs_superpowers_plans_2026_09_24_idea_hub_idea_matches_table [EXTRACTED 0.95]
- **Public idea RPC functions** — docs_superpowers_plans_2026_09_24_idea_hub_submit_idea, docs_superpowers_plans_2026_09_24_idea_hub_idea_status, docs_superpowers_plans_2026_09_24_idea_hub_idea_connect [EXTRACTED 0.95]
- **Paper loan archive pipeline (OCR, review, usage stats)** — docs_superpowers_specs_2026_09_26_equipment_and_archive_design_archive_ocr_py, docs_superpowers_plans_2026_09_26_equipment_and_archive_approve_sheet, docs_superpowers_plans_2026_09_26_equipment_and_archive_archive_office_screens, docs_superpowers_specs_2026_09_26_equipment_and_archive_design_usage_views [EXTRACTED 0.95]
- **Needs attention flow** — docs_superpowers_plans_2026_09_26_smart_storage_storage_issues_view, docs_superpowers_plans_2026_09_26_smart_storage_issue_waivers, docs_superpowers_plans_2026_09_26_smart_storage_merge_items [EXTRACTED 0.95]
- **Smart storage data core** — docs_superpowers_plans_2026_09_26_smart_storage_assets_table, docs_superpowers_plans_2026_09_26_smart_storage_movements_table, docs_superpowers_plans_2026_09_26_smart_storage_asset_place_view [EXTRACTED 0.95]
- **TV playlist pipeline (tables, node job, TV page)** — docs_superpowers_plans_2026_09_24_tv_showcase_migration_tv_tables, docs_superpowers_plans_2026_09_24_tv_showcase_tv_py, docs_superpowers_plans_2026_09_24_tv_showcase_tv_index_html, docs_superpowers_plans_2026_09_24_tv_showcase_tv_screen_dart [EXTRACTED 0.95]
- **Three-layer privacy (grants, RLS, export allowlist)** — docs_superpowers_plans_2026_09_23_milestone_1_core_access, docs_superpowers_plans_2026_09_23_milestone_1_core_export_py, docs_superpowers_plans_2026_09_23_milestone_1_core_three_layer_privacy [EXTRACTED 1.00]
- **Timetable to public site data pipeline** — scripts_timetable_py, scripts_export_py, supabase_database, github_workflows_sync_file, apps_site_jaspr, github_pages_deploy [EXTRACTED 1.00]
- **Smart storage: places, tagged assets, scanner, labels** — places_code_qr, tagged_assets, scanner_feature, scripts_labels_py, needs_attention_issues, data_model_movements_stock [EXTRACTED 1.00]
- **Showcase TV system** — scripts_tv_py, apps_tv_index_file, tv_showcase, tv_clock_sync, tv_video_tier_adaptation, edge_node_techlab01 [EXTRACTED 1.00]
- **HTTPS-only Supabase architecture** — docs_decisions_0003_one_supabase_database_for_the_lab_system_and_the_thesis, docs_decisions_0006_all_database_work_over_https_postgrest_management_api, docs_decisions_0016_urllib_instead_of_the_supabase_python_package, docs_decisions_0023_a_read_only_mirror_on_the_edge_node_not_a_second_writer [INFERRED 0.65]
- **Clock-driven TV scheduling** — docs_decisions_0005_a_tv_page_can_be_linked_to_a_schedule_activity_tv_slides_activity_id, docs_decisions_0010_several_tvs_stay_in_sync_by_the_clock_with_no_server, docs_decisions_0013_the_tv_applies_page_times_and_takeovers_on_its_own_clock [INFERRED 0.75]
- **Videowall render and playback pipeline** — docs_decisions_0017_grid_dimensions_stay_on_the_server, docs_decisions_0019_server_renders_with_ffmpeg_pis_play_with_mpv, docs_decisions_0020_share_tv_media_keep_wall_renders_in_wall_cache, docs_decisions_0022_wall_office_control_uses_polled_supabase_tables [INFERRED 0.75]
- **Wall Pi reliability decisions** — docs_decisions_0033_wall_pis_use_wired_ethernet_only, docs_decisions_0036_stagger_reboot_all_by_30_seconds, docs_decisions_0037_start_the_client_from_cron_until_stable, docs_decisions_0043_power_the_wall_by_rows [INFERRED 0.75]
- **Wall video tile sizing and sync** — docs_decisions_0038_synchronize_playback_with_server_timestamps_and_measured_seek_latency, docs_decisions_0042_video_tiles_at_900x720, docs_decisions_0045_mosaic_tiles_900x720_and_calmer_sync [INFERRED 0.75]
- **Office handling of consultation requests** — docs_superpowers_plans_2026_09_24_book_me_hours_page, docs_superpowers_plans_2026_09_24_book_me_bookings_page, docs_superpowers_plans_2026_09_24_book_me_office_data, docs_superpowers_plans_2026_09_24_book_me_student_history [INFERRED 0.85]
- **Edge node publish pipeline (timetable, export, push, deploy)** — scripts_publish, docs_superpowers_plans_2026_09_23_milestone_1_core_timetable_py, docs_superpowers_plans_2026_09_23_milestone_1_core_export_py, docs_superpowers_plans_2026_09_23_milestone_2_site_pages_deploy [INFERRED 0.85]
- **Approval then mutual-connect consent flow** — docs_superpowers_plans_2026_09_24_idea_hub_staff_approval_gate, docs_superpowers_plans_2026_09_24_idea_hub_mutual_connect_consent, docs_superpowers_plans_2026_09_24_idea_hub_idea_status, docs_superpowers_plans_2026_09_24_idea_hub_idea_connect [INFERRED 0.85]
- **Single loan record: TyLog bridge, trigger and movements** — docs_decisions_0053_tylog_bridge, docs_decisions_0053_prevent_asset_double_issue, docs_decisions_0053_movements_single_loan_record, docs_superpowers_plans_2026_09_23_milestone_4_inventory_inventory_dart [INFERRED 0.85]

## Communities (93 total, 13 thin omitted)

### Community 0 - "logic / active"
Cohesion: 0.02
Nodes (92): active, activityId, _archiveDate, back, _blank, built, buyList, clashes (+84 more)

### Community 1 - "data / activities"
Cohesion: 0.02
Nodes (93): activities, addAsset, addConsultationHours, addItem, addItemPhoto, addMovements, addPerson, approveSheet (+85 more)

### Community 2 - "OPERATIONS.md runbook"
Cohesion: 0.11
Nodes (23): AGENTS.md agent notes, Book me consultation requests, CLAUDE.md (imports AGENTS.md), OPERATIONS.md runbook, PS4 box/console pairing (product + unit digits key), Equipment requests (/kit/), test.yml workflow (CI tests), Master's thesis (everything starts with the storage) (+15 more)

### Community 3 - "tv / export"
Cohesion: 0.07
Nodes (27): occurrences(), lit(), main(), project_ref(), push_migrations(), query(), run_test(), token() (+19 more)

### Community 4 - "item_page_test / storage_home_test"
Cohesion: 0.05
Nodes (21): choose, expected, main, noVerbs, refs, main, main, activities (+13 more)

### Community 5 - "Decision records index"
Cohesion: 0.07
Nodes (41): ADR 0003: One Supabase database for lab system and thesis, Supabase database, ADR 0004: Skills matched phrase by phrase, ADR 0005: TV page linked to schedule activity, link_events (tv.py), tv_slides.activity_id link, ADR 0006: All database work over HTTPS, IADE network port blocking (+33 more)

### Community 6 - "wall_screen / WallScreen"
Cohesion: 0.05
Nodes (37): _adjustBezel, _announcement, build, _command, createState, dispose, _edit, _editSleep (+29 more)

### Community 7 - "json / archive_ocr"
Cohesion: 0.10
Nodes (20): ask(), iso_day(), main(), parse_fields(), prepare(), read_new(), read_sheet(), take_in() (+12 more)

### Community 8 - "bookings / BookingForm"
Cohesion: 0.06
Nodes (33): a, activity, _addKit, attendees, build, busy, _collect, createState (+25 more)

### Community 9 - "ideas_ai.py AI job / IdeasPage (/ideas/)"
Cohesion: 0.08
Nodes (33): BookPage (/book/), check_contact helper, file_student helper, Honeypot anti-bot field, idea_connect function, idea_matches table, idea_skills table (per-phrase vectors), idea_status function (+25 more)

### Community 10 - "pairing_logic / "
Cohesion: 0.05
Nodes (35): a, assignments, b, boxes, boxRaw, cell, charset, console (+27 more)

### Community 11 - "timetable_parse / timetable"
Cohesion: 0.09
Nodes (16): IADE timetable scraper port (from iade-lab-schedule), chunks(), check_scrape(), lesson_hash(), main(), all_lessons_unique(), _brackets(), degree() (+8 more)

### Community 12 - "sys / pathlib"
Cohesion: 0.07
Nodes (6): column_type(), dollar(), main(), table_sql(), pages(), F

### Community 13 - "schedule_page / dart:async"
Cohesion: 0.06
Nodes (33): build, createState, _describe, _details, dispose, drafts, error, f (+25 more)

### Community 14 - "calendar / a"
Cohesion: 0.06
Nodes (33): a, cells, clockNow, cluster, clusterEnd, _d, datesOf, dayName (+25 more)

### Community 15 - "places / PlacePage"
Cohesion: 0.06
Nodes (31): c, changeCondition, code, condition, counting, counts, createState, data (+23 more)

### Community 16 - "schedule / Filters"
Cohesion: 0.05
Nodes (38): code, kind, resolveCode, row, _same, _sameSerial, ScanKind, ScanResult (+30 more)

### Community 17 - "package:material_ui/material / inventory"
Cohesion: 0.08
Nodes (18): false, from, kind, lendable, newKind, newName, ok, qty (+10 more)

### Community 18 - "storage_home / MaterialPageRoute"
Cohesion: 0.08
Nodes (20): _open, build, build, _code, build, createState, data, _fold (+12 more)

### Community 19 - "tv_screen / TvScreen"
Cohesion: 0.08
Nodes (24): build, createState, _edit, error, _eventLabel, events, _file, initState (+16 more)

### Community 20 - "item_page / ItemPage"
Cohesion: 0.06
Nodes (27): available, build, createState, data, everydayMovement, from, history, item (+19 more)

### Community 21 - "ideas / b"
Cohesion: 0.08
Nodes (17): b, canBring, contactProblem, firstName, IdeaMatch, ideaProblem, keywords, link (+9 more)

### Community 22 - "e2e_jobs / e2e_storage"
Cohesion: 0.11
Nodes (10): api(), api(), pick(), rows(), tap(), type_in(), api(), api() (+2 more)

### Community 23 - "archive_screen / int?"
Cohesion: 0.09
Nodes (23): ArchiveScreen, _ArchiveScreenState, backOn, build, course, createState, data, _extracted (+15 more)

### Community 24 - "State / StatefulWidget"
Cohesion: 0.12
Nodes (18): Rec, build, createState, _hit, id, idea, IdeaPage, _IdeaPageState (+10 more)

### Community 25 - "main / LoginPage"
Cohesion: 0.09
Nodes (14): build, createState, email, LoginPage, _LoginPageState, main, message, OfficeHome (+6 more)

### Community 26 - "scan_screen / StatelessWidget"
Cohesion: 0.09
Nodes (21): PhotoView, OfficeApp, PlaceLinkPage, asset, AssetLinkPage, AssetPage, _AssetPageState, camera (+13 more)

### Community 27 - "re"
Cohesion: 0.05
Nodes (38): Inventario Tech Lab.xlsx (untrusted spreadsheet), atomic_write(), build_notes(), add(), equipment_aliases(), keep_user_edits(), main(), merge_kinds() (+30 more)

### Community 28 - "ideas_ai / main()"
Cohesion: 0.16
Nodes (13): ask_model(), best(), check(), cosine(), embed(), idea_text(), main(), mine() (+5 more)

### Community 29 - "kit_page / build"
Cohesion: 0.10
Nodes (20): build, course, courseList, coursesPicked, createState, day, _end, _field (+12 more)

### Community 30 - "kit_status_page.dart"
Cohesion: 0.18
Nodes (9): build, createState, initState, KitStatusPage, KitStatusPageState, lines, _load, message (+1 more)

### Community 31 - "export.py"
Cohesion: 0.15
Nodes (13): activity_records(), assert_whitelist(), build(), lab_items(), lesson_record(), main(), private_kit(), render() (+5 more)

### Community 32 - "book / dart:convert"
Cohesion: 0.11
Nodes (15): body, contactProblem, formProblem, hours, lengths, minutesOfHour, n, null (+7 more)

### Community 33 - "booking_report / usage_export"
Cohesion: 0.10
Nodes (14): main(), _number(), report_rows(), to_csv(), blank(), norm(), apply(), main() (+6 more)

### Community 34 - "main.server.options / main.client.options"
Cohesion: 0.16
Nodes (3): main, defaultClientOptions, defaultServerOptions

### Community 35 - "report_logic / return"
Cohesion: 0.12
Nodes (14): bookingReport, buffer, d, field, issuedByActivity, linesByActivity, _num, out (+6 more)

### Community 36 - "ideas_page / IdeasPage"
Cohesion: 0.13
Nodes (13): bring, build, canBring, createState, _field, IdeasPage, IdeasPageState, lookingFor (+5 more)

### Community 37 - "office/lib/pick / Pick"
Cohesion: 0.14
Nodes (13): build, controller, createState, didUpdateWidget, dispose, label, _menu, nullText (+5 more)

### Community 38 - "storage_tools / inventory"
Cohesion: 0.14
Nodes (9): build, createState, data, _merge, NeedsAttentionPage, _NeedsAttentionPageState, refs, _reload (+1 more)

### Community 39 - "kit / ../schedule"
Cohesion: 0.13
Nodes (12): catalogue, contact, course, courses, Item, kitProblem, localAt, null (+4 more)

### Community 40 - "report_screen / Refs"
Cohesion: 0.15
Nodes (12): Refs, build, createState, _date, from, loader, _pick, refs (+4 more)

### Community 41 - "scan_widget / CodeCapture"
Cohesion: 0.15
Nodes (12): build, camera, CodeCapture, _CodeCaptureState, createState, _detect, dispose, focus (+4 more)

### Community 42 - "List / site/lib/pick"
Cohesion: 0.09
Nodes (9): App, build, build, ChipPicker, draft, free, picked, placeholder (+1 more)

### Community 43 - "request_consultation functio / free_slots function"
Cohesion: 0.21
Nodes (14): activities table, consultation_hours table, consultation_status function, formProblem client validation, free_slots function, lessons table, Migration 20260924100000_book_me.sql, occurs_on helper (+6 more)

### Community 44 - "idea_status_page / IdeaStatusPage"
Cohesion: 0.17
Nodes (11): IdeaView, build, _connect, createState, error, IdeaStatusPage, IdeaStatusPageState, initState (+3 more)

### Community 45 - "book_page / DateTime? get"
Cohesion: 0.12
Nodes (15): BookPage, BookPageState, build, createState, date, _field, initState, minutes (+7 more)

### Community 46 - "scripts/export.py (KEYS allowlist, build, render)"
Cohesion: 0.05
Nodes (45): ADR 0047: Room and professor filters merge by default, ADR 0052: Semana 8 events marked by public note prefix, ADR 0053: Movements are the only loan record; TyLog is a channel, prevent_asset_double_issue trigger, TyLog bridge (tool/lab_bridge.py), tylog:<task-id>:<tag>:out|return note key with partial unique index, scripts/storage_snapshot.py thesis metric, places.yaml (draft places and cabinets seed) (+37 more)

### Community 47 - "movements append-only ledger / Migration 20260926130000_loa"
Cohesion: 0.17
Nodes (13): approve_sheet() and match_item() functions, Office Archive review and Usage screens, kit_not_returned rule in storage_issues, Migration 20260926130000_loan_archive.sql, scripts/usage_export.py (CSV for thesis), movements append-only ledger and stock view, usage_by_item / usage_by_course / peak_on_loan views, assets table (tagged items) and asset_place view (+5 more)

### Community 48 - "assets table (tagged items,  / asset_place view"
Cohesion: 0.21
Nodes (12): asset_place view, assets table (tagged items, TL-nnnn tags), pgTap tests 07_smart_storage and 08_storage_quality, Lab edge node (MX Linux), scripts/edge-setup.sh (10 steps), issue_waivers table, merge_items() soft merge function, Migration 20260926100000_smart_storage.sql (+4 more)

### Community 49 - "status_page.dart"
Cohesion: 0.18
Nodes (9): _answer, build, createState, initState, _load, proposal, StatusPage, StatusPageState (+1 more)

### Community 50 - "hours / Future"
Cohesion: 0.18
Nodes (10): _add, build, createState, _hm, HoursPage, _HoursPageState, refs, rows (+2 more)

### Community 51 - "pairing_screen / PairingPage"
Cohesion: 0.18
Nodes (8): boxes, build, camera, consoles, createState, PairingPage, _PairingPageState, step

### Community 52 - "sync.yml workflow (Sync and deploy)"
Cohesion: 0.16
Nodes (13): office analysis_options.yaml, apps/office (Flutter web back office), office pubspec.yaml, office web/index.html, site analysis_options.yaml, apps/site (Jaspr static public site), site pubspec.yaml, GitHub Pages deployment (+5 more)

### Community 53 - "DateTime / storage_snapshot"
Cohesion: 0.19
Nodes (3): summarize(), test_channels_never_carry_note_text(), test_summarize_storage_rows()

### Community 54 - "Showcase TV page (apps/tv/index.html)"
Cohesion: 0.18
Nodes (14): Showcase TV page (apps/tv/index.html), Plan: labs, common TV, media store, Book me labs, Edge node TechLAB-01, Idea hub (ideas, matches, skills), Media store (derived copies by sha256, 30-day retention), Paper loan archive (archive_sheets, archive_loans), scripts/archive_ocr.py (loan sheet reader), scripts/ideas_ai.py (idea hub AI job) (+6 more)

### Community 55 - "Edge node (lab always-on mac / TV showcase (nginx, Samba, f"
Cohesion: 0.11
Nodes (20): ADR 0049: Local models on Unsloth Studio only, docs/PLAN-screens.md task plan, Unsloth Studio (local model server), ADR 0050: Wall media stays on the node, wall-upload bucket (dropped), ADR 0051: Free plan only, with a request budget, Supabase egress restriction incident (11.66 GB), Edge node (lab always-on machine) (+12 more)

### Community 56 - "scripts/ideas_ai.py (AI norm / ideas and idea_matches table"
Cohesion: 0.17
Nodes (9): Seed ideas insertion and idea hub notice change, Delegation to local pi on Studio and Codex, Edge node Ollama host (local AI, nothing leaves the lab), scripts/ideas_ai.py (AI normalise and match job), ideas and idea_matches tables (pgvector), submit_idea / idea_status / idea_connect functions, 20 seed lab ideas, scripts/archive_ocr.py (two-pass vision OCR) (+1 more)

### Community 57 - "ADR 0019: Server renders with FFmpeg, Pis play with mpv"
Cohesion: 0.21
Nodes (12): ADR 0017: Grid dimensions stay on server, ADR 0018: Only Mosaic and Videowall modes, Mosaic mode, Videowall mode, ADR 0019: Server renders with FFmpeg, Pis play with mpv, FFmpeg server rendering, mpv software-decode playback on Pis, ADR 0020: Share TV media, keep wall renders in wall-cache (+4 more)

### Community 58 - "manifest.json / background_color"
Cohesion: 0.18
Nodes (10): background_color, description, display, icons, name, orientation, prefer_related_applications, short_name (+2 more)

### Community 59 - "ADR 0015: Showcase TV served by edge node"
Cohesion: 0.24
Nodes (9): ADR 0008: Jaspr for site, Flutter for office, Flutter office app, Jaspr site, ADR 0009: Public site is static, ADR 0015: Showcase TV served by edge node, Edge node, Showcase TV, ADR 0022: Wall office control uses polled Supabase tables (+1 more)

### Community 60 - "pick_photo_web.dart"
Cohesion: 0.25
Nodes (5): chosen, file, input, pickPhoto, url

### Community 62 - "check_tv_page / Quiet"
Cohesion: 0.18
Nodes (3): get(), Quiet, takeover_from_next_minute()

### Community 64 - "import_pairing / main()"
Cohesion: 0.27
Nodes (9): apply_sql(), box_note(), console_key(), fetch_existing(), lit(), main(), plan(), pretty_serial() (+1 more)

### Community 65 - "tv.json playlist shape / TV showcase design spec"
Cohesion: 0.20
Nodes (9): TV showcase implementation plan, edge-setup.sh step 9 and tv-nginx.conf, TV showcase design spec, Edge node TechLAB-01 (nginx, Samba, ffprobe), Passe-partout carousel layout (schedule column + carousel), tv.json playlist shape, Labs and common TV design spec, Common TV round-robin mix order (+1 more)

### Community 66 - "request_consultation() funct / activity_items (known demand"
Cohesion: 0.24
Nodes (9): /kit/ form (kit.dart, kit_page.dart, kit_status_page.dart), Migration 20260926120000_equipment_requests.sql, activities table (bookings and events), activity_items (known demand signal), /book/ and /book/status/ site pages, consultation_status() function, request_consultation() function, Demand warning (demandWarnings in office) (+1 more)

### Community 67 - "labels / main()"
Cohesion: 0.31
Nodes (4): label_html(), main(), place_url(), subtree()

### Community 71 - "BookPage (/book/) / Site App router (Jaspr)"
Cohesion: 0.25
Nodes (7): Site App router (Jaspr), BookPage (/book/), Live browser test against the real database, Booking QR code (segno), SchedulePage, StatusPage (/book/status/), apps/site/web/style.css

### Community 72 - "BookingsPage and BookingForm / Office data.dart queries"
Cohesion: 0.39
Nodes (8): BookingsPage and BookingForm, Clash warnings (lessons, bookings, stationary equipment), HoursPage (consultation hours screen), Inventory movements and kit issue/return, Office data.dart queries, Office logic.dart (Activity, clashes, movementRow), Office logic_test.dart, Per-student lab history (people row by email)

### Community 73 - "Place codes (QR label, Godot / apps/office/lib/places.dart "
Cohesion: 0.25
Nodes (8): Godot twin (place codes as node names), apps/office/lib/inventory.dart (InventoryPage, recordMovement), scripts/labels.py (QR label sheet), apps/office/lib/main.dart (OfficeApp, LoginPage), Place codes (QR label, Godot node name), ?place=CODE deep link, apps/office/lib/places.dart (PlacesPage, PlacePage, PlaceLinkPage), Stocktake (countAdjustments, adjust rows)

### Community 76 - "download_web / anchor"
Cohesion: 0.29
Nodes (4): anchor, blob, downloadText, url

### Community 77 - "ADR 0045: Mosaic tiles 900x7 / ADR 0038: Synchronize playba"
Cohesion: 0.21
Nodes (11): ADR 0035: Office uploads use a private bucket, ADR 0038: Synchronize playback with server timestamps, ADR 0041: Tune bezel gaps live from the office, wall_state.bezel, ADR 0042: Video tiles at 900x720, ADR 0044: Office is the only wall control UI, ADR 0045: Mosaic tiles 900x720 and calmer sync, ADR 0046: Default room yields to other filters (+3 more)

### Community 78 - "scripts/tv.py (media_row, in / scripts/export.py (approved "
Cohesion: 0.33
Nodes (5): apps/tv/index.html TV page, scripts/tv.py (media_row, in_window, event_slides, build, assert_public), scripts/export.py (approved rows to JSON, allowlist), apps/site Jaspr public site and TV view, Multi-select filters (OR within field, AND across)

### Community 82 - "Book me design spec / Book me Implementation Plan"
Cohesion: 0.33
Nodes (5): Book me Implementation Plan, Book me consultation booking by QR, Delegation of files to local pi with controller verification, Book me design spec, Idea hub design spec

### Community 83 - "free_slots() function / scripts/timetable.py (IADE s"
Cohesion: 0.40
Nodes (6): lessons table (scraper output), scripts/timetable.py (IADE scraper), consultation_hours table, free_slots() function, Scraped IADE class timetable fixture, multi-week range (MBDM001T01), Scraped IADE class timetable fixture, single week (LDGL001D01)

### Community 84 - "Master's thesis inventory pr / Paper loan archive digitisat"
Cohesion: 0.33
Nodes (5): Master's thesis inventory prototype (digital twin), Paper loan archive digitisation (milestone B), Godot digital twin contract (node named after places.code), scripts/labels.py (A4 QR label sheet), Place codes and QR labels

### Community 88 - "Migration 20260924200000_tv_ / tv_media and tv_slides table"
Cohesion: 0.50
Nodes (5): Migration 20260924200000_tv_showcase.sql, Office TvScreen and TvSlide model, Office TV slide management screen, tv_media and tv_slides tables, labs table and tv_slides.lab FK

### Community 89 - "Supabase core database (sour / OpenLabTwin core design spec"
Cohesion: 0.40
Nodes (5): OpenLabTwin core design spec, apps/office Flutter web back office, Supabase core database (source of truth), UNIDCOM RIMS (reference architecture), scripts/mirror.py (read-only local Postgres mirror)

### Community 91 - "Idea hub Implementation Plan / Docs, browser test, deploy t"
Cohesion: 0.50
Nodes (4): Idea hub Implementation Plan, Docs, browser test, deploy task, Idea hub design spec, Supabase backend

### Community 92 - "Smart storage Implementation / Local pi on Unsloth Studio ("
Cohesion: 0.50
Nodes (3): Smart storage Implementation Plan, Local pi on Unsloth Studio (Qwen3-Coder) workflow, Smart storage design spec

### Community 96 - "Equipment requests and paper / Equipment requests and loan "
Cohesion: 0.67
Nodes (3): Equipment requests and loan archive implementation plan, Equipment requests and paper loan archive design spec, Smart storage design spec

## Knowledge Gaps
- **844 isolated node(s):** `refs`, `data`, `sheet`, `course`, `outOn` (+839 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 1099 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **13 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `Labs and common TV design spec` connect `tv.json playlist shape / TV showcase design spec` to `OPERATIONS.md runbook`, `Book me design spec / Book me Implementation Plan`?**
  _High betweenness centrality (0.077) - this node is a cross-community bridge._
- **What connects `refs`, `data`, `sheet` to the rest of the system?**
  _844 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `logic / active` be split into smaller, more focused modules?**
  _Cohesion score 0.0196078431372549 - nodes in this community are weakly interconnected._
- **Why does `Decision records index` connect `Decision records index` to `office/lib/pick / Pick`, `List / site/lib/pick`, `ADR 0045: Mosaic tiles 900x7 / ADR 0038: Synchronize playba`, `scripts/export.py (KEYS allowlist, build, render)`, `sync.yml workflow (Sync and deploy)`, `Showcase TV page (apps/tv/index.html)`, `Edge node (lab always-on mac / TV showcase (nginx, Samba, f`, `ADR 0019: Server renders with FFmpeg, Pis play with mpv`, `ADR 0015: Showcase TV served by edge node`?**
  _High betweenness centrality (0.066) - this node is a cross-community bridge._
- **Should `data / activities` be split into smaller, more focused modules?**
  _Cohesion score 0.020833333333333332 - nodes in this community are weakly interconnected._
- **Why does `Project LOG.md` connect `ADR 0045: Mosaic tiles 900x7 / ADR 0038: Synchronize playba` to `OPERATIONS.md runbook`, `Decision records index`, `scripts/export.py (KEYS allowlist, build, render)`, `sync.yml workflow (Sync and deploy)`, `Edge node (lab always-on mac / TV showcase (nginx, Samba, f`?**
  _High betweenness centrality (0.060) - this node is a cross-community bridge._
- **Should `OPERATIONS.md runbook` be split into smaller, more focused modules?**
  _Cohesion score 0.11397849462365592 - nodes in this community are weakly interconnected._