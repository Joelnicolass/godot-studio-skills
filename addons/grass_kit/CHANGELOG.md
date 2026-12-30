# GrassKit changelog

## 0.12.0

- **A wave that runs over the ground:** `GrassWind.show_wave(center, radius, speed, height, width, leans)` lifts the grass and everything that sways with the kit where the crest is, and bends it as it goes by. Call it in every frame while it runs. It ends with a `height` of 0, or on its own a moment after the last call: a level left halfway does not hand its wave to the next one. A shader of your own reads it with `grasskit_wave_offset(xz, above)`, from `field/grass_wind.gdshaderinc`.
- **New global uniforms:** `grasskit_wave` and `grasskit_wave_shape`. The plugin adds them by itself.
- **Tests:** 104.

Nothing to update in your project.

## 0.11.0

- **`sharp_in_wind`**, in `GrassQuality` (the grass) and in `GrassSway` (its `materials`): on, as until now, what the wind moves looks sharp with TAA, FSR 2 and MetalFX. Off, Godot works out each vertex only once and a soft trail is left in the gusts. It can change in play, for a graphics options menu.
  It works for the kit's shaders and for your own with the kit's sway, be they in a file or inside a scene. It only changes something in Forward+.
- **Tests:** 102.

Nothing to update in your project.

## 0.10.1

- **The seed head of `silvergrass` weighs half as much** (`looks/seed_head.obj`: 148 vertices instead of 232), with the same seeds.
- **The sway of the branches is worked out with no angles** (`grass_sway.gdshaderinc`): the same movement with fewer sums per vertex.
- The README tells when it is better not to name `TIME` in a shader of your own.

Nothing to update in your project.

## 0.10.0

- **Sharp wind with TAA, FSR 2 and MetalFX.** The grass, the trees and the plants that the wind moves tell the renderer where they were in the frame before, and no longer leave a trail in a storm. `GrassClock` keeps the shaders' `TIME` on the side of the scripts, and the new global `grasskit_wind_flow` hands it out. There is nothing to turn on. It only works in Forward+, where those kinds of smoothing exist.
- **`grasskit_leaf_sway()`** in `grass_sway.gdshaderinc`: each card of leaves shakes around the point of the branch it grows from, at its own beat. Uniforms `leaf_shake` and `leaf_shake_hz`.
- **`GrassSway.branch_sway`, `branch_hz` and `branch_reach_m`**: how the branches move, in one place for all the `materials`, so the wood of a branch does not part from its leaves.
- **Fix:** the movement of the branches had a seam behind the trunk, where two neighbouring leaves went opposite ways.
- **Tests:** 99.

What to update: open the project once in the editor, so that the plugin adds `grasskit_wind_flow` to Project Settings. In a shader of your own that uses the kit's wind, add `float now = TIME;` to its `vertex()`; without that line it works as before, with a trail if you use TAA or MetalFX.

## 0.9.0

- **`silvergrass` look**: tall, thin grass that bends as a mass and ripples in the wind, with seed heads among the blades. The seed head is `looks/seed_head.obj` (made by `tools/make_seed_head.py`) and works in any other look, as a `GrassMesh`.
- **`GrassGround.sparse_cut`**: where the grass thins out, it cuts it sooner, so no lone blades are left on the soil, which look like sticks. A cell left with no grass is not drawn either.
- **`GrassGround.set_layer_colors(weights, colors)`**: the colour of the root comes from a ground made of layers (a splat map), so the grass grows out of the colour of the soil at each spot. `GrassGround.mean_color(texture)` gives the colour of each layer.
- **`GrassGround.shade_image()`**: the grass's contact shade as an image, for a ground that cannot include `grass_ground.gdshaderinc`.
- **Tests:** 96.

What to update: nothing. `sparse_cut` is 0 by default and the earlier looks look the same.

## 0.8.0

