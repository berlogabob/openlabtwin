---
id: 0055
date: 2026-12-14
status: accepted
repos: [openlabtwin, TypstSeq, tylog-form-ocr]
commits: []
---

## Context

0054 put tylog-form-ocr results into the office Archive screen for review, with a downscaled private copy of each photo in the `archive` storage bucket. The owner has reached the free-plan limits of Supabase and Firebase storage, wants new paper scanned from a phone with page detection and distortion correction, and wants digitisation as an optional TyLog extension (scan + collections) that not every user needs. The office page cannot reach lab machines directly (HTTPS page, plain-http LAN). TyLog P2P sync (released 0.38.2) moves files between the owner's devices without a cloud.

## Decision

Scans and their review move to the TyLog Digitisation extension (TypstSeq plan `docs/plans/2026-12-14-digitisation-extension-plan.md`): photos live in a separate TyLog Archive vault synced by P2P between the phone and the Studio PC; tylog-form-ocr reads them there with Gemma; staff check and correct the fields in TyLog. Only reviewed text rows reach openlabtwin (`archive_sheets` reviewed + `archive_loans`), sent from the PC; no photo goes to the `archive` bucket. The 113 existing photos are imported into the Archive vault and reviewed there; the 105 sheets imported under 0054 (ids 7–111) are replaced by the reviewed rows, not duplicated. 0054's reader choice (Gemma, fine-tune only if errors repeat) stands.

## Alternatives considered

- Review in the office Archive screen (0054): needs the photos on the cloud for the office page, against the storage limits.
- A scanner in the office web app: browser camera only, no native page detection, and uploads still need a cloud hop to reach the lab.
- Linux node as the store: deferred; the Studio PC holds the photos and runs the reader.

## Consequences

- 0054 is superseded in where review happens and where photos are kept.
- The office Archive screen stays for the archive's usage views; its review step is no longer the path for request forms.
- The thesis accuracy figure comes from TyLog review (TypstSeq DS.13).
