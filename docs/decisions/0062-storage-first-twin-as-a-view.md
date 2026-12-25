---
id: 0062
date: 2026-12-25
status: accepted
repos: [openlabtwin, videowall, olt-twin]
commits: []
---

## Context

An audit on 2026-12-25 covered openlabtwin, videowall and iade-lab-schedule, and compared the system with Snipe-IT, InvenTree, Shelf.nu, leihs, Homebox and Part-DB (inventory and lending), with Azure Digital Twins, RealEstateCore and warehouse 3D bin views (twins), and with Xibo, Anthias, PiSignage, info-beamer and PiWall (signage). The access rules are sound, but the request budget of [0051](0051-free-plan-only-with-a-request-budget.md) does not hold, database tests run against the live project, the stocktake is not one transaction, and "place" and "stock at a place" have no single definition a 3D twin could read. No ready product covers shelf cells and student lending for free, and none can drive the wall of 20 Pi 3B+ screens.

## Decision

Keep the custom system and order the work as "storage first, twin as a view" (owner, 2026-12-25). One record (Supabase, only what people edit) feeds five faces:

- **Storage**, the core: places, items, tagged units, movements, loans.
- **People and time**: timetable, bookings, consultations, ideas.
- **Screens**: the TV and the video wall as one part with one set of schedule rules and two players. videowall keeps its own repository and server. Each screen is a device in a room.
- **Twin**: a Godot view ([0061](0061-the-godot-twin-is-its-own-repository-cells-are-child-nodes.md), repository olt-twin). Geometry lives in the scene; the database keeps the tree and the state and no coordinates. The join is `places.code` ([0026](0026-place-codes-are-the-link-to-the-godot-twin-smart-storage-2026-09-26.md)); a cell is one more segment (`R15-L-S3-A2`: letter = column from the left, number = row from the top). The node writes `twin.json` when something changed and serves it on the lab network only; the twin never queries Supabase. The file carries places, stock, units and loans, and no people.
- **Archive**: the digitised paper collections ([0055](0055-archive-scans-reviewed-in-tylog-photos-stay-off-the-cloud.md)) shown in the office as reviewed text; names and page pictures for signed-in staff only, pictures by a lab-network link, counts only for the twin and the public.

Practices taken from the compared systems: structural places that cannot hold stock and place types (InvenTree); reserve, approve, hand over, take back with a hand-over record, and late borrowers paused (leihs); a stocktake with found, missing and unexpected (Shelf.nu); next count date and return reminders (Snipe-IT); bin colour states and "find an item" in the 3D view (warehouse systems); dayparts, an interrupt slot, player health and hourly proof of play (Xibo, PiSignage).

The twin is named honestly: a digital shadow (data flows one way and is entered by people) at the descriptive to informative level.

## Alternatives considered

- Adopt Snipe-IT or leihs for the inventory. Rejected: two databases to keep in step for the twin, a second stack on the node, weak fit for cells; Snipe-IT has no reservations, InvenTree no lending, Shelf.nu's free plan is one user.
- Make the node's Postgres the main database and drop Supabase. Not now: the node would hold the only copy. Open again once backups leave the node and it has proved reliable.
- Replace the wall with a signage product. Rejected: info-beamer is the only technical match and is paid per screen; Xibo has no Pi player; Anthias has no sync; PiWall is unmaintained.
- Go on item by item. Rejected: the budget and test risks stay and the twin has nothing clean to read.

## Consequences

The order of work is in [ROADMAP.md](../ROADMAP.md): a safety wave (OLT.20 to 25), the storage core (OLT.30 to 34), then the faces (OLT.40 to 49). The iade-lab-schedule site is retired as written in OPERATIONS. Database changes still need the owner's Supabase login to be applied.
