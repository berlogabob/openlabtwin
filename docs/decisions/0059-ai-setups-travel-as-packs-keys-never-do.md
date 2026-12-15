---
id: 0059
date: 2026-12-15
status: accepted
repos: [TypstSeq]
commits: []
---

## Context

The owner wants to give family members (parents) the family tree together with AI settings, so their screenshots are processed on the owner's unsloth machine, and to keep AI settings as a library of modular pieces. AI settings live in each vault's `_system/settings/ai.json` (servers, which task uses which model, which device processes screenshots); keys are kept per device. Packs (`.tylogpack`, 0057) and shares (`.tylogshare` with live P2P updates, 0056) already exist. Plan: TypstSeq `docs/plans/2026-12-15-ai-setup-packs.md`.

## Decision

- An AI setup is an ordinary `.tylogpack` carrying `settings/ai.json`: servers by address and per-task routing only. Keys, tokens, passwords, logins in URLs and query strings never travel; a pack with any of them is rejected.
- Installing merges the setup into the vault's AI settings and records every value it replaced; removing it restores them unless they were changed by hand since. Setups stack and come off one at a time, listed in the one Installed list, and require the AI helpers extension.
- Family members do not reach the owner's servers directly. Their screenshots go over the paired share link to the owner's device, are processed there with the owner's servers and keys, and the finished notes return over the same link into the family member's own vault, never into the owner's notes. Off by default, switched on per share.

## Alternatives considered

- Share keys or a cloud API key with the family: rejected, keys never leave the device that owns them.
- Put family members on Tailscale and point them at the owner's PC: rejected, too much setup for parents and it exposes the server itself rather than one task.
- AI settings as layered files read by every worker: rejected for now; merging into `ai.json` keeps all Python workers unchanged.
- Upload family screenshots to the owner's Nextcloud: possible, but it puts their screenshots in the owner's files and needs a Nextcloud account on their side.

## Consequences

- TypstSeq tasks AIP.1–AIP.8 in `docs/plans/activity-plan.md`; AIP.1–AIP.3 (pack format, install/uninstall, `tylog ai-pack`) built first.
- The share server gains one write route (`/tylog-drop/<share-id>`) limited to that share's recipients, images only, capped in size.
- Processing needs the owner's PC online; drops wait until it is.
