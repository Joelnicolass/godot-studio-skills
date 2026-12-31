# PropKit API by piece

Everything is in `addons/prop_kit/`. Ground-plane points are `Vector2`: (x, z) in 3D, (x, y) in 2D.

## Scatter (`core/`, `scatter/`)

| Class | What |
|---|---|
| `PropScatter3D` / `PropScatter2D` (@tool) | `rules`, `variants`, `ground`, `mask`, `keep_out`, `name_prefix`; «Scatter» / «Clear» (undoable in the editor). `scatter(scene_owner = null) -> int`, `clear()`, signal `scattered(count)` |
| `PropScatterRules` | `random_seed`, `cluster_size`, `cover`, `edge`, `density`, `lone_chance`, `spacing`, `scale_range`, `scale_jitter`, `keep_out_shrink`, `random_rotation`, `max_count`, `tries`, `sink`, `align_to_normal` |
| `PropGround` | Base: `begin(scatter) -> bool`, `bounds() -> Rect2`, `height_at(at)`, `normal_at(at)`, `weight_at(at)`, `editor_outline()` (what the editor draws). A game's ground extends it with `@tool` |
| `PropFlatGround` | `area`, `outline`, `height` |
| `PropRayGround` (3D) | `area`, `collision_mask`, `max_slope_deg`, `top`, `bottom` |
| `PropMask` | `texture`, `area`, `density_channel`, `density_strength`, `density_invert`, `forbid_channel`, `forbid_above` |
| `PropKeepOut` | `group`, `radius`, `soft`; `PropKeepOut.discs(list, root, skip)` |
| `PropVariant` | `scene`, `weight`; `PropVariant.weights_of(list)` |
| `PropPlanner` | `plan(rules, ground, mask, discs, weights) -> Array[PropSpot]` (pure); `problems(rules, ground, variants)` |
| `PropSpot` | `at`, `scale`, `angle`, `variant`, `depth` |
| `PropScatterRun` | `run_all(scene) -> int` (`tools/scatter_scene.tscn`) |
| `tools/scatter_scene.tscn` | `godot --headless --path . res://addons/prop_kit/tools/scatter_scene.tscn -- --scene=res://… [--out=res://…]` |
| `tools/bake_scene.tscn` | `… res://addons/prop_kit/tools/bake_scene.tscn -- --scene=res://… [--check]`: bakes every zones node headless (as the game runs, autoloads included); `--check` prints a reproducible hash, exit 1 when it differs from the saved bake. «Bake» in the editor runs it |

## Drawing (`draw/`)

| Class | What |
|---|---|
| `PropBatch3D` | `props` (parents), `chunk_size`, `build_on_ready`, `mesh_of: Callable(prop, part) -> Mesh`. `rebuild_all()`, `refresh(prop)`, `clear()`, `batch_count()`, `instance_count()`, `can_draw()` |
| `PropField3D` (@tool, Node3D) | Thousands of props set by code, with no nodes: `square_m` (0: each one by itself), `levels`, `moved_m`, `is_solid` (they are hit, with the shapes of the `StaticBody3D` of each scene; off as it comes), `amount_ratio` (0 to 1: how many there are). `add(model, place, closest_m = 0, data = Color(0, 0, 0, 0))`, `build()`, `clear()`, `prop_count()`, `draw_count()`, `solid_count()`, `materials() -> Array[Material]`. The scripts of the scene do not run; a ray or a collision gets the `PropField3D` as its `collider`; it does not cut the navmesh |
| `PropTree3D` (@tool, StaticBody3D) | A ready-made tree (`trees/*.tscn`): `model` (a scene with meshes `Near`, `Middle`, `Crown`, `Far`, `Shadow`), `vines`, `has_vines`, `levels`, `models()`. `PropBatch3D` leaves it out |
| `PropTreeLevels` (Resource, `trees/levels.tres`) | One for all the trees: `near_m` (11), `far_m` (0: always), `melt_m` (6), `shadow_m` (40; 0: no shadows). Measured to the foot, by the name of the mesh |
| Gaps of light (`trees/shadow_leaves.tres`) | `gaps` (0: closed; 0.4 leaves patches of sun on the ground) and `gap_size_m` (5), with `set_shader_parameter()`. Only in the shadow of a `DirectionalLight3D`. Trees of the game's own: `trees/light_gaps.gdshaderinc` |

## Navmesh (`nav/`)

| Class | What |
|---|---|
| `PropNavZones3D` / `PropNavZones2D` (@tool) | `navigation_mesh` / `navigation_polygon`, `source_root`, `zone_size`, `merge_gap`, `follow_props`; Saved: `saved`, `rebake_when_stale`, «Bake»; Advanced: `apply_mode` (AUTO / MANUAL), `area`, `zone_border`, `height_range` (3D: floor, ceiling; (0, 0) = from the parse), `build_index`, `navigation_layers`, `use_edge_connections`, `obstruction_group`, `obstruction_sides`, `carve` |
| …methods | `rebake(position, radius)` (Vector3 / Vector2: the ground or a building changed), `rebake_prop(prop)` (it moved), `rebake_all()`, `is_ready()`, `is_updating()`, `apply()`, `has_result()`, `region_of(zone)`, `grid()`, `to_saved()`, `save_bake(path)`; `stats`, `index`, `extra_fingerprint: Callable() -> int` (any time) |
| …signals | `updated` (paths and `index` see the latest pieces), `bake_ready(zones)` (MANUAL: a change in play waits for `apply()`), `stale` |
| `PropObstructions` | `GROUP` (`prop_obstruction`), `nodes_under(root)`, `of_3d(node, sides)`, `of_2d(node, sides)`, `gather(nodes, is_3d, sides, within)`, `merged(list, gap, min_edge)`, `add_3d` / `add_2d(source, list, carve)`, `fingerprint(list)`, `area_of(node, is_3d)`, `touches(rect, within)` |
| `PropObstruction` | `outline`, `bottom`, `top`, `rect()` |
| `PropNavIndex` | `can_reach(a, b, max_distance = 0, min_area = 0)`, `closest_point(point, max_distance = INF, min_area = 0)` (`max_distance` on the ground plane; `min_area` skips islands), `component_at(point, max_distance = 0, min_area = 0)`, `polygon_at`, `stitched(like)`, `stitched_2d(like)`; the `_2d` calls; `vertices`, `polygons`, `component_of`, `component_count`, `component_area`. `PropNavIndex.build(pieces, is_3d, weld)` |
| `PropNavBake` | `zone_size`, `area`, `border`, `pieces`, `fingerprint`; `content_hash()` |
| `PropNavStats` | `parse_ms`, `obstruct_ms`, `bake_ms`, `index_ms`, `zones_baked`, `zones_total`, `obstructions`, `polygons`, `components` |
| `PropZoneGrid` | `size`, `first`, `count`; `zone_count()`, `all()`, `area()`, `cell_of(zone)`, `zone_rect(zone)`, `zone_at(point)`, `zones_touching(rect)` |
| `PropZoneBaker` | The engine behind both zone nodes (used through them) |
