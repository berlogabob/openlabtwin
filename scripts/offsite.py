"""A copy of the nightly backup that leaves the lab computer, encrypted. Runs on the owner's Mac, which fetches it over
Tailscale: the lab computer can't reach, change or delete the copies, and nothing goes to a third party (decision 0066).

Usage: uv run python scripts/offsite.py            fetch the newest backup, check it, encrypt it (launchd runs this every day)
       uv run python scripts/offsite.py check      open the newest copy again and count its rows
       uv run python scripts/offsite.py open DIR   unpack the newest copy into DIR, for scripts/restore.py
       uv run python scripts/offsite.py install    make the key if there is none, and run every day at 12:30

Files: ~/openlabtwin-offsite/YYYY-MM-DD.tar.age (the newest 30 days and the first of each month) and photos.tar.age.
The key is in the Mac's keychain ("openlabtwin offsite backup"). OLT_NODE and OLT_NODE_KEY change where it fetches from.
"""
import io
import json
import os
import re
import subprocess
import sys
import tarfile
from datetime import date
from pathlib import Path

import pyrage

from backup import TABLES

DEST = Path.home() / "openlabtwin-offsite"
NODE, NODE_KEY = os.environ.get("OLT_NODE", "TechLAB@techlab-01"), os.environ.get("OLT_NODE_KEY", str(Path.home() / ".ssh/techlab"))
SERVICE = "openlabtwin offsite backup"
KEEP = 30
FILLED = ("places", "items", "people", "movements", "audit_log")  # a backup without these is a broken one
DAY = re.compile(r"\d{4}-\d{2}-\d{2}")


def node(command):
    r = subprocess.run(["ssh", "-i", NODE_KEY, "-o", "BatchMode=yes", "-o", "ConnectTimeout=20", NODE, command], capture_output=True)
    if r.returncode:
        raise RuntimeError(f"lab computer: {r.stderr.decode(errors='replace').strip()[-300:] or r.returncode}")
    return r.stdout


def identity():
    r = subprocess.run(["security", "find-generic-password", "-s", SERVICE, "-w"], capture_output=True, text=True)
    if r.returncode:
        sys.exit("No key in the keychain. Run: uv run python scripts/offsite.py install")
    return pyrage.x25519.Identity.from_str(r.stdout.strip())


def rows_in(tar_bytes):
    """Rows per table of a packed backup; raises when a table is missing, unreadable, or empty where it can't be."""
    counts = {}
    with tarfile.open(fileobj=io.BytesIO(tar_bytes)) as tar:
        files = {Path(m.name).stem: m for m in tar.getmembers() if m.name.endswith(".json")}
        for t in TABLES:
            if t not in files:
                raise ValueError(f"the backup has no {t}")
            counts[t] = len(json.load(tar.extractfile(files[t])))
    if empty := [t for t in FILLED if not counts[t]]:
        raise ValueError(f"the backup is empty: {', '.join(empty)}")
    return counts


def to_delete(days, keep=KEEP):
    """All but the newest [keep] days and the first copy of each month."""
    days = sorted(days)
    first = {}
    for d in days:
        first.setdefault(d[:7], d)
    return [d for d in days[:-keep] if d not in first.values()]


def write(path, data, recipient):
    tmp = path.with_suffix(".part")
    tmp.write_bytes(pyrage.encrypt(data, [recipient]))
    tmp.replace(path)


def newest():
    days = sorted(p for p in DEST.glob("*.tar.age") if DAY.fullmatch(p.name[:-8]))
    if not days:
        sys.exit(f"No copy in {DEST} yet.")
    return days[-1]