- **Crowns by clumps of leaves.** Each clump of a tree's leaves has its lit side and its shade, instead of the whole crown as one ball. It is baked into the mesh:
  - **Bake crown** button in the inspector, with the size of a clump in metres beside it. It saves the new mesh in a file beside the scene, puts it on the tree and turns `crown_baked` on in its material, in one step of the history. The imported mesh is not touched.
  - `GrassCrown.bake_node(node, clump_m)` and `GrassCrown.bake(mesh, clump_m, surfaces)`: the same from code. The same mesh always gives the same crown.
  - `editor/grass_crown_import.gd`: an Import Script that bakes a `.glb` as it is imported, for all its copies.
  - With the crown in the mesh, many models share one material, and it also works with a StandardMaterial3D (with a limit the README tells about).
- **`sway_leaves_backlit.gdshader`**: the leaves of `sway_leaves.gdshader` with the light that comes through them (`leaf_through`) and the sky's according to where they face (`leaf_sky`). The two functions are in `grass_leaf_light.gdshaderinc`, for the game's shader.
- `crown_baked`, `grasskit_crown_sides()` and `grasskit_crown_shade()` in `grass_crown.gdshaderinc`.
- **`crown_3d` example:** the same tree card by card, as a ball, by clumps, and by clumps against the light.
- **Tests:** 93.

What to update: nothing. `crown_baked` is off by default, and `sway_leaves.gdshader` looks the same as in 0.7.0. Its code moved to `sway_leaves_body.gdshaderinc`: if you had a modified copy of the shader, it keeps working as it was. For your copy, or your own shader, to read a baked crown, add the two lines in the README.

## 0.7.0

- **Stains on the grass.** Paint, blood, oil, snow, mud or whatever the game spills lands on a spot and colours the blades and the ground there, with no seam between the two:
  - `GrassStainMap3D` (node): `stain(kind, at, radius_m, strength, along)` stains, `pool(kind, at, radius_m, grow_s)` leaves a pool that spreads, `clear()` cleans everything at once. `size_m` is the area where something can land, `texel_m` the detail and `max_stains` the limit (past it, the oldest goes).
  - `GrassStain` (Resource): a substance. Colour, how much darker where there is plenty, how far up the blade it goes, wetness, drying, a ragged edge, loose drops, a silhouette of your own and how long it lasts. Drying and fading are optional: by default it stays for good. `stains/` has five ready: `paint`, `blood`, `oil`, `snow`, `mud`.
  - `GrassStainMarks`: the stains as data, with no nodes (`stains.marks`). Each one's edge and turn come from its position and its radius, so the same data give the same on every machine.
  - `grasskit_ground_stain(xz, ALBEDO, ROUGHNESS, SPECULAR)` in `grass_ground.gdshaderinc`: the same stain on the game's ground.
  - The colour replaces the blade's, in the light that comes through it too, so red over green stays red. Where the stain is thin, some blades wear all of it and others none.
  - A stain asked for before the node is ready (from the `_ready()` of a node above it) is drawn as soon as it is.
  - **Stain**, **Long stain**, **Pool** and **Clear** buttons in the inspector, to try it without running the game. Nothing is saved in the scene.
  - Drawn into a small map only when something changes. Forward+, Mobile and Compatibility (WebGL 2), no instance uniform; one more texture in the blade shader (10). In Mobile wet stains shine less: that renderer lights in half precision, and a smoother blade with its back to the sun would come out black. Nothing headless or on a dedicated server.
- **`stains_3d` example:** a click stains, a drag splashes, Shift + click leaves a pool.
- `grasskit_srgb_to_linear()` in `grass_color.gdshaderinc`.
- **Tests:** 84.

What to update:
- **Two new global shader uniforms**, `grasskit_stain_map` and `grasskit_stain_area`. With the plugin enabled they are added to `project.godot` when the editor opens. If they are missing, the kit's nodes declare them on start; only a ground that includes `grass_ground.gdshaderinc` in a scene with no GrassKit node warns that it does not find them.
- For the ground to be stained like the blades, add the `grasskit_ground_stain()` line at the end of its `fragment()`.
- With no `GrassStainMap3D` in the scene, the grass looks as it did in 0.6.1.

