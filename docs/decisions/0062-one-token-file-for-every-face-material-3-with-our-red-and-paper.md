---
id: 0062
date: 2026-12-25
status: accepted
repos: [openlabtwin, videowall]
commits: []
---

## Context

The office took its colours from a Material seed plus `Colors.orange`, `Colors.green` and others written in six screens. The site, the TV page and the wall server's page each had their own copy of a second palette. The same state had a different colour in each place, dark mode existed on the site only, and the green of events had too little contrast for text (2.7:1). The owner asked for Material Design 3 with every token in one place and FigCraft in step with the app.

## Decision

- `design/tokens/tokens.json` is the only place where a colour, type size, spacing, radius or elevation is edited. `scripts/design_tokens.py` writes the copies: `apps/office/lib/tokens.g.dart` and the token block in the site's `style.css` and the TV's `index.html`. The videowall page can take the same block.
- Names follow Material 3 (`--md-sys-color-primary`, `ColorScheme.primary`). Colours that Material has no role for (lesson, booking, event, success, warning) are made from their own seeds with the same four roles each (`--md-extended-color-booking`, `LabColors`).
- The palette is computed from seeds (`apps/office/tool/palette.dart`). It is not Material's default scheme: from a red seed that one gives pink surfaces and a brown primary. The brand red keeps its strength and the surfaces stay the site's warm paper.
- The office follows the device's dark mode, like the site. The TV page stays light.
- Tests hold it: the copies are current, text has a contrast of at least 4.5:1, and no screen writes a colour, text size or radius by hand.

## Alternatives considered

- Material's own `ColorScheme.fromSeed`: rejected after seeing it on the public pages (pink page, brown buttons).
- Style Dictionary or Material Theme Builder exports: rejected, a build tool with Node for one JSON file and three outputs.
- `@material/web` components on the site: rejected, the project is in maintenance mode and the site is static HTML with its own small CSS.

## Consequences

- Primary and error are both red. An error or a destructive action therefore needs an icon or words, never colour alone.
- The Semana 8 poster colours on the TV and black or white behind pictures stay literal.
- FigCraft frames are built from the same JSON with the builder in anthorum/anthorum (`FIGCRAFT_PROJECT`).
