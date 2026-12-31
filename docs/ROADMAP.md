# Roadmap

What's next, in rough order. Done work moves to the status table in [ARCHITECTURE.md](ARCHITECTURE.md#status); this file holds only what is still open. Update it in the same commit that finishes or adds an item.

## Next: Material Design 3

The tokens, the office theme and the shared parts are in ([0062](decisions/0062-one-token-file-for-every-face-material-3-with-our-red-and-paper.md)). Left:

1. The designer's findings on the TV and Video wall screens (long forms in a dialog, small buttons) go into Screens (OLT.44).
2. Every office screen has a FigCraft frame in `design/figcraft/specs/`, light and dark (`apps/office/test/support/screens.dart` names them). Without one: small dialogs (Record movement, Add cells, New student, Emergency message, Night sleep) and the camera's own picture.
3. With the next frames, build `openlabtwin-screens.figcraft` again on the Mac (`rebuild-queue.txt` lists what is behind).

## Direction: storage first, twin as a view

This replaces "storage rebuild (Wave 36)": its open parts are OLT.30 to OLT.34 below.

Decided 2026-12-25 after an audit ([0063](decisions/0063-storage-first-twin-as-a-view.md)): one record feeds five faces (storage, people and time, screens, twin, archive). Tasks in order; a wave's tasks can run side by side.

**Wave 0, safety**

