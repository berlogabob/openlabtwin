---
id: 0060
date: 2026-12-15
status: accepted
repos: [TypstSeq]
commits: []
---

## Context

The owner writes a thesis that is handed in with IADE's own Typst template and APA 7 citations. The thesis is a Typst project in `_system/settings/typst-projects.json` with `style: "apa"` hard-coded in `main.typ`. They asked for a place to define templates and citation styles, kept apart from system files and other notes. They chose (2026-12-15) a template folder in the core app, where each extension can also ship its own. Follows 0058 (spaces and deliverables plan).

## Decision

- Each `typst-projects.json` entry is a Document, a thing handed in. It can carry optional `name`, `style`, `bibliography`, `template` and `deadline` fields, and old entries stay valid.
- Templates live in a core vault folder, `templates/<name>/`, with a `template.json`; IADE goes in `templates/iade/`. The folder sits outside the note roots, so template files are never notes. An extension pack ships its templates as `templates/<pack id>/`, installed and removed with the pack.
- New document copies a template into `projects/<slug>/` and adds a Document entry. TyLog still never writes into an existing project's files.
- The build passes `style` and `bibliography` as `sys.inputs`. A Final build names every cited key that has no bibliography entry.

## Alternatives considered

- Templates in `_system/`: hidden from the owner, and mixed with app settings.
- Templates as Typst Universe packages only: they need publishing, and local institution templates stay private.
- Templates only inside extensions: the owner wants them in the core.

## Consequences

- TypstSeq DV.1–DV.3 are built (core plus the build). DV.2's New document sheet and DV.4's document page follow.
