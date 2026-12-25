# Project log

Git is the source of truth. Entries cover work committed in openlabtwin and videowall; decision links point to the records.

## 2026-12-25 (Friday)

- Material Design 3, first part ([0062](decisions/0062-one-token-file-for-every-face-material-3-with-our-red-and-paper.md)): all colours, sizes and radii in `design/tokens/tokens.json`, written into the office, the site and the TV page by `scripts/design_tokens.py`; office theme with dark mode, `StatusChip`, `StatusLine` and `SectionTitle` in `apps/office/lib/ui.dart`; tests for stale copies, contrast and hand-written colours, and for seven office screens on made-up rows.
- Godot twin ([0061](decisions/0061-the-godot-twin-is-its-own-repository-cells-are-child-nodes.md)): the 3D twin gets its own public repository, olt-twin (Godot 4.8, Git LFS, folders for Blender sources, exported models, scenes and data). A node is matched to a place by its name; a cell is a child named by the last part of its code (`ARM1` > `A2`). The skeleton finds an item's cell from a made-up `twin.json` and lists places with no node. Open: the node's `twin.json`, the owner's models, web export.
- Audit of openlabtwin, videowall and iade-lab-schedule (read-only). First fix: `scripts/edge-setup.sh` installed the cron lines from before [0051](decisions/0051-free-plan-only-with-a-request-budget.md) (TV playlist every minute, publish every 10 min, idea AI and archive sheets every 15 min), so a re-run on the node would have brought the fast polling back. The script and the guides now state the 0051 intervals: publish 30 min, TV playlist 5 min, idea AI and archive sheets hourly. A node set up before this change keeps its old lines until the script runs again: check with `crontab -l`.
- Direction after the audit ([0063](decisions/0063-storage-first-twin-as-a-view.md)): keep the custom system, storage first, the Godot twin as a view fed by a `twin.json` from the node, the TV and the wall as one Screens part, the digitised collections as an Archive part. The roadmap lists the tasks OLT.20 to OLT.49.
- Request budget, second part: `tv.py` writes `tv_media` only when the TV folder changed (it remembers what it sent in `~/tv-out/media-sent.json`); the office Wall screen asks every 10 s only for the wall's state and status, for slides, files and events once a minute, and for nothing while its tab is in the background (it was 5 requests every 5 s). The counts per loop are in [edge-node.md](edge-node.md#requests-to-supabase): the wall server and `tv.py` together are still over the 2,000 a day of 0051.

## 2026-12-15 (Tuesday)

