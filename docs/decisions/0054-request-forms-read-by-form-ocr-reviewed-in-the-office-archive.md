---
id: 0054
date: 2026-12-14
status: superseded by 0055 (review and photo storage)
repos: [openlabtwin, tylog-form-ocr]
commits: []
---

## Context

The paper archive turned out to be IADE Tech Lab request forms (one form per loan), not free-form loan sheets: 113 photos on the Studio PC (`digital-arc`: batch01 = 22 GoPro, batch02 = 91 phone). tylog-form-ocr read them on 2026-11-05 (registration to the blank form, one Gemma 4 26B call per page on Unsloth Studio, about 19 s/photo), but its results stayed on the PC: no human check, and nothing reached the office Archive review that `archive_ocr.py` feeds. A spot check found clear phone photos read correctly and GoPro photos with several wrong words. The owner chose (2026-12-14) to finish with Gemma and staff review rather than fine-tune first.

## Decision

`scripts/import_form_ocr.py` turns tylog-form-ocr form rows into `archive_sheets` rows with status `extracted`, mapped to the `archive_ocr.py` field shape, so staff review them in the same Archive screen and approve them into `archive_loans`. Photos marked as duplicates are not imported; the canonical sheet lists them. Nothing becomes a loan without review. A fine-tune (Unsloth LoRA) comes only if the reviewed sheets show repeated errors, and then uses those reviewed sheets as training data.

## Alternatives considered

- Drop the photos into the node's archive inbox and let `archive_ocr.py` read them: its prompts are for free-form sheets, and it would lose the form registration, event annotations and duplicate grouping tylog-form-ocr already does.
- Fine-tune a vision model first: no labelled data yet, and the reader is already good on clear photos; review produces the labels anyway.
- A second review screen in TyLog: duplicates the office screen that already writes loans.

## Consequences

- Imports run on a machine that holds both the photos and the `.env` (the PC or the node), so photos stay on lab machines; only the downscaled private copy goes to the `archive` bucket.
- `archive_sheets.model` records `tylog-form-ocr <template> v<version> <reader>`, so the thesis can tell the two readers apart.
