# PropKit changelog

## 0.8.0

- **Solid props with no nodes:** `is_solid` in `PropField3D`. Characters, bodies and rays hit the props that your code plants, with the shapes of the `StaticBody3D` in their scene. All of them are always solid, near or far: 2200 trees of four capsules take 3 MB, against 28 MB with a `StaticBody3D` for each tree, and nothing measurable per frame. It works in Jolt, in Godot Physics and on a server with no display.
  - `amount_ratio` also takes away the collision of the ones that are no longer seen.
  - `solid_count()` says how many have a body. With Visible Collision Shapes on, the shapes are seen.
- **Tests:** 101, with `test_solid.gd`.

Off as it comes: nothing changes in your project. If today you set a `StaticBody3D` for each prop of a `PropField3D`, take them out and turn on `is_solid`.

## 0.7.0

- **Fewer props without planting again:** `amount_ratio` in `PropField3D`, from 0 (none) to 1 (all). It changes at once, for a "vegetation" graphics option. The ones that go are spread all over, also if you planted them in rows, and are always the same.
- **Tests:** 89.

Nothing to update in your project.

## 0.6.0

- **Gaps of light in the crowns:** `gaps` and `gap_size_m` in `trees/shadow_leaves.tres` open the shadow of the leaves to let in patches and shafts of light, without changing the crowns. The patches stay where they are as the sun moves. For the shadow of a tree of your own, `trees/light_gaps.gdshaderinc`. Off as it comes.
- **Tests:** 87.

Nothing to update in your project.

## 0.5.0

- **`PropField3D`** (node): draws thousands of props that the game sets by code, without a node for each one. `add(scene, place)` for each prop and `build()` at the end. With `square_m` at 0 each prop changes level at its own distance (trees); with a number, they go in batches by square (ferns, stones). It shows in the editor.
- **`Far` level:** a mesh with that name is seen from `far_m` on, for what takes the place of the prop far away. `shadow_m` at 0 turns all the shadows off.
- **The levels stop right where they end.** The engine measured to the middle of the mesh and the shader to the foot: a tall tree was still drawn for several metres after it had melted, with nothing to see.
- **The vines no longer cast a shadow of their own:** the one of the whole tree is the `Shadow` mesh, as the README says.
- **New meshes for the eight trees:** the crown weighs half as much (two triangles per twig instead of four), and the roots and the `Middle` mesh have more detail. With that `Middle`, `near_m` can go down to 8 m without it showing.
- **The trees no longer name `TIME` in their shaders.** That was enough for Forward+ to work out their vertices twice, even though they do not move. The melt takes the change of frame from the smoothing itself (`frame_turn()` in `tree_fade.gdshaderinc`), so it also follows the player who changes the smoothing in the middle of a game. The `smooth_over_time` uniform is gone.
- **Fix in Compatibility** (the renderer of the web): while one level melted into the other, the leaves of the vines went away almost completely.
- **Tests:** 86, with `test_field.gd`.

What to update: nothing, unless a shader of your own includes `tree_fade.gdshaderinc`. There, `is_other_level(share, FRAGCOORD.xy, TIME)` becomes `is_other_level(share, FRAGCOORD.xy, frame_turn(PROJECTION_MATRIX, VIEWPORT_SIZE))`.

## 0.4.0

- **Eight trees ready to plant** in `trees/`: two giants with buttresses, two straight, two leaning and two with several trunks, each with its vine. Drag them into the scene or put them in the variants of a `PropScatter3D`.
  - `PropTree3D` (node): shows the close mesh or the light one according to the distance, one melts into the other, and it casts its shadow with a separate, much lighter mesh. It brings the trunk's collider and the group `prop_obstruction`.
  - `PropTreeLevels` (Resource): how far each level reaches. A single one for all: `trees/levels.tres`.
  - **The crowns take the light by clumps of leaves**: the normal of each leaf is its clump's, saved in the model. The light comes through the leaves when the sun is behind them.
  - They work on Forward+ and on Compatibility.
- **`PropBatch3D` leaves the `PropTree3D` out:** each tree needs its own distance, and the engine already joins equal meshes.
- **`trees_3d` example:** a forest with all eight. Space plants another.
- **Tests:** `test_trees.gd`.