def fetch():
    me = identity()
    DEST.mkdir(mode=0o700, exist_ok=True)
    folder = "openlabtwin-backups"
    days = [d for d in node(f"ls {folder}").decode().split() if DAY.fullmatch(d)]
    if not days or (date.today() - date.fromisoformat(max(days))).days > 2:
        raise RuntimeError(f"the newest backup on the lab computer is {max(days, default='missing')}")
    day = max(days)
    target = DEST / f"{day}.tar.age"
    if not target.exists():
        data = node(f"tar -C {folder} -cf - {day}")
        counts = rows_in(data)
        write(target, data, me.to_public())
        if rows_in(pyrage.decrypt(target.read_bytes(), [me])) != counts:
            raise RuntimeError("the copy does not open again")
        print(f"{day}: {sum(counts.values())} rows")
    # photos never change once taken: pack them again only when their list moved
    listing = node(f"cd {folder} && [ ! -d photos ] || find photos -type f | sort").decode()
    known = DEST / "photos.txt"
    if listing and (not known.exists() or known.read_text() != listing):
        write(DEST / "photos.tar.age", node(f"tar -C {folder} -cf - photos"), me.to_public())
        known.write_text(listing)
        print(f"photos: {len(listing.splitlines())}")
    for d in to_delete([p.name[:-8] for p in DEST.glob("*.tar.age") if DAY.fullmatch(p.name[:-8])]):
        (DEST / f"{d}.tar.age").unlink()


def report(error=None):
    """The lab computer holds the database key, so it passes the word on to the office."""
    why = re.sub(r"[^\w .,:()-]", " ", str(error))[:300] if error else ""
    try:
        node("cd openlabtwin && set -a && . ./.env && set +a && ~/.local/bin/uv run python scripts/job.py offsite" + (f" '{why}'" if error else ""))
    except Exception as e:  # noqa: BLE001 - the office notices the silence by itself
        print(f"not reported: {e}", file=sys.stderr)


def install():
    if subprocess.run(["security", "find-generic-password", "-s", SERVICE], capture_output=True).returncode:
        secret = str(pyrage.x25519.Identity.generate())
        subprocess.run(["security", "-i"], input=f'add-generic-password -a openlabtwin -s "{SERVICE}" -w {secret}\n', text=True, check=True,
                       capture_output=True)
        print("New key in the keychain.")
    here, name = Path(__file__).resolve().parent.parent, "org.openlabtwin.offsite"
    uv = subprocess.run(["which", "uv"], capture_output=True, text=True, check=True).stdout.strip()
    plist = Path.home() / f"Library/LaunchAgents/{name}.plist"
    import plistlib
    plist.parent.mkdir(exist_ok=True)
    plist.write_bytes(plistlib.dumps({
        "Label": name, "ProgramArguments": [uv, "run", "--directory", str(here), "python", "scripts/offsite.py"],
        "StartCalendarInterval": {"Hour": 12, "Minute": 30},  # a Mac asleep then runs it when it wakes
        "StandardOutPath": str(Path.home() / "Library/Logs/openlabtwin-offsite.log"),
        "StandardErrorPath": str(Path.home() / "Library/Logs/openlabtwin-offsite.log")}))
    subprocess.run(["launchctl", "bootout", f"gui/{os.getuid()}/{name}"], capture_output=True)
    subprocess.run(["launchctl", "bootstrap", f"gui/{os.getuid()}", str(plist)], check=True)
    print("Runs every day at 12:30.")


def main():
    what = sys.argv[1] if len(sys.argv) > 1 else "fetch"
    if what == "install":
        install()
    elif what == "check":
        copy = newest()
        counts = rows_in(pyrage.decrypt(copy.read_bytes(), [identity()]))
        print(f"{copy.name} opens: " + ", ".join(f"{t} {n}" for t, n in counts.items()))
    elif what == "open":
        with tarfile.open(fileobj=io.BytesIO(pyrage.decrypt(newest().read_bytes(), [identity()]))) as tar:
            tar.extractall(sys.argv[2], filter="data")
        print(f"unpacked {newest().name[:-8]} into {sys.argv[2]}: private data, delete it afterwards")
    elif what == "fetch":
        try:
            fetch()
        except Exception as e:
            report(e)
            raise
        report()
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
