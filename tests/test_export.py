"""Run: uv run python tests/test_export.py"""
import json
import os
import sys
import tempfile
from datetime import date
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent.parent / "scripts"))
import export  # noqa: E402

places = [{"id": 1, "name": "Tech Lab", "iade_name": "Lab. e Estudo de Jogos - Tech Lab (Oriente)", "public": True},
          {"id": 2, "name": "Long-term storage", "iade_name": None, "public": False}]
orgs = [{"id": 7, "name": "RobotClub"}]
lesson = {"date": "2026-09-21", "start_time": "09:00:00", "end_time": "11:00:00", "course": "Game Frameworks",
          "groups": ["G1"], "teachers": ["T"], "type": "P", "rooms": ["Sala 1"], "programmes": ["P"],
          "degrees": ["Bachelor"]}
club = {"id": 1, "title": "Club meeting", "layer": "booking", "kind": "club", "place_ids": [1, 2],
        "location_text": None, "starts_at": "2026-10-20T16:00:00+00:00", "ends_at": "2026-10-20T18:00:00+00:00",
        "rrule": "FREQ=WEEKLY;COUNT=3", "exdates": ["2026-10-27"], "status": "approved",
        "requester_display": "Prof. Cláudia", "owner_staff_id": 4, "organization_id": 7, "public_note": "Bring laptops"}
fair = {"id": 2, "title": "Open day", "layer": "event", "kind": "external", "place_ids": [],
        "location_text": "Aula Magna", "starts_at": "2026-09-25T09:00:00+00:00", "ends_at": "2026-09-25T12:00:00+00:00",
        "rrule": None, "exdates": [], "status": "approved", "requester_display": None, "organization_id": None,
        "public_note": None}
pending = club | {"id": 3, "title": "Secret", "status": "requested", "rrule": None}
take_home = fair | {"id": 5, "title": "Take-home kit", "kind": "equipment", "location_text": None}
lab_work = fair | {"id": 6, "title": "Lab work", "kind": "equipment", "place_ids": [1], "location_text": None}
kits = export.build([], [take_home, lab_work], places, orgs, date(2026, 9, 23))
assert [r["course"] for r in kits] == ["Lab work"], "a kit with no room stays private; lab work shows as a booking of the lab"

out = export.build([lesson, lesson | {"date": "2026-09-20"}], [club, fair, pending], places, orgs, date(2026, 9, 23),
                   [{"id": 4, "name": "Andrey Dyakov"}])

assert all(set(r) == export.KEYS for r in out), out
assert not any(r["course"] == "Secret" for r in out), "unapproved activity was exported"
assert [r["date"] for r in out if r["layer"] == "lesson"] == ["2026-09-21"], "keep from this Monday, drop Sunday before"
assert out[0]["start"] == "09:00" and out[0]["note"] == ""

clubs = [r for r in out if r["course"] == "Club meeting"]
assert [r["date"] for r in clubs] == ["2026-10-20", "2026-11-03"], "weekly repeat minus the exdate"
assert all(r["start"] == "17:00" and r["end"] == "19:00" for r in clubs), "wall-clock time kept across DST (25 Oct)"
c = clubs[0]
assert c["rooms"] == ["Lab. e Estudo de Jogos - Tech Lab (Oriente)"], "public places only, by their IADE name"
assert c["teachers"] == ["Prof. Cláudia", "Andrey Dyakov"], "requester and staff in charge"
assert c["groups"] == ["RobotClub"] and c["type"] == "Club"
assert c["layer"] == "booking" and c["note"] == "Bring laptops" and c["programmes"] == [] and c["degrees"] == []

f = next(r for r in out if r["course"] == "Open day")
assert f["rooms"] == ["Aula Magna"] and f["layer"] == "event" and f["teachers"] == [] and f["groups"] == []
assert f["start"] == "10:00" and f["note"] == ""

try:
    export.assert_whitelist([out[0] | {"email": "x@example.com"}])
except AssertionError:
    pass
else:
    raise SystemExit("allowlist let an extra key through")

text = export.render(out)
assert text.startswith("[\n{") and text.endswith("}\n]\n") and json.loads(text) == out

# lab.ics: only the lab room's occurrences, CRLF, with the public fields
ics = export.render_ics(export.lab_items(out, {"Lab. e Estudo de Jogos - Tech Lab (Oriente)"}), export.ICS_STAMP)
assert ics.count("BEGIN:VEVENT") == 2 and "SUMMARY:Club meeting" in ics, ics
assert "Game Frameworks" not in ics and "Open day" not in ics, "only lab-room records"
assert ics.startswith("BEGIN:VCALENDAR\r\n") and "\n" not in ics.replace("\r\n", "")
# the paper archive's totals: off by default, totals only
items = [{"id": 1, "name": "Camera"}, {"id": 2, "name": "Tripod"}, {"id": 3, "name": "Rare thing"}]
line = {"item_id": 1, "qty": 2.0, "out_on": "2023-03-01", "person_id": 9, "item_text": "cam, for student 0000"}
lines = ([line] * 6 + [line | {"item_id": 2, "out_on": "2024-05-02"}] * 5 + [line | {"item_id": 3}] * 4
         + [line | {"item_id": None, "qty": 1.0, "out_on": None}])
totals = export.archive_totals(lines, items)
assert totals == {"loans": 16, "units": 31, "first_year": 2023, "last_year": 2024,
                  "items": [{"name": "Camera", "loans": 6}, {"name": "Tripod", "loans": 5}],
                  "years": [{"year": 2023, "loans": 10}, {"year": 2024, "loans": 5}]}, totals
assert "student" not in json.dumps(totals) and "Rare" not in json.dumps(totals)
many = [{"id": n, "name": f"Item {n:02}"} for n in range(25)]
assert len(export.archive_totals([line | {"item_id": n} for n in range(25)] * 5, many)["items"]) == 20
for bad in (totals | {"people": 1}, totals | {"items": [{"name": "Camera", "loans": 6, "person_id": 9}]},
            totals | {"items": [{"name": "Rare thing", "loans": 4}]}):
    try:
        export.assert_archive(bad)
    except AssertionError:
        pass
    else:
        raise SystemExit(f"archive assertion let {bad} through")

asked = []


def fake_select(db, table, params):
    asked.append((table, params["select"]))
    return {"archive_lines": lines, "items": items}[table]


export.select = fake_select
with tempfile.TemporaryDirectory() as tmp:
    out_dir = Path(tmp)
    (out_dir / "data").mkdir()
    path = out_dir / "data/archive.json"
    for switch in (None, "", "0", "true"):
        os.environ.pop("PUBLIC_ARCHIVE_TOTALS", None)
        if switch is not None:
            os.environ["PUBLIC_ARCHIVE_TOTALS"] = switch
        path.write_text("old")
        export.write_archive(None, out_dir)
        assert not path.exists() and not asked, f"switch {switch!r} must remove the file and read nothing"
    export.write_archive(None, out_dir)
    assert not path.exists(), "off and no file: nothing to do"
    os.environ["PUBLIC_ARCHIVE_TOTALS"] = "1"
    export.write_archive(None, out_dir)
    assert json.loads(path.read_text()) == totals
    assert asked == [("archive_lines", "item_id,qty,out_on"), ("items", "id,name")], asked
    lines = []
    export.write_archive(None, out_dir)
    assert not path.exists(), "no checked loans: no file"
print("ok")
