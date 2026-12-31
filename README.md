# OpenLabTwin

The IADE game lab's system of record: rooms, storage, equipment, people, bookings, events, and the official IADE timetable. The public schedule, the lab TV and the staff back office are all built on it. It is also the working prototype for the Master's thesis ("everything starts with the storage"). See [operations](docs/OPERATIONS.md) for the thesis storage snapshot command.

| | URL |
|---|---|
| Schedule (public) | https://berlogabob.github.io/openlabtwin/ |
| Lab TV (showcase: videos, bios, event takeovers; lab network or Tailscale) | http://192.168.1.131/tv/?room=Lab.+e+Estudo+de+Jogos+-+Tech+Lab+(Oriente) |
| Twin feed for the Godot twin (lab network or Tailscale; no people in it) | http://192.168.1.131/twin/twin.json |
| Lab TV (a copy of the showcase TV; anywhere) | https://berlogabob.github.io/openlabtwin/tv/ |
| Calendar feed | https://berlogabob.github.io/openlabtwin/calendar/lab.ics |
| Book a consultation (QR) | https://berlogabob.github.io/openlabtwin/book/ |
| Share an idea (QR) | https://berlogabob.github.io/openlabtwin/ideas/ |
| Ask for equipment: class, lab work, take home (QR) | https://berlogabob.github.io/openlabtwin/kit/ |
| Paper archive totals (linked from nowhere; numbers off by default) | https://berlogabob.github.io/openlabtwin/archive/ |
| Back office (staff) | https://berlogabob.github.io/openlabtwin/office/ |
| A storage place (its QR label; staff) | https://berlogabob.github.io/openlabtwin/office/?place=R15-L-S3 |

## Documentation

- [Architecture](docs/ARCHITECTURE.md): the parts, how data flows, the three privacy layers, and why each decision was made.
- [Operations](docs/OPERATIONS.md): the runbook. Publishing, secrets, staff and rooms, migrations, tests, troubleshooting.
- [Staff guide](docs/STAFF-GUIDE.md): for lab technicians using the back office (bookings, inventory, places and stocktake, labels), the TV and the public site, including live video wall bezel tuning.
- [Edge node](docs/edge-node.md): the always-on lab machine (TechLAB-01): publishing, idea AI, the showcase TV, backups and the read-only database mirror; the lab network, Tailscale, the TV computer.
- [Roadmap](docs/ROADMAP.md): what's next.
- [Screens plan](docs/PLAN-screens.md): labs, the common TV, the media store and Book me labs, as small tasks for local models.
- History: the design spec and the per-milestone implementation plans in [`docs/superpowers/`](docs/superpowers/).

## Repo map

```
supabase/migrations/   schema, row-level security, grants, audit      supabase/tests/database/  pgTAP tests
scripts/               timetable.py (scrape), export.py (public JSON + lab.ics), db.py (PostgREST over urllib),
                       sqltest.py (migrations + DB tests over HTTPS), publish.sh + edge-setup.sh (edge node), backup.py, ideas_ai.py, tv.py, twin.py,
                       ics.py, timetable_parse.py, import_inventory.py (one-off spreadsheet import), labels.py (QR labels),
                       mirror.py (read-only Postgres copy on the node), offsite.py (encrypted backup copy on the owner's Mac),
                       restore.py (a backup into an empty project), job.py (job reports for the office's Alerts)
tests/                 Python tests (plain asserts: uv run python tests/test_x.py)
apps/site/             public site + TV (Jaspr, static)                 apps/office/  back office (Flutter web)
apps/tv/               showcase TV (plain HTML, served by the edge node)
design/tokens/         colours, sizes, radii: the source of every copy (scripts/design_tokens.py)
design/figcraft/      FigCraft specs of the office screens, compared with the app by a test
.github/workflows/     sync.yml (scrape, export, build, deploy)          test.yml (Python, TV page, site, office tests)
```

## Quick start (development)

```bash
uv sync
for t in tests/test_*.py; do uv run python "$t"; done       # Python
uv run python scripts/sqltest.py --local                     # DB migrations + pgTAP on a local Postgres (as CI does)
uv run python scripts/sqltest.py                             # the same on the hosted project: applies pending migrations (needs `supabase login` + link)
(cd apps/site && dart test)                                  # site logic
(cd apps/office && flutter test)                             # office logic
uv run --with playwright python tests/check_tv_page.py      # showcase TV page in Chrome
```

Everything database-side goes over HTTPS, so there's no Docker and no Postgres port. The reason is in [Operations → Network](docs/OPERATIONS.md#network).