## 0.6.1

- The README says how to keep thin cut-outs (needles, ferns) from vanishing with distance, with the import option Godot 4.8 adds.
- `Image.create_empty` in place of `Image.create`, which Godot deprecates.

What to update: nothing.

## 0.6.0

- **The grass out of global illumination** (asked for in the meadow lab, with SDFGI). `GrassQuality.gi_mode` (a `GeometryInstance3D.GIMode`, next to `cast_shadows`) sets how SDFGI, VoxelGI and LightmapGI take the blades; every cell takes it, those made later too, and a change rebuilds the cells. **Disabled by default:** until 0.5.0 the cells were Static, the engine's default, so SDFGI or a VoxelGI bake could take cells that come and go with the camera. With SDFGI or a VoxelGI the blades still receive its light; with a LightmapGI, Dynamic lights them from its probes. Static gives the old behaviour back. `apply_preset()` and the preset buttons leave it as it is.
- The wind particles (`wind/wind_particles.tscn`): each emitter's `gi_mode` is Disabled.
- **A kind's own mesh takes its levels of detail sooner, as an option** (asked for in the meadow lab). `GrassQuality.lod_bias` is a `GeometryInstance3D`'s `lod_bias` for every cell, those made later too, and a change rebuilds the cells: lower takes the coarser levels sooner, higher later. 1 by default, Godot's own, so nothing changes. Godot picks the level by the mesh's own size, not the blade height the kit draws it at, so a mesh made taller than its blades kept its detail too long; the blade height over the mesh's height gives what Godot picks for a mesh made at blade size. Each cell takes one level for all its blades of a kind and switches whole, with no blend. Only a mesh with levels of detail has any (**Generate LODs** on import, on by default); the kit's blade has none. Never below 0, which Godot refuses. `apply_preset()` and the preset buttons leave it as it is.

## 0.5.0

- **Blades rise out of the ground** (asked for in the meadow lab). A blade's root wears the ground's colour and fades into its own colour going up, so the grass grows out of the ground instead of standing on it:
  - `ground_tint` now lays the ground's colour **over** the blade's own colour and texture. Before, a blade with a texture multiplied it by the ground's colour, and its root never looked like the ground. At 1 the root is the ground's colour.
  - `ground_reach` (new, 1 by default): how far up the blade the ground's colour reaches before it gives way to the blade's. 1 fades along the whole blade, as before; 0.3 is a short fade at the root.
  - With **Bake ground colour** the root takes the colour the ground shows right there.
- **The ground under the grass in its shade.** `under_shade` (new, 0 by default): how dark the blades' shade leaves the game's ground under them (`grasskit_ground_color()`), as the bottom of a lawn is. Sunlit soil between the blades stops reading as bare patches. `root_shade` only adds the shade past this one, so a root on that ground is not shaded twice. Bake the ground's colour again after changing it.
- **The grass shades its own bottom, as ambient occlusion does** (asked for in the meadow lab). `root_shade` used to darken each blade from its root to its tip. Now a point of a blade is shaded by how high it stands against the grass's height there (the look's height and the size map), darkest at the ground and none at the top of the grass, and less where the grass grows thin. A short blade under tall grass stays in its shade, and a blade standing alone in sparse grass is lit. The ground's `under_shade` also lightens where the grass grows thin, so it still meets the roots.
- **Fix: `root_shade`, `gust_lighten` and `color_variation` reach every blade.** They were mixed in with the look's palette, so a kind with a texture and a low `palette` got only that share of them: a photo blade at palette 0.3 had 30 % of its root's shade.
- **Blades that do not look alone or stiff.** New look values under **Advanced** in the inspector (Shape and Wind), all 0 by default (the grass looks as before); all together they make the grass look unkempt:
  - `clump_pull`: blades gather towards their clump's heart and grow alike in height, so they read as tufts;
  - `lean_variation`: the rest lean changes from blade to blade;
  - `droop`: a long blade's tip falls under its own weight;
  - `twist`: a blade's flat side turns away from the way it leans, at random;
  - `wind_variation`: each blade takes the wind a little more or less, so a gust does not comb the grass one way.
