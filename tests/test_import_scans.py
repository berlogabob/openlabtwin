"""Run: uv run python tests/test_import_scans.py"""
import json
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent.parent / "scripts"))
import import_scans as s  # noqa: E402

fields = {"name": "Ana Example", "student_number": "20230001", "course": "Project Factory", "out_on": "2026-03-10",
          "back_on": "2026-03-09", "lines": [{"text": "Breadboards", "qty": 2}, {"text": " ", "qty": 1}, {"text": "USB", "qty": 0}]}
assert s.loans(fields, 7, {"Breadboards": 12}) == [
    {"person_id": 7, "course": "Project Factory", "item_id": 12, "item_text": "Breadboards", "qty": 2, "out_on": "2026-03-10", "back_on": None},
    {"person_id": 7, "course": "Project Factory", "item_id": None, "item_text": "USB", "qty": 1, "out_on": "2026-03-10", "back_on": None},
], "blank lines dropped, bad qty counts 1, a return before the loan is dropped"
assert s.loans({}, None, {}) == []

with tempfile.TemporaryDirectory() as tmp:
    vault = Path(tmp)

    def scan(collection, scan_id, kind="loan-form", **record):
        folder = vault / "assets/scans" / collection / scan_id
        folder.mkdir(parents=True)
        (folder.parent / "collection.json").write_text(json.dumps({"id": collection, "name": collection, "type": kind}))
        (folder / "original.jpg").write_bytes(scan_id.encode())
        (folder / "scan.json").write_text(json.dumps({"id": scan_id, "collection": collection, "created": "2026-12-14T19:00:00", **record}))
        return folder

    ok = scan("forms", "20261214-190000-00aa", status="reviewed", fields=fields, pc_key="keep")
    scan("forms", "20261214-190001-00bb", status="reviewed", skip="not a form")
    scan("forms", "20261214-190002-00cc", status="read")
    scan("papers", "20261214-190003-00dd", kind="paper", status="reviewed")
    found = s.reviewed_scans(vault)
    assert [f.name for _, f, _ in found] == ["20261214-190000-00aa"], found

    note = vault / "scans/forms/20261214-190000-00aa.typ"
    note.parent.mkdir(parents=True)
    note.write_text('properties: (scan_status: "reviewed",)', encoding="utf-8")
    s.mark_sent(vault, "forms", ok, found[0][2], 42)
    record = json.loads((ok / "scan.json").read_text())
    assert record["status"] == "sent" and record["sheet_id"] == 42 and record["pc_key"] == "keep"
    assert 'scan_status: "sent"' in note.read_text(encoding="utf-8")
    assert s.reviewed_scans(vault) == []

    scan("forms2", "20261214-190004-00ee", status="reviewed", fields=fields)
    scan("private", "20261214-190005-00ff", status="reviewed", fields=fields)
    run = lambda *more: subprocess.run([sys.executable, str(Path(s.__file__)), str(vault), *more], capture_output=True, text=True)  # noqa: E731
    out = run("--dry-run").stdout
    assert "Nothing sent" in out and "forms2: 1" in out and "private: 1" in out and "Ana Example" not in out, out
    out = run("--collection", "forms2", "--dry-run").stdout
    assert "1 reviewed scans to send" in out and "forms2/20261214-190004-00ee: Ana Example, 2 lines" in out and "private/" not in out, out
    bad = run("--collection", "nope", "--dry-run")
    assert bad.returncode != 0 and "No reviewed scans in: nope" in bad.stderr, bad
print("ok")
