---
id: 0058
date: 2026-12-15
status: accepted
repos: [TypstSeq]
commits: []
---

## Context

The owner writes the thesis inside TyLog (daily capture, project notes, an IADE-templated Typst document) and asked how to work with classmates, how to share the thesis and its linked data with the supervisor and keep working, how to see a project as a graph, and how to keep extension data (the family tree's 136 people) out of the vault while search still finds it. Sharing (0056) is one-way: recipients' own notes never return. The supervisor needs a way to give feedback, and the owner asked to build the reading-mode review tools now (highlight, comment, tag or entity from a selection). Plan: Claude Doc "Thesis deliverables, group work, packages and project graphs"; TypstSeq `docs/plans/activity-plan.md`, section "Review tools and spaces".

## Decision

- Annotations (highlight, comment, tag, entity link) never go inside the annotated text. Each reader keeps one app-owned review note per target: `notes/reviews/<target>.typ` in the vault, `mine/reviews/<target>.typ` in a shared space. Anchoring is quote plus 32 characters of prefix and suffix, as paper passages already do (W3C Web Annotation text-quote selector).
- Supervisor feedback returns as a `.tylogreview` package that carries only `mine/reviews/` and installs under `notes/reviews/from-<reviewer>-<share>/`. The owner's notes and chapters never change; a newer package replaces the older one.
- Extension data lives in its own space mounted into the vault; the family tree moves to a family space with the same ids. Search keeps covering every space (0057), with filter chips.
- Group spaces sync over every transport, chosen per member: P2P and an offline file need no account; Nextcloud and GitHub also work.

## Alternatives considered

- Highlights written into the chapter files: breaks the rule that `typst compile thesis/main.typ` keeps producing the same PDF and that TyLog writes nothing into project files.
- One-way sharing only (comments in typst.app or on the PDF): feedback would not land next to the passage it is about.
- Supervisor as a two-way member of a group space: loses the owner-always-wins guarantee of shares.
- Family notes stay in the vault, hidden by filters: still vault entities; the owner chose the space.
- One transport for group work (GitHub first): some classmates have no GitHub or Nextcloud account.

## Consequences

- TypstSeq RT.1 (core annotations, review packages, CLI) first; RT.2–RT.4 bring the reading-mode bar, review layer and Send review back. DV, SPC, GW, RV and PG tasks follow.
- A recipient's `mine/` notes are not indexed yet (RT.5).
