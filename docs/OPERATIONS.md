# Operations

The runbook. For the why behind any of this see [ARCHITECTURE.md](ARCHITECTURE.md).

Item and unit photos require the `item_photos` migration and private `item-photos` bucket. The office uploads resized JPEGs and requests signed URLs only on item or unit pages; staff access is controlled by the bucket and table policies.

Each item photo `items/<id>/<name>.jpg` has a thumbnail at `items/<id>/<name>.thumb.jpg` (long edge at most 400 px, JPEG quality 80); older thumbnails may be missing. The nightly backup copies photos and available thumbnails to `~/openlabtwin-backups/photos`, which is not pruned. To restore photos, upload that folder’s contents back to the `item-photos` bucket, preserving paths.

## How data reaches the public site

| What | When | How |
|---|---|---|
| IADE timetable | every 6 h (00:15, 06:15, 12:15, 18:15 UTC) | `sync.yml` scheduled run; also on every push and by hand (Actions → Sync and deploy → Run workflow) |
| Approved bookings and events | within about 35 min | the lab edge node runs `scripts/publish.sh` every 30 min and pushes when data changed; the push deploys ([edge-node.md](edge-node.md)) |
| Code changes | on push to `main` | `sync.yml` scrapes, exports, builds both apps, deploys |

A deploy takes about 4–6 minutes.

Until the edge node runs, or if it is down, publish by hand with Actions → Sync and deploy → Run workflow.

GitHub's scheduler is unreliable for this repo. The 10-minute cron never fired, and the 6-hourly one may be delayed or skipped. The edge node's `--scrape` cron is the backup for the timetable; it runs at minute 45, half an hour after GitHub's, so the two don't push at the same moment.

## Secrets and where they live

| Secret | Where | Used by |
|---|---|---|
| Supabase service role key | `.env` (gitignored, mode 600) on the dev Mac and the edge node; GitHub secret `SUPABASE_SERVICE_KEY` | `timetable.py`, `export.py`, `publish.sh`, `sync.yml` |
| Supabase URL | `.env`; GitHub secret `SUPABASE_URL` and variable `SUPABASE_URL` | same, plus the office build |
| Anon (publishable) key | GitHub variable `SUPABASE_ANON_KEY` | office build. Public by design: anon has no grants. |
| Database password | `.env` as `DB_PASSWORD` (the only copy) | recovery, `supabase link` |
| Supabase access token (personal, `sbp_…`) | macOS keychain, via `supabase login` in a real terminal | `scripts/sqltest.py` (migrations, DB tests) |
| GitHub push access for the edge node | a deploy key on that machine | `publish.sh` |

The service key bypasses every privacy rule. Keep it out of browsers, chats and commits. If it leaks, rotate it in the Supabase dashboard (Settings → API) and update `.env` everywhere and the GitHub secret.

## Staff accounts

Staff sign in at the office with an emailed link. Sign-ups are disabled, so an admin creates each account:

```bash
set -a; . ./.env; set +a
curl -s -X POST "$SUPABASE_URL/auth/v1/admin/users" -H "apikey: $SUPABASE_SERVICE_KEY" \
  -H "Authorization: Bearer $SUPABASE_SERVICE_KEY" -H "Content-Type: application/json" \
  -d '{"email":"name@example.com","email_confirm":true}'          # note the returned "id"
uv run python -c "import sys; sys.path.insert(0,'scripts'); import sqltest; print(sqltest.query(
  \"insert into people (name, kind, email, is_staff, auth_user_id) values ('Name', 'staff', 'name@example.com', true, '<id>')\"))"
```

To remove access, set `is_staff = false` (RLS then shows them nothing) or delete the auth user in the dashboard.

Current staff: Andrey Dyakov (people id 4).

Sign-in links may only return to `https://berlogabob.github.io/openlabtwin/office/**` `http://127.0.0.1:8765/**` (local tests) and `org.openlabtwin.phone://login` (the phone app). They are set in Supabase Auth → URL configuration, and in `supabase/config.toml` (`site_url`, `additional_redirect_urls`); a new project needs `supabase config push --project-ref <ref>` (answer n to the storage prompt), or links land on `localhost:3000`. Supabase's built-in mailer sends a few emails per hour. Enough for staff; if links stop arriving, configure custom SMTP.

## The public write path ("Book me")

Anonymous visitors can read and write no table. They can call a few `security definer` functions (`supabase/migrations/20260924100000_book_me.sql`, reworked in `20261007100000_book_me_any_time.sql`):
- `request_consultation` checks the student number (required; name, email and the line are optional, email defaults to `<number>@iade.pt`), that the time is 1 hour to 120 days ahead, the length (15–120 min) and the limits (2 open per email, 20 in total, *requested* and *proposed* count), then files the student under `people` by email;
- `consultation_status` returns only status, time and any proposed time for a private token;
- `answer_proposal` accepts or declines a proposed time, by token only;
- `free_slots` still exists but the site no longer uses it.

The form's hidden "website" field is a honeypot: bots that fill it in get a fake token and nothing is stored. If spam gets through anyway, add a captcha. Student data is kept, identifiable, as their lab history (a decision of 2026-09-24).

