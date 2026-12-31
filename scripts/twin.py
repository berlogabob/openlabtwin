"""Twin feed (edge node, after the TV job): write twin.json for the Godot twin, only when the database changed.

Usage: uv run python scripts/twin.py
Writes ~/twin-out/twin.json (TWIN_OUT); nginx serves it on the lab network as /twin/twin.json, see docs/edge-node.md.
The twin (github.com/berlogabob/olt-twin) matches a node to a place by its code and shows what the place holds.
Runs with the service key, so it selects explicit columns and never a person: a unit on loan has no place and
on_loan = true, loans (out now) and history (ever lent) are totals per item. assert_shape() checks the keys before anything is written.
"""
import json
import os
import time
from datetime import datetime, timezone
from pathlib import Path

from db import connect, request, select

OUT = Path(os.environ.get("TWIN_OUT", Path.home() / "twin-out"))
TV_OUT = Path(os.environ.get("TV_OUT", Path.home() / "tv-out"))
KEYS = {
    "places": {"code", "name", "parent", "kind", "type", "counted_at"},
    "stock": {"place", "item", "name", "qty"},
    "units": {"tag", "item", "name", "place", "condition", "on_loan"},
    "loans": {"item", "name", "qty"},
    "history": {"item", "name", "loans", "units", "last_on"},
}


def read_rows(db):
    """The rows the twin shows. on_loan is read without its person column."""
    return {
        "places": select(db, "places", {"select": "id,code,name,parent_id,kind,type,counted_at", "order": "id"}),
        "items": select(db, "items", {"select": "id,name", "order": "id"}),
        "stock": select(db, "stock", {"select": "item_id,place_id,qty", "order": "item_id,place_id"}),
        "assets": select(db, "assets", {"select": "id,item_id,tag,condition", "order": "id"}),
        "where": select(db, "asset_place", {"select": "asset_id,place_id,person_id", "order": "asset_id"}),
        "loans": select(db, "on_loan", {"select": "item_id,qty", "order": "item_id"}),
        "history": select(db, "loan_counts", {"select": "item_id,loans,units,last_on", "order": "item_id"}),
    }


def nearest_code(place_id, by_id):
    """The code of a place, or of the nearest place above it that has one (a box without a label counts as its
    shelf). None when nothing above has a code, or the parents loop."""
    seen = set()
    while place_id in by_id and place_id not in seen:
        seen.add(place_id)
        if by_id[place_id]["code"]:
            return by_id[place_id]["code"]
        place_id = by_id[place_id]["parent_id"]
    return None


def build(rows, stamp, generated_at):
    """twin.json from the rows. Places without a code are left out and what they hold goes to the coded place above."""
    by_id = {p["id"]: p for p in rows["places"]}
    names = {i["id"]: i["name"] for i in rows["items"]}
    places = [{"code": p["code"], "name": p["name"], "kind": p["kind"], "type": p["type"], "counted_at": p["counted_at"],
               "parent": nearest_code(p["parent_id"], by_id)}
              for p in rows["places"] if p["code"]]
    held = {}
    for s in rows["stock"]:
        code = nearest_code(s["place_id"], by_id)
        if code and s["item_id"] in names:
            held[code, s["item_id"]] = held.get((code, s["item_id"]), 0) + s["qty"]
    stock = [{"place": code, "item": item, "name": names[item], "qty": qty}
             for (code, item), qty in sorted(held.items()) if qty]
    where = {w["asset_id"]: w for w in rows["where"]}
    units = [{"tag": a["tag"], "item": a["item_id"], "name": names.get(a["item_id"], ""), "condition": a["condition"],
              "place": nearest_code(where.get(a["id"], {}).get("place_id"), by_id),
              "on_loan": where.get(a["id"], {}).get("person_id") is not None}
             for a in rows["assets"]]
    out = {}
    for r in rows["loans"]:
        out[r["item_id"]] = out.get(r["item_id"], 0) + r["qty"]
    loans = [{"item": item, "name": names.get(item, ""), "qty": qty} for item, qty in sorted(out.items()) if qty]
    history = [{"item": r["item_id"], "name": names[r["item_id"]], "loans": r["loans"], "units": r["units"], "last_on": r["last_on"]}
               for r in rows["history"] if r["item_id"] in names]
    return {"generated_at": generated_at, "stamp": stamp, "places": sorted(places, key=lambda p: p["code"]),
            "stock": stock, "units": sorted(units, key=lambda u: u["tag"]), "loans": loans, "history": history}


def assert_shape(twin):
    """Only the agreed keys leave the node: a new column can't slip into the file by accident."""
    assert set(twin) == {"generated_at", "stamp", *KEYS}, set(twin)
    for part, keys in KEYS.items():
        for row in twin[part]:
            assert set(row) == keys, (part, set(row))


def change_stamp(db, now, tv_cache, max_age=600, ask=request):
    """The newest audit_log id: every table the twin reads is audited. tv.py asked for it a moment ago, so its cache
    is used while fresh and the twin costs no request of its own; otherwise one tiny request."""
    try:
        cached = json.loads(tv_cache.read_text())
        if cached.get("stamp") is not None and 0 <= now - cached.get("at", 0) < max_age:
            return cached["stamp"]
    except (OSError, ValueError):
        pass
    newest = ask(db, "GET", "audit_log", {"select": "id", "order": "id.desc", "limit": "1"})
    return newest[0]["id"] if newest else 0


def main():
    db = connect()
    stamp = change_stamp(db, time.time(), TV_OUT / "db-rows.json")
    target = OUT / "twin.json"
    if target.exists() and json.loads(target.read_text()).get("stamp") == stamp:
        return  # nothing changed: no reads, the file stays
    twin = build(read_rows(db), stamp, datetime.now(timezone.utc).isoformat(timespec="seconds"))
    assert_shape(twin)
    OUT.mkdir(parents=True, exist_ok=True)
    tmp = OUT / "twin.json.tmp"
    tmp.write_text(json.dumps(twin, ensure_ascii=False), encoding="utf-8")
    tmp.replace(target)  # atomic: the twin never reads half a file
    print(f"places {len(twin['places'])}, stock {len(twin['stock'])}, units {len(twin['units'])}, loans {len(twin['loans'])}")


if __name__ == "__main__":
    main()
