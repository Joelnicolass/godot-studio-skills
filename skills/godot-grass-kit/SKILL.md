---
name: godot-grass-kit
description: >-
  3D grass, and trees and plants that sway in the wind; trampled or stained grass. GrassKit addon:
  blades on the GPU around the camera, painted with brushes in the editor, over the ground's
  colliders; looks that change in play; a shared wind that sways trees, bushes and maize and carries
  pollen and leaves; tree crowns lit as one volume (Fit crown) or by clumps (Bake crown); clearings,
  trampling that recovers and stains (blood, paint, snow). It runs on the web. Use for grass, a
  meadow, flowers, paths through grass, plants in the wind, mottled crowns or /add-grass. It does
  not place trees or rocks (PropKit) or sink the ground (GroundKit).
---

# Godot — grass (GrassKit)

Addon `addons/grass_kit/` in the **game** project. Reference: `addons/grass_kit/README.md`; API by piece: [api.md](api.md).

If the addon is missing:

```bash
bash <repo>/install.sh --addon-only /path/to/godot-project grass_kit  # <repo>: the clone of the kits (skill godot-kits, §5)
```

Enable plugin **GrassKit**. Bounded request: `/add-grass`. Composition: [godot-composition-first](../godot-composition-first/SKILL.md).

## Rules