- TyLog Documents and templates ([0060](decisions/0060-documents-and-templates-folder.md)): each Typst project entry is a Document with an optional style, bibliography, template and deadline. Templates live in a core `templates/<name>/` folder (IADE in `templates/iade/`), and extensions can ship their own. The build passes the style and bibliography to the template, and a Final build names citations that have no entry. Review sheet with Resolve, Send review back and Make task are built (TypstSeq PRs 156, 163).
- TyLog AI setups as packs ([0059](decisions/0059-ai-setups-travel-as-packs-keys-never-do.md)): AI settings (servers and task routing, never keys) travel as `.tylogpack` pieces that install into a vault's AI settings and come off cleanly; a library of setups that stack. Family screenshots will be processed on the owner's machine over the share link and return to the family member's own vault. Built: pack format, install/uninstall, `tylog ai-pack` and Settings > AI > Share as setup; the share editor's "Read their screenshots" switch, the drop route on the owner's device, `tool/drop_worker.py` on the AI machine, and Send screenshots in the shared space (TypstSeq AIP.1–AIP.7, PR 159). Open: automatic sending from the phone, device check with a parent's phone.
- TyLog review tools and spaces ([0058](decisions/0058-review-annotations-outside-the-text-and-spaces.md)): plan for thesis deliverables (Documents with template and citation style), group spaces over every transport, supervisor feedback as a `.tylogreview` package, graph scope per project, family tree data in its own space. Built first: annotations kept in review notes outside the text and review packages (TypstSeq RT.1).
- TyLog core and extensions ([0057](decisions/0057-small-tylog-core-extensions-as-packages.md)): audit of menus and features; core stays a logbook plus audio, screenshots and tables/boards; OpenLabTwin, Digitisation, News desk, Family tree, Research, AI helpers and Developer become extension packages, one Installed list, a purpose picker for new vaults and a GitHub-based marketplace. Plan: TypstSeq `docs/plans/2026-12-15-core-extensions-plan.md`, tasks CX.1–CX.9.
- TyLog sharing built ([0056](decisions/0056-share-content-as-packages-opened-in-tylog.md)): Shares screens, `.tylogshare` files with an optional passphrase (age, TyLog's own Dart implementation, interoperable with `rage`), Open shared file, Android "Open with TyLog" (TypstSeq PR 128). Live updates over P2P: the owner's device serves the newest package to invited devices, which reach nothing else (PR 134). Open: device test, background checks on Wi-Fi and charging, desktop file association.

## 2026-12-14 (Monday)

- TyLog sharing: content (the family tree, boards, class materials) is shared as `.tylogshare` packages opened in TyLog as read-only shared spaces with the recipient's own notes; file and P2P first, password a per-share checkbox ([0056](decisions/0056-share-content-as-packages-opened-in-tylog.md)). Spec: TypstSeq `docs/sharing.md`.
- Digitisation plan: phone scanning with page detection and flattening moves to an optional TyLog extension; photos stay in a TyLog Archive vault synced by P2P to the Studio PC, review happens in TyLog and only reviewed text reaches the office ([0055](decisions/0055-archive-scans-reviewed-in-tylog-photos-stay-off-the-cloud.md), supersedes 0054 for review and photos). Plan: TypstSeq `docs/plans/2026-12-14-digitisation-extension-plan.md`.
- Paper archive status recovered: 113 request-form photos (22 GoPro, 91 phone) were read by tylog-form-ocr on 2026-11-05 but never checked or imported. Decided to finish with the Gemma reader and office review ([0054](decisions/0054-request-forms-read-by-form-ocr-reviewed-in-the-office-archive.md)): `scripts/import_form_ocr.py` puts form-ocr results into the Archive screen; tylog-form-ocr no longer groups two visits by the same student as duplicates.
- Studio PC runs (Gemma page reader): batch01 re-read with auto-undistort, 22 forms at 5.3 s/photo; batch02 duplicates recomputed, 31 marked down to 5. Imported 105 forms (22 + 83; 3 non-forms and 5 duplicates skipped) as Archive sheets 7–111, status extracted, waiting for review. Qwen4-35B-A3B vs Gemma on 10 photos: 13.9 s/photo, 79/110 fields agree; Gemma kept.

## 2026-12-12 (Saturday)

- ESP32 boards into the inventory as unlabelled portable stock: new place `ESP32-BOX` (the plastic box, in the main storage `STORE`), item ESP32, 5 working boards received there (Andre's count; several broken boards were set aside). They are not TL-tagged units, so TyLog `/loan esp32` shows them as "not in inventory" until untagged items can be loaned (TypstSeq NC.2).
- TyLog loans now reach OLT automatically (TypstSeq `tool/install_lab.sh`, `org.tylog.lab` on the Mac every 30 min, staff 4). Unknown students written with a student number on a loan line are added to `people` (kind student).

## 2026-12-11 (Friday)

- Timetable sync stuck since Dec 9: on Dec 8 a wrong IADE index (1926 pages, other campuses) reached `lessons` (8013 rows instead of about 2600), so every later scrape of the normal index was refused as "more than 25% apart". `sync.yml` now has a **force** input for Run workflow, so the repair runs from GitHub.
- /kit/ (equipment requests): a take-home kit picked up today no longer fails with "Pick a date from today up to 6 months ahead" after 11:00 (it starts now instead of at 10:00); the form checks the date window itself before sending, date fields can't go before today, and date and time fields also read the change event, which some phone pickers send instead of input. The Dec 8 fix (date inputs read the raw value) was live already.

## 2026-11-21 (Saturday)

- Recovered the idea bank. The 2026-10-21 move restored the 10-12 backup, which never had the idea, TV or wall tables, so the ideas stayed in the paused old project `huqecytswaswkswofrqd`. unidcom-iade was paused for about 15 minutes (free plan: 2 active projects), the old project restored, every table exported (node `~/openlabtwin-backups/old-project-huqecytswaswkswofrqd/`), then both swapped back. 51 ideas (old ids and status tokens) and 178 skill phrases imported into live; the audit logs show no real idea was ever deleted.
- Backup now copies ideas, idea_skills, idea_matches, tv_media, tv_slides, wall_slides and wall_state; `tests/test_backup.py` fails when a migration adds a table the backup misses. Office bar: Bookings | Storage | Ideas | TV | More; the Ideas filter buttons show counts.

## 2026-11-17 (Tuesday)

- Added thumbnails to the photo import and an incremental nightly photo backup.

- Added staff-only item photos, the disassembled asset condition, and an offline-reviewable spreadsheet photo importer.
- Added consumable use and staff-only item and unit photos to the office.

- Added a browser test and tap/time measurement for the everyday storage jobs.

- Rewrote the storage guide around finding, handing out, taking back, moving and counting shelves.
- Added item and unit pages for everyday loans and moves, simplified place actions, and sorted tagged loans by recency.

- Reorganized office navigation and added storage search, loans, attention and tools.

- Added a read-only aggregate storage snapshot for thesis metrics, with optional JSONL append output.
- Added nightly 04:00 storage metrics on the edge node, including tagged loan return times and movement channels.
- Added database rules against issuing an already loaned tagged unit and recording a TyLog step twice.

## 2026-11-13 (Friday)

- TyLog equipment notes now normalize unit labels from item names, assign units to same-named assets by tag order, and retain `[n]` label aliases; unchanged exports stay byte-identical.

## 2026-11-12 (Thursday)

- Added `scripts/read_labels.py` to read PS4 serials from label photos with the archive vision model, and let Pairing accept pasted serial lists.

- Office serial comparisons now ignore punctuation and case; began PS4 label photo calibration, which does not yet reliably decode the sample labels.

- Added a local staff-only equipment booking CSV report with requester and issue/return details.

- Office pairs scanned PlayStation boxes and consoles, with CSV results and printable move stickers.

- Office scan screen opens place and asset labels, shows current location and movement history, and helps find unknown codes.

## 2026-11-03 (Tuesday)

- TV Pi `techlab-tv` reflashed with user `techlab` (same user, password and SSH key as the other lab Pis, was `tv`); set up again with `scripts/tv-pi-setup.sh`.

## 2026-10-26 (Monday)

- Semana 8: `scripts/semana8.py` loads the 49 programme events (26.10 from the corrected Day1 PDF) as schedule events; `public_note` prefix `Semana 8` makes `tv.py` tag them (today only, first in the carousel) and the TV colours them in the day column. Lab events (TechLab | GameStudio) carry the Tech Lab place. Not yet loaded: the Mac's `.env` still points at the old Supabase project ([0052](decisions/0052-semana-8-events-are-marked-by-a-public-note-prefix.md)).
- Office sign-in on the new Supabase project: no auth user existed (created and linked to `people` id 4), and Site URL / redirect allow-list were defaults (links went to `localhost:3000`). Set with `supabase config push`; `config.toml` now matches the remote auth settings.

## 2026-10-21 (Wednesday)

- Supabase org egress-restricted (about 264k REST requests in 7 days, mostly pollers), project paused, Pro not an option. New free org and project `ukelqvkanfimiafnomex`; migrations pushed and the 2026-10-12 backup loaded with `scripts/restore.py` (`audit_log` skipped; `people.auth_user_id` cleared, staff sign in again; data from 10-12 to the pause is lost). Node `.env`, GitHub secrets and variables repointed. Polling slowed: wall server 10 s / heartbeat 30 s, `tv.py` 5 min, `publish.sh` 30 min, `ideas_ai` and `archive_ocr` hourly ([0051](decisions/0051-free-plan-only-with-a-request-budget.md)). unidcom-iade is still paused in the old org.

## 2026-10-12 (Monday)

- Schedule showed "No lessons" for the Tech Lab: the 12:15 scrape got an odd IADE index (952 pages, no programme tree) and overwrote programmes and rooms in `lessons`. Repaired with `timetable.py --force`; `timetable.py` now refuses a scrape with no programmes or a row count more than 25% from the stored one (`--force` overrides). Unrelated to the TV Pi work.
- Schedule filters: only listed values can be pinned (no more chips for typed junk); the Room / professor switch is hidden, merge is always on. Edit drafted by Unsloth `ollama/ornith-1.5:35b`, fixed by hand.

## 2026-10-10 (Saturday)

- Supabase Storage quota: video wall media stays on the node. Office upload and the node's `wall-upload` download removed (videowall: `PUT /api/media/<name>` and an Upload button on the LAN page); migration `20261010100000_drop_wall_upload.sql` drops the policies. GitHub Pages TV: 480p video copy only, photos as 1280 px copies, 15 MB limit per file ([0050](decisions/0050-wall-media-stays-on-the-node.md)).

## 2026-10-09 (Friday)

- Video wall: row 4 added (`wall-a4`…`wall-e4`), server runs 5×4 (20 Pis). Gap compensation defaults 132/150 px, Test pattern correct. Video is composed at 900×720 tiles (Reel render ~8 min instead of ~45); all 20 Pis play it in step, 0 dropped frames, 45–60 °C ([0045](decisions/0045-mosaic-tiles-900x720-and-calmer-sync.md)). Office Wall screen is the only control UI, CanvasKit self-hosted ([0044](decisions/0044-office-is-the-only-wall-control-ui.md)). Open: gap check at the wall, render queue priority, under-voltage on b3/c4/d4/e4, TV must skip `announcement*`; see videowall `docs/ROADMAP.md`.

## 2026-10-09 (Friday)

- TV page: a video that runs but decodes no frames (black), or fires an error, steps the quality down one level (`judge()` only reacted to dropped frames, so a black video never did). Not seen on the Pi yet: it was offline.
- Spec for labs and the common TV: `docs/superpowers/specs/2026-10-08-labs-and-common-tv-design.md`.
- Project audit: all Python, office and site tests pass. Found: `file_student()` lets any public form change a stored student number; Book me overwrites names with numbers; no rate limit on public forms; backups only on the node; sign-ups on in `config.toml`. Fixes are Plan phase 4.
- New [PLAN-screens.md](PLAN-screens.md): five phases of small tasks for Unsloth Studio ([0049](decisions/0049-local-models-on-unsloth-studio-only.md)). The TV Pi was off the network all day and is switched off; the step-down fix is untested on it.

## 2026-10-07 (Wednesday)

- Book me: only the student number is required (name, email, need optional; email defaults to number@iade.pt) — migration `20261007110000_book_me_number_only.sql`, the other public forms unchanged; time is a two-column scroll wheel in 15-minute steps. Office: `Pick` gets vertical padding so its floating label no longer overlaps the field above; wall grid, count buttons, hours dialog and the ideas filter wrap instead of overflowing.

- Book me: students request any date, time and length (no slot list); staff see the day's lessons in the lab room and in their own master, and can propose another time that the student accepts on the status link ([0048](decisions/0048-book-me-any-time-with-proposals.md)). New migration `20261007100000_book_me_any_time.sql`. Fixed: the date and time inputs never stored a value (Jaspr gives date/time inputs a `DateTime`, not a string), so every request said "Pick a date and time"; the date reads the raw input value and the time is a dropdown in 15-minute steps.
- Schedule: the preselected Tech Lab room hid professors from other rooms, so room and professor looked exclusive; picking any other filter now drops the untouched default room ([0046](decisions/0046-default-room-yields-to-other-filters.md)).
- Schedule: new **Room / professor** switch, Any (merge, default) or All; Any ORs rooms and professors to show merged busy times for planning a booking ([0047](decisions/0047-room-and-professor-filters-merge-by-default.md)).

## 2026-10-06 (Tuesday)

- Book me (`/book/`): the "Pick a time first" error appeared only under Send, far from the slots; it now also shows above the slots, with a "Your time" line above the form and "(required)" in the intro.
- Rows 1–3 rebuilt on the per-row power layout ([0043](decisions/0043-power-the-wall-by-rows.md)); D2 fixed by a new LAN cable; D3 and E3 reflashed and set up; 15 of 15 Pis of rows 1–3 online.
- Reel (6.5 min) plays as a videowall over 5×3 with 900×720 tiles at 2.5 Mb/s ([0042](decisions/0042-video-tiles-at-900x720.md)): 44–57 °C, drift −28 to −2 ms, 0 dropped frames. Render 12 min for 15 tiles; download through the 2.4 GHz Wi-Fi bridge about 11 MB/s in total.
- Fixed: a LAN-page change wrote the whole state back and undid a Play from the same 2 s poll (videowall `79e1ec0`).
- TV: announcement slide 175 switched off; the TV Pi had lost Wi-Fi and showed its cached page of 1 October; back on Wi-Fi at 192.168.1.194.
- Wall: office Wall screen restructured as the only control UI ([0044](decisions/0044-office-is-the-only-wall-control-ui.md)), office build self-hosts CanvasKit (blank page when gstatic is blocked); mosaic tiles 900×720, measured loop period, calmer sync, gap defaults 132/151 px ([0045](decisions/0045-mosaic-tiles-900x720-and-calmer-sync.md)); `announcement*` files play only on direct request. Not deployed.
- Found: Claude Code's command sandbox, not macOS, blocked writes to the repos from this session.

## 2026-10-04 (Sunday)

- The wall had played for about 2 days; rows 1–2 at 60–67 °C (soft limit). Playback stopped from home: 45–56 °C within 10 min.
- Display off: `vcgencmd display_power 0` has no effect under the KMS driver; stopping mpv and `echo 1 > /sys/class/graphics/fb0/blank` gives DPMS Off (videowall `05f3da3`).

## 2026-10-03 (Saturday)

- Rows 1–3 partly online (12 Pis). A3 and B3 under-voltage at that moment (0x50005); D2, D3, E3 not on the network.

## 2026-10-02 (Friday)

- openlabtwin: `8f999b1` Live bezel tuning: gaps set from the office or LAN page while the test pattern shows (task 19, Codex gpt-6-luna)
- videowall: `816bdc4` Task 19 done; `3b43cf7` Live bezel tuning: gaps set from the office or LAN page while the test pattern shows (task 19, Codex gpt-6-luna); `95079bf` Brief 19: live bezel tuning
- Bezel gap tuning was added; frame width in millimetres converts to pixels by dividing by 0.264 (videowall `3b43cf7`).

## 2026-10-01 (Thursday)

- openlabtwin: `e37b1ea` Wall upload: 500 MB cap (web reads files into memory), delete own uploads only; `9427b0f` Wall stale-line test: expected time in local time (CI runs in UTC); `ddc46da` Wall upload: mounted check before the snackbar (analyze info failed CI); `dbc1f9a` Night sleep window: black wall and display power off between set times (task 18, Codex gpt-6-luna); `fb4551c` Upload from the office: private bucket wall-upload, the node copies new files into the media folder (task 17, Codex gpt-6-luna); `cc8045a` Emergency message: text across the whole wall until Back to schedule (task 16, Codex gpt-6-luna); `23f9b16` Restart client / reboot Pi from the office; 'all' staggered 30 s, offline screens skipped (task 15, Codex gpt-6-luna); `d89477a` Wall timeline: the next 12 h in the office (task 14, Codex gpt-6-luna); `237582c` Wall preview in the office: private bucket wall-preview, preview on the Wall screen (task 13, Codex gpt-6-luna); `0d8d22f` Wall presets: one-tap buttons from playlist entries marked preset (task 12, Codex gpt-6-luna); `d4dafa2` Wall screen: wall-off state as one grey line; grid shows last seen (task 11, Codex gpt-6-luna); `6eeba7f` Wall: Identify and Test pattern from the office (wall_state.overlay); `ddb6818` Wall screen: power line and per-screen power/heat from throttled flags; `53a086c` Video wall link: wall_slides / wall_state / wall_status, pgTAP, office Wall screen; `db2bed0` Publish schedule (edge node); `c159d3f` Publish schedule (edge node)
- videowall: `c94ad13` Review fixes: office task survives bad sleep values, error cleared, stagger and clock skew, restart stops mpv, supervised client at boot; `4c76e26` Server: command state keys default when the cached office state lacks them (KeyError broke the office link); `e940458` Roadmap: operator panel done; tasks README; `e8507a1` Task 18 done; `e3a3eba` Night sleep window: black wall and display power off between set times (task 18, Codex gpt-6-luna); `53c4e5f` Task 17 done; `51e79ed` Upload from the office: private bucket wall-upload, the node copies new files into the media folder (task 17, Codex gpt-6-luna); `34a420e` Task 16 done; `0716288` Emergency message: text across the whole wall until Back to schedule (task 16, Codex gpt-6-luna); `a8181e4` Task 15 done; `082d3c1` Restart client / reboot Pi from the office; 'all' staggered 30 s, offline screens skipped (task 15, Codex gpt-6-luna); `b26011b` Task 14 done; `a860975` Wall timeline: the next 12 h in the office (task 14, Codex gpt-6-luna); `a0f7d9a` Task 13 done; `ad7009a` Server uploads the current wall picture to Storage on change; mosaic preview (task 13, Codex gpt-6-luna); `e4f4170` Task 12 done; later briefs use their own migration files; `0559961` Task 11 done; `7e033b6` Codex briefs 11-18 for the operator panel; `b44ea19` Operator panel plan and Codex briefs 11-18; first-build briefs removed (done); `8579918` Roadmap: rows 1-2 done, autostart and staggered reboot measured; `32e4941` pi-setup: start the wall client at boot (cron @reboot), so screens recover after a power dip; `ac2373d` Server applies Identify / Test requests from the office (wall_state.overlay); `be0a9a3` Roadmap: 8080 open on the node, 6 Pis direct, drift and throttling measured; `7c84f45` Client: wait for seeks and learn their latency, loop video in mpv; roadmap with measured drift; `d9b83e2` wall.sh runs remote commands over stdin; client drops late mpv replies; docs for running; `6face79` Wall server, Pi client, FFmpeg renders, schedule and Supabase link
- Wall sync was measured at -13..-33 ms; Pi 3 seek latency was about 2 s. Software decode dropped 2 frames versus 155 with hardware decode (videowall `7c84f45`, `be0a9a3`).

## 2026-09-30 (Wednesday)

- openlabtwin: `9d94b50` Publish schedule (edge node)
- videowall: `66b9484` Codex task briefs 04-08: video, schedule, Supabase, composition, office; `6da0df9` Cable-only Pis, SSH jump config, 5x5 wall plan and Codex task briefs
- Wi-Fi was disabled on wall Pis after two addresses caused wall-XX.local to flip and SSH to time out (videowall `6da0df9`).

## 2026-09-29 (Tuesday)

- openlabtwin: `8913fd1` Publish schedule (edge node); `bae627f` Publish schedule (edge node); `2eda801` Report: the public TV is a copy of the lab TV; `6df632d` Publish schedule (edge node); `d6532fb` Public TV deploys through main: the node records the tv-public commit in data/tv-public.sha (a tv-public push has no workflow to run); `3af8dbd` publish.sh: the tv-public repo takes the node's git name (it is set per repo there); `6a088f9` Public TV is a copy of the lab TV: the node writes ~/tv-public (playlist, photos, video copies under 95 MB) and force-pushes it to tv-public; the deploy serves apps/tv with it at /tv/; the Jaspr TV page goes; docs follow; `2d528b4` Status report 2026-09-29: one page of links (anywhere, lab network) and what's not done; `022af40` Status report 2026-09-29: everything live, TV Pi and announcements, next steps (Typst + PDF); `a070a22` Docs: TV Pi on Wi-Fi (TechClub, 192.168.1.194); `1cbf7cb` TV nginx: the page itself is no-cache, so a TV loads the new page after a deploy (the Pi kept the old one); `194d911` TV announcements: a page with 'Show every … seconds' leaves the loop and interrupts the TV on the clock (full screen or the pages area); office field, tv.json 'every', DB check; tests and docs follow; `d243e01` TV Pi reinstalled as a kiosk: scripts/tv-pi-setup.sh (cage + Chromium on the TV page, 720p output, Pi 3 tuning, HDMI-CEC on/off, nightly reboot); docs follow
- Reports document the public TV copy and deployed links (`022af40`, `2d528b4`, `2eda801`).

## 2026-09-28 (Monday)

- openlabtwin: `65ac9b2` Publish schedule (edge node); `8af66e9` Publish schedule (edge node)

## 2026-09-27 (Sunday)

- openlabtwin: `fddc0a4` Office: one searchable picker for every long list (items, places, people), items with nothing left hidden; e2e tests follow; site e2e kept in the repo; `451c7a1` Site: one picker everywhere (schedule filters, equipment courses and items, idea skills); student number required on every public form; links resolve from the site base; `e05760a` Docs: node set up (archive share, reader, Postgres mirror); everything live; `eadf951` Mirror: tables the views read take their column types from the schema (all-null from_place broke stock); edge-setup: GitHub key check survives pipefail; `256f976` TV page check: build the takeover at its step, at least 20 s ahead (it flaked when the minute turned before the step); `82f438a` TV page check: wait up to 15 s for a page (a slow CI runner missed the 4 s takeover step once); `db0aa5d` Roadmap: note the flaky TV page check on CI; `4e3eca4` Docs: deployed 2026-09-27; labels printed; node setup left for sudo; `2ef1c79` Import applied (140 items, 83 tagged); portable items requestable, new ones too; docs and plans record the deployment

## 2026-09-26 (Saturday)

- openlabtwin: `37e394d` Plan status: equipment requests and loan archive built; `9692f3b` Office: Archive review screen (photo beside the fields, item suggestions, approve or reject) and Usage screen (used most, buy list, by course); `4a98664` Usage statistics as CSV for the thesis; the mirror keeps dates as dates and gains usage_events; `6b4ac66` Loan sheet reader on the node: shared folder in, vision model on Studio, fields out for staff review; `5067fdf` Loan archive: sheets, historic loans apart from stock, item matching, approval, usage and peak views; `f2122d9` Office: demand warning when overlapping kits ask for more than the lab owns; lendable toggle per item; `3a898af` Site: /kit/ equipment request form (class, lab work, take home) and its private status page; `a293abb` Equipment requests: public catalogue, request and status functions, overdue kits in Needs attention; kits without a room stay off the public schedule; `2ce6733` Keep the smart storage browser e2e in the repo: QR through sign-in, count, found here, kit with a tag, merge; `9f4d321` Back up issue_waivers (and so mirror them); `4398ffb` Office: kits pick tagged units, found here in the stocktake, tagging never double-counts, QR link survives sign-in; `0bc0d0b` Import in one transaction (Management API) and fold case-only duplicate names; `879612e` Status report 2026-09-26: every part and its links (Typst + PDF); `7d91a34` Docs: storage in the README, agent notes (pi on Studio, staff-only storage data, place codes, mirror), privacy layers, troubleshooting, plan status; `dff2f1f` Edge node: read-only Postgres mirror loaded nightly from the backup; storage docs; `954d468` Printable QR labels for places and tagged items; `ae85260` Office: Places, place screen with stocktake, tagged items, Needs attention, ?place= QR link; `08390d4` Import the previous team spreadsheet: strict place codes, legacy tags, every place uncounted; `f343f75` Storage Needs attention: one issues view, waivers, soft merge of duplicate items (RIMS patterns); `d17ebc2` Smart storage: place codes, tagged items (assets) and where each one is; `ea2958c` Smart storage: design and implementation plan; `426f8a7` Edge node doc: Tailscale from home goes through the relay; SSH by name needs its known_hosts line
- videowall: `d6e8ff9` Agent notes for new sessions; node resolves .local, Tailscale relay note
- Status report records the system state; storage import and archive work were deployed, including 140 items and 83 tagged items (`879612e`, `2ef1c79`).

## 2026-09-25 (Friday)

- openlabtwin: `7ffab22` Roadmap: video wall moves to its own repo, controlled through two tables; `9f52afe` Publish schedule (edge node); `7197eb7` TV pages can play during a schedule event: linked to an activity, they take its time slot (and stop if it is cancelled); `5a4eb08` Publish schedule (edge node); `593762e` TV: phone pictures measured the way they show (EXIF/video rotation), next page preloaded (no black gap), TVs keep video copies (cache headers); `ca3e97d` TV clock sync: every screen shows the page (and video second, and ideas) the clock says; reloads aligned to the minute; `30fcd80` Docs: roadmap (TV computer next), and every doc brought up to date with the TV showcase, Tailscale, Studio and the agent gotchas; `4638a1d` Sync schedule; `33a3982` GitHub Pages TV shrinks busy days to fit; TV page check runs in CI; TV computer (Pi) setup notes: clock, kiosk, Pi 3 tuning; `ccd61be` TV: probe only changed files, remove Mac litter (and Samba veto), pages keep their file name while the file is missing; `a905cf2` Office TV list: red warnings for overlapping takeovers and pages sharing a file; `1f13ff0` TV: pages carry their times; the TV switches takeovers on its own clock (checked every 5 s), not after the next rebuild; `f14efd6` TV video: node makes 480/720/1080p copies; the TV picks one by device and dropped frames; lighter drawing (no blurred shadow, contained layout); `d0f2db7` test: tvWarnings (red); `ba1e809` TV status: the office shows what plays now (takeover and until when, or the normal loop); `7fb96a6` test: describe_playing (red); `a929f65` Office: a takeover page must have an end (date or time); `09188eb` TV: node heartbeat shown in the office, stale-playlist warning on the TV, schedule column shrinks to fit busy days; `f5f6d8d` TV event mode: page times of day, full screen, takeover (only takeover pages play during their window); `fbb7aaa` List cards: keep the time on one line; `58f112c` Site list view: same cards as the TVs (colour stripe, finished dimmed, running slot outlined, time and course on one line); `e40235a` TV cards: colour stripe only, current slot outlined inside the card in its own colour (no glow, no layout shift); `5c79307` TV videos: play the whole video by default, or cut after N seconds; safety skip if a video stalls; `1028e8b` GitHub Pages TV: same layout as the showcase TV (top line, compact cards, QR codes and events on the right); schedule only on phones; `5c43fea` Showcase TV: one top line (day left, rooms right, no clock), compact cards, slide text shrinks to fit the frame; `fbffd69` Red current-time line: day/week grid, list view, both TVs; `e2c4b84` TV: every page is an editable row (QR codes, events, ideas included); red lesson edge on the TVs; week view scrolls on phones; `991d891` Book me, simpler: next 7 days, name, email and one line; staff add notes in the office
- videowall: `c3352af` Pi setup script: fresh Pi OS Lite, then one command for all wall Pis; `b0e0194` Summary and roadmap from the June video wall notes

## 2026-09-24 (Thursday)

- openlabtwin: `924a92c` Idea AI: never match one person's ideas with each other; `e630483` README: layout line for apps/tv; `a3f3cff` Edge node: nginx, Samba and cron for the TV showcase; docs; `b910061` Idea hub: notice mentions the anonymous TV showing; 20 lab seed ideas added; `a0c6e0f` Office: TV screen to manage the showcase slides; `fdd9a13` TV showcase: schedule column and passe-partout carousel page; `365798d` TV showcase: node job syncs the media folder and writes the public playlist; `0ac0876` TV showcase: tv_media and tv_slides tables, staff only; implementation plan; `3153344` Spec: TV ideas are the AI-normalised version only, anonymous; `edf1d12` Spec: TV showcase (node-hosted carousel, office TV screen, seed ideas); `055cf91` Sync schedule; `b2c1d82` Office: 24-hour time pickers regardless of the phone's locale; `ff72b3f` Export: list the staff member in charge on bookings, so Professor / staff finds a technician's bookings; `c77e422` Publish schedule (edge node); `2a30008` Docs: edge node on the lab router network, chat on Studio, HDMI check; `4efaa55` Docs: Unsloth Studio does serve embeddings; chat on Studio, embeddings on the node (768-dim nomic) by choice; `53125bf` Sync schedule; `9bf41fc` Idea AI: separate embedding server (EMBED_URL/EMBED_API) so chat can run on Unsloth Studio; `ba5b59e` Docs: edge node live on TechLAB-01 (ornith on CPU); GPU driver attempt and how it was undone; `ad1fd04` Edge node on TechLAB-01: GitHub over port 443, DNS and firewall notes, PC facts; `5c17e8d` Idea AI: OpenAI-compatible mode (Unsloth Studio, llama.cpp, vLLM) and --check; docs; `8a24b16` edge-setup: wait up to 60 s for Ollama to answer before pulling models; `960ba3f` Idea hub: printable QR code for /ideas/; idea title no longer in the uppercase day-heading style; `7cc3ca9` Docs: idea hub (staff guide, AI job runbook and thresholds, architecture, edge node Ollama); `feb3845` Office: Ideas screen (bank, AI text editing, approve, workshop, reprocess, matches); `69a586d` Site: idea form and private idea page (matches, connect), Book me prefill; `6441730` Idea hub AI job: ornith normalises, nomic-embed-text embeds per skill phrase, similar and complementary matches; `9706836` Idea hub: ideas, idea_matches, idea_skills; submit_idea, idea_status, idea_connect; shared contact helpers; `ab6cc84` Plan: idea hub; `88b7256` Spec: idea hub; `b072634` Book me: build keys for the site, docs, accessible student link in the office; `9ef57c8` Office: consultation hours, student link and lab history on the booking form; `3250991` Site: Book me form and private status page, QR code; `06b0b6f` Book me: consultation hours, three public functions (free_slots, request_consultation, consultation_status); `4f0730c` Plan: Book me; `cc7f151` Spec: Book me keeps identifiable student history (user decision); no consent tick, notice line, optional student number; `e80a36e` Spec: Book me, office shows link and research consent; `8dc5bd6` Spec: Book me, research opt-in, pseudonymise after 6 months (incl. audit log), keep data for research; `8844d30` Spec: Book me, consultation requests by QR; `9df0fef` Edge node one-command setup, nightly backup, security advisor fixes; docs updated

## 2026-09-23 (Wednesday)

- openlabtwin: `8eaf20a` Docs: architecture, operations runbook, staff guide, edge-node setup; AGENTS.md keeps them current; `cf508dc` CI without Docker DB tests; publishing moves to the lab edge node; `44457b2` Sync schedule; `7320e03` Office inventory: stock per place, loans, movements, kit issue/return, stationary clashes; `73c1b26` Inventory: on_loan view (issued minus returned per item and person); `dc60676` Plan: milestone 4, inventory; `c5c0c41` Sync schedule; `09ecc8e` Publish approved bookings every 10 minutes; build and deploy the office; CI for the office; `1ded7cc` Office: staff sign-in, bookings list and form with repeats, equipment, clash warnings, approval; `73554c0` Plan: milestone 3, back office; `3b04750` Sync schedule; `ac6c515` CI builds and deploys the site to GitHub Pages; README; `4c0be91` Site: schedule page with multi-select filters, lab TV page, event colours; `96839dc` Site: Jaspr scaffold, schedule filters and calendar maths with tests; `c7607d4` Export writes the site's data/all.json and calendar/lab.ics; `4ad08ed` Plan: milestone 2, Jaspr site + multi-select + TV + lab.ics; `bb397c1` Ponytail audit cuts: urllib instead of the supabase package, drop unused code; `3aa48be` CI tests, 6-hourly timetable sync + export, runbook; `a85da4f` First export from the hosted database: 10621 lessons from Monday 21 Sep; `f613f1c` Access: staff-only RLS, no anon grants, append-only movements, audit log; `1b2f27b` Core schema: places, items, movements, stock view, people, activities, lessons; `ed15418` Database tests over HTTPS: sqltest.py applies migrations and runs pgTAP via the Management API; `2326c20` Plan: database tests against the hosted project with psql, no Docker; `04dafca` Export: approved lessons and activities to all.json through a field allowlist; `57c05c0` Timetable run: paginated reads, chunked upsert and delete of this week onward; `48c4ce5` Timetable: port the IADE parser, lesson rows with stable hashes, sync plan; `ad7b8ff` Plan: milestone 1, core database, timetable sync and export; `c0fec76` Design spec: OpenLabTwin core (shared DB, Jaspr site, Flutter back office)
