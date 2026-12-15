---
id: 0056
date: 2026-12-14
status: accepted
repos: [TypstSeq]
commits: []
---

## Context

The owner wants to share results not only as PDF but as something others open in TyLog: the family tree with relatives, boards, projects, class materials. Recipients include people who are not technical. TyLog already has data-only packs (`.tylogpack`), mounts, several vaults and P2P sync of the open vault. Family data must not end up in a public place by accident.

## Decision

A share is a record in the owner's vault (`_system/shares/<id>.json`: selection rules, field filter, living-people rule, password checkbox, deliveries, sync timing). TyLog builds a `.tylogshare` package from it (ZIP, manifest schema 2 `kind: share`) and delivers it as a file and over P2P in the first release; Nextcloud and GitHub follow. Recipients open it as a separate read-only shared space and add their own notes under `mine/`, which updates never touch. Password is a per-share checkbox for any content: paired devices get packages encrypted to their age key, others a passphrase; leaving it off is allowed with a warning for person notes. Live shares sync on Wi-Fi and charging by default. Spec: TypstSeq `docs/sharing.md`.

## Alternatives considered

- Share the whole vault (Obsidian Sync model): too coarse, exposes private notes.
- P2P only: fails when the owner's and relatives' devices are rarely online together.
- Two-way editing from the start: needs conflict handling for non-technical users; read-only plus own notes chosen instead.
- Block family content from unencrypted or public deliveries: the owner chose a warning instead.

## Consequences

- TypstSeq tasks SH.4–SH.19 in `docs/plans/activity-plan.md`.
- Serving a vault that is not open over P2P is needed both here and for the Archive vault (TypstSeq DS.9).
