---
id: 0065
date: 2026-12-25
status: accepted
repos: [openlabtwin, videowall]
commits: []
---

## Context

[0051](0051-free-plan-only-with-a-request-budget.md) set a budget of under 2,000 REST requests a day after the org was restricted for egress. The audit of 2026-12-25 found that the budget was broken by its own intervals: the wall server alone polls 8,640 times a day and writes 2,880 heartbeats.

What the free plan limits is data sent, not requests: Supabase's usage page gives the Free plan 5 GB of uncached egress a month (read 2026-12-24; 0051 recorded 5.5 GB from the dashboard). The restriction of October came from polls that read whole tables every 2 seconds. Since 2026-12-25 a poll asks only for the newest `audit_log` id (wall server, `tv.py`, `twin.py`) and the full reads happen only when it moved, so a request is about 1 KB with its headers (an estimate from the response sizes, not a measurement on the usage page).

## Decision

Free plan only, as before. The budget is data sent: under 30 MB a day for all loops together (about 0.9 GB a month, under a fifth of the free quota). The rules that keep it:

- a loop asks for the newest `audit_log` id and reads tables only when it moved, so every table a loop reads is audited;
- writes use `return=minimal` and happen on change, or as a small heartbeat;
- a new script or loop states its requests and its megabytes a day before it ships (the table in `docs/edge-node.md`);
- the usage page is checked monthly, and the estimate is corrected from it.

The wall server keeps its 10 s poll and 30 s heartbeat: about 11,500 requests and 12 MB a day.

Decided by the project coordinator for the owner on 2026-12-25; the owner can reverse it.

## Alternatives considered

- Keep the count of 2,000 requests a day. Rejected: the wall would react to the office in 30 s instead of 10 s and the office would notice a dead wall server after about 3 minutes, to save about 8 MB a day.
- Leave 0051 as written. Rejected: a budget that the system breaks every day protects nothing.

## Consequences

The number to watch is megabytes on Supabase's usage page, not requests. A loop that reads whole tables on a timer breaks the budget again, however slow it looks. If the monthly check shows more than 1 GB, the intervals of 0051 are the fallback.
