"""Load a scripts/backup.py folder into an empty project (migrations applied first), whole or not at all per table.

Usage: uv run python scripts/restore.py DIR            the hosted project of supabase/.temp/project-ref (asks for its name first)
       uv run python scripts/restore.py DIR --local    a throwaway local Postgres (see sqltest.py), to try a backup

SQL over HTTPS, as sqltest.py: ids are kept (the tables number their own rows, so the REST API refuses them), the triggers rest
while a table loads (old rows are not judged by today's rules, and the change log is loaded, not written), then every
table counts on from its highest id.
"""
import json
import sys
from pathlib import Path

import sqltest
from backup import ORDER, TABLES

BATCH = 2000
GENERATED = {"items": {"name_norm"}}  # computed by the database; inserting them is an error
UNLINKED = {"people": {"auth_user_id"}}  # auth.users are not in the backup; staff sign in again and are re-linked


def load_sql(table, rows):
    """One transaction that puts [rows] into [table]; a row that is there already is replaced."""
    rows = [{k: v for k, v in r.items() if k not in GENERATED.get(table, ())} | dict.fromkeys(UNLINKED.get(table, ())) for r in rows]
    cols = list(dict.fromkeys(k for r in rows for k in r))
    names = ", ".join(f'"{c}"' for c in cols)
    key = ORDER.get(table, "id").split(",")
    change = ", ".join(f'"{c}" = excluded."{c}"' for c in cols if c not in key)
    sql = f"alter table {table} disable trigger user;\n"
    for i in range(0, len(rows), BATCH):
        data = sqltest.lit(json.dumps(rows[i:i + BATCH], ensure_ascii=False))
        sql += (f"insert into {table} ({names}) overriding system value select {names} from jsonb_populate_recordset(null::{table}, {data}::jsonb)"
                f" on conflict ({', '.join(key)}) do {f'update set {change}' if change else 'nothing'};\n")
    if "id" in cols:
        sql += (f"select setval(s, (select max(id) from {table})) from pg_get_serial_sequence('{table}', 'id') s"
                f" where s is not null and exists (select 1 from {table});\n")
    return sql + f"alter table {table} enable trigger user;"


def restore(src):
    for t in TABLES:
        rows = json.loads((src / f"{t}.json").read_text(encoding="utf-8"))
        if rows:
            _, err = sqltest.query(load_sql(t, rows))
            if err:
                sys.exit(f"{t}: {err[:500]}")
        print(f"{t}: {len(rows)}")


def main():
    if sqltest.LOCAL:
        sqltest.local_reset()
        sqltest.push_migrations()
    else:
        ref = sqltest.project_ref()
        if input(f"This writes the backup over the project {ref}. Type its name to go on: ").strip() != ref:
            sys.exit("Nothing written.")
    restore(Path(sys.argv[1]))


if __name__ == "__main__":
    main()
