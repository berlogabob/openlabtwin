"""Run: uv run --with pyyaml python tests/test_seed_places.py"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent.parent / "scripts"))
import seed_places  # noqa: E402

tiny = {"places": [], "cabinets": [{"code": "CAB", "name": "Cabinet", "parent": "R15",
        "doors": ["L", "R"], "shelves": 2}]}
expanded = seed_places.expand(tiny)
assert [(p["code"], p["name"], p["parent"]) for p in expanded] == [
    ("CAB", "Cabinet", "R15"), ("CAB-L", "Cabinet, left door", "CAB"),
    ("CAB-L-S1", "Cabinet, left door, shelf 1", "CAB-L"),
    ("CAB-L-S2", "Cabinet, left door, shelf 2", "CAB-L"),
    ("CAB-R", "Cabinet, right door", "CAB"),
    ("CAB-R-S1", "Cabinet, right door, shelf 1", "CAB-R"),
    ("CAB-R-S2", "Cabinet, right door, shelf 2", "CAB-R")]

named = {"cabinets": [{"code": "CAB", "name": "Cabinet", "parent": "R15", "type": "cabinet", "structural": True,
                       "sort": 3, "doors": ["L"], "shelves": [
                           {"code": "L-S1", "name": "Cables", "sort": 1, "cells": [2, 2]},
                           {"code": "L-S2"}, {"code": "S3", "type": "box"}]}]}
built = seed_places.validate(seed_places.expand(named))
by_code = {p["code"]: p for p in built}
assert list(by_code) == ["CAB", "CAB-L", "CAB-L-S1", "CAB-L-S1-A1", "CAB-L-S1-B1", "CAB-L-S1-A2", "CAB-L-S1-B2",
                         "CAB-L-S2", "CAB-S3"]
assert (by_code["CAB"]["type"], by_code["CAB"]["structural"], by_code["CAB"]["sort"]) == ("cabinet", True, 3)
cell = by_code["CAB-L-S1-A2"]
assert (cell["name"], cell["parent"], cell["type"], cell["sort"]) == ("Cables, cell A2", "CAB-L-S1", "cell", 3)
assert (by_code["CAB-L-S2"]["name"], by_code["CAB-L-S2"]["type"]) == ("Cabinet, left door, shelf 2", "shelf")
assert (by_code["CAB-S3"]["parent"], by_code["CAB-S3"]["type"]) == ("CAB", "box")
sql = seed_places.apply_sql(built)
assert "parent_id,type,structural,sort)" in sql and "'cabinet',true,3 " in sql
assert "(code,name,kind,tier,parent_id) select 'CAB-L'," in sql


def refused(cabinet):
    try:
        seed_places.validate(seed_places.expand({"cabinets": [{"code": "CAB", "name": "Cabinet", "parent": "R15",
                                                               **cabinet}]}))
    except AssertionError:
        return True
    return False


assert refused({"type": "drawer"}) and refused({"structural": "yes"}) and refused({"sort": "1"})
assert refused({"shelves": [{"code": "R-S1"}]}), "a shelf behind a door the cabinet does not have"
assert refused({"shelves": [{"code": "S1", "cells": [27, 1]}]}) and refused({"shelves": [{"code": "s1"}]})

plan = seed_places.validate(seed_places.expand(seed_places.load_plan(Path(__file__).parent.parent / "docs/places.yaml")))
codes, names = [p["code"] for p in plan], [p["name"] for p in plan]
assert len(codes) == len(set(codes)) and len(names) == len(set(names))
assert all(seed_places.CODE.fullmatch(code) for code in codes)
assert "ARM1-L" in codes and "SOLDA-B-R" in codes and not any("-S" in c for c in codes)
cabinet_codes = {f"ARM{i}" for i in range(1, 5)} | {f"SOLDA-{c}" for c in "AB"}
assert sum(1 for p in plan if p["code"] in cabinet_codes) == 6
assert {"LEJ", "PHC", "BOOTH", "STORE", "B2-UNMAPPED"} <= set(codes)
known = {p["code"] for p in plan} | {p["code"] for p in seed_places.KNOWN_EXISTING}
assert all(p["parent"] is None or p["parent"] in known for p in plan)
new, same, conflicts = seed_places.diff(plan, seed_places.KNOWN_EXISTING)
assert not same and not conflicts and len(new) == len(plan)

arm = next(p for p in plan if p["code"] == "ARM1")
same_existing = seed_places.KNOWN_EXISTING + [{"code": "ARM1", "name": arm["name"], "parent_code": arm["parent"]}]
assert seed_places.diff(plan, same_existing)[1] == [arm]
bad_existing = seed_places.KNOWN_EXISTING + [{"code": "ARM1", "name": "Different", "parent_code": arm["parent"]}]
bad = seed_places.diff(plan, bad_existing)
assert bad[2] and bad[2][0][0]["code"] == "ARM1"
assert not seed_places.can_apply(bad[2]), "apply path must refuse whenever diff reports conflicts"
assert seed_places.can_apply(conflicts)

sql = seed_places.apply_sql(new)
assert "on conflict (code) do nothing" in sql and "delete" not in sql.lower() and "update" not in sql.lower()
assert sql.index("'STORE'") < sql.index("'ARM1'") < sql.index("'ARM1-L'")
print("ok")
