# Roadmap

What's next, in rough order. Done work moves to the status table in [ARCHITECTURE.md](ARCHITECTURE.md#status); this file holds only what is still open. Update it in the same commit that finishes or adds an item.

## Next: Material Design 3

The tokens, the office theme and the shared parts are in ([0062](decisions/0062-one-token-file-for-every-face-material-3-with-our-red-and-paper.md)). Left:

1. The picky designer's findings, screen by screen.
2. FigCraft frames of the booking form, the TV and Video wall screens (after they become Screens) and the storage screens (after their rebuild). Sign in, Bookings, Ideas, More, Consultation hours and the shared parts are framed in `design/figcraft/specs/`.
3. Build `openlabtwin-screens.figcraft` on the Mac.

## Next: storage rebuild (Wave 36)

Tracker: TyLog `docs/plans/activity-plan.md` § Wave 36 (branch `storage`): a storage office organised around jobs, a DB double-loan rule, real stocktakes, the TyLog loan bridge, and thesis metrics. PLAN-loans A0, A3 and A4 moved there.

## Next: lab loans in natural language

Tracker: [PLAN-loans.md](PLAN-loans.md) (branch `loans`): addressed storage cells, PS4 pairing key and import, staff guide, and the catalogue export that feeds TyLog.

## Next: the video wall link

Built on branch `wall` (2026-10-01): migrations `20261001100000_wall.sql` (`wall_slides`, `wall_state`, `wall_status`), `20261002100003_timeline.sql` (office Today timeline), and `20261002100004_commands.sql` (one-shot screen restart/reboot commands); pgTAP wall coverage; office Wall screen, preview URL and per-screen / staggered reboot controls. Left:

1. Apply and test the migration: `uv run python scripts/sqltest.py`.
2. Merge `wall` into `main` (deploys the office).
3. Start the wall server with the `.env` on the node ([edge-node.md → Video wall server](edge-node.md#video-wall-server)) and check its status line in the office.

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
6. Godot twin ([olt-twin](https://github.com/berlogabob/olt-twin), decision 0061): the project skeleton finds an item's cell from a sample file. Next: the node writes `twin.json` (places, `stock`, tagged units and loans by place code, no people) from the mirror on change, like `tv.json`; compare the twin's `data/scene_codes.txt` with the places; add the cells (`ARM1-A2`…) as places in the office once the shelves are in; model the furniture, the lab, then the campus first floor; web export for an office link to a place and for the video wall.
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