- **The person paints, the agent sets up.** Where grass grows, paths, short grass, the ground's colour and flower patches are painted by hand: select the GrassField3D and use the brushes on top of the 3D view (Grass, Height, Colour, Kind; Ctrl/Cmd erases, Shift smooths, `[` `]` size, `-` `=` strength). Never write those maps by code for a person's level; the agent adds the field, the look and the shaders, and tells the person how to paint. Code paints only what the game changes in play (`ground.paint()` with a `GrassBrush`: a burnt patch, a worn path).
- **One node, four resources.** A `GrassField3D` at the origin with `ground` (GrassGround), `look` (GrassLook), `quality` (GrassQuality) and `wind` (GrassWind). Added in the editor it sets itself up (`set_up()`: a ground fitted to the colliders, the meadow look, medium quality, a wind) and bakes when the scene is saved.
- **Looks are `.tres`.** Start from `addons/grass_kit/looks/` (meadow, autumn, lush, steppe, silvergrass); one per biome, season or palette. Kinds of blade (`GrassMesh`: the kit's blade or any mesh, PBR textures, alpha scissor) mixed by weight; a kind with a `map_name` grows where the Kind brush paints it, adding its blades. Swapping looks or values is uniforms only.
- **The wind is shared.** The game's trees, particles and ground read it with `#include "res://addons/grass_kit/field/grass_wind.gdshaderinc"`. Weather sets `wind.strength` and `wind.direction`; changes blend in. A world with no GrassField3D moves its wind with a `GrassWindTicker`.
- **Something heavy that shakes the ground is a wave.** `GrassWind.show_wave(center, radius, speed, height, width)` in every frame while it runs: grass, trees and whatever sways with the kit go up and bend as it goes by. The ground itself is lifted apart, with the same numbers (GroundKit has its own `show_wave`). Presentation only.
- **Props sway with the kit's shaders, not the agent's.** Trees, bushes, maize, flowers and fences use `wind/sway_leaves.gdshader` / `sway_solid.gdshader`, or the game's own shader with `#include "res://addons/grass_kit/wind/grass_sway.gdshaderinc"` and `VERTEX = grasskit_sway(VERTEX, COLOR, MODEL_MATRIX, INSTANCE_CUSTOM, gust);`. A shader of the game's own also carries `float now = TIME;` in its `vertex()`: without that line, with TAA, FSR 2 or MetalFX the leaves leave a trail. How each kind moves is a `GrassSway` on the game's type (`@export var sway: GrassSway`: `bend_m` in a full gust at strength 1, `height_m`, `wobble_m`, `wobble_hz`), never numbers in a material: in a MultiMesh, `GrassSway.prepare(multimesh)` and `sway.write_to(multimesh, i)` (bark and leaves bend as one); models on their own, their materials in the sway's `materials` (it writes them, in the editor too). The model's foot at its origin; props that stand still. With PropKit's `PropBatch3D`, the game connects `batch.custom_data_of = func(prop, part): return <prop's kind>.sway.custom_data()`.
- **A crown of cards is lit as one volume, with Fit crown.** A tree whose crown is cards of leaves looks mottled; with `sway_leaves.gdshader` (or the game's own shader with `#include "res://addons/grass_kit/wind/grass_crown.gdshaderinc"`: `grasskit_crown_ball(VERTEX, MODEL_MATRIX)` and `grasskit_crown_spot(VERTEX)` in `vertex()` before the wind, each in a varying; `grasskit_crown_normal()` and `grasskit_crown_tint()` in `fragment()`), the whole crown has one lit side and one shaded side. It works for any model of a tree or bush made of cards. One leaf material per tree model; the person selects the tree (its mesh, its instance of a `.glb` or of a scene, a node of trees, or several together) and presses **Fit crown** on top of the inspector (it writes `crown_center` and `crown_size` to the material, and undoes). In a `.glb`, the leaves use a crown material of their own with **Use External** in its import settings. A grove built in code: `GrassCrown.fit_node(node)`. The look is on the material: `crown_soften` (1), `crown_inner`, `crown_outer`. Never crown numbers written by hand in code, nor the crown in the MultiMesh custom data or an instance uniform.
- **A big tree seen up close goes by clumps, with Bake crown.** Instead of one ball, each clump of leaves has its lit side and its shade, baked into the mesh: the person selects the tree, sets the size of a clump in metres and presses **Bake crown** (the new mesh goes beside the scene; the imported one is not touched; it undoes). Pick like this: small tufts, no crown; round, small or distant crowns, **Fit crown**; big or uneven trees, of hundreds of cards, **Bake crown**, which also lets many models share one material. An instanced `.glb` is baked on import: **Import Script** = `addons/grass_kit/editor/grass_crown_import.gd`. From code, `GrassCrown.bake_node(tree, 1.2)`, in the editor or while loading, never in the middle of the game. Leaves that glow with the sun behind them: `wind/sway_leaves_backlit.gdshader`. Trees made with [godot-vegetation](../godot-vegetation/SKILL.md) already have the light of the crown in the mesh: do not bake them, and turn on `WITH_GRASSKIT` in their shaders so that they read this wind.
- **Wind particles under the camera.** `wind/wind_particles.tscn` as a child of the Camera3D: pollen, leaves and streaks in world space, drifting with the wind. The box and how many show are on its root (`GrassWindParticles`: `box_center_m`, `box_half_m`, `amount_ratio`, which the game's quality setting scales); each emitter's material keeps its look (speeds, size, colour). Not the shader.
- **The game's ground includes `grass_ground.gdshaderinc`.** `grasskit_ground_color(rgb, xz, grass_here)` takes the grass's colour under the blades (`look.under_grass`, `under_relief`), lies in their shade (`under_shade`) and meets the far grass; `grasskit_painted_grass(xz)` shows soil on a painted path; `grasskit_under_cover(xz, grass_here)` says how much the blades cover the ground, to damp its shine and relief there. Blades rising out of the ground: `look.ground_tint = 1.0` (the root wears the ground's colour over its own and its texture) and `look.ground_reach = 0.35` (how far up it fades). `color_texture` is the ground *with* that colour: GrassKit ▸ Bake ground colour (`await field.bake_ground_color()`, the ground on `ground.color_layers`) renders it; a game rendering its own view sets `field.ground_bake_view` (or calls `GrassGlobals.write_bake_view(look, ground)` before any field draws), never writing GrassKit's globals itself.
- **A ground made of layers gives its colour without rendering anything.** `ground.set_layer_colors(splat_map, [colour of each layer])`, with `GrassGround.mean_color(texture)` to take each colour. A ground that cannot include `grass_ground.gdshaderinc` takes the contact shade as an image: `ground.shade_image()` (red, from 0 to 1), and the game hands it over. `sparse_cut` cuts the sparse grass of a painted edge that fades, so no lone blades are left.
- **The ground is the game's colliders.** «Bake ground» reads them (exact heights and normals); a game with its own height data calls `ground.set_heights_image(image)` (red = metres; 4× quicker than `set_heights(rect, sampler)`). `texel_size` at most a quarter of the terrain's triangles; the inspector warns when a bake gets big. The area follows the colliders (GrassKit ▸ Fit area) or its handles.
- **A change in play is a call, not a rebuild.** Ground: `field.ground_changed(position, radius)`. Look, palette: assign or edit the `GrassLook`. Quality: assign another `GrassQuality`. Graphics options menu in Forward+: `sharp_in_wind` in the quality and in each `GrassSway` (off, it saves graphics card time and leaves a soft trail with TAA, FSR 2 or MetalFX). Off: `enabled = false`.
- **Clearings and trampling are groups.** `clearings` ({group, radius, soft}), `GrassClear3D` nodes (their `changed` signal for the game's flora), `trample_group` (each body's own width with `grass_trample_radius`), `trample_recover` for grass that stands up again. The kit never names a game class.
- **What lands on the grass stains it with a `GrassStainMap3D`.** One node per world, in the middle of the area where something can land (`size_m`), and the last line of the game's ground `fragment()`: `grasskit_ground_stain(world_position.xz, ALBEDO, ROUGHNESS, SPECULAR);` (blades and ground wear the same stain). The game says what and where: `stains.stain(kind, at, radius_m, strength, along)` (`along` is a direction; its length is how much it stretches, never a velocity), `stains.pool(kind, at, radius_m, grow_s)`, `stains.clear()`. Each substance is a `GrassStain` (`.tres`; `stains/`: paint, blood, oil, snow, mud): colour, `climb`, `wet`, `dry_s`, edge, `stay_s` / `fade_s`; by default it stays for good. Over the network, send the call's data: the same call gives the same stain. To try it in the editor, the **Stain** and **Pool** buttons of the inspector. Blood on a floor with no grass is SpillKit.
- **No kit depends on another.** GrassKit has no network: grass is drawn by each peer from the same ground. Nothing is drawn headless or on a dedicated server.
- **The cost is the instanced blades.** Read `field.stats` (blades and draws, in view and by kind) and the quality's cost line (Low / Medium / High buttons in the inspector); lower `density` or `radius` before anything else. A kind adds a draw per cell where it grows; painted-out cells draw nothing. No `instance uniform` (WebGL). With SDFGI or a VoxelGI the blades stay out of the GI (`quality.gi_mode` Disabled, the default) and still receive its light; with a LightmapGI, Dynamic lights them from its probes. A kind's own mesh with levels of detail takes them sooner with a lower `quality.lod_bias` (1, Godot's, by default).

## Tree

```
World
├── Terrain              # collision on the layer of ground.collision_mask
├── Grass                # GrassField3D (ground, look, quality, wind; its cells are internal)
├── Camp                 # in a group a GrassClearing names
├── Stains               # GrassStainMap3D (size_m), if something stains the grass
└── Units/…              # in trample_group
```

Start from `addons/grass_kit/examples/minimal_3d/minimal_3d.tscn` (the minimum: a floor with a collider, a field, and `floor.gdshader` with `grass_ground.gdshaderinc` so the floor meets the far grass) or `grass_3d/grass_3d.tscn`: its path, short grass, flower patches and dry patch were painted with the brushes.

## What belongs where

| Kit | Game |
|---|---|
| Blades, cells, tiers, the shader, the wind's shape | What grass means (hiding, slowing), the weather that sets the wind |
| Reading the ground (rays or heights), the brushes and their maps | The terrain and when it changes; what the person paints |
| Looks, quality presets, `enabled` | The options menu and which look a biome uses |
| Clearings and trampling by group | Which nodes are in those groups |
| The stains: the map, the edge, how they dry and fade | What stains, where it lands, how big, and when it is cleaned |

## Done when

- The field shows no warning; `<scene>_grass_ground.res` is next to the scene; the grass shows in the editor around the 3D view.
- The person knows how to paint: select the field, pick a brush, paint, Ctrl erases, save the scene.
- F6: grass around the camera, none on painted paths, in the clearings or on slopes past `slope_fade`; blades bending around trampling units and standing up again behind them.
- `print(field.stats)` and the quality's cost give the cost; another look changes the colours with the same cells; the wind blends when the weather changes.
- `godot --headless --path grasskit_lab --script res://addons/grass_kit/tests/grass_test_runner.gd` gives `GRASSKIT TESTS PASS` (in the kit repo).

## Anti-patterns

- Writing a person's paths, flower patches or bare patches as code or generated textures: they paint them with the brushes, and can change them.
- A grass mesh per blade or per patch as nodes: thousands of draw calls instead of a few cells.
- Rebuilding the field to change colour or wind: change the look or the wind.
- `alpha_scissor` on plain blades: opaque costs less; keep it for petals and cards.
- A game shader declaring its own wind uniforms instead of including `grass_wind.gdshaderinc`: the grass and the trees sway apart.
- Mixing the crown's normal in `vertex()`, or reading it after the wind: the back of half the cards comes out inside out, and the light flickers with the sway. Use `grass_crown.gdshaderinc` as it is.
- One leaf material shared with a crown by trees of different shapes, or by one model's leaves in objects with different origins: the crown is the model's, one material per model (or the leaves joined into one object).
- **Bake crown** on a material with `bend_from_color`: they use the same red of the vertex colour, so the kit does not bake it.
- Baking a huge map at 0.5 m texels: raise `texel_size` (a quarter of the triangles is enough) or write the heights with `set_heights_image`.
- Decals or quads to stain the grass: they do not follow the blades, and the blood floats. Use `GrassStainMap3D`.
- The terrain's layer missing from `ground.collision_mask`, or units in it: the bake reads the wrong height.
- Moving the GrassField3D away from the origin.
- Sinking the ground with trampling or stains: trampling bends blades. Footprints in mud or snow belong to [godot-ground-kit](../godot-ground-kit/SKILL.md) (Forward+); the game hands it `ground.shade_image()` for the shade of the grass.
