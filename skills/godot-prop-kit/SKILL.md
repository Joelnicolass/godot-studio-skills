---
name: godot-prop-kit
description: >-
  Trees, rocks and bushes: eight 3D trees ready, planting a forest and its navmesh; 2D or 3D.
  PropKit addon: spreads props over the ground as saved nodes (woods, clearings, keep-outs, a
  painted mask), draws thousands in batches and bakes the navmesh in zones, which bake again by
  themselves where something changed. Use for a forest, foliage, scattered props, trees that
  players walk through, a navmesh that props cut, slow re-bakes, connected regions or /add-props.
  Not grass or wind in the leaves (GrassKit), and not what a prop does in the game. Trees up to the
  horizon: ImpostorKit. Making a tree of your own: TreeKit.
---

# Godot — props and their navmesh (PropKit)

Addon `addons/prop_kit/` in the **game** project. Reference: `addons/prop_kit/README.md`; API by piece: [api.md](api.md).

If the addon is missing:

```bash
bash <repo>/install.sh --addon-only /path/to/godot-project prop_kit  # <repo>: the clone of the kits (skill godot-kits, §5)
```

Enable plugin **PropKit**. Bounded request: `/add-props`. Composition: [godot-composition-first](../godot-composition-first/SKILL.md).

## Rules

- **Three pieces, each on its own.** Scatter (`PropScatter3D` / `PropScatter2D`), batch drawing (`PropBatch3D`) and the navmesh in zones (`PropNavZones3D` / `PropNavZones2D`). A game takes one, two or all three.
- **The props are the scene's nodes.** A scatter plants saved children: edit them with the gizmo, and scatter again only to replace them all. Never generate props at runtime "to save the scene" when they must cut the navmesh the same on every peer; the scatter is deterministic anyway.
- **Nodes, or props set by code?** Props that are edited by hand, chopped or that cut the navmesh: nodes, with `PropScatter3D` and `PropBatch3D`. Thousands that the game works out: `PropField3D`, `field.add(scene, place)` for each one and `field.build()` at the end; `square_m` 0 for trees (each one changes level at its own distance), 10 to 30 for ferns or stones (in batches). Do not write a MultiMesh by hand for this. A "vegetation" graphics option is `amount_ratio` (0 to 1, at once, without planting again); in a networked game, only on fields without `is_solid`.
- **To bump into them: `is_solid` in the `PropField3D`.** It uses the `StaticBody3D` with its `CollisionShape3D` nodes in the scene of the prop (the trees of the kit bring one; give a `.glb` of the game its own in a scene that holds it). All of them are always solid, near or far, for rays too and on a server with no display. Do not add a `StaticBody3D` for each prop, or turn bodies on and off by distance: 2200 trees take 3 MB. A tree that leans or has several trunks takes several capsules along the trunk, up to about 2 m. An even scale.
- **If the game has no trees, the kit brings eight.** `trees/*.tscn` (`buttress`, `straight`, `leaning`, `stems`, two of each) go in the variants of a `PropScatter3D`, with the trunk's collider and the group `prop_obstruction` in place. How far each level reaches changes in `trees/levels.tres` (`near_m`, `far_m`, `melt_m`, `shadow_m`), one for all. If the ground of the forest is left in an even shadow, `gaps` in `trees/shadow_leaves.tres` lets patches of sun in: do not take trees out or weaken the shadow for that. Do not put them in a `PropBatch3D`: it leaves them out, because each one needs its own distance; thousands go in a `PropField3D`. **Making** trees of your own that pass for a photo: TreeKit, skill [godot-vegetation](../godot-vegetation/SKILL.md); they go straight into a `PropField3D`. A tree of the game's own with levels: a scene with meshes named `Near`, `Middle`, `Crown`, `Far` and `Shadow` (the ones it has) in the `model` of a `PropTree3D`. They weigh 57 MB: a game that does not use them deletes `trees/`, `examples/trees_3d/` and `tests/test_trees.gd`. Trees up to the horizon, in Forward+: `far_m` where the photos of [godot-impostor-kit](../godot-impostor-kit/SKILL.md) start.
- **The ground is a contract.** `PropFlatGround`, `PropRayGround` (3D, any collider), or the game's own script that `extends PropGround` with `@tool`. The kit never names a game class: keep-outs are groups (`PropKeepOut`).
- **Props cut the navmesh as obstructions, not geometry.** Each prop scene sets the group `prop_obstruction`, and its collision layer stays out of the navmesh template's collision mask.
- **The navmesh follows its props.** Freeing or adding a prop re-bakes its zones on its own (`follow_props`). Only a moved prop (`rebake_prop(prop)`) or a change to the ground or a building (`rebake(position, radius)`) needs a call. Paths: `if not nav.is_ready(): await nav.updated`.
- **No kit depends on another.** PropKit has no network: a deterministic scatter gives every peer the same props. A change in play travels as game data over the game's transport, every peer makes it, and `apply_mode` MANUAL plus `apply()` swaps it in at the same tick.
- **Distances are world units**: metres in 3D, pixels in 2D (`spacing`, `zone_size`, `merge_gap`).

## Tree

```
World                    # source_root of the navmesh
├── Ground               # collision on a layer the navmesh parses
├── Forest               # PropScatter3D (its children: the props, group prop_obstruction, own layer)
└── Camps/…              # nodes in a group the scatter keeps out of
Batch                    # PropBatch3D (props = [Forest])
Nav                      # PropNavZones3D (navigation_mesh template, saved .res)
```

Start from `addons/prop_kit/examples/minimal_3d/minimal_3d.tscn` (the minimum: scatter on a `PropFlatGround` with a `PropKeepOut`, and a `PropBatch3D`), `forest_3d/forest_3d.tscn` (plus the navmesh in zones), `trees_3d/trees_3d.tscn` (a forest with the kit's trees) or `grove_2d/grove_2d.tscn` (2D, a ground of its own).

## What belongs where

| Kit | Game |
|---|---|
| Where props stand, how many, which variant | What a prop is (health, loot, a chop animation) |
| Drawing them cheaply | Its meshes and materials; another look per biome (`mesh_of`); per-instance data for its shaders (`custom_data_of`, e.g. a GrassKit `GrassSway` so its trees sway) |
| Obstructions, zones, re-bakes, the index | When to re-bake, the transport, the tick to apply |
| The ground contract (`PropGround`) | The terrain's data behind it |

## Done when

- «Scatter» fills the area: none within a keep-out, none on a forbidden mask, the same result twice.
- «Bake» saves `<scene>_nav.res` and the inspector shows no warning; F6 loads it without baking (`stats.zones_baked` 0) and a path goes around the props.
- Freeing a prop re-bakes only its zones (`stats.zones_baked` < `zones_total`, `parse_ms` 0).
- In CI, `godot --headless --path . res://addons/prop_kit/tools/bake_scene.tscn -- --scene=… --check` exits 0: the committed bake matches a fresh one.
- `godot --headless --path propkit_lab --script res://addons/prop_kit/tests/prop_test_runner.gd` gives `PROPKIT TESTS PASS` (in the kit repo).

## Anti-patterns

- Props parsed as navmesh geometry: their layer is in the template's mask, so the bake pays twice. The kit warns once.
- Baking one big NavigationRegion3D again on every change instead of zones.
- Calling `rebake()` after freeing a prop: the node already follows its props, and `rebake` parses the geometry again for nothing.
- Asking for paths before `is_ready()`.
- `merge_gap` larger than the agent's diameter: it closes passages an agent could walk through.
- A ground script without `@tool`: the scatter cannot call it in the editor.
