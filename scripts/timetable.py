"""Scrape the IADE timetable into the lessons table.

Usage: SUPABASE_URL=... SUPABASE_SERVICE_KEY=... uv run python scripts/timetable.py
"""
import hashlib
import json
import sys
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime
from pathlib import Path

from db import chunks, connect, request, select
from job import job
from timetable_parse import (BASE, TZ, all_lessons_unique, degree, find_pages, get, group_programmes, monday_of,
                             parse_page)


def lesson_hash(l):
    """Identity of a lesson across runs: the same key all_lessons_unique() merges on (groups excluded)."""
    return hashlib.sha1("|".join([l["date"], l["start"], l["end"], l["course"], *l["rooms"]]).encode()).hexdigest()


def to_rows(lessons, programmes):
    rows = []
    for l in all_lessons_unique(lessons):
        progs = sorted({programmes[g] for g in l["groups"] if g in programmes})
        rows.append({"hash": lesson_hash(l), "date": l["date"], "start_time": l["start"], "end_time": l["end"],
                     "course": l["course"], "teachers": l["teachers"], "groups": l["groups"], "rooms": l["rooms"],
                     "type": l["type"], "programmes": progs, "degrees": sorted({degree(p) for p in progs})})
    return rows


def plan_sync(existing_hashes, rows):
    """Upsert every scraped row; delete stored rows (this week onward) the source no longer lists."""
    return rows, sorted(set(existing_hashes) - {r["hash"] for r in rows})


REPAIR = ("If the source is right and the stored lessons are wrong (or a new term began): "
          "Actions > Sync and deploy > Run workflow with force ticked, or `timetable.py --force`.")


def check_scrape(n_existing, rows, known=None):
    """Refuse a scrape that looks like a different source (12:15 on 2026-10-12: no programme tree, +45% rows;
    2026-12-08: an index of other campuses, three times the rows). `known` is the set of programmes already stored."""
    if not any(r["programmes"] for r in rows):
        sys.exit("No programmes found in the index. Source format may have changed.")
    if known:
        strange = sum(1 for r in rows if r["programmes"] and not set(r["programmes"]) & known)
        if strange > len(rows) // 4:
            sys.exit(f"{strange} of {len(rows)} lessons belong to programmes that are not stored yet "
                     f"(more than 25%): this looks like another index. Nothing was written. {REPAIR}")
    if n_existing and abs(len(rows) - n_existing) > n_existing // 4:
        sys.exit(f"{len(rows)} lessons scraped vs {n_existing} stored (more than 25% apart). Nothing was written. {REPAIR}")


# Committed by both publishers; aggregates only, never teachers, groups or lesson hashes.
MEMORY = Path(__file__).resolve().parent / "timetable-good.json"


def scrape_summary(rows):
    return {"days": dict(sorted(Counter(r["date"] for r in rows).items())),
            "programmes": sorted({p for r in rows for p in r["programmes"]})}


def check_with_memory(stored, rows, monday, memory):
    try:
        check_scrape(len(stored), rows, {p for r in stored for p in r["programmes"] or []})
    except SystemExit:
        n = sum(count for day, count in memory.get("days", {}).items() if day >= monday)
        if not n:
            raise  # no comparable good scrape yet (or the old term has ended)
        check_scrape(n, rows, set(memory["programmes"]))
        print("Scrape matches the previous good summary; repairing stored lessons.")


def main():
    today = datetime.now(TZ).date()
    monday = monday_of(today).isoformat()
    index_html = get(BASE)
    pages = find_pages(index_html, today)
    print(f"Pages found: {len(pages)}")
    if not pages:
        sys.exit("No timetable pages found. Source format may have changed.")

    lessons, failed = [], 0
    with ThreadPoolExecutor(max_workers=4) as pool:  # ponytail: 4 workers keeps load on the IADE server polite
        futures = {name: pool.submit(lambda n: parse_page(get(BASE + n), BASE + n), name) for name in pages}
        for name, f in futures.items():
            try:
                lessons += [l for l in f.result() if l["date"] >= monday]
            except Exception as ex:  # one broken page must not stop the run
                failed += 1
                if failed <= 5:
                    print(f"  failed {name}: {ex!r}", file=sys.stderr)
    print(f"Pages parsed: {len(pages) - failed}\nPages failed: {failed}\nLessons found: {len(lessons)}")
    # sanity check before touching the database: never replace a good schedule with a broken one
    if len(lessons) < 10 or failed > len(pages) // 2:
        sys.exit("Too few lessons or too many failures. Source format may have changed.")

    rows = to_rows(lessons, group_programmes(index_html))
    db = connect()
    stored = select(db, "lessons", {"select": "hash,programmes", "date": f"gte.{monday}", "order": "id"})
    existing = [r["hash"] for r in stored]
    if "--force" not in sys.argv:  # after a term change, or to repair a bad scrape
        check_with_memory(stored, rows, monday, json.loads(MEMORY.read_text(encoding="utf-8")))
    upserts, deletes = plan_sync(existing, rows)
    for c in chunks(upserts):
        request(db, "POST", "lessons", {"on_conflict": "hash"}, c,
                {"Prefer": "resolution=merge-duplicates,return=minimal"})
    for c in chunks(deletes, 100):  # hashes go in the URL; 100 keeps it short
        request(db, "DELETE", "lessons", {"hash": "in.(" + ",".join(c) + ")"}, headers={"Prefer": "return=minimal"})
    if "--force" not in sys.argv:
        MEMORY.write_text(json.dumps(scrape_summary(rows), ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Upserted: {len(upserts)}\nDeleted: {len(deletes)}")


if __name__ == "__main__":
    with job("scrape"):
        main()
