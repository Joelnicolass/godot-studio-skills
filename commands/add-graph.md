---
description: "Mazes, node maps, roads and branching dialogues (GraphKit addon): points joined by links that open and close during the game without cutting anybody off; an organic map or a grid with one call, paths, curved trails, a minimap and saving, with the game's rng."
---

Add a **graph** to the **game's Godot project** with the GraphKit addon:
- the points and their links, made with one call (`organic`, `grid`) or by hand;
- if there is a world to build, a `LinkGraph3D` or `LinkGraph2D` with the game's scenes for each point and each link;
- what changes during the game, decided by the game and with its rng.

This is **not** a board of cells (`/add-grid`), **not** a tree of purchases (`/add-unlocks`), and **not** the character's movement.

Load: `godot-graph-kit`, `godot-composition-first`.

If `addons/graph_kit/` is missing:

```bash
./install.sh --addon /ABS/GODOT_ROOT graph_kit
```

If `godot-studio-workflow` is loaded: orchestrator → tree (this chat if 1–3 files; else `studio-tech-lead`) → OK → `studio-developer`. No extra subagent.

## 1. Scope

If missing, ask in one batch:

1. What is a point and what is a link (room and door, city and road, line and answer)?
2. Generated or made by hand? If generated, how many points and how far apart.
3. Does it change during the game? When, and what cannot be closed (where the player is, the only exit)?
4. Is it seen in the world (2D or 3D, with which scenes), on a map, or is it only data?
5. Is the game saved? Is there a game rng, or a network?

## 2. Plan

Show the file tree before touching the game (`[+]` new, `[~]` changed, `[-]` removed), for example:

```
[~] levels/maze/maze.tscn          # LinkGraph3D: points, spacing, link_width, the two scenes
[+] levels/maze/clearing.tscn      # what goes on each point
[+] levels/maze/trail.tscn         # what goes on each link (build(map, number) if it needs the walls)
[~] levels/maze/maze.gd            # the game's rng; when to change_one(weight)
[~] ui/hud/hud.tscn                # LinkGraphMap, if there is a map
```

Start from `addons/graph_kit/examples/minimal/minimal.tscn`.

## 3. Implement

Follow [godot-graph-kit](../skills/godot-graph-kit/SKILL.md) and `addons/graph_kit/README.md`.

- The rng is the game's: `LinkGraph.organic(count, spacing, rng)`, or `rng` on the node.
- What belongs to the game goes in `point_data` and `link_data`, not in the scenes of the copies.
- To change it: `change_one(weight)` or `close_some(count, weight)`; `weight` returns 0 for what is left alone.
- To save: `graph.to_dict()` plus the rng's `seed` and `state`.
- Tell the person how to check it: change `rng_seed` in the inspector and look at the map in the editor.

## 4. Done when

- The same seed gives the same map and the same changes.
- No change cuts a point off or closes where the player is.
- No game rules inside `addons/graph_kit`.

## Anti-patterns

- A new rng on each call.
- State kept in the copies, which are made again.
- A random `close` without `can_close`.