| Id | Task | State |
|---|---|---|
| OLT.20 | Data budget ([0065](decisions/0065-the-supabase-budget-is-data-sent-not-a-request-count.md)): every loop is counted in the [table](edge-node.md#requests-to-supabase); `publish.sh` alone was near the whole budget and now asks for packed answers. Left: compare the estimate with Supabase's usage page at the end of January. | partly done |
| OLT.21 | Public forms: a real bot check (the forms have only a hidden field), so one sender cannot fill the open consultation and kit request limits. The usual ones (Turnstile, reCAPTCHA) are third parties: the owner chooses. | open |
| OLT.22 | Database tests off the live project: done. Left: storage bucket rules are not tested (the local storage tables are stand-ins). | partly done |
| OLT.23 | The backup's copy on the owner's Mac ([0066](decisions/0066-the-backup-copy-is-fetched-by-the-owners-mac-encrypted.md)): built, restore tested in CI. Optional, switched off: it only helps when the lab computer and Supabase are lost together. To switch it on: `offsite.py install` on the Mac, then open the first real copy. | partly done |
| OLT.25 | Clean-up: `SP4/` and `graphify-out/` out of the repo (owner decides); the unused database function `free_slots`; retire iade-lab-schedule ([OPERATIONS → The old site](OPERATIONS.md#the-old-site)). | open |

**Wave 1, storage core**

| Id | Task |
|---|---|
| OLT.30 | Places down to cells: done in the database (types, structural flag, sort order, `add_cells`, `stock_under`) and on the office place page (Add cells, the places inside, what they hold). `places.yaml` and `seed_places.py` go down to shelves and cells. Left: the rule that structural places take no stock, once the stock imported into the Tech Lab is on its shelves (before that the rule would refuse take-backs). |
| OLT.31 | Stocktake as one database step: done in the database and the office (`count_place`, `by_staff` set by the database, `places.count_every`). The **Count due** list (`places_due`), and units found in the wrong place move in the same step as the count. Done; live after migration `20261231150000`. |
| OLT.32 | Loans. Asking, approving, handing over and taking back exist (equipment requests, kits). Done: a Late returns list and a warning on a late person's next request (`late_loans`; no mail, the public form never refuses). A hand-over record on the booking (when, to whom, by whom, what). A return date for a loan outside a booking (`movements.due_on`, migration `20261231160000`). Left: a signature or a photo on a hand-over, a reminder by mail if a mail channel is added. |
| OLT.33 | Move a box, and everything in it, with one scan: done (place page, More options, Move to another place; only the parent changes, the code stays). Left: check with a real USB scanner whether a second code typed right after the first reaches the scan field (in a headless browser it did not, also in the count's scan sheet). |
| OLT.34 | Office: stock logic out of the widgets and tests. Done: tests for the booking form (hand-over record, late warning) and the Wall screen (controls stay on a failed refresh); the item page's sums in `logic.dart`; the item page follows the design review (one main button, dates in words, section titles, readable width). Typed Place, Item, Unit and StockLine (`lib/models.dart`) in the storage code. Done; the other screens still read rows by key, and change when they are next worked on. |

**Wave 2, faces**

| Id | Task |
|---|---|
| OLT.40 | `twin.json`: written by `scripts/twin.py` on change, served at `/twin/twin.json` on the lab network (places, stock, units, loan totals; no people). Left: run `edge-setup.sh` on the node so it starts, and a check of place codes against the twin's `data/scene_codes.txt`. |
| OLT.41 | The Godot twin (repository olt-twin, [0061](decisions/0061-the-godot-twin-is-its-own-repository-cells-are-child-nodes.md)): scene nodes named by place code, colour states, find an item. |
| OLT.42 | Material Design 3 ([0062](decisions/0062-one-token-file-for-every-face-material-3-with-our-red-and-paper.md)): see "Next: Material Design 3" above. |
| OLT.43 | Design review by screen and flow, fed into OLT.42 and the wave 1 screens. |
| OLT.44 | Screens: one set of schedule rules for the TV and the wall, each screen a device in a room, hourly proof of play, draft and publish. Done: health alerts (view `alerts`, More → Alerts, [0067](decisions/0067-alerts-are-a-view-computed-when-read.md)); the office has one **Screens** tab (TV and Video wall side by side) and one set of schedule checks and wording in `logic.dart` for both. Left: screens as devices in rooms (with the labs of [PLAN-screens.md](PLAN-screens.md)), a heartbeat of the TV's own Pi, proof of play, draft and publish. The wall's own open items stay in videowall `docs/ROADMAP.md`. |
| OLT.45 | The wall shows twin data, for example where a booked kit is stored. |
| OLT.46 | Archive: the digitised collections in the office. Done: the list of collections with their numbers, a collection as checked lines with a search by item, course, year or person (views `archive_collections`, `archive_lines`); `import_scans.py` sends only the collections named to it. Left: reader accuracy per collection; the sheet itself as text from a line. |
| OLT.48 | The page picture of a scan by a lab-network link from the machine that holds the vault; no picture in Supabase or GitHub. |
| OLT.49 | Public totals from the archive: built (`/archive/`, [0068](decisions/0068-public-archive-totals-behind-a-switch.md)) and switched off. Left: the owner's yes to publish; a TV slide from the same file. |

## Next: the phone app

Built ([0069](decisions/0069-the-phone-app-checks-by-itself-no-push-service.md)): alerts, numbers, background check. Left: a week on a real phone (how late do notifications arrive?), and only if that is too slow, ntfy on a server the phone reaches from outside.

Idea, not planned: the same small dashboard as a Mac window written in [Blood](https://github.com/anomalyco/blood), as a trial, to compare size, memory and effort with the Flutter app ([transfuse](https://github.com/s-kris/transfuse) is an app made with it).

## Next: lab loans in natural language

Tracker: [PLAN-loans.md](PLAN-loans.md): addressed storage cells (now OLT.30), PS4 pairing key and import, staff guide, and the catalogue export that feeds TyLog.

## Next: the video wall link

Built and in `main` (2026-10-01 to 2026-10-10): the wall tables, the office Wall screen, preview, timeline, restart and reboot commands, bezel gaps. Left: its merge with the TV into Screens (OLT.44).

## Next: all screens

Labs, the common TV, one media store for TV and wall, Book me with a lab choice, audit fixes: see [PLAN-screens.md](PLAN-screens.md) (tasks for local models). It replaces the TV items "Rooms" and "Preview link" below.

## Next: the TV computer (Raspberry Pi)

The Pi 3 B is reinstalled and runs the kiosk (2026-09-29): see [edge-node.md → The TV computer](edge-node.md#the-tv-computer-raspberry-pi). Left:

1. Rooms: now Plan phase 1 (`/tv/techlab/`).
2. Check that HDMI-CEC switches the Samsung (`echo 'standby 0' | cec-client -s -d 1`).
3. Measure: which video level the TV settles on (its footer shows "video 480p/720p/1080p") and whether cards and slides stay smooth. If a Pi 3 can't manage, get a Pi 4 (2 GB+) or Pi 5, or an old laptop or mini-PC.
4. Then retire the old site: point the TV at the new address for good, and follow [OPERATIONS → The old site](OPERATIONS.md#the-old-site) (the local branch `retire-to-openlabtwin` in `iade-lab-schedule` is ready and not pushed).

## Scanner and reports

Office scanner, stocktake by scanning, PlayStation box/console pairing and equipment-request reports: tracker in [PLAN-scanner.md](PLAN-scanner.md).

## Smart storage: first stocktakes

The office side is built (2026-09-26); what's left is walking the store with a phone.

1. Print labels and stick them on: all 28 places and all 83 tagged items were generated on 2026-09-27 (`~/Downloads/labels-places.html`, `labels-assets.html`); later ones with `scripts/labels.py --root CODE` or `--assets`.
2. Count every place in Room 15 and the Vitrine; Needs attention empties as you go. Merge the duplicate names it finds.
3. -2 floor: add the racks and shelves from the office (`B2-R1`, `B2-R1-S1`, …), print their labels, count them.
4. Classroom cupboards `CUP1`–`CUP8`: set each one's room (Edit → Inside) and name.
5. PlayStation loans: the import (applied 2026-09-27) listed 12 student loan records and one console outside IADE. Record the ones still out as issue movements (tagged console to the student).
6. Godot twin ([olt-twin](https://github.com/berlogabob/olt-twin), decision 0061): the project skeleton finds an item's cell from a sample file. The node writes `twin.json` (`scripts/twin.py`). Next: start it on the node; compare the twin's `data/scene_codes.txt` with the places; add the cells (`ARM1-A2`…) as places in the office once the shelves are in; model the furniture, the lab, then the campus first floor; web export for an office link to a place and for the video wall. Tracked as OLT.40 and OLT.41 above.
7. Test the scanner on the real phone and a USB scanner ([PLAN-scanner.md](PLAN-scanner.md)).
8. After the first counts, re-tune the duplicate threshold (0.5 flags 21 pairs in the import, about 6 real; 0.6 would flag 14).

## Paper loan archive: request forms

The archive is IADE Tech Lab request forms, read by tylog-form-ocr on the Studio PC ([0054](decisions/0054-request-forms-read-by-form-ocr-reviewed-in-the-office-archive.md)). Scanning and review move to the TyLog Digitisation extension; photos stay off the cloud ([0055](decisions/0055-archive-scans-reviewed-in-tylog-photos-stay-off-the-cloud.md), tasks DS.1–DS.15 in TypstSeq `docs/plans/2026-12-14-digitisation-extension-plan.md`).
1. Build the scan + review flow in TyLog and import the 113 photos into its Archive vault (TypstSeq DS.1–DS.11).
2. Send reviewed rows to `archive_sheets` / `archive_loans` from the PC, replacing sheets 7–111 (TypstSeq DS.12). Fine-tune (Unsloth LoRA on the reviewed sheets) only if errors repeat.
3. Export the statistics for the thesis: `scripts/usage_export.py`.

## TV showcase, later

- **"Play now" button in the office:** tell the TV to reload within seconds after a change (today: within a minute).
- **Preview link in the office:** see the TV page from anywhere over Tailscale.
- **Upload from the office:** needs HTTPS on the node (for example a Tailscale certificate) and a staff check on the node. Today files go in through the shared folder, on the lab network only.
- **Event pages with photos:** approved events carry an optional image, shown on their TV page.
- **Video wall:** one picture split across several screens, built in its own repo [videowall](https://github.com/berlogabob/videowall) (Pi per monitor, FFmpeg server on the lab network; plan in its `docs/ROADMAP.md`). This repo's part comes last: tables `wall_state` (mode, play/stop, blackout) and `wall_status` (heartbeat), which the wall server polls like `tv.py`, plus a Video wall screen in the office. The office can't call the wall directly: HTTPS page, plain-http LAN server. (Several screens showing the same page in sync is done: they follow the clock.)

## Other

- **Milestone 5, thesis layer:** demand forecast; the Godot view is item 6 under storage. Scope depends on the thesis topic.
- **Idea hub:** re-tune the matching thresholds once there are real student ideas.
- **Local models for development:** `pi` hangs at start-up now and then; asking Unsloth Studio's API directly works (a draft in 13 to 60 s, always checked by tests). Look into the hang, or keep the direct route. pi also renames its process, so `pkill -f` doesn't find it: stop it by process group.
- **Fully local database:** the node already keeps a read-only mirror (nightly, from the backup). Making it the main database (PostgREST, HTTPS for the office) stays open, if the node proves reliable. Supabase stays until then.