Nothing to update in your project. The kit weighs 56 MB more: if you do not use the trees, delete `trees/`, `examples/trees_3d/` and `tests/test_trees.gd`.

## 0.3.0

- **Per-instance data in the batches.** `PropBatch3D.custom_data_of`: `func(prop, part) -> Color`, the INSTANCE_CUSTOM of each batched part, for a shader that reads it (how a kind of tree sways in a wind, a tint per kind). With it, the batches carry custom data and white instance colours (in Compatibility, Godot 4.7 hands a MultiMesh's custom data to COLOR when it has no instance colours). Without it, nothing changes.

Nothing to update in your project.

## 0.2.5

- **Baking without a screen prints no errors:** **Bake** saves the scene before baking. In an editor with no screen (`--headless`) it now saves it without a thumbnail, since there is no view to take one from and Godot reported `Parameter "t" is null`. With a screen, nothing changes.

Nothing to update in your project.

## 0.2.4

- **Its own icons in the editor:** every node and resource of the kit has one, in the kit's colour: they show in the scene tree, in "Add Node" and in the FileSystem.

Nothing to update in your project.

## 0.2.3

- **Minimal example** `examples/minimal_3d/`: trees planted on a `PropFlatGround` around a camp (`PropKeepOut`) and drawn by a `PropBatch3D`. Space gives another seed.
- **Tests:** the runner fails a test that stops on a script error or made no check at all; it used to count it as a pass.

Nothing to update in your project.

## 0.2.2

- **`component_at(point, max_distance, min_area)`** and **`can_reach(a, b, max_distance, min_area)`**: a component smaller than `min_area` (a roof, a walled pocket next to the point) does not count, and the closest land that large within `max_distance` does. The same idea as `closest_point`'s `min_area`, without calling both.

## 0.2.1

- **Synchronous navigation iterations.** With `navigation/world/map_use_async_iterations` off (a lockstep game sets it so, for the same swap tick on every machine), `is_ready()` never came and `updated` never arrived: the map rebuilds with the regions in the same step, and the node waited for one more map iteration that never comes. Now a synchronous map counts as up to date once its regions have rebuilt. `tools/bake_scene.tscn` finishes in such projects too.
- **Tests**: 68.

## 0.2.0

The navmesh API, rethought for people. **It breaks 0.1.**

- **The navmesh follows its props.** A prop freed or added in play re-bakes its zones on its own (`follow_props`, the changes of a frame joined); a group added right after `add_child()` counts. `rebake_prop(prop)` for one that moved. The game's code to chop a tree is `tree.queue_free()`.
- **Re-bakes said by name.** `rebake(position, radius)` (the ground or a building changed: parse again), `rebake_prop(prop)`, `rebake_all()`. Gone: `rebake(areas, reparse)` and `rebake_all(reparse)`.
- **One signal for "the paths see it".** `updated` (the navigation map uses the latest pieces, with their `index`), `is_ready()` (the first pieces are in; it stays true) and `is_updating()`. Gone: `applied`, `synced`, `is_done()`, `is_synced()`.
- **MANUAL waits only for changes in play.** The kit's own bakes (the start, a stale saved bake) apply at once.
- **A stale saved bake is never used**: it bakes again first (`rebake_when_stale`). A saved bake loads with its index, swapped in together.
- **The fingerprint covers the settings**: the template, the zone grid, `height_range`, the obstruction settings. A saved bake cut on another grid emits `stale` too. `extra_fingerprint` can be set any time; the pieces in force are checked again then. Bakes saved with 0.1 are stale: press «Bake».
- **The index**: `can_reach(a, b, max_distance)` (was `same_component`), `component_at(point, max_distance)`, and `closest_point(point, max_distance, min_area)` measures `max_distance` on the ground plane, whatever the navmesh's height above it.
- **The inspector**: what most games set first, the rest under Advanced.
- **The command-line tools are scenes**: `tools/bake_scene.tscn` and `tools/scatter_scene.tscn`, so the project runs as the game does (its main loop, its autoloads).
- **In the editor**: «Bake» saves the scene, bakes it in a separate headless Godot and reloads it (the scene's place in the editor plays no part); «Scatter» and «Clear» can be undone, and a scatter that cannot run keeps the props; Project > Tools > *PropKit: Bake the open scene*; the 3D and 2D views draw a scatter's ground and a zones node's zones; warnings for a stale saved bake, no props, props parsed as geometry, a zone size or cell size off.
- **2D: no edge errors.** Godot's 2D bake can leave vertices closer than a cell of the navigation map, which then leaves edges unjoined ("More than 2 edges…"). The kit welds them in each piece; `merge_gap` outlines lose their edges shorter than a cell.
- **Tests**: 66, and an editor check (`PROPKIT_EDITOR_CHECK=1`, 17 checks in a real editor).

## 0.1.1

- **Seams that hold when the ground changes height (3D).** The floor and ceiling of every zone's bake are whole cells of `cell_height` from 0. Before, they came straight from the parse's bounds: a zone re-baked after the ground went below its lowest point measured its heights from another floor, and the navigation map no longer joined it to the zones next to it. `height_range` (floor, ceiling) gives every zone the same box. A bake saved with 0.1.0 can have its floor off the cell grid: press «Bake» again.
- **Islands in the index.** `PropNavIndex.component_area` (each component's area on the ground plane) and `closest_point(point, max_distance, min_area)` (and `closest_point_2d`): the closest land, skipping a walkable roof or a pocket closed off by walls.
- **Tests**: 58.

## 0.1.0

- **Scatter** (`PropScatter3D`, `PropScatter2D`): props over any ground as saved, editable children, from the inspector («Scatter», «Clear»), from code (`scatter()`), from the Tools menu or headless (`tools/scatter_scene.gd`). Deterministic. Shared `PropScatterRules`: clusters from a noise, spacing that grows with scale, size from a cluster's edge to its heart, a cap that cuts at the edges, sink and lean with the slope (3D).
- **Grounds** (`PropGround`): `PropFlatGround` (a rect or an outline), `PropRayGround` (3D: rays against any collider, a maximum slope), or the game's own (`extends PropGround`). **Keep-outs** by group (`PropKeepOut`), a painted **mask** (`PropMask`: thin part way with `density_strength`, `density_invert`), weighted **variants** (`PropVariant`).
- **Batch drawing** (`PropBatch3D`): a MultiMesh per kind of part and per square, the parts hidden, a square redrawn when a prop goes, `refresh()`, `rebuild_all()`, a `mesh_of` hook. Nothing in the editor, headless or on a dedicated server.
- **Navmesh in zones** (`PropNavZones3D`, `PropNavZones2D`):
  - square zones that meet exactly, one region per zone with no edge connections, bakes and index on worker threads (the kit's own tasks: freeing the node or quitting mid-bake waits for them, never hangs);
  - `rebake(areas, reparse)`, with an index of the obstruction nodes by zone, and requests joined while a bake runs;
  - apply AUTO or MANUAL (`bake_ready`, `has_result()`, `is_done()`, `apply()` in zone order), `applied` and `synced`;
  - a saved bake (`PropNavBake`, «Bake», `save_bake()`) that loads at once and goes `stale` when the props or the game's `extra_fingerprint` differ;
  - headless bakes for CI (`tools/bake_scene.gd`, `--check` prints a reproducible content hash);
  - `stats` (PropNavStats).
- **Obstructions** (`PropObstructions`): props of the group `prop_obstruction` cut the navmesh as projected obstructions from their shapes:
  - 3D: Cylinder, Capsule, Sphere, Box, ConvexPolygon and CollisionPolygon3D;
  - 2D: Circle, Rectangle, Capsule, ConvexPolygon and CollisionPolygon2D;
  - `merge_gap` joins close props with a closing that never covers a passage wider than the gap;
  - the fingerprint detects a stale bake.
- **Index** (`PropNavIndex`): connected components across zones, the polygon and component at a point, the closest walkable point, the stitched navmesh.
- **Works around a Godot 4.7 bug**: a navmesh set on a region during its previous asynchronous iteration is lost, so the zones node holds the piece until the region is ready.
- **Examples**: `forest_3d` and `grove_2d` (with the game's own ground). **Tests**: `propkit_lab` (54).
