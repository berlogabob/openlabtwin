"""Run: uv run python tests/test_import_form_ocr.py"""
import json
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent.parent / "scripts"))
import import_form_ocr as f  # noqa: E402

assert f.day_in("13:54 - 10/03/2026") == "2026-03-10" and f.day_in("18/05/2026 17:10") == "2026-05-18"
assert f.day_in("18 / 05 / 26") == "2026-05-18" and f.day_in("17:10") is None and f.day_in(None) is None
assert f.request_lines("2 Breadboards (PF171)") == [{"text": "Breadboards (PF171)", "qty": 2}]
assert f.request_lines("20 jumpers e 2 breadboards") == [{"text": "jumpers", "qty": 20}, {"text": "breadboards", "qty": 2}]
assert f.request_lines("1 Buzzer, 2 led; vermelho e Amarelo\n2 Botões, USB, Arduino.") == [
    {"text": "Buzzer", "qty": 1}, {"text": "led; vermelho e Amarelo", "qty": 2}, {"text": "Botões", "qty": 2},
    {"text": "USB", "qty": 1}, {"text": "Arduino", "qty": 1}], "a line without a number counts 1"
assert f.request_lines(None) == []


def field(v, c=0.9):
    return {"value": v, "confidence": c}


row = {"id": "batch02/a.jpg", "source_photo": "a.jpg", "kind": "form", "fields": {
    "DATA": field("10/03/2026"), "NOME": field("Ana Example", 0.8), "N.º ESTUDANTE": field("20230001"),
    "DESCRIÇÃO DO PROJETO": field("Project Factory"), "ÂMBITO": field("Curricular"),
    "PEDIDO/REQUERIMENTO": field("2 Breadboards", 0.7), "DATA LEVANTAMENTO": field("13:54 - 10/03/2026", 0.95),
    "DATA ENTREGA": field("11:00 - 11/03/2026", 0.6), "OBSERVAÇÕES": field(None, 0.5)},
    "annotations": {"event": {"name": "Games for Good", "date": None}}, "extra_notes": [{"text": "PF171"}]}
e = f.extracted(row)
assert e["out_on"] == "2026-03-10" and e["back_on"] == "2026-03-11" and e["name"] == "Ana Example"
assert e["student_number"] == "20230001" and e["course"] == "Project Factory"
assert e["lines"] == [{"text": "Breadboards", "qty": 2}]
assert e["notes"] == "Âmbito: Curricular\nEvent: Games for Good\nNote: PF171", e["notes"]
assert e["confidence"] == {"name": 0.8, "dates": 0.6, "lines": 0.7}
no_out = dict(row, fields=dict(row["fields"], **{"DATA LEVANTAMENTO": field("")}))
assert f.extracted(no_out)["out_on"] == "2026-03-10", "the form's date when the pick-up date is missing"

dup = {"id": "batch02/b.jpg", "source_photo": "b.jpg", "kind": "form", "duplicate_of": "batch02/a.jpg", "fields": row["fields"]}
other = {"id": "batch02/c.jpg", "source_photo": "c.jpg", "kind": "not_form", "fields": {}}
failed = {"source_photo": "d.jpg", "fields": {}, "error": "alignment"}
keep, duplicates, skipped = f.plan([row, dup, other, failed])
assert keep == [row] and duplicates == {"batch02/a.jpg": ["batch02/b.jpg"]}
assert skipped == {"not_form": 1, "error": 1, "duplicate": 1}
assert f.raw_text(row, ["batch02/b.jpg"]).endswith("Same form also photographed in: batch02/b.jpg")

# a dry run reads the dataset, checks the photos and writes nothing
with tempfile.TemporaryDirectory() as tmp:
    import hashlib
    data, photos = Path(tmp) / "out", Path(tmp) / "batch02"
    data.mkdir()
    photos.mkdir()
    (photos / "a.jpg").write_bytes(b"photo")
    r = dict(row, source_photo_hash=hashlib.sha256(b"photo").hexdigest())
    (data / "manifest.json").write_text(json.dumps({"template_id": "iade-techlab", "version": 1, "reader": "studio-page"}))
    (data / "rows.jsonl").write_text(json.dumps(r) + "\n" + json.dumps(dup) + "\n")
    script = Path(__file__).parent.parent / "scripts" / "import_form_ocr.py"
    out = subprocess.run([sys.executable, str(script), str(data), str(photos), "--dry-run"], capture_output=True, text=True)
    assert out.returncode == 0, out.stderr
    assert "1 to import" in out.stdout and "batch02/a.jpg: out 2026-03-10, back 2026-03-11, 1 lines" in out.stdout, out.stdout
    (photos / "a.jpg").write_bytes(b"other")
    out = subprocess.run([sys.executable, str(script), str(data), str(photos), "--batch", "b2", "--dry-run"], capture_output=True, text=True)
    assert out.returncode != 0 and "hash differs" in out.stderr

print("ok")
