# GraphKit changelog

## 0.2.0

- **The chance comes from your game.** The kit no longer creates a `RandomNumberGenerator` on its own:
  - `LinkGraph.organic(count, spacing, rng)` takes the generator, and the graph goes on with it.
  - `grid(columns, rows, spacing)` and `from_positions(positions)` no longer ask for a seed.
  - `close_some` and `change_one` need `graph.rng`. Without it they report an error and change nothing.
  - `to_dict()` does not save the generator; `from_dict(saved, rng)` takes it.
- `LinkGraph2D` and `LinkGraph3D`: `graph_seed` is now `rng_seed` (0: a seed of its own, different each time), and there is `rng`, to give them your game's.
- The colours of `LinkGraphMap` say in the inspector what they are for.
- **Tests:** 43.

What to update: `LinkGraph.organic(20, 10.0, 7)` becomes `LinkGraph.organic(20, 10.0, rng)` and `graph_seed` becomes `rng_seed`, in the scenes too. The same seed may give another graph than in 0.1.1.

## 0.1.1

- Fixed: with wide links (nearly half a point's radius, or more), two that left the same point side by side touched at the mouth. Now they leave apart whenever the point is big enough. The curves a given seed gives change.

## 0.1.0

- First version: `LinkGraph` (the graph), `LinkCurves` (curved links), `LinkGraph2D` and `LinkGraph3D` (the graph in a scene), `LinkGraphMap` (the map), a minimal example and tests with several kinds of graph.
