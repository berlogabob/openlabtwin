---
id: 0066
date: 2026-12-31
status: accepted
repos: [openlabtwin]
commits: []
---

## Context

The free plan keeps no backups, and the nightly one (`scripts/backup.py`) lay only on the lab computer: a fire, a theft or a broken disk there would take the backup with it (OLT.23). The files hold names and emails. The owner does not want third-party services for them. Restoring was also never tried from zero: the tables number their own rows, so the REST API refuses the old ids.

## Decision

The owner's Mac fetches the newest backup folder over Tailscale once a day (`scripts/offsite.py`, run by launchd), checks that every table is there and readable, encrypts it with age (package `pyrage`) and keeps it in `~/openlabtwin-offsite`. The key is in the Mac's keychain. The copy is opened again after it is written. The office shows an alert when no copy was made for 3 days.

`scripts/restore.py` loads a backup by SQL over HTTPS with the old ids and the change log; CI saves, encrypts, opens and loads made-up rows and compares every table (`tests/restore_roundtrip.py`).

Chosen by Claude within the owner's order to build the copy; the copies stay on the owner's own machine. The owner can add a second place later.

## Alternatives considered

- The lab computer pushes its copy. Rejected: whoever controls that computer could then delete the copies too.
- Supabase Storage, GitHub or a cloud drive. Rejected: a third party, or the same one that would be lost.
- Encrypt with openssl or gpg. Rejected: another key format to handle by hand; age has one short key and its files open with the standard `age` tool.

## Consequences

The Mac is needed about every third day. The key and the copies are on the same Mac: copies may go elsewhere only once the key is kept in a password manager.
