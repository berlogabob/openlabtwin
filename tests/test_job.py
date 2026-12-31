"""uv run python tests/test_job.py"""
import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "scripts"))
import job  # noqa: E402

os.environ |= {"SUPABASE_URL": "http://fake.local", "SUPABASE_SERVICE_KEY": "fake"}
sent = []


def send(db, method, table, params, body, headers):
    sent.append((method, params, body))


job.report("backup", send=send)
[(method, params, [row])] = sent
assert method == "POST" and params == {"on_conflict": "job"} and row["ok_at"] and row["error"] is None and row["error_at"] is None

sent.clear()
job.report("backup", "x" * 900, send=send)
(_, _, [row]), (method, params, body) = sent
assert len(row["error"]) == 500 and "ok_at" not in row, "a failure keeps the last good run"
assert method == "PATCH" and params["error_at"] == "is.null" and body.keys() == {"error_at"}, "and the moment it began"


def broken(*a):
    raise OSError("no network")


job.report("backup", send=broken)  # must not raise

seen = []
job.report = lambda name, error=None: seen.append((name, error))
with job.job("scrape"):
    pass
for bad in (SystemExit("12 lessons, refused"), ValueError("bad page")):
    try:
        with job.job("scrape"):
            raise bad
        raise AssertionError("the job's own failure must go on")
    except (SystemExit, ValueError):
        pass
assert seen == [("scrape", None), ("scrape", "12 lessons, refused"), ("scrape", "ValueError: bad page")], seen
assert set(job.LATE_AFTER) >= {"publish", "scrape", "backup", "offsite"}
print("ok")
