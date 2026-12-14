"""Import tylog-form-ocr results (IADE Tech Lab request forms) into the paper loan archive for staff review.

tylog-form-ocr reads each photo of a filled request form with the Studio vision model and writes a dataset folder
(rows.jsonl, manifest.json). This script turns each form row into an archive_sheets row with status 'extracted', so it
appears in the office Archive screen beside its photo, exactly like a sheet read by archive_ocr.py. Nothing becomes a
loan until staff approve it there.

Skipped: non-form photos, rows that failed, and photos marked duplicate_of another (listed in the canonical sheet's
transcription instead). A photo already in archive_sheets (same SHA-256) is never imported twice.

Usage: uv run python scripts/import_form_ocr.py DATASET PHOTOS [--batch NAME] [--dry-run]
  DATASET  a form-ocr output folder (rows.jsonl, manifest.json)
  PHOTOS   the folder of original photos it read (the row's source_photo names)
  --batch  prefix for file_name (default: the PHOTOS folder name), e.g. batch01/GOPR1912.JPG
  --dry-run  print what would be imported and write nothing (no database settings needed)
Settings (.env): SUPABASE_URL, SUPABASE_SERVICE_KEY. Run it where the photos are: they stay on lab machines, and only the
downscaled private copy goes to the Supabase Storage bucket 'archive', as with archive_ocr.py.
"""
import hashlib
import json
import re
import sys
from datetime import datetime, timezone
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from archive_ocr import iso_day, prepare, upload  # noqa: E402

# IADE Tech Lab request form (tylog-form-ocr templates/iade-techlab) -> archive fields
DATE, NAME, NUMBER, PROJECT, SCOPE = "DATA", "NOME", "N.º ESTUDANTE", "DESCRIÇÃO DO PROJETO", "ÂMBITO"
REQUEST, OUT, BACK, OBS = "PEDIDO/REQUERIMENTO", "DATA LEVANTAMENTO", "DATA ENTREGA", "OBSERVAÇÕES"


def value(row, name):
    v = (row.get("fields", {}).get(name) or {}).get("value")
    return v.strip() if isinstance(v, str) and v.strip() and v.strip().lower() not in ("null", "none", "-") else None


def confidence(row, name):
    c = (row.get("fields", {}).get(name) or {}).get("confidence")
    return c if isinstance(c, (int, float)) else None


def day_in(text):
    """The first day/month/year in a field such as '13:54 - 10/03/2026' or '18/05/2026 17:10', as YYYY-MM-DD."""
    m = re.search(r"(?<!\d)\d{1,2}(?:\s*([/.])\s*\d{1,2}\s*\1\s*|-\d{1,2}-)\d{2,4}(?!\d)", text or "")
    return iso_day(re.sub(r"\s", "", m.group(0))) if m else None


def request_lines(text):
    """'2 Breadboards (PF171), 20 jumpers' -> [{'text': 'Breadboards (PF171)', 'qty': 2}, ...]; one line per comma or row."""
    lines = []
    for part in re.split(r"[,\n]| e (?=\d)", text or ""):
        part = part.strip(" .;")
        if not part:
            continue
        m = re.match(r"(\d{1,3})\s*(?:x\s*)?(\D.*)", part)
        lines.append({"text": m.group(2).strip(), "qty": int(m.group(1))} if m and int(m.group(1)) > 0 else {"text": part, "qty": 1})
    return lines


def extracted(row):
    """The archive_ocr field shape the office Archive screen reads."""
    notes = [f"{label}: {v}" for label, v in (("Âmbito", value(row, SCOPE)), ("Observações", value(row, OBS))) if v]
    event = (row.get("annotations") or {}).get("event")
    if event:
        notes.append(f"Event: {event['name']}" + (f" ({event['date']})" if event.get("date") else ""))
    notes += [f"Note: {n['text']}" for n in row.get("extra_notes") or [] if isinstance(n, dict) and n.get("text")]
    dates = [c for c in (confidence(row, OUT), confidence(row, BACK)) if c is not None]
    conf = {"name": confidence(row, NAME), "dates": min(dates) if dates else None, "lines": confidence(row, REQUEST)}
    return {"out_on": day_in(value(row, OUT)) or day_in(value(row, DATE)), "back_on": day_in(value(row, BACK)),
            "name": value(row, NAME), "student_number": value(row, NUMBER), "course": value(row, PROJECT),
            "lines": request_lines(value(row, REQUEST)), "notes": "\n".join(notes) or None,
            "confidence": {k: v for k, v in conf.items() if v is not None}}


