"""Plan and seed storage places without changing existing places.

Usage: uv run --with pyyaml python scripts/seed_places.py [PLAN]          dry run
       uv run --with pyyaml python scripts/seed_places.py [PLAN] --sql    prints one transaction
       uv run --with pyyaml python scripts/seed_places.py [PLAN] --apply  runs it; refuses conflicts
       --offline uses the known existing places instead of querying Supabase.
The plan's format (shelves, cells, type, structural, sort) is shown at the end of docs/places.yaml.
"""
import re
import sys
from pathlib import Path

CODE = re.compile(r"^[A-Z0-9]+(-[A-Z0-9]+)*$")
TYPES = ("zone", "room", "cabinet", "door", "rack", "shelf", "cell", "box")  # the check on places.type
KNOWN_EXISTING = [
    {"code": "LAB", "name": "Tech Lab", "parent_code": None},
    {"code": "R15", "name": "Room 15", "parent_code": None},
    {"code": "B2", "name": "-2 floor", "parent_code": None},
]

try:
    from import_inventory import PLACES
except ImportError:
    PLACES = []

KNOWN_EXISTING += [{"code": code, "name": name, "parent_code": parent}
                   for code, name, tier, parent in PLACES]


def load_plan(path):
    import yaml
    with open(path, encoding="utf-8") as f:
        return yaml.safe_load(f)


def cells(shelf, cols, rows):
    """The cells of a place, as add_cells makes them: letter = column from the left, number = row from the top."""
    assert 1 <= cols <= 26 and 1 <= rows <= 30, f"{shelf['code']}: 1 to 26 columns and 1 to 30 rows of cells"
    return [{"code": f"{shelf['code']}-{chr(64 + c)}{r}", "name": f"{shelf['name']}, cell {chr(64 + c)}{r}",
             "kind": "storage", "tier": shelf["tier"], "parent": shelf["code"], "type": "cell",
             "sort": (r - 1) * cols + c}
            for r in range(1, rows + 1) for c in range(1, cols + 1)]


def extras(entry):
    return {key: entry[key] for key in ("type", "structural", "sort") if key in entry}


def expand(doc):
    out = [dict(p) for p in doc.get("places", [])]
    for cabinet in doc.get("cabinets", []):
        code, name = cabinet["code"], cabinet["name"]
        tier = cabinet.get("tier", "fast")
        out.append({"code": code, "name": name, "kind": "storage", "tier": tier, "parent": cabinet.get("parent"),
                    **extras(cabinet)})
        shelves = cabinet.get("shelves", 0)
        names = {code: name}
        for door in cabinet.get("doors", []):
            side = {"L": "left", "R": "right"}.get(door, door.lower())
            door_code = f"{code}-{door}"
            names[door_code] = f"{name}, {side} door"
            out.append({"code": door_code, "name": names[door_code], "kind": "storage", "tier": tier, "parent": code})
            for n in range(1, shelves + 1 if isinstance(shelves, int) else 1):
                out.append({"code": f"{door_code}-S{n}", "name": f"{names[door_code]}, shelf {n}",
                            "kind": "storage", "tier": tier, "parent": door_code, "type": "shelf", "sort": n})
        # named shelves: `code` is what follows the cabinet's code; L-S1 sits behind the door L, S1 in the cabinet
        for entry in [] if isinstance(shelves, int) else shelves:
            full = f"{code}-{entry['code']}"
            parent = full.rsplit("-", 1)[0]
            assert parent in names, f"{full}: no door {parent} in this cabinet"
            last = entry["code"].rsplit("-", 1)[-1]
            shelf = {"code": full, "name": entry.get("name") or f"{names[parent]}, shelf {last.removeprefix('S')}",
                     "kind": "storage", "tier": tier, "parent": parent, "type": "shelf", **extras(entry)}
            out.append(shelf)
            if "cells" in entry:
                out += cells(shelf, *entry["cells"])
    return out


