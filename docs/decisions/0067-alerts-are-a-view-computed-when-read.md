---
id: 0067
date: 2026-12-31
status: accepted
repos: [openlabtwin]
commits: []
---

## Context

The office showed the state of the TV and the wall on their own screens, and a failed job only as a line in a log file. The owner wants notifications, also on a phone. A dead lab computer can't report its own death.

## Decision

One view, `alerts`, says what is wrong now: `key`, `area`, `level`, `title`, `detail`, `since`, `n`. It is computed when it is read, from the heartbeats and rows that exist already plus `job_status`, where the lab computer's jobs report. Readers (the office, the phone app) keep for themselves what they have shown, by `key` and `since`. It carries no names, emails or booking titles: a notification shows on a lock screen.

## Alternatives considered

- A table of alerts written by a watcher. Rejected: the watcher would run on the computer it watches, and alerts would have to be closed again.
- Push from the database (pg_cron and pg_net to a push service). Rejected for now: a third party, a secret in the database, and nothing here needs an answer within seconds.
- Email. Rejected: there is no mail channel, and a provider would be another third party.

## Consequences

A fault is seen when somebody looks, or within the phone app's interval (15 minutes). A new source of faults is a new branch in the view, by migration.
