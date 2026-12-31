"""A backup really comes back: made-up rows in a local database, saved as backup.py saves them, encrypted, opened, loaded
into a fresh database, compared row by row. Run after scripts/sqltest.py --local, with the same Postgres settings:
uv run python tests/restore_roundtrip.py"""
import json
import subprocess
import sys
import tempfile
from pathlib import Path

sys.argv = [sys.argv[0], "--local"]
sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "scripts"))
import pyrage  # noqa: E402

import restore  # noqa: E402
import sqltest  # noqa: E402
from backup import ORDER, TABLES  # noqa: E402

ROWS = """
insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000aa', 'staff@example.org');
insert into people (name, kind, email, is_staff, auth_user_id) values ('Ana Prova', 'staff', 'staff@example.org', true, '00000000-0000-0000-0000-0000000000aa');
insert into people (name, kind, email) values ('Rui "O''Exemplo" \\ Ção', 'student', 'rui@example.org');
insert into places (name, kind, tier, code) values ('Rack', 'storage', 'fast', 'RT1');
insert into places (name, kind, tier, code, parent_id) select 'Shelf', 'storage', 'fast', 'RT1-S1', id from places where code = 'RT1';
delete from places where code = 'RT1-S1';  -- a gap in the ids
insert into places (name, kind, tier, code, parent_id) select 'Shelf 2', 'storage', 'fast', 'RT1-S2', id from places where code = 'RT1';
insert into items (name, kind) values ('Câmara de teste', 'portable');
insert into assets (item_id, tag) select id, 'RT-0001' from items where name = 'Câmara de teste';
insert into activities (title, layer, kind, starts_at, ends_at, exdates) values ('Kit', 'booking', 'equipment', now(), now() + interval '1 day', '{2026-12-25}');
insert into activity_items (activity_id, item_id, qty) select a.id, i.id, 2 from activities a, items i where a.title = 'Kit' and i.name = 'Câmara de teste';
insert into movements (item_id, asset_id, qty, to_place, kind) select a.item_id, a.id, 1, p.id, 'receive' from assets a, places p where a.tag = 'RT-0001' and p.code = 'RT1-S2';
insert into movements (item_id, asset_id, qty, from_place, person_id, kind) select a.item_id, a.id, 1, p.id, pe.id, 'issue' from assets a, places p, people pe where a.tag = 'RT-0001' and p.code = 'RT1-S2' and pe.email = 'rui@example.org';
insert into archive_sheets (sha256, file_name, status, extracted) values ('rt', 'a.jpg', 'reviewed', '{"lines": ["x"]}');
insert into archive_loans (sheet_id, item_text, qty, out_on) select id, 'x', 1, '2019-03-01' from archive_sheets where sha256 = 'rt';
insert into tv_media (name, kind) values ('a.mp4', 'video');
insert into wall_slides (mode, media_names) values ('mosaic', '{a.mp4,b.mp4}');
"""


def dump(table):
    r = subprocess.run(["psql", "-X", "-q", "-A", "-t", "-d", sqltest.LOCAL, "-c",
                        f"select coalesce(jsonb_agg(to_jsonb(t) order by {ORDER.get(table, 'id')}), '[]') from {table} t"],
                       capture_output=True, text=True, check=True)
    return json.loads(r.stdout)


def run(sql):
    _, err = sqltest.query(sql)
    assert not err, err


sqltest.local_reset()
sqltest.push_migrations()
run(ROWS)
before = {t: dump(t) for t in TABLES}
assert len(before["movements"]) == 2 and before["audit_log"]
me = pyrage.x25519.Identity.generate()
with tempfile.TemporaryDirectory() as tmp:
    for t, rows in before.items():
        locked = pyrage.encrypt(json.dumps(rows, ensure_ascii=False).encode(), [me.to_public()])
        (Path(tmp) / f"{t}.json").write_bytes(pyrage.decrypt(locked, [me]))
    sqltest.local_reset()
    sqltest.push_migrations()
    restore.restore(Path(tmp))
    restore.restore(Path(tmp))  # again over itself: the same rows
after = {t: dump(t) for t in TABLES}
for p in before["people"]:
    p["auth_user_id"] = None  # staff sign in again
for t in TABLES:
    assert after[t] == before[t], f"{t} came back different"
run("insert into places (name, kind, tier) values ('New after restore', 'storage', 'fast');")  # the numbering goes on
assert dump("places")[-1]["id"] > max(p["id"] for p in before["places"])
assert len(dump("audit_log")) == len(before["audit_log"]) + 1, "and the change log writes again"
print("restore round trip ok")
