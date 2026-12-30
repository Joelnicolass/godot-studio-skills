# <img src="icons/grass_kit.svg" width="32" height="32" alt=""> GrassKit

Grass for 3D worlds, drawn on the GPU around the camera:
- **Painted by hand:** brushes in the 3D view paint where grass grows, how tall, the ground's colour under it and where each kind of blade grows (flowers). Every stroke undoes.
- **Cells:** the blades stand in square cells that move with the camera.
- **Distance:** near cells hold more blades, far ones fewer and wider, and nothing pops.
- **The ground:** read from the game's colliders: exact heights, the slope, and the normal the blades grow along.
- **The wind:** a shared wind moves them, and the game's ground, trees or particles can read the same wind.
- **Stains:** paint, blood, oil, snow or mud that lands in play and colours the blades and the ground in the same place.
- **Crowns as one volume:** a tree whose crown is cards of leaves is lit as one ball, with a lit side and a shaded side, instead of card by card.
- **Crowns by clumps:** or each clump of leaves with its own light and shade, baked into the mesh with a button, and leaves that glow against the light.
- **The blades:** the kit's own blade, or any mesh with PBR textures, mixed by weight.

There is no network, no game rule and no autoload, and GrassKit depends on no other kit.

```bash
./install.sh --addon /path/to/godot-project grass_kit
```

Enable the **GrassKit** plugin. It brings the tools in the 3D view, and adds GrassKit's global shader uniforms to Project Settings (only the ones missing, also after an update). The nodes work without it.

**Examples:**