The site calls the functions with the anon key, which the Pages build gets from the `SUPABASE_URL` and `SUPABASE_ANON_KEY` repository variables. To build locally: `jaspr build --dart-define=BASE=/openlabtwin/ --dart-define=SUPABASE_URL=… --dart-define=SUPABASE_ANON_KEY=…`.

To regenerate the printable QR code: `uv run --with segno python -c "import segno; segno.make('https://berlogabob.github.io/openlabtwin/book/', error='m').save('apps/site/web/qr/book.svg', scale=8, border=2)"`.

## Equipment requests

The public `/kit/` form calls `equipment_catalogue()` (names of lendable items only), `request_equipment()` and `equipment_status()`, all security definer and granted to anon, like Book me. Limits: a student number (staff number) is required, as on every public form (`check_contact`); 3 open requests per email, 30 open in total, 1–20 lines, 1–100 each, courses up to 300 characters (several are joined with "; "), up to 6 months ahead, at most 90 days, weekly repeats for classes only; a filled honeypot gets a token and stores nothing. `export.py` skips approved equipment bookings with no room (`private_kit`).

## Loan sheet archive

The reader runs on the node ([edge-node.md → Loan sheet archive](edge-node.md#loan-sheet-archive)). The model's output is only a proposal: a sheet becomes loans (`archive_loans`) when staff approve it. The prompts are `PROMPT_READ` and `PROMPT_FIELDS` in `scripts/archive_ocr.py`; tune them on real sheets with `--file`. For the thesis, `uv run python scripts/usage_export.py` writes `usage_by_item.csv`, `usage_by_course.csv` and `peak_on_loan.csv` (counts, no names) to `~/Downloads/openlabtwin-usage-<date>/`; `uv run python scripts/storage_snapshot.py` prints an aggregate storage snapshot, or `--out FILE` appends one compact JSON line to a JSONL file. Both use the service key and read only. Run `uv run python scripts/booking_report.py [--from YYYY-MM-DD] [--to YYYY-MM-DD] [out.csv]` for the staff-only equipment requests report (contains requester names and emails; saved locally by default). On the node, `psql openlabtwin` has `usage_events` in the mirror. Studio's OpenAI API needs `chat_template_kwargs.enable_thinking=false` for Gemma 4, or the answer ends up in the reasoning. Loading the vision model on Studio can unload the model pi or the idea AI uses; the next call loads it back (slower once).

**Public totals** (`/archive/` on the site, linked from nowhere) are **off by default**. To publish them, set `PUBLIC_ARCHIVE_TOTALS` to `1` in **both** places that run `export.py`: the GitHub repository variable (read by `sync.yml`) and the edge node's `.env` (read by `publish.sh`). If only one has it, each run of the other removes `data/archive.json` again. To switch off, remove both, then run Actions → Sync and deploy: that export deletes the file (it stays in git history). Only checked sheets count; with none, no file is written and the page says "No numbers are public yet". What the file holds: [ARCHITECTURE.md → Privacy](ARCHITECTURE.md#privacy-layers-and-why-all-of-them).

**Request forms from tylog-form-ocr** ([0054](decisions/0054-request-forms-read-by-form-ocr-reviewed-in-the-office-archive.md)): the IADE Tech Lab request forms are read by tylog-form-ocr on the Studio PC, not by `archive_ocr.py`. Import a finished dataset with `uv run python scripts/import_form_ocr.py DATASET PHOTOS [--batch NAME]`, on a machine that has both the photos and the `.env`; try `--dry-run` first (no database settings needed). Each form becomes an `extracted` sheet in the Archive screen; non-forms, failed rows and duplicate photos are skipped, and a photo already imported (same SHA-256) is never imported twice. Pick-up date → `out_on` (the form date when empty), delivery date → `back_on`, project description → course, the request split at commas into lines with their leading quantity.

**Reviewed scans from TyLog** ([0055](decisions/0055-archive-scans-reviewed-in-tylog-photos-stay-off-the-cloud.md)): scans live in the TyLog Archive vault on the Studio PC and are reviewed in TyLog's Digitisation extension. Send the reviewed ones with `uv run python scripts/import_scans.py VAULT --collection NAME` on the PC (`.env` there; try `--dry-run` first). Without `--collection` the script only lists the collections that have reviewed scans and sends nothing, so a collection that must stay off the cloud stays there by not being named. Only text goes: each reviewed, not skipped scan of a loan-form collection becomes an approved sheet (no photo) and its lines `archive_loans`; a sheet with the same original photo (an 0054 import) is updated, not duplicated. People are matched by student number, items by `match_item` (score ≥ 0.5, else the written text only). The scan is then marked `sent` in its `scan.json`.

## Idea hub AI

`scripts/ideas_ai.py` runs on the edge node every hour, as a cron line from `edge-setup.sh`.
1. It reads new ideas (`ai_done_at is null`).
2. It asks the chat model for JSON: title, summary, keywords, and English `brings` / `needs` skill lists.
3. It embeds the summary and each skill phrase.
4. It rebuilds the matches between approved ideas. The upsert leaves the students' connect flags alone.

- **Settings (`.env` on the edge node):**
  - `AI_API`: `ollama` (default) or `openai`, for any OpenAI-compatible server such as Unsloth Studio, llama.cpp or vLLM;
  - `AI_URL`: the server address (default `http://localhost:11434`; the older `OLLAMA_URL` still works);
  - `AI_KEY`: optional, for servers that want a key;
  - `IDEAS_MODEL` (default `ornith-1.5:9b`; use a small model such as `qwen2.5:3b` if the PC has under 16 GB of RAM);
  - `EMBED_MODEL` (default `nomic-embed-text`);
  - `EMBED_URL` and `EMBED_API`: a separate server for embeddings (default: the chat server).

  **Unsloth Studio** runs on the big lab PC (`http://192.168.1.42:8888` on the router network). It serves chat through `/v1/chat/completions` and also embeddings through `/v1/embeddings`: without a loaded embedding model it uses its built-in `bge-small-en-v1.5` (384 numbers per vector). With "Switch model by request" on (Studio → Settings → API) it serves any downloaded model by name, for example `ornith-ai/Ornith-1.5-9B-GGUF` or `ollama/qwen3-embedding:8b`. The key comes from Studio → avatar → Settings → API and starts with `sk-unsloth-`; `GET /v1/models` lists the model IDs.

  **Chosen setup (2026-09-24): chat on Studio, embeddings on the node.** The idea tables store 768-number vectors from `nomic-embed-text`, and the thresholds were measured on it, so embeddings stay on the node's Ollama. Settings: `AI_API=openai`, `AI_URL=http://192.168.1.42:8888`, `AI_KEY=sk-unsloth-…`, `IDEAS_MODEL=<model id>`, `EMBED_URL=http://localhost:11434`, `EMBED_API=ollama`. Chat on Studio's GPU took 6 s per idea, against about 1 minute on the node's CPU. If the big PC is off, ideas wait until it's back.

  **Check a server before switching:** `set -a; . ./.env; set +a; uv run python scripts/ideas_ai.py --check` runs one tiny chat and one embedding, and prints what works. It writes nothing. Both modes were verified against Ollama on 2026-09-24.
- **Changing the embedding model** (or its server) changes the vector numbers. Reprocess every idea afterwards (Office → Reprocess, or `update ideas set ai_done_at = null`), so all vectors come from the same model. Vectors from different models can't be compared.
- **Thresholds** (constants at the top of `ideas_ai.py`, measured on 2026-09-24 with a handful of examples):
  - `SIMILAR = 0.68`, the cosine between summaries;
  - `COMPLEMENTARY = 0.60`, the best phrase-to-phrase cosine between one side's needs and the other's skills;
  - `TOP = 5` matches per idea and kind.

  Re-tune them once there are real ideas, by printing the scores for pairs that staff agree should or shouldn't match.
- **Failures:** if the model doesn't give usable JSON twice, the idea waits for the next run (logged in `~/ideas_ai.log`). To test from the Mac, point `OLLAMA_URL` at the Mac's Ollama.
- **Anonymous access** is exactly three more functions: `submit_idea` (the same contact checks as Book me, 5 ideas per email per day, and a honeypot), `idea_status`, and `idea_connect` (both ideas must be approved). Contact details leave the database only when both sides have connected.

## Rooms and the TV

Office uploads go to the private `wall-upload` bucket (staff only; 500 MB per object; staff delete only their own uploads, image and video MIME types). The edge node polls it every 30 seconds and copies unseen files into `~/tv-media`, recording completed names in `~/wall-cache/uploads.json`. It downloads to a `.part` file before rename and leaves existing files in that directory untouched.

The lab rooms are rows in `places` (`kind = 'room'`). `iade_name` must be the exact room name the IADE timetable uses, so lessons, bookings and filters line up. `public = true` lets the room appear in the export. To add the second lab room:

```bash
# list the timetable's room names
uv run python -c "import sys; sys.path.insert(0,'scripts'); import sqltest; print(sqltest.query(\"select distinct unnest(rooms) r from lessons order by r\"))"
# add the room
uv run python -c "import sys; sys.path.insert(0,'scripts'); import sqltest; print(sqltest.query(
  \"insert into places (name, kind, iade_name, public) values ('Short name', 'room', '<exact IADE name>', true)\"))"
```

There are two TV pages, both showing the rooms named in the URL (`?room=<IADE name>&room=<IADE name>`, spaces as `+` or `%20`; without `room`, the Tech Lab), stacked in the left third under a top line with the day and the room names:
- **Showcase TV** `http://192.168.1.131/tv/…`, served by the edge node on the lab network (or over Tailscale): the right two thirds play the pages from the office TV list. Every screen shows the page the clock says (so several TVs stay in sync) and reloads at second 20 of each minute; takeovers switch on the TV's own clock; the last good copy keeps playing if a reload fails, and the footer says in red when the playlist is over 5 minutes old. Details in [edge-node.md → TV showcase](edge-node.md#tv-showcase).
- **Twin feed** `http://192.168.1.131/twin/twin.json`, written by the edge node when the database changed ([edge-node.md](edge-node.md), Twin feed): what the Godot twin shows. It has place codes, item names, tags and quantities, and no people.
- **Public TV** `https://berlogabob.github.io/openlabtwin/tv/…`: a copy of the showcase TV that works anywhere: the same page and pages, from the node's public copy (`~/tv-public`, pushed to the `tv-public` branch). Videos play their lighter copies; a video whose copies are all over 95 MB stays lab-only. It follows the lab within about 15 minutes, and keeps its last version when the node is off.

## Database changes

1. Write the pgTAP test first in `supabase/tests/database/NN_name.test.sql`, wrapped in `begin … rollback`. Put every top-level pgTAP call at the start of a line as `select …`. `sqltest.py` captures exactly those lines, so indent any other `select`.
2. Add `supabase/migrations/<timestamp>_name.sql`.
3. Run `uv run python scripts/sqltest.py --local`. It never touches the hosted project: it recreates the database `olt_test` on a local Postgres (psql's own settings: `PGHOST`, `PGPORT`, `PGUSER`, `PGPASSWORD`; the server needs the `pgtap`, `vector` and `pg_trgm` extensions: `brew install postgresql@16 pgvector pgtap`, or on Ubuntu `postgresql-16-pgtap postgresql-16-pgvector`), loads `supabase/tests/local.sql` (stand-ins for Supabase's roles, `auth.users`, `auth.uid()` and the storage tables), then applies every migration from zero and runs every test. CI does the same on every push (job `database`).
4. Only when that passes, run `uv run python scripts/sqltest.py`. It applies pending migrations (recorded in `supabase_migrations.schema_migrations`, the same table `supabase db push` uses), then runs every test file in a rolled-back transaction.

There are no down migrations; write the inverse by hand. The seed (`supabase/seed.sql`) has already been loaded into production. Load it into a fresh project with `sqltest.py --seed`.

Anything new that must be public goes through `export.py`: add it to the explicit column list and to `KEYS`. Nothing else is exported.

## Tests

| What | Command | In CI |
|---|---|---|
| Python (parser, export, db helpers, idea AI, TV playlist, inventory import, labels, mirror) | `for t in tests/test_*.py; do uv run python "$t"; done` | yes |
| Showcase TV page (layout, carousel, takeover, video copies, busy days) | `uv run --with playwright python tests/check_tv_page.py` | yes (Chrome on the runner) |
| Database (schema, access, inventory, Book me, ideas, TV, smart storage, Needs attention) | `uv run python scripts/sqltest.py --local` | yes, on the runner's own Postgres (job `database`) |
| Site logic (filters, calendar maths) | `cd apps/site && dart analyze && dart test` | yes |
| Office logic (repeats, clashes, movements, place codes and tree, stocktake) | `cd apps/office && flutter analyze && flutter test` | yes |
| Browser, end to end | Playwright with system Chrome: `uv run --with playwright python …` | no |
| Public forms (one picker, courses and items, required student number, schedule chips, idea skills, Book me) | site built and served, or the live site: `set -a; . ./.env; set +a; uv run --with playwright python tests/e2e_site.py [base URL]` (throwaway rows, removed at the end) | no |
| Paper archive in the office (a fictional sheet → Archive → approve → loans → Usage) | the same office build and server, then `set -a; . ./.env; set +a; uv run --with playwright python tests/e2e_archive.py` (throwaway rows and photo, removed at the end) | no |
| Smart storage in the office (QR link through sign-in, count, found here, kit with a tag, merge) | office built with `E2E=true` and served at `127.0.0.1:8765/openlabtwin/office/`, then `set -a; . ./.env; set +a; uv run --with playwright python tests/e2e_storage.py` (throwaway rows, removed at the end) | no |
| Storage jobs and thesis effort measurement | same office build, server and environment as smart storage; `uv run --with playwright python tests/e2e_jobs.py` (throwaway rows removed at the end; set `E2E_JOBS_OUT` to save the tap and time table as JSON) | no |

For browser tests of the office, build it with `--dart-define=E2E=true` plus the same `SUPABASE_URL` and `SUPABASE_ANON_KEY` defines as CI (`gh variable get SUPABASE_URL`, `gh variable get SUPABASE_ANON_KEY`); without them the sign-in link lands back on the email form. To open a place's screen, give the admin link a `redirect_to` ending in `?place=CODE`; the stocktake's count boxes are named "Count of <item>". That turns on Flutter's accessibility tree, which Playwright reads. Sign in with an admin-generated link (`POST /auth/v1/admin/generate_link`, type `magiclink`), so no email is needed. Wait about 400 ms after focusing a field before typing: Flutter drops keys typed too early.

To test Jaspr pages, use Playwright on system Chrome, not headless `--dump-dom` / `--virtual-time-budget`. The virtual clock makes the 3 MB data fetch look stuck at "Loading…".

## Look: colours, sizes, shared parts

Edit `design/tokens/tokens.json`, then `python3 scripts/design_tokens.py` writes every copy (`--check` only looks). After changing a seed, first compute the palette: `cd apps/office && dart run tool/palette.dart`. The videowall's page: `python3 scripts/design_tokens.py ../videowall/server/page.html`.

- Office screens take colours from the theme and `lib/ui.dart` (`StatusChip`, `StatusLine`, `SectionTitle`, `PickField` for a date or time, `PageBody` for the width on a computer, `confirm` before a removal, `toneColor`), spacing and radii from the `kSpace…` and `kRadius…` constants. `test/design_test.dart` fails on a colour, text size or radius written by hand.
- `primary` is ink, for buttons; the lab's red is `brand` ([0064](decisions/0064-buttons-are-ink-red-is-for-the-brand-and-errors.md)).
- Pages use `var(--md-sys-color-…)`; brand, lesson, booking, event, success and warning are `var(--md-extended-color-…)`.
- Pictures of the office screens on made-up rows, light and dark: `cd apps/office && SHOTS=/tmp/shots flutter test test/design_test.dart`.

### FigCraft frames

`design/figcraft/specs/` holds one JSON file per screen and mode; `apps/office/test/frames_test.dart` checks that the screen shows the same texts, in order, in the frame's text styles and colours, with the same segment chosen. So a changed screen changes its spec in the same commit, and a new screen gets a spec and a line in `apps/office/test/support/screens.dart`, which also names what to tap or type first. `SHOTS=<folder> flutter test test/design_test.dart` saves a picture of every screen (phone light and dark, desktop).

- `bash design/figcraft/build.sh check` checks the specs. After a change of a spec or a token run `bash design/figcraft/build.sh audit --queue` and commit `rebuild-queue.txt`; CI checks both.
- The builder is anthorum's ([SPEC.md](https://github.com/anthorum/anthorum/blob/main/design/figcraft/SPEC.md)), at the commit named in `build.sh`.
- `openlabtwin-screens.figcraft` is built from the specs on the Mac, with FigCraft running, from an up-to-date main: `bash design/figcraft/build.sh all --save`. Never edit or save it by hand.

## Phone app

A small Android app for staff: alerts, four numbers, links into the web office ([0069](decisions/0069-the-phone-app-checks-by-itself-no-push-service.md)). It lives in `apps/office` as a second start file, `lib/phone_app.dart`; `lib/phone_home.dart` is its screen, `lib/phone_watch.dart` the background check and the notifications. The web build does not contain it.

- **Build** (on a computer with the Android SDK; the two values are the public ones CI uses): `cd apps/office && flutter build apk --release --target-platform android-arm64 -t lib/phone_app.dart --dart-define=SUPABASE_URL=$(gh variable get SUPABASE_URL) --dart-define=SUPABASE_ANON_KEY=$(gh variable get SUPABASE_ANON_KEY)`. Build it on the same computer each time: Android updates an app only when it is signed with the same key.
- **Signing key:** `android/key.properties` (never in git) names the keystore; without it the build uses the test key.
- **Sign-in:** the mailed link returns to `org.openlabtwin.phone://login`. Without that address in Supabase Auth's redirect list the link opens the web office instead.
- **Alerts** come from the staff view `alerts`. A new alert is a new key, a changed start, or a higher count; an error that repeats on every run is told once.
- **Google code:** the office's QR scanner brings ML Kit into the app. The manifest removes the parts that start by themselves and send statistics; the app has no camera permission.
- **No notifications for hours:** Android delays the checks of an app that is seldom opened. In the phone's settings, set the battery use of Lab phone to unrestricted; the app shows when it last checked.

## Network

The IADE network blocks outgoing Postgres ports 5432 and 6543, so `psql` and `supabase db push` time out from the lab. HTTPS works, so everything here uses it:
- the scripts use PostgREST;
- migrations and database tests use the Management API's SQL endpoint (`scripts/sqltest.py`);
- the office uses the Supabase REST and auth APIs.

The lab machines sit on the lab's ASUS router (`192.168.1.0/24`); the Mac, the node and the Studio PC are also on one Tailscale network, for access from home: [edge-node.md → The lab router network](edge-node.md#the-lab-router-network-since-2026-09-24).

## Storage: import, labels, mirror

- **Supabase Storage quota:** check Dashboard → Storage monthly. Only `archive` (loan sheet scans) and `wall-preview` should hold files; wall media lives on the node only ([0050](decisions/0050-wall-media-stays-on-the-node.md)).
- **Import (once; applied 2026-09-27: 140 items, 83 tagged, 209 movements; the 12 student loan records and one console outside IADE were left for staff):** `uv run python scripts/import_inventory.py ~/Downloads/"Inventario Tech Lab.xlsx"` prints what it would write: the place tree, items, tagged items, and the rows it won't import (student loan records from the PlayStation sheet, to settle by hand). `--sql` prints the script, and `--apply` runs it as **one transaction** through the Management API (your `supabase login`, like `sqltest.py`), so a dropped connection writes nothing. It refuses a second run, and it folds names that differ only in case, accents or punctuation into one item. An unknown location spelling stops it; add the spelling to `place_code()`. To rehearse without writing, append a `raise exception` to the `--sql` output and run it through `sqltest.query()`: the counts come back in the error and everything rolls back.
- **Labels:** `uv run python scripts/labels.py [--root CODE] [--assets]` writes `~/Downloads/labels.html` (A4, 3 × 8). Each QR opens `office/?place=CODE`. The page shows where tagged items are, so it stays on the Mac.
- **Cells of a shelf:** `select add_cells('ARM1-L-S2', 4, 3)` (as staff; in the office: the place page, More options, Add cells) adds the cells `ARM1-L-S2-A1` to `ARM1-L-S2-D3`; asking again adds only what is missing and never changes a cell that exists. Print their labels with `scripts/labels.py --root ARM1-L-S2`.
- **Count plan:** `update places set count_every = 90 where code = 'ARM1-L-S2'` makes that place due for a count every 90 days; `count_place` answers with the next date, and the office lists what is due (view `places_due`: Storage, Tools, Count due).
- **Structural places:** `places.structural = true` (rooms, zones) means the place only organises the tree: the office offers no count there. Stock recorded on a room by the first import (the Tech Lab) stays until someone moves it to a shelf.
- **Addressed storage cells:** `docs/places.yaml` (confirmed 2026-11-28) lists the zone `LEJ` (Tech Lab + Physical Computing `PHC`, tech booth `BOOTH`, main storage `STORE` in the middle), the cabinets (`ARM1`-`ARM4` in `STORE`, `SOLDA-A`, `SOLDA-B` in `LAB`) with their doors, and `B2-UNMAPPED`. Shelves, Solda open shelves and boxes come after the reorganisation. `uv run --with pyyaml python scripts/seed_places.py` (dry run) prints existing places next to the proposed ones and reports name/code conflicts; `--apply` creates only the missing places in one transaction, never renames or deletes, and refuses while conflicts exist. The plan can also name a cabinet's shelves and their cells, and set `type`, `structural` and `sort` (format: the comment at the end of `docs/places.yaml`); they apply to new places only. Then `scripts/labels.py --root ARM1` etc. Test: `uv run --with pyyaml python tests/test_seed_places.py`.
- **PS4 pairing import:** `uv run python scripts/import_pairing.py PAIRING.csv [--place LAB-VIT] [--item "Consola PS4 Slim"]` reads the CSV downloaded from the pairing screen, matches consoles to existing assets by product + unit digits, and prints which are new. Dry run by default (it reads `assets` only); `--sql` prints the transaction, `--apply` registers the missing consoles (box serial in the note, one `receive` into the place) and prints the new tags for `scripts/labels.py --assets`. It never updates or deletes. Test: `uv run python tests/test_import_pairing.py`.
- **Anthorum catalogue export** (TyLog before the rename): `uv run python scripts/export_tylog.py` (dry run: counts only) writes, with `--vault DIR`, one TyLog note per coded place, tagged asset and professor into `DIR/notes/labs/inventory/` (kinds `place`, `equipment`, `person`; id = place code / asset tag; item labels such as `[1]`, `(1)`, `#1`, `№1`, `no. 1`, `nº 1`, `n1` and `unit 1` set a unit; same-named assets get units by tag order; equipment aliases include label forms and existing name variants; place as `part_of`) and adds the `equipment` kind to `_system/settings/kinds.json`. Atomic, only when content changed, never deletes (orphans are listed). Students, staff, emails and loan holders are never exported; the output is staff-only data, so the script refuses a vault inside this repo. `--data SNAPSHOT.json` replaces the database read. Test (compiles every note with `typst` when `~/Documents/GitHub/TypstSeq` exists): `uv run python tests/test_export_tylog.py`. The notes call the Typst helper the vault names in `_system/settings/helper.json` (`anthorum`; `tylog` only in a vault from before Anthorum 0.49.1), so a converted vault keeps its Anthorum names.
- **PS4 serial labels:** with `AI_URL`, `AI_KEY` and `ARCHIVE_MODEL` set as for `archive_ocr.py`, run `uv run python scripts/read_labels.py FOLDER [--csv OUT]`. It reads sorted JPG/JPEG/PNG photos with the same Studio vision model and prints each filename and serial (or `UNREAD`), followed by a paste-ready serial list; `--csv` writes `file,serial` rows.
- **Mirror:** the edge node loads its nightly backup into local Postgres at 03:45 ([edge-node.md → Mirror](edge-node.md#mirror)). It's read-only: write through the office or Supabase, never into the mirror.

## Keeping the project alive, and backups

- **Free plan only, data budget:** the Free plan has 5 GB of uncached egress a month per org (Supabase's usage page; the dashboard showed 5.5 GB in October); exceeding it restricts the org and pauses its projects, and only Pro lifts that ([0051](decisions/0051-free-plan-only-with-a-request-budget.md)). Budget: under 30 MB of data sent a day ([0065](decisions/0065-the-supabase-budget-is-data-sent-not-a-request-count.md)); the table of loops is in `docs/edge-node.md`. Check monthly: `supabase projects list` (status), the egress on the dashboard's usage page, and the 7-day count via the Management API `analytics/endpoints/usage.api-counts?interval=7day`. Never add a poller without stating its requests and megabytes per day, and never one that reads whole tables on a timer.
- **If the org is restricted again:** `supabase orgs create`, `supabase projects create`, `supabase db push`, load the newest non-empty folder of `~/openlabtwin-backups` with `uv run python scripts/restore.py DIR` (it asks for the project's name, keeps every id and the change log, and can be repeated); without the lab computer, first unpack the Mac's copy with `scripts/offsite.py open DIR`, then repoint the node `.env` and the GitHub secret/variables `SUPABASE_URL`, `SUPABASE_SERVICE_KEY`, `SUPABASE_ANON_KEY`, and delete `~/tv-out/media-sent.json` and `~/tv-out/db-rows.json` on the node so the next `tv.py` run writes `tv_media` again. After the move, compare the old project's tables with the new one before calling anything lost: the 2026-10-21 move left the idea bank behind until 2026-11-21.
- **The old project** `huqecytswaswkswofrqd` (old org) stays paused; a full JSON export of every table is in the node's `~/openlabtwin-backups/old-project-huqecytswaswkswofrqd/`. To open it again: the free plan allows 2 active projects per account, so pause one (Management API `POST /v1/projects/<ref>/pause`), `POST /v1/projects/huqecytswaswkswofrqd/restore`, read it through `POST /v1/projects/<ref>/database/query`, then pause it and restore the other (about 4 minutes each way).

- **Pausing:** free Supabase projects pause after 7 days of low activity, and any API request resets the timer. The edge node's export keeps it awake. A paused project can be restored from the dashboard within a year.
- **Backups:** the free plan keeps none. `scripts/backup.py` on the edge node writes a nightly JSON copy of every table except the status tables (`tv_status`, `wall_status`, `job_status`); `tests/test_backup.py` fails when a migration adds a table the backup misses ([edge-node.md → Backups](edge-node.md#backups)). An encrypted copy on the owner's Mac is optional and not switched on (`scripts/offsite.py install`, see edge-node.md); until then the only backups are on the lab computer. Try a backup without touching the live project: `uv run python scripts/restore.py DIR --local`; CI does the whole way with made-up rows (`tests/restore_roundtrip.py`).

## Alerts

The view `alerts` says what is wrong now, one row per fault, computed when it is read ([0067](decisions/0067-alerts-are-a-view-computed-when-read.md)). The office shows it under More → Alerts (the number on More counts warnings and urgent ones), `office/?open=requests|storage|tv|wall|node` opens the page of an alert, and the phone app shows the same rows as notifications. No names, emails or booking titles in it.

| Key | Level | When |
|---|---|---|
| `node:silent` | urgent | `tv.py` wrote no heartbeat for 30 minutes |
| `job:publish:late`, `job:scrape:late`, `job:backup:late`, `job:offsite:late` | warning | no good run for 3 hours, 1 day, 30 hours, 3 days (not repeated while the lab computer is silent) |
| `job:…:failed` | warning | the last run failed; the reason is in the row |
| `tv:error`, `tv:files` | warning | the playlist could not be built; an active page's file is not in the shared folder |
| `wall:silent`, `wall:error`, `wall:files`, `wall:disk` | warning | no heartbeat for 10 minutes; a fault it reports; entries that failed to render; under 5 GB free |
| `wall:screens` | warning, urgent when all are off | screens without a connection, by code |
| `wall:hot` | urgent | a screen at 80 °C or more |
| `loans:late`, `stock:negative` | warning | kits and loans out a day after they were due; stock below zero |
| `requests:waiting`, `ideas:new` | info | requests not answered yet; ideas not read yet |

A job reports through `scripts/job.py` into `job_status`. A new job: a line in `LATE_AFTER` there, `with job("name"):` around its `main()`, and its label in the view.

## Security advisor

Run it after schema changes: Supabase dashboard → Advisors, or `GET https://api.supabase.com/v1/projects/<ref>/advisors/security` with the access token. As of 2026-09-24, the accepted findings are:
- `is_staff()` is callable by signed-in users. The RLS policies call it as the user, and it only reveals whether you yourself are staff.
- Leaked-password protection is off. There are no passwords, only email links.
- The performance advisor lists foreign keys without indexes. The tables are tiny; add indexes when `movements` or `activities` reach thousands of rows.

## Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| An approved booking isn't on the site | nothing has exported since | check the edge node log (`~/publish.log`), or run Actions → Sync and deploy by hand |
| The site shows old lessons | the scheduled scrape didn't fire | run the workflow by hand; confirm the edge node's `--scrape` cron |
| `sync.yml` fails at `timetable.py` with "Too few lessons" | the IADE site changed or is down | the published site keeps its last version; check the source site, fix `timetable_parse.py` |
| `timetable.py` stops with "No programmes found", "more than 25% apart" or "programmes that are not stored yet" (another index: over a quarter of the lessons are of programmes the lab has never stored) | the IADE index was different for one run (2026-10-12 12:15: 952 pages, no programme tree, programmes and Tech Lab rows overwritten) | nothing was written; rerun later. If the change is real (new term), or to repair a bad scrape that got through once the source is normal, run Actions → Sync and deploy → Run workflow with **force** ticked (`gh workflow run sync.yml -f force=true`), or `uv run python scripts/timetable.py --force`. 2026-12-08: a 1926-page index (other campuses, QBN and Lispolis rooms) reached `lessons` between 18:44 and 20:25 (most likely a `--force` run by hand), and every run after it refused the normal 754-page index ("2786 lessons scraped vs 8013 stored") until a forced rerun |
| `sync.yml` deploy fails at `deploy-pages` with "Fetching artifact metadata failed" / "No artifacts named github-pages" | a GitHub-side artifact hiccup (2026-11-21 and 11-23, status page green) | start a new run (`gh workflow run sync.yml`); "Re-run failed jobs" fails again with "Multiple artifacts named github-pages" |
| `~/ideas_ai.log` shows HTTP 401 from the chat server | the node's `AI_KEY` no longer matches Unsloth Studio's key | copy the working key into `~/openlabtwin/.env` (`AI_KEY=`), then `uv run python scripts/ideas_ai.py --check` |
| `supabase login` fails with "non-TTY" | it needs a real terminal | run it in Terminal.app, from any folder |
| `sqltest.py` says "Cannot read migration history" | no or expired Supabase login | run `supabase login` again |
| The office says "Could not start" | the build is missing `SUPABASE_URL` or `SUPABASE_ANON_KEY` | check the GitHub variables |
| A sign-in link opens the office but stays on the login page | a different browser, or an expired link (1 h) | open the link in the same browser; send a new one |
| The office TV screen is red: "TV not updating" | the edge node is off, or `tv.py` fails (the error is shown) | check the node; `cat ~/tv.log` |
| `import_inventory.py` stops with "unknown location" | a spelling `place_code()` doesn't know | add it to `place_code()` and its test; nothing was written |
| `import_inventory.py --apply` says "Already imported" | the import note is already on movements | it runs once; correct counts with a stocktake instead |
| A QR label opens Bookings, not the place | the code was changed after printing, or the place was deleted | reprint the label (`labels.py --root CODE`) |
| `~/mirror.log` on the node says "mirror count mismatch" or a psql error | the backup was incomplete, or a new column a view reads | check `~/backup.log`; for an empty table a view reads, add its columns to `EMPTY` in `mirror.py` |
| A TV page says FILE MISSING | its file was renamed or deleted in the shared folder | put the file back (same name), or pick another file |
| The TV goes full screen or stays on one page at the wrong time | a takeover page is on; the office shows "Takeover: … until …" | switch that page off, or fix its dates and times |
| Videos stutter on the TV | the TV computer is slow | the TV steps down to lighter copies by itself (footer: "video 480p"); see [edge-node.md → The TV computer](edge-node.md#the-tv-computer-raspberry-pi) |

## The old site

`iade-lab-schedule` (https://berlogabob.github.io/iade-lab-schedule/) still runs on its own 6-hourly workflow until the TV computer is set to the showcase TV address for good (a [roadmap](ROADMAP.md) item). After that:
- replace its `docs/index.html` with a link to the new site;
- tell `lab.ics` subscribers the new address;
- archive the repo.

### Importing inventory photos

After reviewing and applying the item photo migration, run `uv run python scripts/import_photos.py "/Users/berloga/Downloads/Inventario Tech Lab.xlsx"` with `SUPABASE_URL` and `SUPABASE_SERVICE_KEY` set. Review the matched and unmatched images; `--items-json FILE` supplies an offline JSON array of `{id, name}` items for a dry run. Add `--apply` to upload matched photos and insert reference rows. Another run uploads and inserts only photos whose path is not in item_photos yet. Uploads overwrite the same paths, so if an upload or the insert fails, just run `--apply` again. The original spreadsheet stays private.

### Timetable guard memory and local setup

`scripts/timetable-good.json` stores only daily lesson counts and programme names from the last successful **normal** scrape. It contains no teachers, students, groups or lesson hashes. Both `sync.yml` and `publish.sh` stage it with their data commit, so a fresh Actions checkout and the node share the reference. If the stored-lessons guard refuses, the same 25% count and programme checks run against this summary, counting only dates from the current Monday. Matching the summary permits automatic repair after a forced bad import. Forced runs never replace the summary; refused runs and failed database writes never replace it either. The initial file is empty: until a normal run succeeds, or after all summary dates expire, repair still needs an explicitly reviewed force.

The local Supabase config disables general, email and SMS sign-ups (decision 0011). `seed.sql` is loaded after migrations, so it supplies the LAB/R15/B2 codes and the room type/structural values that migration backfills cannot apply to later inserts. Check it with `scripts/sqltest.py --local --seed` (needs a local Postgres).

Running `edge-setup.sh` installs logrotate and `/etc/logrotate.d/openlabtwin`: daily rotation, seven retained rotations, compression after one cycle, missing/empty files skipped, and `copytruncate` for writers that keep a file open (a small concurrent-write loss is possible). It covers publish, ideas_ai, tv, twin, backup, mirror, storage_metrics, ollama and the old archive_ocr log, under the setup user's home. Nothing is installed until somebody runs the script. The archive OCR cron entry is removed on the next setup run (decision 0055); the script remains for existing tests and manual historical use.
