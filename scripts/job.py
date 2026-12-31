"""Tells the office whether a job of the lab computer works (table job_status, read by the view `alerts`).

In Python:  with job("backup"): main()
In a shell: uv run python scripts/job.py publish            the job worked
            uv run python scripts/job.py publish "why not"  it failed
A report never breaks the job: without a connection, or before the table is there, it is dropped.
One or two requests of about 1 KB per run (decision 0065): publish 48 runs a day, scrape 8, the backup and its copy 1 each.
"""
import sys
from contextlib import contextmanager
from datetime import datetime, timezone

from db import connect, request

LATE_AFTER = {"publish": "3 hours", "scrape": "1 day", "backup": "30 hours", "offsite": "3 days"}  # the Mac travels


def report(name, error=None, send=request):
    now = datetime.now(timezone.utc).isoformat()
    row = {"job": name, "late_after": LATE_AFTER[name]}
    row |= {"error": str(error)[:500]} if error else {"ok_at": now, "error": None, "error_at": None}
    try:
        db = connect()
        send(db, "POST", "job_status", {"on_conflict": "job"}, [row], {"Prefer": "resolution=merge-duplicates,return=minimal"})
        if error:  # keep the moment it began to fail
            send(db, "PATCH", "job_status", {"job": f"eq.{name}", "error_at": "is.null"}, {"error_at": now}, {"Prefer": "return=minimal"})
    except (Exception, SystemExit) as e:  # noqa: BLE001 - see above
        print(f"job report dropped: {e}", file=sys.stderr)


@contextmanager
def job(name):
    try:
        yield
    except SystemExit as e:
        report(name, e.code if e.code else None)
        raise
    except Exception as e:
        report(name, f"{type(e).__name__}: {e}")
        raise
    report(name)


if __name__ == "__main__":
    report(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else None)