- `examples/minimal_3d/minimal_3d.tscn`: the minimum, a floor and a field (below, [Minimal example](#minimal-example)).
- `examples/grass_3d/grass_3d.tscn`: hills of grass with:
- a dirt path painted with the brushes, short grass along it, flower patches and a dry patch;
- a walker trampling a path that stands up again behind it;
- camps cleared by group, and a hand-placed clearing;
- a mound too steep for grass;
- a ground that meets the grass, near and far.

`examples/stains_3d/stains_3d.tscn` stains the grass: a click stains, a drag splashes that way, Shift + click leaves a pool that spreads, 1 to 5 change the substance and Space cleans.

`examples/crown_3d/crown_3d.tscn` sets the same tree four times: card by card, one ball, by clumps, and by clumps with the light coming through the leaves. Space moves the sun from the front to the back.

`grass_3d` keys:
- **1 2 3:** quality.
- **L:** the next look (summer, autumn, flowers).
- **T:** a storm rising or calming.
- **G:** grass off and on.
- **C:** a crater under the mouse.

## Start

1. **Add a GrassField3D** to the world, at the origin. It sets itself up:
   - a ground fitted to the scene's colliders;
   - the meadow look;
   - medium quality;
   - a wind.

   When the scene has been saved, it also bakes the ground. Otherwise use **GrassKit ▸ Bake ground** once it is saved. The grass shows around the 3D view's camera.
2. **Select it.** The 3D view gets the **GrassKit** menu and four brushes on top, and the brush's settings underneath.
3. **Paint.** Pick a brush and paint on the ground; Ctrl (Cmd on a Mac) erases. The grass follows the brush, so you see what you paint wherever it is.
4. **Save the scene.** The painted maps are kept inside the ground's file, `<scene>_grass_ground.res`.

To change the look, pick another `.tres` from `addons/grass_kit/looks/` (meadow, autumn, lush, silvergrass, steppe) or duplicate one and edit it. To change the cost, press **Low**, **Medium** or **High** in the quality's inspector and read the cost line under the buttons.

## Minimal example

`examples/minimal_3d/minimal_3d.tscn` (F6): a 100 × 100 m floor with a collider and a field of grass around the camera. Space changes the look.

```
Minimal3D (minimal_3d.gd)
├── Environment, Sun, Camera
├── Floor (StaticBody3D)
│   ├── Shape            # BoxShape3D: the grass reads the ground from here
│   └── Mesh             # its material uses floor.gdshader
└── %GrassField3D        # ground (default area), look = meadow.tres, quality (medium), wind
```

The script bakes the ground when the scene starts. A game does not need it: you press **Bake ground** in the editor, paint and save, and the ground comes baked in its file.

```gdscript
# minimal_3d.gd (the essentials)
@onready var field: GrassField3D = %GrassField3D


func _ready() -> void:
	await get_tree().physics_frame  # a collider is in the physics space one frame after it enters
	field.bake_ground()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_accept"):
		field.look = LOOKS[(LOOKS.find(field.look) + 1) % LOOKS.size()]  # uniforms only: nothing is rebuilt
```

The floor meets the far grass without a seam because its shader includes `grass_ground.gdshaderinc`:

```glsl
// floor.gdshader
shader_type spatial;

#include "res://addons/grass_kit/field/grass_ground.gdshaderinc"

uniform vec3 soil_color : source_color = vec3(0.33, 0.27, 0.18);

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	ALBEDO = grasskit_ground_color(soil_color, world_position.xz, 1.0);
	ROUGHNESS = 0.95;
}
```

## Paint by hand

| Brush | Paints | Ctrl (Cmd) |
|---|---|---|
| **Grass** | Where grass grows (a path, a bare patch) | No grass |
| **Height** | How tall it grows: the bar's **Height** against the look's (0.5 = half as tall) | Back to the look's height |
| **Colour** | The ground's colour under the grass, in the bar's colour picker | Back to the look's ground colour |
| **Kind** | Where the kind picked in the bar grows (flowers among the blades) | Not here |

**Shift** smooths any map under the brush.

The bar under the 3D view:
- **Size**, **Strength** (how far one dab goes), **Falloff** (how much of the radius fades out).
- **Noise**: a ragged edge, fixed in the world, so going over a place grows one natural patch.
- **Erase**: erase without holding Ctrl.
- **Map**: shows the brush's map over the ground. Green has grass and red has none; blue is shorter, orange taller; the colour itself; magenta where the kind grows.
- The map's size and the blades in view.

A tablet pen's pressure scales the strength.

| Key over the 3D view | Does |
|---|---|
| Left button | Paint |
| Ctrl / Cmd + left button | Erase |
| Shift + left button | Smooth |
| `[` `]` | Brush smaller, bigger |
| `-` `=` | Strength down, up |
| Esc | Put the brush down (the view selects again) |

These are the keys Terrain3D uses, so they will be familiar.

**The GrassKit menu:**
- **Bake ground**.
- **Fit area to the colliders**: the area follows the scene's colliders. What is painted stays where it is, and the new parts are baked.
- **Set up what is missing**.
- For the brush's map:
  - **Fill** with the brush's value: no grass everywhere when Erase is on, then paint where it grows;
  - **Clear**: back to never painted;
  - **Import from a PNG…**;
  - **Export to a PNG…**, to edit it in Krita or Photoshop and import it back.
- **Bake ground colour**: renders the game's ground from above as `color_texture` (below).
- **Show the painted map**, and **Shortcuts**.

**Handles in the 3D view:**
- The ground's area has a handle on each side. Dragging one moves that side, keeps what is painted where it is, and bakes the new part.
- A `GrassClear3D` has handles for its `radius` and its `soft` edge.

Every stroke, fill, import, bake, area change and handle drag is one step of the editor's history (Ctrl+Z, Ctrl+Shift+Z). Project ▸ Tools ▸ **GrassKit: Bake the open scene** bakes every field of the scene.

**Where the maps live.** A map is a `GrassMap`: a texture that keeps its painted image and saves it inside the ground's file. A texture made elsewhere also works: set `density_texture`, `size_texture`, `color_texture` or a `kind_maps` entry in the inspector. The first stroke over it paints a copy kept in the ground, and the file stays as it was. A new map has `paint_texel_size` metres a texel (0.25 by default, never more than 2048 a side).

## In the game

| You want to | Write |
|---|---|
| Swap the biome, season or a god's palette | `field.look = autumn` (a `.tres`), or `field.look.tip_color = …`: uniforms only |
| Raise a storm | `field.wind.strength = 1.3`, `field.wind.direction = …`: it blends in over `blend_time` |
| Let the player pick a quality | `field.quality = GrassQuality.preset(GrassQuality.Level.LOW)` |
| Turn grass off from the options | `field.enabled = false`: every cell is freed |
| A crater or a mound changed the ground | `field.ground_changed(position, radius)`: reads the colliders again there |
| Write the ground from the game's own data | `field.ground.set_heights_image(heights)` (red = metres), or `set_heights(rect, func(x, z): return terrain.height_at(x, z))` |
| Burn or wear the grass in play | `field.ground.paint(GrassGround.DENSITY, Vector2(x, z), brush)` with a `GrassBrush` (`mode = GrassBrush.Mode.ERASE`) |
| Clear grass around buildings or spawns | `clearings`: a `GrassClearing` {group, radius, soft}; or a `GrassClear3D` node (its `changed` signal tells the game) |
| Let units push the grass aside | `trample_group`, `trample_radius` (or `grass_trample_radius` on the unit), `trample_recover` (s) for it to stand up again |
| Centre the grass on what an RTS camera follows | `field.center = unit` |
| Aim at the grass with the mouse | `field.ground.ray_hit(camera.project_ray_origin(at), camera.project_ray_normal(at))` |
| Move trees, particles or the ground with the same wind | `#include "res://addons/grass_kit/field/grass_wind.gdshaderinc"` |
| Make the ground meet the grass, and show soil on a painted path | `#include "res://addons/grass_kit/field/grass_ground.gdshaderinc"` |
| Make blades rise out of the ground: the root wears its colour and fades into the blade's | **Bake ground colour**, then `look.ground_tint = 1.0`, `look.ground_reach = 0.35` |
| Darken the ground between the blades, as the bottom of a lawn | `look.under_shade = 0.45` (next to `root_shade`), and bake the ground's colour again |
| See what it costs | `print(field.stats)`, `field.quality.describe()` |

## The ground (`GrassGround`)

Where grass grows and how high the ground is, over `area`.

- **Heights.**
  - `bake()` (Bake ground, or `field.bake_ground()` from code) casts a ray down at every texel against `collision_mask`. It keeps the exact height, the ground's normal and whether there was ground, all in one float texture (`data`), so a blade reads it once.
  - A game with its own height data writes it with `set_heights_image(image, rect)`: the image's red is the height in metres, NAN where there is no ground. Heights in a PackedFloat32Array make an image with `Image.create_from_data(w, h, false, Image.FORMAT_RF, heights.to_byte_array())`. On 1 million texels it takes about 0.3 s, against 1.4 s for `set_heights(rect, sampler)`, which calls `func(x, z) -> float` per texel.
- **Resolution.** Keep `texel_size` at most a quarter of the terrain's triangles, and a root sits within 5 cm of the exact ground, even on rough, steep slopes (`test_roots_sit_on_the_ground` measures it at 30° and 60°). On a plane the reading is exact at any slope; the error only comes from the creases between triangles.
- **Size.** `bake_cost()` says how many rays a full bake casts and how many megabytes it keeps (16 bytes a texel), and the inspector warns above 64 MB. A 2560 m map at 0.5 m is 26 million rays and 400 MB; at 2.5 m it is 16 MB.
- **Slopes.** `slope_fade` (degrees): from the first, blades thin and shorten; past the second, none. Blades grow along the ground's normal at their base (`look.align_to_normal`) and turn up towards the tip. Their width lies on the slope, so no base sinks into a hillside.
- **Painted maps**, stretched over `area` (the brushes paint them; `paint()`, `fill_map()`, `clear_map()`, `import_map()`, `export_map()` from code):
  - `density_texture` (red): white = grass, black = none.
    - `sparse_cut` cuts the grass where the map leaves it thinner than that value, down to none at a quarter of it. Without it, an edge that fades little by little leaves lone blades on the soil, which look like sticks.
  - `size_texture` (red): 0.5 = as the look says, black = flat, white = twice as tall.
  - `color_texture`: the ground's colour, which goes into the blades' base. Its alpha is how much it covers the look's `ground_color`. It should be the ground **as it shows with GrassKit's colour under the grass** (below), so the roots match what shows between them:
    - **GrassKit ▸ Bake ground colour**, or `await field.bake_ground_color()`, renders it from above. It sees the render layers in `color_layers` (keep props, units and trees off them), without light or fog, and with the field's own blades hidden.
    - A game that renders its own view sets `field.ground_bake_view = true` around that render. Before any field draws, it calls `GrassGlobals.write_bake_view(look, ground)`. Either way the game's ground shader shows the colour under the grass, and the game never writes GrassKit's globals itself.
    - Any other texture works too, such as the game's albedo map.
    - A ground made of layers (a splat map) does it without rendering anything: `ground.set_layer_colors(weights, colors)`, with the colour of each layer. `GrassGround.mean_color(texture)` takes it from its texture:

      ```gdscript
      ground.set_layer_colors(splat_map, [GrassGround.mean_color(mud), GrassGround.mean_color(leaves)])
      ```
  - `kind_maps`: where each kind with a `map_name` grows (red).
- **Moving the area.** `resize_area(rect)` moves its edges keeping the heights and the maps where they are in the world. It is what Fit area and the handles use.
- **Changes in play.** Baking or writing heights emits `area_changed(rect)` at once. The field gives new bounds only to the cells there. Painting emits `map_painted(map)`. Either way, the textures go to the GPU once at the end of the frame, however many changes they had.

## The look (`GrassLook`)

A `.tres` to duplicate and edit in the inspector; a game keeps several (a meadow, a desert, snow, flowers) and swaps them in play. `looks/` has five to start from: meadow, autumn, lush, steppe and silvergrass.

**silvergrass** is tall, thin, waving grass with seed heads. Its blades are 1 cm wide, so it asks for another quality and another wind than the other looks:

| Resource | Values to start from |
|---|---|
| `GrassQuality` | `density` 420, `near_radius` 4, `far_density` 0.2, `cell_size` 4, `min_blade_pixels` 1.2, and the shortest `radius` that will do (12 m in a forest) |
| `GrassWind` | `strength` 0.5, `speed` 2.5, `scale` 14 |
| `GrassGround` | `sparse_cut` 0.4 if the grass ends little by little against a path |

700 blades of 0.8 cm per m² look the same as 420 of 1.1 cm, and cost almost twice as much.

- **Shape:** `height_range` (0.25 to 0.8 m by default, right for an RTS), `width`, `tip_width`, `lean`, `align_to_normal`, `clump_size`. Blades in a clump are taller near its heart, lean out of it and share its shade. Four more under **Advanced**, all 0 (off) by default, keep blades from looking alone and stiff; all together they make the grass look unkempt, so turn them up one at a time:
  - `clump_pull`: the blades gather towards their clump's heart and grow alike in height, so they read as tufts;
  - `lean_variation`: how much the rest lean changes from blade to blade;
  - `droop`: a long blade's tip falls under its own weight;
  - `twist`: a blade's flat side turns away from the way it leans, at random, so blades catch the light at different angles.
- **Colour:**
  - `base_color` and `tip_color`, with `color_variation`;
  - `ground_tint` (how much of the ground's colour the root wears, over the blade's own colour and texture: 1 = the root is the ground's colour), `ground_reach` (how far up the blade it reaches before giving way to the blade's colour: 1 = all along it, 0.3 = a short fade at the root) and `ground_color` (where the ground has no colour map);
  - `fade_to_ground` and `far_grass` (where the far grass and the game's ground meet, below);
  - `roughness`.
- **Light:** `translucency` (light through the blades from behind, more at the thin tip), `root_shade` (how dark the bottom of the grass is where it grows thick: the blades shade each other as ambient occlusion would, by how high each point stands against the grass's height there, so a short blade under tall grass stays dark), `roundness` (a blade's normal turns out at its edges), `view_thicken` (blades seen edge-on widen, so a field never looks thin from the side).
- **Wind:** `wind_response`, `wind_variation` (under **Advanced**, 0 by default: how much it changes from blade to blade, so a gust does not comb the grass one way), `flutter` (each blade's own shiver across the wind), `gust_lighten` (gusts lighten the tips and their shine, so waves read from far away).
- **Ground under the grass:**
  - `under_grass` (0.6): how much the game's ground takes the grass's colour under the drawn blades, so what shows between them reads as more grass, not bare mottled ground;
  - `under_relief` (0.35): how much of the ground's own light and dark it keeps there;
  - `under_shade` (0): how dark the blades' shade leaves the ground under them, as the bottom of a lawn is. Sunlit soil between the blades stops reading as bare patches, and `root_shade` only adds the shade past this one, so a root on that ground is not shaded twice. Both lighten where the grass grows thin.
- **Meshes:** the kinds of blade (below).

Every value is a shader uniform: another look, or a changed value, rebuilds nothing. Only other meshes, or other weights, build the field's meshes again.

## Kinds of blade (`GrassMesh`)

`look.meshes` mixes kinds of blade by `weight`: say 90 % the kit's blade, 8 % a tuft, 2 % a flower. Empty means the kit's blade alone.

- **The mesh.** `mesh` is any mesh, such as a `.glb` from Blender: y up, the root at y 0. It is scaled to the look's blade height (times `size`) and turned at random. Its base grows along the ground's normal and its tip stays upright. The wind and trampling bend it more the higher a vertex is, or by its vertex colour's red with `bend_from_color`. Empty = the kit's blade, a cubic Bézier curve. An imported mesh keeps its levels of detail, and the quality's `lod_bias` says how soon the cells take them.
- **Material.**
  - `albedo_texture`, `normal_texture`, `orm_texture` (occlusion, roughness, metallic);
  - `tint`;
  - `alpha_scissor` for cut-out petals or cards. It uses the cut shader, and the blade's shadow is cut too. Keep it 0 for plain blades: opaque costs less. Thin shapes: see [thin cut-outs](#thin-cut-outs-far-away).
- **The palette.** `palette` is how much the look's colours tint the kind: 1 for blades, 0 for a flower with its own colours.
- **Where.**
  - `map_name` is the name of the ground's painted map for this kind. The **Kind** brush paints it, and names the kind on its first stroke. Looks that share a name grow their kinds in the same places, such as flowers in summer and in autumn. A name with no map painted yet grows everywhere.
  - `mask_texture` is a texture of its own (red over the ground's area), used when the ground has no map by that name.
- **How they share the blades.**
  - Kinds that grow everywhere split one shared sequence by a fixed roll on their weights, so each is a prefix of its own share and the density still changes smoothly with distance.
  - A kind that grows by a map has points of its own and adds its share where it grows: painting flowers leaves the rest of the meadow as dense.
  - A cell draws such a kind only where its map is painted.
- **To copy:** `examples/grass_3d/flower.tres` is a flower made this way: `flower_mesh.tres`, `flower_petals.png`, alpha scissor 0.5, palette 0, `map_name` "flower". The example's flowers look grows it in the painted patches.

## The wind (`GrassWind`)

The world's wind, shared: the field ticks it, and any shader can read it.

- **Settings:** `direction`, `strength` (0 calm, 1 a storm), `speed` (how fast the bands travel), `scale` (a band's size) and `noise` (a seamless texture; empty = the kit's).
- **No jumps.** The pattern's position is carried frame by frame, so a new direction or speed never makes the field jump. A new direction or strength is reached over `blend_time`.
- **Frozen.** `time_override` (0 or more) freezes it, for tests and screenshots.
- **Pause.** It moves with the field's processing, so it holds while the tree is paused (default process mode). Set the field to process always to keep it blowing.
- **Shared.** Several fields can share one wind; it moves once a frame.
- **In the blades.** A steady breeze plus gusts where the noise's bands crest. Each blade also shivers across the wind at its own phase, and gusts lighten the tips they pass.
- **For other shaders.** `field/grass_wind.gdshaderinc` gives `grasskit_wind_wave(xz)` (0..1), `grasskit_wind_gust(xz)` and `grasskit_wind_push(xz)`.
- **Sharp with TAA and MetalFX.** Those kinds of smoothing use the frames before and need to know how far each thing moved; if they do not, the leaves leave a trail. The kit tells them by itself (Forward+; `GrassClock`). A shader of your own needs one line, `float now = TIME;`, written in `vertex()` itself: if `TIME` is only inside a function, Godot does not find out that the mesh moves. It adds work for the graphics card: measured in a dense wood at 1600×900 (Apple M4), 3.5 ms for 225,000 blades of grass. What hardly sways, like a trunk, does not need it: if its shader names `TIME` nowhere, not in `fragment()` either, Godot draws it only once and no trail is seen.
- **Sharp or cheap, for the player to choose.** `sharp_in_wind` turns that double work off: in the quality of the grass (`GrassQuality`) and in each kind of prop (`GrassSway`, for its `materials`). The gusts are still the same for all. It can change in play, from an options menu: `field.quality.sharp_in_wind = false`, `tree_type.sway.sharp_in_wind = false`. The first change compiles the shaders and may stall for an instant. It only changes something in Forward+, where those kinds of smoothing exist, and the editor always draws sharp. Off, the `TIME` of a shader of your own becomes the wind's clock: it is 0 with the wind frozen (`time_override`).
- **A wave.** `GrassWind.show_wave(center, radius, speed, height, width, leans)`, in every frame while it runs, lifts the grass and everything that sways with the kit where the crest is and bends it as it goes by. A `height` of 0 ends it, and with no one calling it goes away on its own in a quarter of a second. The ground is the game's to lift. A shader of your own reads it with `grasskit_wave_offset(xz, above)`. A tree at the edge of the screen may vanish for an instant as it goes up: give its `MeshInstance3D` or `MultiMeshInstance3D` an `extra_cull_margin` as tall as the wave (the grass does it by itself).
- **With no field.** A world whose trees or particles sway with no GrassField3D: a `GrassWindTicker` node with the wind moves it every frame (in the editor too).

## Trees, plants and particles in the wind (`wind/`)

The same wind moves the rest of the world: trees, bushes, maize, flowers and fences bend and sway with the grass's gusts, and pollen, leaves and streaks drift with it. Everything is in `addons/grass_kit/wind/` and runs on Compatibility and WebGL 2 (no uniform per instance).

**How a kind of prop moves: `GrassSway`** (a Resource, one per kind, on the game's own type: `@export var sway: GrassSway`). Its numbers live there only.

| | |
|---|---|
| `bend_m` | How far the top bends away in a full gust at the wind's strength 1 (less in a breeze; 0: still, like a rock) |
| `height_m` | The height where it moves fully; lower parts move less (by the square). The lean is capped at `max_lean` (a material uniform, 0.45) of this height |
| `wobble_m`, `wobble_hz` | A back-and-forth of its own at strength 1 (up to half again in a gust), each model at its own phase |
| `branch_sway`, `branch_hz`, `branch_reach_m` | Only for `materials`: how far the branches sway around the trunk, their beat, and how far from the trunk they move fully. Written to all of them, so the wood goes with its leaves. With `branch_sway` at −1 each material keeps its own |
| `sharp_in_wind` | Only for `materials`: sharp in the wind with TAA, FSR 2 or MetalFX (the default), or cheaper and with a soft trail. See "Sharp or cheap" in The wind |
| `materials` | Materials of models of this kind drawn on their own: it writes its numbers to them, in the editor too |
| `custom_data() -> Color` | What the shaders read: x wobble, y rate, z bend, w height |
| `static prepare(multimesh)`, `write_to(multimesh, i)` | Many models: the sway per instance, so a tree's bark and leaves (two materials) bend as one |
| `apply_to(material)` | One material from code (what `materials` does for its list) |

```gdscript
GrassSway.prepare(multimesh)          # before instance_count
multimesh.instance_count = spots.size()
for i in spots.size():
	multimesh.set_instance_transform(i, spots[i])
	tree_type.sway.write_to(multimesh, i)
```

`prepare` also turns on white instance colours: in Compatibility, Godot (4.7 and 4.8) hands a MultiMesh's custom data to `COLOR` when it has no instance colours. A batcher that asks for each instance's custom data with a hook can be given `func(prop, part): return <the prop's kind>.sway.custom_data()`.

**The shaders.** The model's foot must be at its origin: the bend grows from there. Any scale works, even a different one on each axis.

- `sway_leaves.gdshader`: leaves, petals, maize, tufts (cards cut by the texture's alpha, both sides drawn). Optional two-colour `recolor`; `gust_lighten` makes passing gusts read as bright bands. Leaves also have, as material uniforms, `branch_sway` (the crown's outer parts bob around the trunk) and `flutter` (a quick ripple along the plant). Both are shares of each kind's bend, so one material shared by a tall and a short kind stays light on the short one.
- `sway_leaves_backlit.gdshader`: the same leaves and the same uniforms, with the light that comes through them (below, [The light of the leaves](#the-light-of-the-leaves-grass_leaf_lightgdshaderinc)).
- `sway_solid.gdshader`: bark, stems, fences, rocks, with optional moss on the faces that look up. Branches and flutter stay at 0, so bark moves exactly with its leaves.
- `grass_sway.gdshaderinc` for the game's own shaders: `VERTEX = grasskit_sway(VERTEX, COLOR, MODEL_MATRIX, INSTANCE_CUSTOM, gust);` and `grasskit_sway_shade(MODEL_MATRIX)` (a shade per model). With `bend_from_color`, a tuft bends by its vertex colour's red (0 root, 1 tip) instead of its height. Bent, the top dips a little, so it arcs.
- `grasskit_leaf_sway(VERTEX, anchor, turn, COLOR, MODEL_MATRIX, INSTANCE_CUSTOM, gust)`, from the same file: for leaves drawn as cards whose mesh knows where each one grows from (`anchor`, in `CUSTOM0` for instance). That point goes with the plant and the card turns around it, so the leaf shakes without coming off its branch. `turn` is a random number per leaf (0 to 1); `leaf_shake` (degrees) and `leaf_shake_hz` are uniforms of the material.
- The phase and the shade come from where a model stands, to a quarter metre: for props that stand still (one that moves changes its phase as it goes).

**Wind particles.** Put `wind/wind_particles.tscn` under the camera: pollen, small leaves and streaks born in a box around it, in world space (the camera runs through them), drifting with the wind's push and showing more in a gust. The box turns with the camera's heading, never its pitch, so a camera looking down keeps it; streaks face the camera. Its root, a `GrassWindParticles`, sets for all three emitters `box_center_m`, `box_half_m` (x right, y up, z back: -z is ahead) and `amount_ratio`, which a quality setting can scale; each copy has its own. Each emitter's `wind_drift.gdshader` material keeps its look: speeds, size, colour (as picked) and fade; the cards use `soft_dot.png`.

Example: `examples/wind_3d/wind_3d.tscn`: a grove in MultiMeshes with a GrassSway per kind, a lone tree whose materials are in the trees' GrassSway, crowns of leaf cards lit as one volume, and the particles under the camera. Space: a breeze or a storm. C: the crowns as one volume, or card by card.

### The crown as one volume (`GrassCrown`)

Many trees' crowns are cards of leaves: squares with a leaf texture cut by its alpha, each one turned its own way. Each card is lit by its own normal, so the crown looks mottled, like loose leaves. With a crown, `sway_leaves.gdshader` lights the whole crown as one ball:
- **The normal:** each card's turns toward that of a ball filling the crown. So the crown has one lit side and one shaded side, like a painted tree.
- **The depth:** the leaves inside are darker and cooler than the ones at the rim.

It works for any tree or bush made of cards: your own model, one from a pack, or one built in code. The leaves are drawn with `sway_leaves.gdshader` or with the game's own shader (below).

**In the editor:**
1. One leaf material per tree model: the crown is the model's.
2. Select the tree and press **Fit crown** on top of the inspector. It can be:
   - its mesh (a MeshInstance3D, or the MultiMeshInstance3D that draws it);
   - the tree's instance (a `.glb` or a scene);
   - a node that groups trees;
   - several of these, selected together.

   The button measures the box of the leaves of each crown material, on that node and below it (only those surfaces, not the trunk), and writes it to the material. Under the button it says which crown each material has.
3. While the tree (or a node above it) is selected, the 3D view draws the crown's ball as three rings; on a MultiMeshInstance3D, on each tree (the first 64).

Each press is one step of the history (Ctrl+Z), and the crown is saved with the material. Every instance that material draws takes it, in any place and at any scale, a MultiMesh's too. A flat crown (all its leaves in one plane) gets the depth of its thinnest side, so it still has a ball (`as_crown`).

- **A tree split into several objects** (the leaves in two meshes, at the same place in the model): the leaves of one material make one crown.
- **Two models with the same leaf material** (common in a pack), **or one model's leaves in objects with different origins**: each needs another crown, so **Fit crown** leaves that material alone and says why. Give each model its own leaf material, or join the leaves into one object.
- **A `.glb`:** the leaves come with the model's material, kept inside the imported file, where whatever is written to it is not saved. Give them your crown material as a file of its own in the import settings: the material, **Use External**, with a `.tres` that uses `sway_leaves.gdshader`. A surface override on the mesh in an inherited scene works too. If a crown material lives inside the `.glb` (an import script put it there), **Fit crown** leaves it alone and says so.
- **A material that lives inside another scene** (the tree is an instanced scene and its material is saved in it): **Fit crown** leaves it alone, because saving this scene would not save it. Open that scene and fit it there.
- **A material saved inside the mesh** (a mesh `.tres` with its material inside): **Fit crown** fits it, and saving the scene keeps it in the mesh's file.

For a big crown, of many cards, see also [The crown by clumps](#the-crown-by-clumps-bake-crown).

| Material uniform | |
|---|---|
| `crown_center`, `crown_size` | The crown's box in the model's space (m); the ball fills it, so a tall crown or a wide one gets a ball of its shape. **Fit crown** writes them. With no size (0, the default) there is no crown: the material looks as before |
| `crown_soften` | 0: each card with its own normal; 1: the whole crown as one ball, the painted look (1; a little less lets each card's own light show through) |
| `crown_inner` | Multiplies the colour of the leaves inside: darker and cooler |
| `crown_outer` | Multiplies the colour of the leaves at the rim: lighter and warmer |

**From code** (a grove built in code, as in the example; an import script):

| `GrassCrown` | |
|---|---|
| `fit_node(node) -> int` | What **Fit crown** does: each crown material of the node and of the ones below it, fitted to the leaves it draws. It leaves out the ones whose leaves need different crowns |
| `fit(material, mesh, surface = -1) -> AABB` | Writes the mesh's box (one surface or all of it) to the material |
| `measure(mesh, surface = -1) -> AABB`, `measure_node(node)` | The box, without writing it |
| `shared_materials(node)` | The crown materials whose leaves need different crowns (two models, or leaves in objects with different origins) |
| `write(material, box)`, `box_of(material) -> AABB` | Write and read the crown; an empty box takes it away |
| `as_crown(box) -> AABB` | The box as a crown: a flat box gets the depth of its thinnest side (what `write` and `fit` store) |
| `is_crown(material)`, `materials_of(node)`, `crown_nodes(node, at_most = 0)` | Whether a material draws a crown, a node's crown materials with their surfaces, and the nodes with crown leaves on a node and below it (the first `at_most`; 0, all) |

**In the game's own shader**, for instance to add cloud shadows or other light:

```glsl
#include "res://addons/grass_kit/wind/grass_crown.gdshaderinc"
varying vec3 crown_ball;
varying vec3 crown_spot;

void vertex() {
	crown_ball = grasskit_crown_ball(VERTEX, MODEL_MATRIX);  // before the wind moves VERTEX
	crown_spot = grasskit_crown_spot(VERTEX);
	float now = TIME;  // so that Godot knows that it moves
	float gust = 0.0;
	VERTEX = grasskit_sway(VERTEX, COLOR, MODEL_MATRIX, INSTANCE_CUSTOM, gust);
}

void fragment() {
	...
	ALBEDO = grasskit_from_linear(color * grasskit_crown_tint(crown_spot));
	NORMAL = grasskit_crown_normal(NORMAL, crown_ball, VIEW_MATRIX);
}
```

- **Before the wind.** The ball and the depth come from where each leaf rests: a ball that moved with the sway would make the light flicker.
- **Two varyings.** `vertex()` hands over quantities that change in a straight line across the card (where the leaf is in the ball, and the ball's normal before it is made unit length), so they blend exactly across a card of any size; `fragment()` measures and normalises them. The normal goes to the world by the inverse transpose of the model: right at any scale, a MultiMesh instance's too.
- **In `fragment()`.** The normal is mixed there because Godot has already turned the normal of each card's back. The crown takes the side of each card that faces out of it, so the front and the back on one side get the same light; where a card is edge-on to the ball, that side fades out gradually, with no seam. Mixed in `vertex()`, half the cards (the ones showing their back) would look inside out again.
- **The wrapped light stays.** `sway_leaves` keeps `diffuse_lambert_wrap`; its `roughness` (0.9) says how far the light wraps, so lowering it marks the edge between light and shade more.
- **Web.** Material uniforms only: it runs on Compatibility and WebGL 2, and the MultiMesh custom data stays free for the game.

### The crown by clumps (**Bake crown**)

A real tree is not a ball: it is a heap of clumps of leaves, each with its lit side and its shade. **Bake crown** finds those clumps and leaves them in the mesh: the normal of each leaf comes from its clump, and the red of the vertex colour says how much light reaches it.

**Which one to pick:**

| | |
|---|---|
| Card by card (no crown) | Tufts and small bushes, of a few cards |
| One ball (**Fit crown**) | Round crowns, small or distant trees, a painted look. It does not touch the mesh. One material per model |
| By clumps (**Bake crown**) | Big trees seen up close, uneven crowns, hundreds of cards. Many models with a single material. With a StandardMaterial3D too |

**In the editor:**
1. Save the scene. Select the tree (the same as with **Fit crown**).
2. Beside the button, set the size of a clump in metres: how wide the leaves are around the tip of a branch. It starts at a quarter of the crown.
3. Press **Bake crown**. The new mesh goes in a file beside the scene (`<scene>_<node>_crown.res`), the tree starts using it and its material turns `crown_baked` on. The imported mesh is not touched.
4. To make it show more, put `sway_leaves_backlit.gdshader` on the material. With `sway_leaves.gdshader` the light wraps further and the clumps look soft; lowering `roughness` marks them. In Mobile, `sway_leaves.gdshader` also leaves the shade slightly bluer than in the other renderers; the backlit version does not.

Ctrl+Z goes back to the mesh from before (the file stays). Pressing it again with another size writes the same file. **Fit crown** after baking goes back to a single ball.

- **An instanced `.glb`:** what is inside is not saved in your scene, so the button does not touch it and says so. The best is to bake it on import: in Import, set **Import Script › Path** to `addons/grass_kit/editor/grass_crown_import.gd` and reimport. Every copy takes it. For another clump size, a script of yours that extends it and changes `clump_m`. For a single copy, turn on **Editable Children**.
- **With a StandardMaterial3D** (cut by alpha and with **Cull Mode** on Disabled): it works, with no wind and one limit. Godot turns over the normal of each card's back, so some leaves at the rim are lit the wrong way round. To darken the inside, turn on **Vertex Color › Use as Albedo**.
- **The vertex colour:** if the mesh had none, or it was grey, the light goes in all three channels. If it kept something else in green, blue or alpha, that stays and only the red changes. A material with `bend_from_color` needs that red to bend: its leaves are not baked.
- **A few big cards** (a hundred or so): not enough to draw clumps, and it looks almost like a ball.
- **A crown split into several meshes:** each mesh is baked on its own, and the clumps of one cast no shade on the other. Join the leaves into one object.
- **A model that already brings the crown's normals** (made in Blender, for example): turn `crown_baked` on by hand, without baking.

**From code:** `GrassCrown.bake_node(tree, 1.2)` bakes the tree in clumps of 1.2 m.

| `GrassCrown` | |
|---|---|
| `bake_node(node, clump_m = 0.0) -> int` | Bakes the leaf meshes of the node and of the ones below it, puts them in place and turns `crown_baked` on. A mesh used by several nodes is baked once |
| `bake(mesh, clump_m = 0.0, surfaces = []) -> ArrayMesh` | A baked copy of the mesh (those surfaces, or all of them). It keeps materials, names, levels of detail and custom channels. The same mesh always gives the same |
| `leaf_nodes(node, at_most = 0)`, `leaf_surfaces(node)` | The nodes with leaves that can be baked, and which of their surfaces are leaves |
| `clump_of(mesh) -> float`, `reads_baked(material) -> bool` | The clump size of a baked mesh (0: it is not), and whether a material reads it |
| `mesh_of(node)`, `set_mesh_of(node, mesh)` | The mesh that a MeshInstance3D or a MultiMeshInstance3D draws |

A crown of 8,000 triangles takes around a tenth of a second on a Mac M4: bake it in the editor or while loading, not in the middle of the game. Drawing it adds no textures and no draws.

**In the game's own shader**, on top of the crown lines above:

```glsl
varying float crown_light;  // in vertex(): crown_light = COLOR.r;

void fragment() {
	...
	color *= grasskit_crown_shade(crown_light);
	NORMAL = grasskit_crown_sides(NORMAL, FRONT_FACING, VERTEX);
}
```

With `crown_baked` off (the default) the two lines change nothing. If by day the baked crown shows a bluish veil, it is the sky's reflection on the leaves that face away: `SPECULAR = 0.0;` takes it off.

### The light of the leaves (`grass_leaf_light.gdshaderinc`)

A leaf with the sun behind it glows, and one that faces the sky gets more sky. `sway_leaves_backlit.gdshader` already has it. In a shader of your own it is three lines:

```glsl
#include "res://addons/grass_kit/wind/grass_leaf_light.gdshaderinc"
varying vec3 leaf_face;

void fragment() {
	...
	leaf_face = grasskit_leaf_face(VERTEX, VIEW);  // after writing NORMAL
	AO = grasskit_leaf_sky(NORMAL, leaf_face, VIEW_MATRIX);
}

void light() {
	DIFFUSE_LIGHT += grasskit_leaf_light(NORMAL, leaf_face, LIGHT, VIEW) * ATTENUATION * LIGHT_COLOR / PI;
}
```

| Material uniform | |
|---|---|
| `leaf_through` | How much light comes through the leaf, more when looking towards the light (0.9) |
| `leaf_sky` | How much the sky's light depends on where the leaf faces (1; 0: the same on all) |

It runs on Forward+, Mobile and Compatibility. In `sway_leaves_backlit.gdshader`, `roughness` does nothing.

### Thin cut-outs far away

Needles, ferns or fine twigs cut by a texture's alpha vanish with distance: each smaller mipmap averages them away until nothing passes the cut. In the texture's import (Godot 4.8 or later), turn on **Mipmaps › Preserve Alpha Test Coverage**, with **Alpha Test Threshold** at your cut (`alpha_cut` or `alpha_scissor`, 0.5 by default). Measured with pine needles that cover 20% of the texture: at 16 pixels, 4% was left without it and 21% with it. Broad leaves and petals, like the kit's, keep their cover on their own.

## The game's ground (`grass_ground.gdshaderinc`)

Include it in the game's ground shader so the ground and the grass meet without a seam:

```glsl
#include "res://addons/grass_kit/field/grass_ground.gdshaderinc"
...
float grass = grasskit_painted_grass(xz);          // the painted density map: 0 on a path
vec3 ground = grasskit_from_linear(mix(grasskit_to_linear(soil), grasskit_to_linear(ground_color), smoothstep(0.1, 0.7, grass)));
vec3 colour = grasskit_to_linear(grasskit_ground_color(ground, xz, grass));
ALBEDO = grasskit_from_linear(colour * (1.0 + grasskit_ground_bands(xz, 0.12)));
```

- `grasskit_ground_color(rgb, xz, grass_here)`:
  - under the drawn blades, the ground takes the grass's colour by the look's `under_grass`, keeps `under_relief` of its own light and dark, and lies in their shade (`under_shade`);
  - from where the blades fade, it goes to the colour the far grass fades to, so the edge of the drawn grass never shows.
- `grasskit_painted_grass(xz)`: where the ground's density map grows grass (1 where nothing is painted, 0 outside the area). A path painted with the Grass brush can show the game's own soil.
- `grasskit_ground_bands(xz, amount)`: pale bands where the gusts cross the ground.
- `grasskit_under_cover(xz, grass_here)`: how much the drawn blades cover the ground there (1 under them, 0 where they have faded to the far colour). Damp with it what the blades would hide: the soil's shine against a low sun and its normal map's relief (`SPECULAR = 0.3 * (1.0 - cover * 0.9)`, `ROUGHNESS = mix(roughness, 1.0, cover)`, `NORMAL_MAP_DEPTH *= 1.0 - cover * 0.6`).
- `grasskit_ground_stain(xz, ALBEDO, ROUGHNESS, SPECULAR)`: the stains of a `GrassStainMap3D`, at the end of `fragment()` ([Stains](#stains-grassstainmap3d)).

The example's hills use the first three.

The values are global shader uniforms:
- `grasskit_wind`, `grasskit_wind_offset`, `grasskit_wind_time`, `grasskit_wind_noise`, `grasskit_wind_flow`;
- `grasskit_field`, `grasskit_grass`, `grasskit_under`;
- `grasskit_density`, `grasskit_area`;
- `grasskit_stain_map`, `grasskit_stain_area` (the `GrassStainMap3D` writes them).

The plugin adds the missing ones to Project Settings each time the editor starts and touches no other. Disabling it leaves them, in case a game shader reads them. Without the plugin, a field declares them before its own shaders compile. One field per world writes them.

**Every renderer, one colour.** GrassKit's shared colours are linear. Forward+ and Mobile shade in linear, while Compatibility takes `source_color` colours and ALBEDO as they are. `grasskit_ground_color()`, the blades, the sway shaders and the wind particles convert by `CURRENT_RENDERER` (`field/grass_color.gdshaderinc`), so the ground under the grass, the far grass and the props look the same in all three. A game's own shader that mixes, tints or shades colours does the same: each colour through `grasskit_to_linear()`, the math, the result through `grasskit_from_linear()` (both do nothing outside Compatibility); a plain colour × texture needs neither.

**A ground that cannot include it** (another addon's terrain, for example) can take the contact shade as an image: `ground.shade_image()` gives, over `area`, how much light the grass takes away (red, from 0 to 1). With it the ground darkens its `AO` or its `ALBEDO`, and the grass stops looking as if it floated. It costs no real shadows, which hardly show between blades this thin anyway.

## The quality (`GrassQuality`)

| Setting | What it does |
|---|---|
| `density` | Blades per m² near the centre |
| `radius`, `near_radius`, `far_density` | Full density up to `near_radius`, thinning to `far_density` at `radius`, none past it |
| `cell_size`, `tiers` | Cells of the ring, and how many sets of fewer blades by distance |
| `segments` | The nearest blades' segments (1, 2, 4 or 8), halved at each step out down to one triangle |
| `min_blade_pixels` | Far blades widen rather than shrink under this many pixels (no shimmer) |
| `near_fade` | Blades this close to the lens shrink to the ground, so none fills the screen |
| `cast_shadows` | Blades cast shadows |
| `sharp_in_wind` | Sharp in the wind with TAA, FSR 2 or MetalFX (the default), or cheaper and with a soft trail. See "Sharp or cheap" in The wind |
| `gi_mode` | How global illumination (SDFGI, VoxelGI, LightmapGI) takes the blades, as a `GeometryInstance3D`'s. Disabled (the default) keeps the cells out of it, and with SDFGI or a VoxelGI they still receive its light; Static lets SDFGI or a VoxelGI bake take cells that come and go with the camera; with a LightmapGI, Dynamic lights them from its probes |
| `lod_bias` | How soon a kind's own mesh takes its coarser levels of detail, as a `GeometryInstance3D`'s: 1 (the default) is Godot's, lower takes them sooner, higher later. Godot picks the level by the mesh's own size, not the blade height the kit draws it at, so a mesh made taller than its blades keeps its detail too long; the blade height over the mesh's height gives what Godot picks for a mesh made at blade size. Each cell takes one level for all its blades of a kind and switches whole, with no blend. Only a mesh with levels of detail has any (**Generate LODs** on import, on by default); the kit's blade has none |

In the inspector, the **Low**, **Medium** and **High** buttons set a preset (one undoable step), and the **cost** line under them says what a ring instances while you tune. From code: `preset(LOW | MEDIUM | HIGH)`, `apply_preset()`, `blades_in_ring()`, `describe()`.

`field.stats` (GrassStats) counts what is drawn now:
- cells and blades, in total and in view;
- the blades in view of each kind;
- the draw calls (one per kind per cell in view: a kind added to a look adds a draw per cell where it grows).

The blades are instanced, so their vertex shader runs whether or not the shader then thins them; the ones in view are what the GPU pays for.

## Smooth changes

No change with distance or in play is a step:

- **Density:** a blade goes when its rank passes the density. It is the same blade in every tier, so fewer blades never pop, and the ones left widen.
- **Segments:** before a cell switches to a mesh with half as many, each row the coarser mesh lacks has blended into its neighbours.
- **The edge:** blades shorten to nothing at the radius.
- **Colour at distance:** blades fade to a colour between the ground's and the grass's (`GrassLook.average_color()`). The game's ground fades to the same one, and takes the grass's colour under the drawn blades, so the grass and the ground meet seamlessly near and far.
- **The wind:** carried and blended, never restarted.
- **Painting:** a brush's falloff and noise make soft, ragged edges; trampled grass stands up again over `trample_recover`.

## Clearings and trampling

- **By group:** `clearings`, a list of `GrassClearing` {group, radius, soft}. No grass within `radius` of each node of the group, thinning back to full over `soft`. The nodes are read again every half second, so a building placed in play clears its ground.
- **By hand:** a `GrassClear3D` node with `radius` and `soft`, dragged by its handles in the 3D view. Its `changed` signal tells anything else that follows it (the game's own flora).
- **Both** count together, up to 48 clearings.
- **Trampling:** the nodes of `trample_group` near the field bend the grass away from them. Each is `trample_radius` wide, or its own `grass_trample_radius` (property or meta). With `trample_recover` (s), each leaves a trail that fades, so the grass stands up slowly behind it. A body standing still keeps its spot pressed. Bodies come first, then the freshest trail points, up to 48 stamps.

## Stains (`GrassStainMap3D`)

Something lands on the grass and stains it: the blades there take its colour and so does the ground under them, in the same place and with no seam. The stain stays with each blade as the wind moves it or something tramples it.

1. **Add a `GrassStainMap3D`** to the world and set in `size_m` the area where something can land (the 3D view draws it).
2. **Add the last line** to the game's ground shader, at the end of `fragment()`:

   ```glsl
   grasskit_ground_stain(world_position.xz, ALBEDO, ROUGHNESS, SPECULAR);
   ```
3. **Stain:**

   ```gdscript
   const PAINT := preload("res://addons/grass_kit/stains/paint.tres")

   stains.stain(PAINT, where, 0.7)                       # a stain 0.7 m in radius
   stains.stain(PAINT, where, 0.5, 1.0, direction)       # a long splash, towards direction
   stains.pool(PAINT, where, 1.2, 5.0)                   # a pool that spreads for 5 s
   stains.clear()                                        # all clean, at once
   ```

**The substance is a `GrassStain`** (a `.tres` per substance). `stains/` has five to start from: `paint`, `blood`, `oil`, `snow`, `mud`. A value changed in the inspector shows at once in all its stains.

| Value | What it does |
|---|---|
| `color` | Its colour. It replaces the blade's, in the light that comes through it too: red over green stays red, not brown. |
| `thick_shade` | How much darker it is where there is plenty: the middle, and where several meet. |
| `climb` | How far up the blade it goes: 1 to the tip, 0.3 the foot only. A low camera sees the upper half of the grass, so a stain that stays low is hidden. |
| `wet`, `dry_s`, `dry_shade` | How much it shines fresh, how long it takes to dry (0 = never) and how much darker it ends. |
| `ragged`, `drops` | How irregular its edge is, and the loose drops around it. |
| `shape_texture` | A silhouette of yours instead of the kit's: white where it stains. |
| `stay_s`, `fade_s` | When it starts to go and how long that takes. With `stay_s` 0 it stays for good. |

- **They pile up.** A new stain lies over the ones before, and up to 16 substances live together. `max_stains` is the limit: past it, the oldest goes.
- **The same call gives the same stain.** Its turn and its edge come from the position and the radius; the kit uses no randomness. A networked game only has to send the call's data.
- **`strength`** (0 to 1) is how much it covers. With less, some blades stay clean, instead of all of them turning halfway. Below 0.3 it hardly shows.
- **`along`** stretches the stain that way, `along.length()` times longer than a round one: pass it a direction (`velocity.normalized()`), not a velocity. With a silhouette of yours, the right side of the picture points that way.
- **To try it without running the game:** the **Stain**, **Long stain**, **Pool** and **Clear** buttons in the inspector stain with `try_stain`. None of it is saved in the scene.
- **The data:** `stains.marks` (`GrassStainMarks`) holds what is on the ground now.

**How it works.** The node draws the stains into a small texture (`texel_m` metres a texel) only when one lands or while one spreads, dries or fades; the rest of the time it does nothing. The blades read it once, at their root. With no stains nobody reads the texture, and the grass looks as it does without the node.

**Limits:**
- one `GrassStainMap3D` per world: the shaders read a single map;
- the map never passes 2048 texels a side: over a bigger area, each texel covers more;
- there are no stains outside the area, and one that crosses its edge is cut there: leave room around where things land;
- it is a map seen from above: with a bridge over the grass, the stain shows on both;
- in the Mobile renderer wet stains shine less (it lights in half precision, and a smoother blade with its back to the sun would come out black);
- a kind of blade with its own shader takes them if it includes `grass_body.gdshaderinc`; other objects are not stained.

## Performance

Grass costs per instanced blade: in a vertex shader every vertex of a blade does the blade's work again. Pixels matter little; rendering at a quarter of the pixels saved under 10 % here.

What keeps it down:

- **Meshes:** one MultiMesh per tier and kind, shared by every cell, and one material per kind.
- **Cells:** crossing a cell only moves nodes, and each cell's bounds fit its ground, so the renderer culls the cells out of view.
- **Painted out costs nothing:** a cell where the density map is empty draws nothing, and a kind that grows by a map draws only in the cells where it is painted. In the example, flower patches cost 31 draws instead of 46.
- **Cheapest first:** the shader decides whether a blade is drawn with distance and rank, then one read of the ground. Only the blades left do the clumps, the wind and the trampling. A blade not drawn collapses to a point.
- **No discard:** blades are opaque and two-sided, and only kinds with `alpha_scissor` discard.

**Measured** on an M4 Mac at 1280×720, Compatibility renderer, vsync off, in the example. MEDIUM quality instances about 200 000 blades, 175 000 in view:

| What | Cost |
|---|---|
| The grass | about 5.4 ms a frame |
| The sun's shadows on it | about 1.1 ms of that |
| The clumps | 0.4 ms |
| Four segments against one | 1.4 ms |

**What to tune:**
- the cost scales with `density` and `radius`, so a preset is the first knob;
- `cast_shadows` stays off, and `gi_mode` Disabled;
- a kind of blade adds a draw per cell where it grows;
- a kind's own mesh with levels of detail takes them sooner with a lower `lod_bias`.

With a depth prepass (Forward+) every blade's vertex shader runs twice; a game with much grass can measure with `rendering/driver/depth_prepass/enable` off.

**WebGL and the web.** Nothing uses `instance uniform`, which WebGL limits: the blades read MultiMesh custom data and material uniforms (a test checks it). The blade shader reads 10 textures; WebGL 2 guarantees 16 and Godot takes some of them for itself.

**Nothing is drawn headless or on a dedicated server.** `can_draw()` says so, and tests set `GrassField3D.draw_anywhere`.

## Tips and recommendations

- **Start in the editor.** Add the field, let it set itself up, press **Bake ground**, paint and save. Baking at start (like the minimal example) suits a ground the game generates; for a hand-made level, a ground baked in its file starts faster.
- **The game's ground with `grass_ground.gdshaderinc`.** It is the most visible thing: without it, where the drawn grass ends (`radius` from the camera) shows an edge against the ground's own colour.
- **The ground's area covers the floor.** No grass grows outside the area; **Fit area to the colliders** fits it to the scene's colliders.
- **The cost is the quality.** `density` and `radius` are the first knobs; read the **cost** line in the inspector while you change them, and `field.stats` in the game. `cast_shadows` stays off; `gi_mode` stays Disabled, and the wind particles' emitters are Disabled too.
- **A look is a `.tres`.** Changing the look in the game is uniforms only; adding a kind of blade to a look adds one draw per cell where it grows.
- **Tell it what the game changes.** A crater or a new building: `field.ground_changed(position, radius)` (only those cells). Burning or cutting grass: `ground.paint(...)` with a `GrassBrush`.
- **Render layers.** What is not ground (units, camps) goes on a layer outside `ground.color_layers`, so **Bake ground colour** sees only the ground.
- **One field per world.** GrassKit's shader globals are written by one field.

## Where the ideas come from

Ghost of Tsushima's grass talk (Eric Wohllaib, GDC 2021) and write-ups of it shaped most of the rendering:
- Bézier blades with tilt and bend;
- Voronoi clumps that set height, shade and lean;
- one wind of scrolled noise, shared by everything, plus a per-blade bob;
- blades that drop and widen with distance, and the kit's blade's LOD vertices blended before a switch;
- view-space thickening and rounded normals that tend to a common one far away;
- distant ground that takes the grass's colour.

Pigment from the ground's colour follows The Witcher 3. Breath of the Wild has no public technical source; its look (flat colours base to tip, clumps, wind waves that read from afar) is the reference for the defaults.

The editor tools follow what people already know from other tools:
- Terrain3D's keys and its bar of settings under the view;
- density maps painted per kind, as Unity's detail painting and HTerrain's detail layers do, with Unity's Shift and Ctrl;
- Spatial Gardener's paint and erase brushes;
- a brush that paints toward a target value, like Unreal's foliage paint density.

## Tests

```bash
godot --headless --path grasskit_lab --script res://addons/grass_kit/tests/grass_test_runner.gd
```

The result is `GRASSKIT TESTS PASS (n)`. The tests cover:

- **the quality**: the density curve, tiers that are prefixes, presets (and their buttons), the ring's count;
- **the cells and blades**:
  - the ring covers its circle;
  - the shared pattern spreads evenly at any prefix, and every tier is a prefix of it;
  - kinds share the blades by weight, and a kind that grows by a map adds its own;
  - segments halve and blend where a cell can switch;
- **the ground**:
  - flat;
  - written from the game's data (a sampler, or an image, and how much quicker the image is);
  - baked from colliders, then baked again in one part;
  - roots within 5 cm of the exact ground at 30° and 60°;
  - changes in one frame uploaded once;
  - the bake's cost;
  - a ray that meets it;
  - the sparse grass that gets cut, the shade it leaves on the ground and the colour taken from a ground made of layers;
- **painting**:
  - a dab and its falloff;
  - erase, smooth, and noise that is the same every time;
  - colour laid over and uncovered;
  - a map made on the first dab;
  - a texture made elsewhere copied, never changed;
  - maps saved inside the ground;
  - a stroke put back;
  - fill, clear, import and export;
  - the area resized keeping what is painted;
- **the field**:
  - cells that follow the camera without new meshes, and bounds that fit the ground;
  - the counts and draws by kind, enabled off;
  - a new look with no rebuild, kinds of blade with their shaders;
  - a changed part of the ground;
  - clearings, trampling, each body's own width, trampled grass standing up again;
  - where the ring centres, a painted size;
  - a kind's painted map reaching its blades, and painted-out cells drawing nothing;
  - the ground under the grass;
  - set up, fit to the colliders;
  - the wind (shared, smooth, frozen, held by the pause);
  - nothing headless;
- **the ready-made looks**, a clearing's `changed`;
- **the crown**: which materials draw a crown (a game's own shader too), the box of one surface or of the whole mesh (the whole mesh is its surfaces together), writing and taking away the crown, a flat crown given a depth, a box with one side at zero as no crown, `material_override`, a surface's material and the mesh's, a MultiMesh; a tree of several nodes fitted from its root, split into two objects (one crown), two of the same model in another place and at another scale (the same crown) and two models with one material (left alone); where the leaves stand (a `top_level` node, and the same node back where its parent is); the crown read before the wind; the example's cards with their front on their normal's side;
- **the crown by clumps**: each leaf faces out of its clump, less light reaches the inside than the top, and the cards show their front outwards; the source mesh does not change, baking twice gives the same, and so does baking what is baked; what it keeps (the trunk, materials, names, custom channels, levels of detail, colours); triangles with no index and a crown in one piece; a node with shared meshes and materials, a MultiMesh, a StandardMaterial3D, and a material with `bend_from_color` left alone; **Fit** after baking; how long a crown of 8,000 triangles takes;
- **the stains**:
  - the same data give the same stain, and 10 cm away another;
  - the limit takes away the oldest, and up to 16 substances;
  - a pool that spreads and stops, one that dries and fades;
  - what the MultiMesh gets (the stretch, the turn with no mirroring);
  - drawn only when something changes, and nothing headless;
  - the inspector's buttons, and no stain saved in the scene;
- **no instance uniform** in the shaders, and 10 textures in the blades';
- **a ground painted in the game is freed** like any resource;
- **the five examples, end to end** (`wind_3d` with its crowns and the C key, `stains_3d` with the mouse, `crown_3d` with its four crowns and Space).

A test that stops on a script error, or never gets to check anything, fails.

The editor tools have their own check in a real editor, used the way a person uses them:
- **the grass and the ground:**
  - the grass around the 3D view's camera;
  - the flat-ground warning;
  - Bake ground, its file and its undo;
- **painting:**
  - selecting the field shows the toolbar; the sliders set the brush;
  - the brush aims where the mouse is, the grass follows it, and a click paints instead of selecting;
  - Ctrl + drag erases;
  - the stroke undoes and redoes, as does the map a first stroke makes;
  - `]` sizes the brush;
  - saving the scene keeps the map;
- **the menu:**
  - the Kind brush names a kind and paints where it grows;
  - Fill and Clear, and their undo;
- **the handles:**
  - the area's side dragged in and out, the painted path staying where it was, the new part baked, undone;
  - a clearing's radius;
- **set-up:** a new field sets itself up, fits the hills and bakes; the quality's Low button undoes;
- **the crown:** a tree with a crown material has **Fit crown** (a mesh without one does not); the button fits the crown to the leaves, undoes, redoes and is saved in the material's file; the crown is drawn while the tree is selected.
- **a `.glb`:** a model exported with its leaf material, imported with **Use External** to a crown material and instanced: **Fit crown** on the instance's root fits the leaves inside and draws their rings, in their own colour and in front of the leaves (not in the grey the editor gives the nodes of an instance). Undone, the inspector says there is no crown and the rings go; it redoes and is saved in the material's file. A crown material inside the `.glb` and one saved inside an instanced tree scene are left alone, and the inspector says why.
- **a material inside a mesh:** a mesh `.tres` with its crown material inside is fitted and saved in the mesh's file.
- **two trees selected together** get one **Fit crown**.

```bash
GRASSKIT_EDITOR_CHECK=1 godot --headless --editor --path grasskit_lab
```

It prints `EDITOR CHECK PASS`. The shaders themselves (the blade, the cut one, the example's ground) and the brushes' circle and map overlay are checked in a window, in Forward+ and Compatibility, by running the example and the editor.

The ground-colour bake renders, so it has its own check in a window:

```bash
godot --path grasskit_lab --script res://checks/bake_color_check.gd
godot --rendering-method gl_compatibility --path grasskit_lab --script res://checks/bake_color_check.gd
```

It checks the image's size, soil on the painted path, the colour under the grass on the meadow, no blades in it, and the map kept in the ground. It prints `BAKE COLOR CHECK PASS`.

The crown is checked in a window, in each renderer:

```bash
godot --path grasskit_lab --script res://checks/crown_check.gd
godot --rendering-method gl_compatibility --path grasskit_lab --script res://checks/crown_check.gd
godot --rendering-method mobile --path grasskit_lab --script res://checks/crown_check.gd
```

- A card showing its front and one showing its back, at the same spot of a crown, are lit the same.
- Two cards at the crown's rim, tilted the mirror way (one shows the camera a side that faces into the crown, the other one that faces out), with `crown_soften` 0.5 and the light from the side: lit the same. With no crown, not.
- A leaf inside and one at the rim are tinted by `crown_inner` against `crown_outer`, in linear.
- A card moved after the crown is read (as the wind moves a leaf) keeps the light of where it rests; read after the move, it changes: what a crown that swayed would do.
- The example's crown of cards, in a light from one side: card by card, the half away from the sun comes out lighter (Godot turns each card toward the camera); as one volume, the sun's half is the light one and the light jumps less between cards.

It prints `CROWN CHECK PASS`. With `CROWN_SHOTS=<folder>` it saves the example card by card (`crown_before.png`) and as one volume (`crown_after.png`).

The stains are checked in a window, in each renderer:

```bash
godot --path grasskit_lab --script res://checks/stain_check.gd
godot --rendering-method gl_compatibility --path grasskit_lab --script res://checks/stain_check.gd
godot --rendering-method mobile --path grasskit_lab --script res://checks/stain_check.gd
```

- On bare ground, a stain gives the colour a material of that colour has in the same light.
- On the grass, the middle of the stain takes its colour and no pixel changes beyond it; a long one lies ahead of where it hit.
- With another `texel_m`, or the node somewhere else, the stain stays where it was.
- `clear()` gives back the frame of before the first one, pixel by pixel.

It prints `STAIN CHECK PASS`. With `STAIN_PNG=<folder>` it saves the frames and the example with every substance of `stains/` (`stains.png`).

## Not in the kit

These are the game's:

- what grass means to the game (hiding units, slowing them);
- its terrain, and when it changes;
- its weather, which sets the wind;
- what stains, where it lands and how big, and when it is cleaned;
- the options menu that sets the quality.
