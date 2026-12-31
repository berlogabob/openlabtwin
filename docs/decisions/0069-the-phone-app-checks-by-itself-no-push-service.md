---
id: 0069
date: 2026-12-31
status: accepted
repos: [openlabtwin]
commits: []
---

## Context

The lab needs notifications on a phone (a wall screen off, a backup that did not run, late kits, requests that wait) and a view simpler than the whole office. The owner asked for a small app with numbers and notifications, the rest staying on the web, and turned down third-party services the same day.

## Decision

A small Flutter app, `apps/office/lib/phone_app.dart`: a second start file of the office, so sign-in, theme and data are the same code. One screen: the rows of the view `alerts`, four numbers, and links into the web office.

The phone fetches its alerts itself: a background check every 15 minutes (Android WorkManager) reads the view `alerts` and shows a notification for a new key, a changed start or a higher count. No push service, no server of ours to reach, no key in the app but the public one. A check that fails is shown as failed, never as "nothing wrong". Alert texts carry no names, because they show on a lock screen.

## Alternatives considered

| Way | Delay | Battery | Needs |
|---|---|---|---|
| **The phone checks** (chosen) | up to 15 min in use; longer while the phone lies unused, because Android defers jobs in Doze and gives a rarely opened app fewer of them | small: about 100 short requests a day | nothing |
| ntfy on our own server | seconds | a constant connection; its author measured 0 to 1 % in 17 hours | a server the phone reaches from anywhere: the lab node is only on the lab network and Tailscale |
| Google's push (FCM) | seconds | none extra | a Google project, a key on a sender, Google in the path |

- The full office as an app: later possible from the same project, not needed for notifications.
- Comparable tools: Snipe-IT mails expected check-ins, low stock and due audits; uptime monitors notify when something goes down. We take both kinds (late kits and waiting requests; screens and lab jobs) and leave the rest on the web, so that a notification always asks for an action.

## Consequences

An urgent alert can reach the phone late; the app shows when it last checked. If that proves too slow, ntfy on a server reachable from outside is the next step, and only the way the alert arrives changes. The checks cost about 100 to 200 small requests a day per phone, well under 1 MB (decision 0065).
