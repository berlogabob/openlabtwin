"""The off-site copy, with made-up rows: pack, encrypt, open, refuse a broken one. Run: uv run python tests/test_offsite.py"""
import io
import json
import sys
import tarfile
import tempfile
from datetime import date, timedelta
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "scripts"))
import pyrage  # noqa: E402

import offsite  # noqa: E402
from backup import TABLES  # noqa: E402


def packed(rows):
    out = io.BytesIO()
    with tarfile.open(fileobj=out, mode="w") as tar:
        for t, r in rows.items():
            data = json.dumps(r).encode()
            info = tarfile.TarInfo(f"2026-12-31/{t}.json")
            info.size = len(data)
            tar.addfile(info, io.BytesIO(data))
    return out.getvalue()


def refuses(data, word):
    try:
        offsite.rows_in(data)
    except ValueError as e:
        assert word in str(e), e
    else:
        raise AssertionError(f"accepted a backup: {word}")


rows = {t: [{"id": 1}] for t in TABLES}
refuses(packed({t: r for t, r in rows.items() if t != "movements"}), "no movements")
refuses(packed(rows | {"people": []}), "empty: people")
assert offsite.rows_in(packed(rows | {"ideas": []}))["ideas"] == 0, "an empty idea bank is fine"

days = [(date(2026, 9, 10) + timedelta(d)).isoformat() for d in range(60)]
gone = offsite.to_delete(days)
assert set(days) - set(gone) == {"2026-09-10", "2026-10-01", *days[-30:]}, "30 days and the first of each month"
assert offsite.to_delete(days[:5]) == []

me = pyrage.x25519.Identity.generate()
today = date.today().isoformat()
asked = []


def node(command):
    asked.append(command)
    if command.startswith("ls"):
        return f"photos\n2026-01-01\n{today}\nold-project\n".encode()
    if "find photos" in command:
        return b"photos/items/1/a.jpg\n"
    return b"pictures" if command.endswith("photos") else packed(rows)


with tempfile.TemporaryDirectory() as tmp:
    offsite.DEST, offsite.identity, offsite.node = Path(tmp) / "copies", lambda: me, node
    offsite.fetch()
    copy = offsite.DEST / f"{today}.tar.age"
    assert b"movements" not in copy.read_bytes(), "encrypted"
    assert offsite.rows_in(pyrage.decrypt(copy.read_bytes(), [me]))["movements"] == 1
    assert pyrage.decrypt((offsite.DEST / "photos.tar.age").read_bytes(), [me]) == b"pictures"
    asked.clear()
    offsite.fetch()
    assert not any("tar" in c for c in asked), "a second run on the same day fetches nothing again"
    offsite.node = lambda c: b"2026-01-01\n"
    try:
        offsite.fetch()
    except RuntimeError as e:
        assert "2026-01-01" in str(e)
    else:
        raise AssertionError("an old backup must be reported")
print("ok")
