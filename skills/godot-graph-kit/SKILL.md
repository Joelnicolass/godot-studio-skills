---
name: godot-graph-kit
description: >-
  Mazes that change, node maps, roads between cities, connected rooms and
  branching dialogues in a Godot 4 game, with the GraphKit addon: a LinkGraph
  holds points and links, both ways or one way, that open and close during the
  game without cutting anybody off. An organic map or a grid with one call,
  paths by count, length or a cost of your own, what can be reached, saving and
  loading, and the chance always from the game's rng. LinkGraph2D and
  LinkGraph3D put a scene of yours on each point and each link, LinkCurves makes
  curved trails that do not touch, and LinkGraphMap draws the map. Use when the
  user wants a graph, a maze, a node map (roguelike style), roads between
  cities, connected rooms, generated trails, a branching dialogue, doors that
  open and close without blocking the way, a minimap, or /add-graph. Not a board
  of cells (GridKit), not a tree of purchases with requirements (UnlockKit), and
  not the movement through the world.
---

# Godot — graphs (GraphKit)

Addon `addons/graph_kit/` in the **game** project. Reference: `addons/graph_kit/README.md`.

If the addon is missing:

```bash
./install.sh --addon /path/to/godot-project graph_kit
```

There is nothing to enable. Bounded request: `/add-graph`. Composition: [godot-composition-first](../godot-composition-first/SKILL.md).

## Rules

- **Pick the smallest piece that will do.** Only data (a dialogue, a road network): `LinkGraph`. A world built out of scenes: `LinkGraph3D` or `LinkGraph2D`. A minimap: `LinkGraphMap` with the same `graph`.
- **The graph does not know what anything means.** Each point and each link is a number that is never reused. What belongs to the game (the text, the toll, the kind of room) goes in `point_data` and `link_data`, with data that survives JSON if the game is saved.
- **The chance is the game's.** `LinkGraph.organic(count, spacing, rng)` takes the generator and the graph goes on with it. On a graph made by hand or with `grid`, set `graph.rng` before `close_some` or `change_one`. On the nodes: `rng_seed` (0: a seed of its own, different each time) or `rng` with the game's.
- **Closing without cutting the way.** `close(link)` does what it is asked even if it cuts a point off. If that matters, ask `can_close(link)`, or use `close_some(count, weight)` and `change_one(weight)`, which already ask. `min_exits` is how many exits each point keeps.
- **`weight` protects what the player is looking at.** It is a `func(link: int) -> float`: 0 is never. Return 0 for the link where the player is.
- **A cost is a function.** `find_path(a, b)` gives the one with fewest links; `find_path(a, b, graph.length_of)`, the shortest; with a function of your own, the cheapest.
- **The copies are made again.** The nodes create their scenes anew when something is added, taken out or moved (opening and closing does not). Keep no state in them: it goes in `point_data` and `link_data`.
- **A link's scene goes without a script if that will do.** It stands in the middle, with its X towards the second point. With `func build(map, number)` it gets its number, and with `is_open` it follows the link.
- **Curves:** `LinkCurves.bend(graph, radius, width)` returns the links where no curve fitted. Decide what to do with them: take them out, or leave them straight.
- **No kit depends on another.** Over a network, the host decides and sends which link opened or closed, or every peer does the same with the same rng.

## Tree

```
Level (Node3D)
├── LinkGraph3D            # points, spacing, rng_seed; point_scene = room.tscn, link_scene = trail.tscn
├── Player
└── Hud (CanvasLayer)
    └── LinkGraphMap       # graph = the LinkGraph3D's; set_marker(at, angle)
```

Start from `addons/graph_kit/examples/minimal/minimal.tscn` (**New** makes another, **Change** closes a link and opens another).

## What goes where

| Kit | Game |
|---|---|
| What joins what, what is open, paths, what can be reached | What a point is (a room, a city, a line of dialogue) |
| Making an organic map or a grid, and its curves | The scenes of each point and each link |
| Closing and opening without cutting anybody off | When it changes, and which links are left alone (`weight`) |
| Drawing the map | How much of the map shows and where the player is (`to_graph(position)`) |

## Done when

- The same seed gives the same map and the same changes.
- After each change, `graph.is_whole()` is still `true` (if the game needs it).
- No link where the player stands gets closed.
- Saving and loading gives the same: `LinkGraph.from_dict(saved, rng)` with the rng's `seed` and `state`.
- `godot --headless --path graphkit_lab --script res://addons/graph_kit/tests/graph_test_runner.gd` gives `GRAPHKIT TESTS PASS` (in the kit's repo).

## Anti-patterns

- A new `RandomNumberGenerator` on each call: the game does not repeat with its seed.
- Keeping a room's state in its scene: it is lost when the node makes it again.
- Closing a random link with `close` without asking `can_close`.
- Using it for a board of cells with distances and reach: that is GridKit.
- Using it for a tree of upgrades with costs and requirements: that is UnlockKit.
