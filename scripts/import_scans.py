"""Send reviewed scans from a TyLog Archive vault to the paper loan archive (decision 0055; TypstSeq task DS.12).

The TyLog Digitisation extension keeps each scan in the Archive vault (`assets/scans/<collection>/<id>/`: original.jpg,
page.jpg, scan.json). Staff review the fields in TyLog; this script sends every reviewed, not skipped scan of a loan-form
collection as text only: an `archive_sheets` row (no photo; photos stay off the cloud) approved with its lines through
`approve_sheet`, so they land in `archive_loans`. A sheet with the same original photo (SHA-256), such as one imported
under 0054, is updated and approved instead of duplicated. The scan is then marked `sent` in its scan.json.

Lines: the person is found by student number in `people`; an item by `match_item` when its best score is at least
MATCH (otherwise the line keeps only its written text, as in the office review).

Only the collections named with --collection are sent; without one the script lists the loan-form collections that
have reviewed scans and sends nothing. A collection that must stay off the cloud is kept there by not naming it.

Usage: uv run python scripts/import_scans.py VAULT --collection NAME [--collection NAME ...] [--dry-run]
       uv run python scripts/import_scans.py VAULT          # list the collections, send nothing
Settings (.env): SUPABASE_URL, SUPABASE_SERVICE_KEY. Run it on the PC that holds the Archive vault.
"""
import hashlib
import json
import re
import sys
from datetime import datetime, timezone
from pathlib import Path

MATCH = 0.5
ID = re.compile(r"^\d{8}-\d{6}-[0-9a-f]{4}$")


def reviewed_scans(vault):
    """(collection, folder, record) of every reviewed, not skipped scan in a loan-form collection, oldest first."""
    out = []
    root = Path(vault) / "assets" / "scans"
    if not root.is_dir():
        return out
    for collection in sorted(p for p in root.iterdir() if p.is_dir()):
        try:
            meta = json.loads((collection / "collection.json").read_text(encoding="utf-8"))
        except (OSError, ValueError):
            continue
        if meta.get("type") != "loan-form":
            continue
        for folder in sorted(p for p in collection.iterdir() if p.is_dir() and ID.match(p.name)):
            try:
                record = json.loads((folder / "scan.json").read_text(encoding="utf-8"))
            except (OSError, ValueError):
                continue
            if record.get("status") == "reviewed" and not record.get("skip") and (folder / "original.jpg").is_file():
                out.append((collection.name, folder, record))
    return out


def loans(fields, person_id, item_ids):
    """approve_sheet's p_loans for a reviewed scan; item_ids maps a line's text to an item id or None."""
    out_on, back_on = fields.get("out_on") or None, fields.get("back_on") or None
    if out_on and back_on and back_on < out_on:
        back_on = None  # the table refuses it; the reviewer's note keeps what was written
    rows = []
    for line in fields.get("lines") or []:
        text = str((line or {}).get("text") or "").strip()
        if not text:
            continue
        qty = line.get("qty")
        rows.append({"person_id": person_id, "course": fields.get("course") or None, "item_id": item_ids.get(text),
                     "item_text": text, "qty": qty if isinstance(qty, (int, float)) and not isinstance(qty, bool) and qty > 0 else 1,
                     "out_on": out_on, "back_on": back_on})
    return rows


def raw_text(record, reading):
    out = [f"{k}: {v}" for k, v in (record.get("fields") or {}).items() if k != "lines"]
    out += [f"- {line.get('qty', 1)} x {line.get('text')}" for line in (record.get("fields") or {}).get("lines") or []]
    if reading and reading.get("text"):
        out += ["", "As read:", reading["text"]]
    return "\n".join(out)


def mark_sent(vault, collection, folder, record, sheet_id):
    record.update(status="sent", sent_at=datetime.now().isoformat(), sheet_id=sheet_id)
    path = folder / "scan.json"
    temporary = path.with_suffix(".tmp")
    temporary.write_text(json.dumps(record, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    temporary.replace(path)
    note = Path(vault) / "scans" / collection / f"{folder.name}.typ"
    try:
        text = note.read_text(encoding="utf-8")
        note.write_text(re.sub(r'scan_status: "reviewed"', 'scan_status: "sent"', text, count=1), encoding="utf-8")
    except OSError:
        pass


def main():
    argv, wanted, args = sys.argv[1:], [], []
    while argv:
        a = argv.pop(0)
        if a == "--collection" and argv:
            wanted.append(argv.pop(0))
        elif not a.startswith("--"):
            args.append(a)
    if len(args) != 1 or "--help" in sys.argv:
        sys.exit(__doc__)
    vault, dry = Path(args[0]), "--dry-run" in sys.argv
    scans = reviewed_scans(vault)
    names = sorted({c for c, _, _ in scans})
    if not wanted:
        print("Nothing sent. Name the collections to send with --collection. Reviewed scans wait in:")
        for name in names:
            print(f"  {name}: {sum(c == name for c, _, _ in scans)}")
        return
    unknown = [w for w in wanted if w not in names]
    if unknown:
        sys.exit(f"No reviewed scans in: {', '.join(unknown)}. Collections with reviewed scans: {', '.join(names) or 'none'}")
    scans = [x for x in scans if x[0] in wanted]
    print(f"{len(scans)} reviewed scans to send")
    db = None
    if not dry:
        sys.path.insert(0, str(Path(__file__).parent))
        from db import connect, request, select
        db = connect()
    for collection, folder, record in scans:
        fields = record.get("fields") or {}
        sha = hashlib.sha256((folder / "original.jpg").read_bytes()).hexdigest()
        reading_path = folder / "reading.json"
        reading = json.loads(reading_path.read_text(encoding="utf-8")) if reading_path.is_file() else None
        name = f"{collection}/{folder.name}"
        if dry:
            print(f"{name}: {fields.get('name')}, {len(loans(fields, None, {}))} lines, out {fields.get('out_on')}")
            continue
        number = (fields.get("student_number") or "").strip()
        person = select(db, "people", {"select": "id", "student_number": f"eq.{number}", "order": "id"}) if number else []
        item_ids = {}
        for line in fields.get("lines") or []:
            text = str((line or {}).get("text") or "").strip()
            if text and text not in item_ids:
                best = request(db, "POST", "rpc/match_item", body={"p_text": text}) or []
                item_ids[text] = best[0]["id"] if best and best[0]["score"] >= MATCH else None
        sheet = {"file_name": record.get("source") or name, "raw_text": raw_text(record, reading),
                 "extracted": {**fields, "scan": name}, "model": (reading or {}).get("model") or "tylog scan review",
                 "read_at": (reading or {}).get("read_at") or datetime.now(timezone.utc).isoformat()}
        existing = select(db, "archive_sheets", {"select": "id", "sha256": f"eq.{sha}", "order": "id"})
        if existing:
            sheet_id = existing[0]["id"]
            request(db, "PATCH", "archive_sheets", {"id": f"eq.{sheet_id}"}, sheet)
        else:
            sheet_id = request(db, "POST", "archive_sheets", {"select": "id"}, {**sheet, "sha256": sha, "status": "extracted"},
                               {"Prefer": "return=representation"})[0]["id"]
        request(db, "POST", "rpc/approve_sheet", body={"p_sheet": sheet_id,
                                                       "p_loans": loans(fields, person[0]["id"] if person else None, item_ids)})
        mark_sent(vault, collection, folder, record, sheet_id)
        print(f"{name}: sheet {sheet_id}" + (" (updated)" if existing else ""))


if __name__ == "__main__":
    main()