def raw_text(row, duplicates):
    """The transcription panel: every field as read, then the other photos of the same form."""
    out = [f"{name}: {(item or {}).get('value')}" for name, item in row.get("fields", {}).items()]
    if duplicates:
        out.append("Same form also photographed in: " + ", ".join(duplicates))
    return "\n".join(out)


def plan(rows):
    """(rows to import, {canonical id: [duplicate ids]}, skipped counts)."""
    duplicates, skipped, keep = {}, {"not_form": 0, "error": 0, "duplicate": 0}, []
    for r in rows:
        if r.get("duplicate_of"):
            duplicates.setdefault(r["duplicate_of"], []).append(r.get("id") or r["source_photo"])
            skipped["duplicate"] += 1
        elif r.get("kind") == "not_form":
            skipped["not_form"] += 1
        elif r.get("error") or not r.get("fields"):
            skipped["error"] += 1
        else:
            keep.append(r)
    return keep, duplicates, skipped


def main():
    argv = sys.argv[1:]
    batch = None
    if "--batch" in argv:
        i = argv.index("--batch")
        batch, argv = argv[i + 1], argv[:i] + argv[i + 2:]
    args = [a for a in argv if not a.startswith("--")]
    if len(args) != 2 or "--help" in argv:
        sys.exit(__doc__)
    dataset, photos = Path(args[0]), Path(args[1])
    batch = batch or photos.name
    dry = "--dry-run" in argv
    manifest = json.loads((dataset / "manifest.json").read_text(encoding="utf-8"))
    model = f"tylog-form-ocr {manifest.get('template_id')} v{manifest.get('version')} {manifest.get('reader')}"
    rows = [json.loads(line) for line in (dataset / "rows.jsonl").read_text(encoding="utf-8").splitlines() if line.strip()]
    keep, duplicates, skipped = plan(rows)
    print(f"{len(rows)} rows: {len(keep)} to import, skipped {skipped}")
    db = known = None
    if not dry:
        from db import connect, request, select
        db = connect()
        known = {r["sha256"] for r in select(db, "archive_sheets", {"select": "sha256", "order": "id"})}
    for r in keep:
        photo = photos / r["source_photo"]
        sha = hashlib.sha256(photo.read_bytes()).hexdigest()
        if sha != r["source_photo_hash"]:
            sys.exit(f"{photo}: not the photo this dataset read (hash differs)")
        fields = extracted(r)
        if dry:
            print(f"{batch}/{r['source_photo']}: out {fields['out_on']}, back {fields['back_on']}, {len(fields['lines'])} lines")
            continue
        if sha in known:
            print(f"{batch}/{r['source_photo']}: already in the archive")
            continue
        jpeg, taken = prepare(photo)
        sheet = request(db, "POST", "archive_sheets", {"select": "id"}, {
            "sha256": sha, "file_name": f"{batch}/{r['source_photo']}", "photo_at": taken, "model": model,
            "raw_text": raw_text(r, duplicates.get(r.get("id"), [])), "extracted": fields, "status": "extracted",
            "read_at": datetime.now(timezone.utc).isoformat()}, {"Prefer": "return=representation"})[0]
        upload(db, f"{sheet['id']}.jpg", jpeg)
        request(db, "PATCH", "archive_sheets", {"id": f"eq.{sheet['id']}"}, {"image_path": f"{sheet['id']}.jpg"})
        known.add(sha)
        print(f"{batch}/{r['source_photo']}: sheet {sheet['id']}")


if __name__ == "__main__":
    main()
