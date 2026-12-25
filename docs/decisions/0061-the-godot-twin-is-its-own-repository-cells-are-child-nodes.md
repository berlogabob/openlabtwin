---
id: 0061
date: 2026-12-25
status: accepted
repos: [openlabtwin, olt-twin]
commits: []
---

## Context

The owner starts the 3D twin: first the lab with all its storage, later a simplified first floor of the campus. Items must connect to a place on a shelf, such as cell A2. Decision 0026 already makes the place code the link (node name = `places.code`), but says nothing about where the Godot project lives, how repeated furniture is named, or how the data reaches Godot. Models are binary files that grow with every saved version; this repository is cloned by the edge node and by the office deploy.

## Decision

The Godot twin is its own public repository, `berlogabob/olt-twin` (Godot 4.8, large files in Git LFS), chosen by the owner on 2026-12-25. This refines 0026 and does not replace it:

- A node is a place when its name is a place code, or when the code of the nearest place above it, a dash and its name make a place code. A cabinet type is modelled once with cells `A1`, `A2`, `B1`… and placed as `ARM1`, `ARM2`; the cells are `ARM1-A2`, `ARM2-A2`. Existing codes work the same way (`ARM1` > `L` > `S2` is `ARM1-L-S2`).
- A cell code is a column letter from the left and a row number from the top, `A1` top left, as on the video wall. A cell is a place row like any other; items reach it through movements. Nothing about the 3D layout is stored in the database.
- Capitals, digits and dashes in a node name are for place codes only, so a check can run both ways: places with no node, and nodes whose code is no place. The twin commits `data/scene_codes.txt`, the list of its code nodes as chains (`LEJ/STORE/ARM1/A2`).
- The twin reads one JSON file, `twin.json`: `generated_at`, `places` (code, name, parent, kind), `stock` (place, item, name, qty), `units` (tag, item, name, place, condition) and `loans`, with no people in it. The edge node writes it from its mirror only on change and serves it on the lab network only, like `tv.json`, so the twin costs no Supabase requests. A place with no node lights its nearest modelled parent.

## Alternatives considered

- A `twin/` folder in this repository. Rejected: models would add weight to every clone on the node and in CI, and the node's schedule commits would mix with model commits. Same reasoning as 0021 for the video wall.
- A table that maps places to 3D positions. Rejected in 0026 already: the layout lives in Godot.
- A property on each node instead of its name. Rejected: the name is visible in Blender and in Godot's tree, and one rule is easier to keep than two.
- Godot signing in to Supabase as staff. Rejected: awkward from Godot, and it spends the free plan's request budget (0051).

## Consequences

Place codes stay fixed once labelled (unchanged). A node name must not end in one of Godot's import suffixes (`-col`, `-noimp` and the like; listed in the twin's README). The twin's `tests/check.gd` lists places that have no node. Open: the writer of `twin.json` on the node, and a web export so the office can link to a place and the video wall can show it.