- **`grasskit_under_cover(xz, grass_here)`** in `grass_ground.gdshaderinc`: how much the drawn blades cover the game's ground there (1 under them, 0 where they have faded to the far colour). The game's ground damps with it what the blades would hide, such as the soil's shine against a low sun and its normal map's relief.
- **Tests:** 68. The ground-colour bake check passes in Forward+, Compatibility and Mobile.

What looks different in your grass:
- A blade with a texture and `ground_tint` above 0, at its root: it now wears the ground's colour instead of the texture tinted by it. To keep it closer to before, lower `ground_tint`. `ground_reach` 1 and `under_shade` 0 look as before.
- The shade of the grass: it now follows the height over the ground, not each blade's own length, and a kind with a texture and a `palette` below 1 now takes all of `root_shade`, `gust_lighten` and `color_variation`. If that grass turns darker or more mottled than you want, lower those three.

## 0.4.0

- **A tree's crown as one volume** (asked for by Agsy), for trees whose crown is cards of leaves. Each card used to be lit on its own and the crown looked mottled, like loose leaves. Now the whole crown has one lit side and one shaded side, like a painted tree:
  - each card's normal turns toward that of a ball filling the crown (`crown_soften`: 0 each card on its own, 1 the whole crown as one ball, the default);
  - the leaves inside are darker and cooler than the ones at the rim (`crown_inner`, `crown_outer`).
  - The defaults are the ones approved in Agsy's runner.
  - It works for any tree or bush made of cards: your own model, one from a pack, or one built in code.
  - **In the editor:** select the tree and press **Fit crown** on top of the inspector. It can be its mesh (a MeshInstance3D or a MultiMeshInstance3D), the tree's instance (a `.glb` or a scene), a node that groups trees or several of these selected together. It measures the box of the leaves of each crown material, on that node and below it, and writes it to the material (`crown_center`, `crown_size`). It is one step of the history and is saved with the material (also when the material is saved inside a mesh's `.tres`). While the tree (or a node above it) is selected, the 3D view draws the crown's ball as three rings, on the leaves inside an instance too and on each tree of a MultiMesh (the first 64).
  - A tree split into several objects makes one crown per material. A flat crown gets the depth of its thinnest side.
  - **Fit crown** leaves alone, and says why:
    - a material whose leaves need different crowns: two models, or one model's leaves in objects with different origins (give each its own material, or join the leaves into one object);
    - a material that lives inside another file: an imported `.glb` (give the leaves a material of their own with **Use External**) or another scene.
  - **From code** (a grove built in code, an import script): `GrassCrown.fit_node(node)`, `GrassCrown.fit(material, mesh)`, `GrassCrown.shared_materials(node)`, `GrassCrown.as_crown(box)`.
  - It is in `sway_leaves.gdshader`. A game's own shader includes `wind/grass_crown.gdshaderinc` (`grasskit_crown_ball()` and `grasskit_crown_spot()` in `vertex()`, each in a varying; `grasskit_crown_normal()` and `grasskit_crown_tint()` in `fragment()`) and can add its own light, such as cloud shadows.
  - The ball and the depth come from where each leaf rests, before the wind: the light does not flicker with the sway. `vertex()` hands over quantities that change in a straight line across the card, so they blend exactly across a card of any size.
  - The normal is mixed in `fragment()`: the back of a card drawn on both sides gets the same light as its front, and a card edge-on to the ball turns from one side to the other with no seam.
  - Material uniforms only: it runs on Compatibility and WebGL 2, the MultiMesh custom data stays free, and every instance (at any scale, a MultiMesh's too) takes its model's crown.
- **`wind_3d` example:** the trees' crowns are now cards of leaves (`leaves.png`), lit as one volume, and the sun comes from the side. The C key shows the difference: card by card or one crown.
- **`GrassSway`:** `bend_m` and `height_m` can go past the end of their slider (4 m and 40 m), for very tall trees.
- **Tests:** 67. The editor check presses **Fit crown**, undoes it, redoes it and saves, also on the root of a `.glb` imported with **Use External**, on a mesh `.tres` with its material inside and with two trees selected. `checks/crown_check.gd` draws the crown in a window, in Forward+, Compatibility and Mobile.

Nothing to update in your project. A leaf material with no `crown_size` looks as before. For a crown of cards to look like one volume: one leaf material per tree model, and **Fit crown**.

## 0.3.1

- **The props look the same on the web.** `sway_leaves`, `sway_solid` and the wind particles (`wind_drift`) now tint, recolor, shade and add moss in linear, as the blades and the ground already did: in Compatibility (the web's renderer), which takes colours as they are, the leaves came out darker and their palette mix off. Forward+ and Mobile draw exactly as before. The example's hills do the same, and the README's ground recipe shows how.

Nothing to update in your project. A game shader of its own that mixes or shades colours can use `grasskit_to_linear()` and `grasskit_from_linear()` from `field/grass_color.gdshaderinc`.

## 0.3.0

- **The wind moves the rest of the world** (`addons/grass_kit/wind/`), from the Agsy runner: trees, bushes, maize, flowers and fences bend, wobble and flutter with the grass's gusts, and pollen, leaves and streaks drift with them. One wind, no other kit needed.
  - `GrassSway` (Resource): how a kind of prop moves (`bend_m` in a full gust at strength 1, `height_m`, `wobble_m`, `wobble_hz`). `prepare(multimesh)` and `write_to(multimesh, i)` put it on each instance (so bark and leaves bend as one); its `materials` (models drawn on their own) get its numbers, in the editor too.
  - `grass_sway.gdshaderinc`: `grasskit_sway(...)` in four layers (bend by the gusts, a wobble of its own, branches, flutter), for any scale, capped at `max_lean` of the height so a gust never breaks a shape. `sway_leaves.gdshader` and `sway_solid.gdshader` ready to use.
  - `wind_particles.tscn` (pollen, leaves, streaks with `wind_drift.gdshader`) to put under the camera; its `GrassWindParticles` root sets the box and `amount_ratio`. The box keeps to the camera's heading, so a camera looking down keeps it.
  - `GrassWindTicker` (Node): moves a wind with no GrassField3D, in the editor too.
  - Example `examples/wind_3d/`.

Nothing to update in your project. To move a game's own prop wind to the kit: its sway shaders include `wind/grass_sway.gdshaderinc`, and its kinds carry a `GrassSway`.

## 0.2.3

- **Its own icons in the editor:** every node and resource of the kit has one, in the kit's colour: they show in the scene tree, in "Add Node" and in the FileSystem. The kit's emblem is in its bar of the 3D view.

Nothing to update in your project.

## 0.2.2

- **A ground painted in the game is freed.** `GrassGround` kept every painted or baked ground in a static list, so the editor would save it with the scene, in an exported game too. A ground painted in the game (burning grass with `ground.paint`) was never freed, and on quit that list crashed the process (exit 134 in the tests). Now only the editor keeps it, with weak references (`GrassGround.edited_grounds()`, `GrassGround.mark_saved()`).
- **Minimal example** `examples/minimal_3d/`: a floor with a collider, a field, the ground baked at start, and `floor.gdshader` with `grass_ground.gdshaderinc` so the floor meets the far grass. Space changes the look.
- **Tests:** 54. The runner fails a test that stops on a script error or made no check at all (it used to count it as a pass), and the process exits with 0.

Nothing to update in your project.

## 0.2.1

- **Bake the ground's colour** (asked by Sacrifice): `await field.bake_ground_color()`, or GrassKit ▸ **Bake ground colour** (undoable).
  - It renders the game's ground from above as `ground.color_texture`, the colour the blades' roots take: only the render layers in the new `ground.color_layers`, without light or fog, as the ground shows under the drawn grass. The field's own blades are hidden meanwhile.
  - `field.ground_bake_view` holds that view of GrassKit's shader globals for a game that renders its own.
  - `GrassGlobals.write_bake_view(look, ground)` writes it before any field draws, so a game never writes GrassKit's globals itself.
- **The same colours in Compatibility.** Compatibility takes `source_color` colours as they are, while GrassKit's shared colours are linear. In Compatibility, the ground under the grass and the far blades' meeting colour came out darker than in Forward+. `field/grass_color.gdshaderinc` converts them by `CURRENT_RENDERER`, so `grasskit_ground_color()` and the blades now give one colour in every renderer.
- **Example:** the walker and the camps are on render layer 2, so the colour bake sees the hills only.
- **Tests:** 52; the editor check (42) bakes from the menu; `checks/bake_color_check.gd` renders the bake in a window (soil on the path, grass colour on the meadow, in Forward+ and Compatibility).

## 0.2.0

Tools for doing it by hand, and the fixes Sacrifice's migration asked for.

- **Brushes in the 3D view.** Select a GrassField3D and the 3D view gets the **GrassKit** menu and four brushes on top, with their settings underneath:
  - **Grass**: where grass grows;
  - **Height**: how tall;
  - **Colour**: the ground's colour under the grass;
  - **Kind**: where a kind of blade grows.

  They paint the ground's own maps, the textures the field draws from.
  - Size, strength, falloff and noise (a ragged edge, fixed in the world); a pen's pressure.
  - Terrain3D's keys: Ctrl (Cmd) erases, Shift smooths, `[` `]` size, `-` `=` strength, Esc puts the brush down.
  - The grass follows the brush, the brush's circle lies on the ground, and the map can show over it.
  - Every stroke is one step of the editor's history. The maps are saved inside the ground with the scene.
- **The menu.** Bake ground, fit the area to the colliders, set up what is missing; fill, clear, import or export the brush's map as a PNG.
- **Handles.** The ground's area has a handle per side: what is painted stays where it is, and the new part is baked. A GrassClear3D has handles for its `radius` and `soft` edge. Every drag undoes.
- **Undo** for Bake ground, area changes, fills, imports, a kind's new name and the quality's presets.
- **Set-up.** A GrassField3D added in the editor sets itself up: a ground fitted to the scene's colliders, the meadow look, medium quality, a wind. When the scene has been saved, it also bakes. Use `set_up()` and `colliders_area()` from code.
- **GrassQuality.** **Low**, **Medium** and **High** buttons, and a live **cost** line in the inspector; `apply_preset()`.
- **Looks.** `looks/`: meadow, autumn, lush, steppe.
- **Painted maps.**
  - `GrassMap`: a texture that keeps its painted image and saves it, also headless.
  - From code: `GrassBrush`, and `GrassGround.paint()`, `fill_map()`, `clear_map()`, `import_map()`, `export_map()`, `map_region()` / `put_map()`.
  - `kind_maps` by a kind's new `GrassMesh.map_name`, so looks that share a name grow their kinds in the same places.
  - `paint_texel_size`.
  - `color_texture`'s alpha covers the look's ground colour.
- **Kinds that grow by a map add their blades** instead of taking a share of the others, so painting flowers thins nothing.
- **Cells skip what is painted out.** Nothing is drawn where the density map is empty, and a kind that grows by a map only where it is painted (the example's flowers: 31 draws instead of 46).
- **The ground under the grass** (from Sacrifice).
  - `grasskit_ground_color()` takes the game's ground to the grass's colour under the drawn blades, keeping some of its relief: `GrassLook.under_grass` and `under_relief`, in the new global `grasskit_under`. Up close the field no longer reads as shaded and patchy.
  - `grasskit_painted_grass(xz)` (globals `grasskit_density`, `grasskit_area`) lets the game's ground show its soil on a painted path.
- **`trample_recover`** (from Sacrifice): trampled grass stands up again over that many seconds, from a trail that fades. A body standing still keeps its spot pressed.
- **`GrassClear3D.changed`** (from Sacrifice): emitted when `radius` or `soft` changes.
- **`GrassGround.set_heights_image(image, rect)`** (from Sacrifice): heights from an image or a PackedFloat32Array. On 1 million texels it takes 0.3 s, against 1.4 s for `set_heights()`.
- **Also on `GrassGround`:**
  - `ray_hit()`: where a ray meets the ground (the brushes aim with it);
  - `resize_area()`, `layout()` / `set_layout()`;
  - `map_empty_in()`;
  - the `map_painted` signal.
- **The plugin** adds missing shader globals each time the editor starts, so an update brings its new ones.
- **Example:** a painted dirt path with short grass along it, flower patches, a dry patch, and trampled grass that stands up again; its ground shows soil on the path.
- **Tests:** 51, and an editor check of 41 that paints, undoes, saves, drags handles and sets a new field up.

## 0.1.0

- **GrassField3D**: grass around the camera on the GPU, in square cells that move with it.
  - Per kind of blade, one shared MultiMesh per tier, each tier a prefix of the same evenly spread blades, so nothing pops.
  - Each cell's bounds fit its ground, so the renderer culls it.
  - Centred on where the camera looks (never farther ahead than it is high), or on a `center` node.
  - `enabled` frees every cell. Nothing is drawn headless or on a dedicated server.
  - In the editor it follows the 3D view's camera within `editor_radius`.
  - `stats`: cells, blades, draws, in total, in view and by kind.
- **GrassGround**: the ground over `area`, in one float texture (height, normal, ground).
  - Baked from the colliders (exact heights) or written from the game's data (`set_heights`).
  - `slope_fade` thins and shortens grass on steep ground.
  - Painted `density_texture` and `size_texture`, and the ground's `color_texture`.
  - `area_changed` for a part changed in play, with the texture uploaded once a frame.
  - `bake_cost()`, and an inspector warning for a big bake.
- **GrassLook**: a `.tres` for each look (a biome, a season, a palette), all uniforms, so swapping looks rebuilds nothing.
  - Shape: heights 0.25 to 0.8 m, width, lean, `align_to_normal`, clumps.
  - Colour: base, tip, variation, the ground's tint, and a colour the far grass and the ground share.
  - Light: translucency, root shade, roundness, view thickening.
  - Wind: response, flutter, gust light.
- **GrassMesh**: kinds of blade mixed by weight (the kit's blade, or any mesh), each a prefix of its share.
  - Size, a mask of where it grows.
  - Albedo, normal and ORM textures, alpha scissor with cut shadows, tint, how much the palette applies, and bending from the vertex colour.
- **GrassWind**: the world's wind, shared through global shader uniforms.
  - Bands of seamless noise travel at its speed, and gusts crest them.
  - Changes blend in over `blend_time` and the pattern never jumps.
  - `time_override` freezes it; it holds with the pause.
  - `grass_wind.gdshaderinc` for any shader; `grass_ground.gdshaderinc` lets the game's ground meet the far grass's colour and carry the gusts' bands.
- **GrassQuality**: density, radius, near and far density, cells, tiers (8), segments (halved at each step out, blended before a switch), `min_blade_pixels`, `near_fade`, shadows; `preset()`, `blades_in_ring()`, `describe()`.
- **Clearings** by group (`GrassClearing`) and by hand (`GrassClear3D`, with its gizmo); **trampling** by group, each body its own width.
- **The blade shader**:
  - Early exits, cheapest first, with one read of the ground.
  - A cubic Bézier blade along the ground's normal, the wind's push and flutter, trampling.
  - LOD rows blended into the coarser shape, view-space thickening, rounded normals tending to the ground's.
  - Width never under `min_blade_pixels`; shorter near the lens and at the ring's edge.
  - No `instance uniform`. Forward+ and Compatibility.
- **Plugin**: gizmos, and GrassKit's shader globals added to Project Settings (only the missing ones).
- **Example** `grass_3d`: three looks (one with flowers), a storm, a crater, trampling, clearings, a ground shader that meets the grass. **Tests**: `grasskit_lab` (31), and an editor check (`GRASSKIT_EDITOR_CHECK=1`).
