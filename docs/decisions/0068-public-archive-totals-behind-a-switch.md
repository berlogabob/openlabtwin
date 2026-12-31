---
id: 0068
date: 2026-12-31
status: accepted
repos: [openlabtwin]
commits: []
---

## Context

The digitised paper loans show what the lab lent over the years. Totals could be shown to the public (OLT.49), the lines could not: they carry people.

## Decision

`scripts/export.py` can write `data/archive.json` with totals only (loans, units, years, the 20 items lent most, items with fewer than 5 loans left out) and the site has a page `/archive/` for it. It happens only with `PUBLIC_ARCHIVE_TOTALS=1`, set both as a GitHub repository variable and in the lab computer's `.env`. It is off; turning it on is the owner's choice.

## Alternatives considered

- Always on. Rejected: publishing can't be taken back, the file stays in git history.
- A TV slide first. Left for later: it would read the same file.

## Consequences

Until the switch is on, the page says that no numbers are public yet, and nothing links to it.
