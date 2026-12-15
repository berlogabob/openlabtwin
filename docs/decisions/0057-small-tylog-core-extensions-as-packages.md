---
id: 0057
date: 2026-12-15
status: accepted
repos: [TypstSeq]
commits: []
---

## Context

TyLog started as a logbook and now also carries lab loans (OpenLabTwin), archive scanning, the Amadora News desk, research tools, AI helpers, boards, repo map and agent memory. OpenLabTwin, Digitisation and News desk are already off by default per vault (TypstSeq EXT.3), but a fresh vault still shows 7 Library tabs, up to 16 More entries and 7 Settings groups, and some lab parts (Loans, Out now, lab refusals) show even with OpenLabTwin off. The owner wants family members to find the app simple at first glance, with power added through extensions (Reaper, Logseq), not an Obsidian-style pile. Audit and plan: TypstSeq `docs/plans/2026-12-15-core-extensions-plan.md`.

## Decision

- Core is logbook first: Today and Journal, pages and people, links, tasks, calendar, audio notes, screenshots inbox, boards and tables (databases, kanban, whiteboard), search, graph, sync, sharing.
- Seven first-party extensions: OpenLabTwin, Digitisation, News desk, Family tree, Research, AI helpers (also transcription and screenshot OCR), Developer. Existing vaults turn on what they already use; nothing is lost.
- The index and search are core and cover every note whatever is switched on; an extension that is off hides only its menus, tabs and commands.
- Every extension is a `.tylogpack`. Built-in code stays in the app but is dormant until a pack that requires it is installed; Settings shows one Installed list. Outside logic comes only as workers (records plus an outbox, as the News desk bot does) or Typst WASM plugins, never as downloaded app code.
- A new vault asks once what it is for (Journal only by default, Family, Research, Lab, Everything) and installs that preset.
- A simple marketplace is built in this plan: a GitHub registry repo with one entry per extension, an `index.json`, and Browse and detail screens in the app.

## Alternatives considered

- Audio, Screenshots, and Boards and tables as extensions (first draft): the owner kept them in core ("all things that connect to tables"); their AI parts stay with AI helpers.
- Core only with no first-run question, or everything on: rejected for the purpose picker.
- Keep separate "Built in" switches next to packs: rejected for one Installed list.
- Marketplace after the split: rejected; moving features out needs a one-tap way back.

## Consequences

- TypstSeq tasks CX.1–CX.9 in `docs/plans/activity-plan.md`; a surface-budget test stops core from growing back.
- The extension developer guide gains tiers (data pack, pack + built-in, pack + worker), new manifest fields and a worker contract.
