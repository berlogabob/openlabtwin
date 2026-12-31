"""Run: uv run python tests/test_twin.py"""
import json
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent.parent / "scripts"))
import twin  # noqa: E402

rows = {
    "places": [
        {"id": 1, "code": "LAB", "name": "Tech Lab", "parent_id": None, "kind": "room", "type": "room", "counted_at": None},
        {"id": 2, "code": "ARM1", "name": "Cabinet 1", "parent_id": 1, "kind": "storage", "type": "cabinet", "counted_at": None},
        {"id": 3, "code": "ARM1-A2", "name": "Cabinet 1, cell A2", "parent_id": 2, "kind": "storage", "type": "cell",
         "counted_at": "2026-12-25T10:00:00+00:00"},
        {"id": 4, "code": None, "name": "Loose box", "parent_id": 3, "kind": "storage", "type": "box", "counted_at": None},
        {"id": 5, "code": None, "name": "Nowhere", "parent_id": None, "kind": "storage", "type": None, "counted_at": None},
    ],
    "items": [{"id": 10, "name": "HDMI cable"}, {"id": 11, "name": "Camera"}],
    "stock": [
        {"item_id": 10, "place_id": 3, "qty": 2},
        {"item_id": 10, "place_id": 4, "qty": 3},   # a box without a code counts as its cell
        {"item_id": 10, "place_id": 5, "qty": 9},   # no coded place above: left out
        {"item_id": 11, "place_id": 2, "qty": 0},   # nothing there: left out
    ],
    "assets": [
        {"id": 20, "item_id": 11, "tag": "TL-0002", "condition": "ok"},
        {"id": 21, "item_id": 11, "tag": "TL-0001", "condition": "broken"},
        {"id": 22, "item_id": 11, "tag": "TL-0003", "condition": "ok"},
    ],
    "where": [
        {"asset_id": 20, "place_id": 4, "person_id": None},
        {"asset_id": 21, "place_id": None, "person_id": 77},
    ],
    "loans": [{"item_id": 11, "qty": 1}, {"item_id": 11, "qty": 2}],
    "history": [{"item_id": 11, "loans": 4, "units": 7, "last_on": "2026-12-01"}, {"item_id": 99, "loans": 1, "units": 1, "last_on": None}],
}
out = twin.build(rows, 5, "2026-12-25T12:00:00+00:00")
twin.assert_shape(out)
assert [p["code"] for p in out["places"]] == ["ARM1", "ARM1-A2", "LAB"], "only places with a code, by code"
assert out["places"][1] == {"code": "ARM1-A2", "name": "Cabinet 1, cell A2", "kind": "storage", "type": "cell",
                            "counted_at": "2026-12-25T10:00:00+00:00", "parent": "ARM1"}
assert out["stock"] == [{"place": "ARM1-A2", "item": 10, "name": "HDMI cable", "qty": 5}]
assert out["units"] == [
    {"tag": "TL-0001", "item": 11, "name": "Camera", "condition": "broken", "place": None, "on_loan": True},
    {"tag": "TL-0002", "item": 11, "name": "Camera", "condition": "ok", "place": "ARM1-A2", "on_loan": False},
    {"tag": "TL-0003", "item": 11, "name": "Camera", "condition": "ok", "place": None, "on_loan": False},
]
assert out["history"] == [{"item": 11, "name": "Camera", "loans": 4, "units": 7, "last_on": "2026-12-01"}], "ever lent, as counts"
assert out["loans"] == [{"item": 11, "name": "Camera", "qty": 3}], "totals per item"
assert "77" not in json.dumps(out) and "person" not in json.dumps(out), "no people in the file"

# a parent loop ends, and a stray key is refused
loop = {1: {"code": None, "parent_id": 2}, 2: {"code": None, "parent_id": 1}}
assert twin.nearest_code(1, loop) is None
try:
    twin.assert_shape({**out, "units": [{**out["units"][0], "person_id": 77}]})
    raise SystemExit("a person column got through")
except AssertionError:
    pass

# the change stamp: tv.py's fresh cache costs no request; a stale or missing one asks once
asked = []


def ask(db, method, table, params):
    asked.append(table)
    return [{"id": 42}]


with tempfile.TemporaryDirectory() as d:
    cache = Path(d) / "db-rows.json"
    assert twin.change_stamp(None, 1000, cache, ask=ask) == 42 and asked == ["audit_log"], "no cache: ask"
    cache.write_text(json.dumps({"stamp": 7, "at": 900, "rows": {}}))
    assert twin.change_stamp(None, 1000, cache, ask=ask) == 7 and len(asked) == 1, "fresh cache: no request"
    assert twin.change_stamp(None, 2000, cache, ask=ask) == 42 and len(asked) == 2, "stale cache: ask"
    cache.write_text(json.dumps({"stamp": None, "at": 1990, "rows": {}}))
    assert twin.change_stamp(None, 2000, cache, ask=ask) == 42 and len(asked) == 3, "tv.py could not read the stamp: ask"

print("twin ok")