def validate(plan, existing=KNOWN_EXISTING):
    codes, names = set(), set()
    known = {p["code"] for p in existing}
    for p in plan:
        assert CODE.fullmatch(p["code"]), f"invalid code: {p['code']}"
        assert p["code"] not in codes, f"duplicate code: {p['code']}"
        assert p["name"] not in names, f"duplicate name: {p['name']}"
        assert p["kind"] in {"room", "storage"}
        assert p["tier"] in {"fast", "long", None}
        assert p.get("type") in {None, *TYPES}, f"unknown type: {p.get('type')}"
        assert isinstance(p.get("structural", False), bool), f"structural is true or false: {p['code']}"
        assert p.get("sort") is None or type(p["sort"]) is int, f"sort is a whole number: {p['code']}"
        codes.add(p["code"])
        names.add(p["name"])
        if p["parent"] is not None:
            assert p["parent"] in known or p["parent"] in codes, f"unknown parent: {p['parent']}"
    return plan


def diff(plan, existing):
    by_code = {p["code"]: p for p in existing}
    by_name = {p["name"]: p for p in existing}
    to_create, already_same, conflicts = [], [], []
    for p in plan:
        old = by_code.get(p["code"])
        same_name = by_name.get(p["name"])
        parent = p["parent"]
        if old:
            if old["name"] == p["name"] and old.get("parent_code") == parent:
                already_same.append(p)
            else:
                conflicts.append((p, old))
        elif same_name and same_name["code"] != p["code"]:
            conflicts.append((p, same_name))
        else:
            to_create.append(p)
    return to_create, already_same, conflicts


def can_apply(conflicts):
    return not conflicts


def fetch_existing():
    try:
        import db
        conn = db.connect()
        rows = db.select(conn, "places", {"select": "code,name,parent:parent_id(code)", "order": "code"})
        return [{"code": p["code"], "name": p["name"],
                 "parent_code": (p.get("parent") or {}).get("code")} for p in rows]
    except Exception as exc:
        print(f"Could not fetch places ({exc}); using KNOWN_EXISTING offline fallback.", file=sys.stderr)
        return KNOWN_EXISTING


def lit(value):
    if isinstance(value, (bool, int)):
        return str(value).lower()
    return "null" if value is None else "'" + str(value).replace("'", "''") + "'"


def apply_sql(to_create):
    def insert(p):
        more = extras(p)  # only what the plan names: the rest takes the database's defaults
        return (f"insert into places (code,name,kind,tier,parent_id{''.join(',' + k for k in more)}) "
                f"select {lit(p['code'])},{lit(p['name'])},{lit(p['kind'])},{lit(p['tier'])},"
                f"(select id from places where code={lit(p['parent'])}){''.join(',' + lit(v) for v in more.values())} "
                "on conflict (code) do nothing;")
    return "\n".join(insert(p) for p in to_create)


def report(existing, proposed, conflicts):
    print(f"{'existing places':<55} proposed (new)")
    for i in range(max(len(existing), len(proposed))):
        left = f"{existing[i]['code']}  {existing[i]['name']}" if i < len(existing) else ""
        right = f"{proposed[i]['code']}  {proposed[i]['name']}" if i < len(proposed) else ""
        print(f"{left:<55} {right}")
    if conflicts:
        print("\nConflicts:")
        for new, old in conflicts:
            print(f"  {new['code']} {new['name']} conflicts with {old['code']} {old['name']}")


def main():
    args = sys.argv[1:]
    path = next((a for a in args if not a.startswith("--")), "docs/places.yaml")
    plan = validate(expand(load_plan(path)))
    existing = KNOWN_EXISTING if "--offline" in args else fetch_existing()
    create, same, conflicts = diff(plan, existing)
    report(existing, create, conflicts)
    if "--sql" in args:
        print(apply_sql(create))
    if "--apply" in args:
        if not can_apply(conflicts):
            sys.exit("Refusing to apply while conflicts exist.")
        import sqltest
        rows, err = sqltest.query(apply_sql(create))
        if err:
            sys.exit(f"Nothing written: {err}")
        print("New codes to label: " + ", ".join(p["code"] for p in create))


if __name__ == "__main__":
    main()
