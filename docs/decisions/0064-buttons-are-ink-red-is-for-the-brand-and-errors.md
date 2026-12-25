---
id: 0064
date: 2026-12-25
status: accepted
repos: [openlabtwin, videowall]
commits: []
---

## Context

[0062](0062-one-token-file-for-every-face-material-3-with-our-red-and-paper.md) made the brand red Material's primary colour. A design review found that primary (#B4271F) and error (#BA1A1A) look the same: Save, Hand out and Count this shelf read as errors, and the public forms mixed red send buttons with blue chips.

## Decision

- Material's `primary` roles are ink on paper (almost black in light mode, almost white in dark mode), made from the `paper` seed.
- The red is a role of its own, `brand`: links, today and the current time. Lessons keep their red.
- Error stays Material's red, so a red button or message means trouble. It still carries words or an icon.

## Alternatives considered

- Keep red buttons and rely on icons for errors: rejected, staff see the button before they read.
- Move the error colour towards orange: rejected, warnings are orange.

## Consequences

- To go back, change the ink tones in `apps/office/tool/palette.dart`; every screen follows.
