# <img src="icons/mist_kit.svg" width="32" height="32" alt=""> MistKit

Low mist over the ground that reacts to what moves through it. A body walking through opens a furrow that fills back in, heaps the mist at its sides and leaves eddies behind; a sword's sweep drags it along, a gust blows it away, a spell lifts it. The mist lies in banks that the wind carries and that change shape as they go, like clouds on the ground, only where you paint it, over a world of any size.

- **`MistField3D`** (Node3D): the mist. It simulates a window of the ground (24 × 24 m by default) on the GPU and draws it as a carpet that Godot lights like any material. With `follow` (the camera, the player) the window moves with it in whole cells: the mist stays where it is in the world.
- **`MistBanks3D`** (Node3D): tall mist, a child of the field. Thick below and torn into banks and veils higher up: whoever stands in it shows in parts, which change with the wind. Forward+ only.
- **`MistStirrer3D`** (Node3D): under a body, at its feet, or on a blade: it applies its effect while it moves, and once with `play()`.
- **`MistPush`** (Resource): one effect (a step, a sweep, a gust, a whirl, a plume). `presets/` has five; tune one in the inspector and save your own.
- **`MistMap`** (Resource): where the mist can lie, a grey image over the ground. Paint it in the 3D view with the field selected.
- **`MistPatch`** (RefCounted): the core as plain data: the window, the ground under it, the effects waiting.

It runs in Compatibility, Forward+ and Mobile, and in a web build (WebGL 2). The simulation is a texture of `resolution` texels (128) stepped `sim_hz` times a second (60), at most once a frame; off screen it does not step. No autoload, no network.

What it is not: the scene's distance or height fog, smoke, or clouds. It has no collision and no game rule. The mist does not flow around walls (it passes through them) and casts no shadow. It is drawn with no depth test up to the scene's depth, so a transparent material (water, glass, particles) is drawn wholly before or after it, not through it.

## What Godot does and what the kit adds

| | Godot 4.8 | MistKit |
|---|---|---|
| `Environment` fog and height fog | Fog over the whole scene by distance and height: nothing moves it | A carpet a few dozen centimetres to a metre high, in banks, that bodies and effects push around |
| Volumetric fog and `FogVolume` | Fog in a 3D grid in front of the camera, Forward+ only (not Compatibility, not the web); a volume can be shaped by a shader, but nothing reacts to the bodies in it | A simulation of how much mist lies at each spot, its lift and its velocity, in every renderer |
| `GPUParticles3D` with soft sprites | Puffs that drift: they do not part around a body or fill back in | One continuous layer that parts, heaps, swirls and settles |

## Install

```bash
./install.sh --addon /path/to/godot-project mist_kit
```

Enable the **MistKit** plugin: it shows a field's window and its mask's area in the 3D view, a stirrer's reach, and the «MistKit» bar with the mask brush when a field is selected.

## In 3 steps

1. Add a `MistField3D` where the mist lies, its ground on the colliders of `ground_mask` (it reads them by itself; **Read ground** reads them again). Over a big world, set `follow` to the camera or the player.
2. Add a `MistStirrer3D` under each body that walks through it, at its feet. It stirs the mist as the body moves, with the walk effect.
3. From code, play effects where they happen and give the field the game's wind:

```
Level (Node3D)
├── Ground (StaticBody3D)            # layer 1: the field's ground_mask
├── Player (CharacterBody3D)
│   └── MistStirrer3D                # at the feet (y -0.85 for a 1.7 m capsule)
└── MistField3D                      # follow = Player (a big world)
```

```gdscript
const SWEEP := preload("res://addons/mist_kit/presets/sweep.tres")


func _on_sword_swung(tip: Vector3, tip_velocity: Vector3) -> void:
	%MistField3D.play(SWEEP, tip, tip_velocity)     # parts the mist along the swing


func _process(_delta: float) -> void:
	%MistField3D.wind = Vector2(wind_velocity.x, wind_velocity.z)   # the game's own wind, metres a second
```

In the editor, the mist moves in the 3D view. **Try** on the field plays its `try_push` through the middle of the window, moving with `try_velocity`, for at least a second; **Play** on a stirrer plays its effect where it is.

## Banks, a big world and a mask

- **Banks.** `coverage` (1: a carpet everywhere) leaves clear ground between banks when lower. Their shape comes from `shape_texture`: the kit's noise, or any tiling grey texture whose light parts gather the mist, `bank_size` metres across. The wind carries them, and `evolve` changes their shape on its own (two layers of the texture slide past each other). `breakup` makes the mist patchy inside a bank and frays it into wisps.
- **Following.** Only the window is simulated and drawn: `size` (24 × 24 m) around the field, or around `follow`. It moves in whole cells (`size` / (`resolution` / 2)), so the mist does not slide, and the furrows already in it stay where they are in the world. The ground the window moves onto is read a few hundred cells a frame.
- **The window's edge.** The mist lies in the ellipse that fits in the window (its corners are empty). It fades out over `edge_fade` metres at the edge, frayed inward by the noise. Let the scene's own fog take over past it: the roaming example uses a fog density of 0.02 with a 48 m window and `edge_fade` 10.
- **The mask.** `mask`, a `MistMap` over an area of the ground: white where the mist lies as the banks say, black where none does (a road, a house, a lake). Off its area, `mask_outside`. Select the field: **MistKit ▸ New mask over the window** (or over the ground's colliders) makes one in a file next to the scene, and the **Mask** brush paints it (Ctrl or Cmd erases). From code: `MistMap.new(area, metres = 0.25, level = 1)`, `paint()`, or `map.image = MistMap.grey_of(your_image)`.

## Tall mist (`MistBanks3D`)

The carpet reaches the knees. For somebody to show in pieces (the head, a shoulder, and the legs lost), put a `MistBanks3D` under the field:

```
MistField3D            # the carpet: the ground, the window, the wind
└── MistBanks3D        # the tall banks
```

- It is written into Godot's volumetric fog: turn on `volumetric_fog_enabled` in the Environment (its density can be 0). The lights and their shadows cross it. **Forward+ only.**
- The ground, the window, the wind, the mask and the furrows are the field's: where the mask is black there is no mist at any height, and where a body opens the carpet, the tall mist opens too, up to the waist.
- How bright it is: in the shade, the Environment's `volumetric_fog_ambient_inject` (at 0, a bank with no direct light is black); under a light, that light's `light_volumetric_fog_energy`.
- A silhouette reads when the mist behind it is lighter than it: a light or a clearing behind helps more than raising `density`.
- `clear_near` keeps what is around the camera clean: what is near stays sharp and dark, and the mist starts farther away.
- Details smaller than a cell of the volumetric fog (some 30 cm at 11 m) do not show; `rendering/environment/volumetric_fog/volume_size` makes them finer and costs more.

## Effects (`MistPush`)

An effect is a resource. Its numbers are at full strength in its middle and fade to nothing at its `radius`, times the strength it is applied with. `clear`, `thicken` and `lift` are rates a second; `outward` and `swirl` are speeds. Its own velocity (a stirrer's, or the one given to `play()`) is capped at 8 m/s (`MistPatch.MAX_SPEED`).

| | What it does |
|---|---|
| `radius` | How far it reaches, in metres (its pushes, heaps and eddies reach about twice as far) |
| `clear`, `thicken`, `lift` | Clears the mist where it is (20: about two thirds of it in a twentieth of a second), adds mist, lifts it (up to the field's `lift_height` over its top) |
| `drag` | How much of its own velocity the mist takes (0 to 1) |
| `outward`, `swirl` | Pushes the mist out from its middle (less than 0: pulls it in), turns it around it, in metres a second |
| `heap`, `wake` | While it moves: the mist it pushed aside piles up at its sides and ahead, and a pair of eddies turns behind it; both scale with its speed |
| `seconds` | How long it lasts when played, fading out |

| Preset | radius | clear | thicken | lift | drag | outward | swirl | heap | wake | seconds |
|---|---|---|---|---|---|---|---|---|---|---|
| `walk` (a stirrer's default) | 0.5 | 20 | | | | | | 1 | 0.6 | 1 |
| `sweep` (a blade) | 0.4 | 6 | | | 0.7 | | | 0.4 | 1.5 | 0.3 |
| `gust` | 1.5 | 2.5 | | | | 4 | | | | 0.3 |
| `whirl` | 2 | 1.5 | | | | 0.6 | 4 | | | 0.8 |
| `plume` | 1.2 | | 1.5 | 4 | | 1.5 | | | | 0.25 |

Your own: in the FileSystem dock, **New Resource ▸ MistPush**, set its numbers, and give it to a stirrer (`effect`) or to `play()`. Try it on the field (`try_push`, **Try**) as you tune it. `drag` near 1 with a moving effect makes a wake that follows it; `outward` with `lift` throws the mist up and out; a negative `swirl` turns the other way.

## Examples

- `examples/minimal/minimal.tscn` (the lab's main scene, F5): a carpet of morning mist around a post, carried by a light wind. The walker circles the post and hops; its stirrer opens a furrow that fills back in. Space hops, a click plays a gust, E a whirl around the walker, W turns the wind around.
- `examples/roaming/roaming.tscn`: banks over a 160 m field, far bigger than the 48 m window, which follows the walker (WASD or the arrows, Shift runs). The banks drift and change shape; the mask (`roaming_mask.res`) keeps the road clear; C turns the coverage up and down, a click plays a gust.
- `examples/banks/banks.tscn` (Forward+ only: `godot --path mistkit_lab --rendering-method forward_plus res://addons/mist_kit/examples/banks/banks.tscn`): at night, with a lamp behind, some figures that the tall mist hides in parts. B turns it on and off.

## How it works

- **The simulation.** A texture (`resolution` texels across the window's longer side) holds, for each spot, how much mist lies there, how far it is lifted and its velocity. Two `SubViewport`s take turns: each step reads the one before, shifted by the cells the window moved, and carries everything along its velocity and the wind. The mist fills back in toward its banks over `refill_seconds`, lifted mist settles over `settle_seconds`, a push calms down over `calm_seconds`. Up to 16 effects a step, the newest: a push stands for the step it came in. Steps run at `sim_hz` (at most one a frame), not at all off screen.
- **The draw.** The inside of a box around the window: each pixel marches its ray through the carpet in `steps` steps up to what the scene drew there, adding the mist it crossed. The carpet is thick up to two fifths of its top, then thins out. Its top rises over a heap, sinks into a furrow and climbs where it was lifted. Wisps come from a noise the wind carries.
- **The light.** Godot lights it at the middle of the mist the ray crossed, facing the way the top slopes there: the sun with its shadows (`receive_shadows`), the ambient light, the scene's fog, so it takes the day's colours. With global illumination the box stays out of it and the mist's own light is the Environment's ambient light (`gi_mode` Dynamic: SDFGI's light). The box's lower faces are raised onto the mist (a vertex about every metre), so Compatibility, which looks the sun's shadow up where the faces are, takes it over the ground and not under it.
- **The ground.** Rays down onto the colliders of `ground_mask`, the lowest hit under each cell: what stands on the ground (a post, a rock, a house) pokes out of the mist instead of carrying it on top. A hill in the ground's own collider is ground. `ground_from = FLAT` lays it at the field's height.
- **In 8 bits.** Where the simulation's texture keeps 8 bits a channel (a browser without float targets), its rounding is dithered so a slow fill still fills. Browsers with WebGL 2 usually keep half floats, so this path has not been seen in a browser yet.

## What it costs

- **The simulation:** one pass over `resolution` × `resolution` texels (fewer on a window that is not square), `sim_hz` times a second, with up to 16 effects a step.
- **The draw:** `steps` × 4 texture reads for each pixel the window's box covers, plus 8 reads for its light. A bigger `size` on screen costs more pixels.
- **The ground:** `read_ground()` casts up to 6 rays for every cell at once ((`resolution` / 2)², 4,096 by default): call it at a quiet moment. While following, 256 cells a frame, so after a teleport the whole window takes 16 frames.
- **Measured** (`probe/cost.gd`: the roaming example's camera, the mist over most of the screen, 1920 × 1080, an Apple M4): the draw takes 2.1 ms of GPU in Forward+ and 1.4 ms in Mobile; in Compatibility the frame takes 2.0 ms longer with the mist shown (the simulation, the draw and the CPU's part together). In Forward+, 0.8 ms of it is the light with the sun's shadows (`receive_shadows` off saves 0.4 ms of it), and `steps` = 4 saves 0.4 ms; `resolution` 64 saves next to nothing. The pixels the mist covers cost the most.

## API

### `MistField3D` (Node3D)

| | |
|---|---|
| `size` (24, 24), `height` (0.6 m), `density` (1.8), `color`, `wind` (Vector2, m/s) | The window, how high and thick the carpet lies at rest, its colour, the wind on x and z |
| `follow: Node3D` | The node the window follows (none: around the field) |
| Banks: `coverage` (1), `shape_texture`, `bank_size` (6 m), `evolve` (0.3 m/s), `breakup` (0.3) | |
| Mask: `mask: MistMap`, `mask_outside` (1) | |
| Motion: `refill_seconds` (3), `calm_seconds` (1.2), `lift_height` (1.5 m), `settle_seconds` (2.5) | |
| Look: `edge_fade` (6 m), `glow` (1), `receive_shadows` (true) | Off: no shadow falls on the mist |
| Look: `direct_light` (1) | How much direct light the carpet takes, next to the ambient light, which it takes whole. Under a strong sun or moon, less keeps it from being a white sheet |
| Look: `shadow_depth` (1) | How dark the sun's shadows fall. With less, the light spreads inside the mist; lamps do not change |
| Billows: `billows` (0), `billow_size` (5 m), `billow_stretch` (3), `billow_turn`, `hollow` (0) | The carpet rolls as a sea of mist. `hollow` thins it between two billows: with a lot, raise `steps` to 16 or a fine pattern shows. It reads the texture several more times a step: measure it on the slowest target |
| Look: `gi_mode` (Disabled) | How global illumination (SDFGI, VoxelGI, LightmapGI) takes the box the mist is drawn in, as a `GeometryInstance3D`'s. Disabled: out of it, the mist's own light the Environment's ambient light (what shows through it still takes the GI's). Static: SDFGI takes the box's faces, a lid over what lies under the mist. Dynamic: the mist lit by SDFGI's light without that lid (a cave, under trees), but a VoxelGI takes the box every frame; with a LightmapGI, lit from its probes |
| Ground: `ground_from` (`COLLIDERS`, `FLAT`), `ground_mask` (1) | Button **Read ground** |
| Cost: `resolution` (128), `sim_hz` (60), `steps` (8), `preview_in_editor` | |
| Try: `try_push` (walk), `try_velocity` (3, 0) | Button **Try** |
| `patch: MistPatch` | The core |
| `stir(at, velocity, effect = null, strength = 1)` | Applies an effect for this frame (null: the walk), `strength` 0 to 1; call it every frame from something that moves. Away from the mist or off the window, nothing |
| `play(effect, at, velocity = ZERO, strength = 1)` | Plays an effect once for its `seconds`, travelling with `velocity`; `strength` 0 to 1. Away from the mist or off the window, nothing |
| `read_ground() -> int` | Reads the ground under the window again (after the level changed); how many cells found ground |
| `sim_texture() -> Texture2D` | The simulation's newest step (r mist, g lift, ba velocity), for a shader of the game's (wet grass where the mist lies); null while it does not draw |
| `ground_texture() -> Texture2D` | The height of the ground under the window (r, in the field's space); null while it does not draw |
| `drift() -> Vector2` | How far the wind has carried the banks, in the field's space |
| `is_drawing() -> bool` | False headless, on a dedicated server, or in the editor with the preview off |
| Constants | `GROUP`, `WALK`, `NOISE`, `GROUND_REACH` (200 m), `GROUND_HITS` (6), `GROUND_READS_PER_FRAME` (256) |
| Warnings | Scaled, tilted, no collider under the window, a mask with no image |

### `MistBanks3D` (Node3D)

`height` (2.6 m), `density` (0.35 per metre), `color`, `coverage` (0.6: how much of the ground has banks; the rest, low and thin mist), `torn` (0.7: how much they break up higher), `bank_size` (14 m), `evolve` (0.3), `clear_near` (2 m). Warnings: not a child of a `MistField3D`, moved off its field, another renderer, the Environment's volumetric fog off.

### `MistStirrer3D` (Node3D)

`effect` (walk), `strength` (1), `stir_while_moving` (true), `stir_in_wind` (true: standing still in the field's `wind` it stirs too), `min_speed` (0.2 m/s, through the mist), `velocity` (measured each physics frame), `play(strength = 1)`, button **Play**, `GROUP`.

### `MistPush` (Resource)

`radius`, `clear`, `thicken`, `lift`, `drag`, `outward`, `swirl`, `heap`, `wake`, `seconds`; `packed(uv, velocity, strength) -> Array[Vector4]` (what the simulation reads).

### `MistMap` (Resource)

`area` (Rect2, the field's space), `image` (L8); `MistMap.new(area, metres = 0.25, level = 1)` (at most 2048 texels across, filled with `level`), `static grey_of(image) -> Image`, `texture()`, `value_at(at, outside = 1)`, `paint(at, radius, strength, erase = false, falloff = 0.5) -> Rect2i`, `fill(value)`, `region(rect)`, `put(part, at)`.

### `MistPatch` (RefCounted)

`size`, `center`, `ground_cells`; `uv_of(local)`, `local_of(uv)`, `covers(local)`, `cell_size()`, `move_to(to) -> Vector2i`, `unread(limit)`, `unread_count()`, `set_height(index, height)` (NAN: no ground there, keeps the height), `stir(effect, local, velocity, strength, seconds = 0)`, `play(effect, local, velocity, strength, seconds = -1)`, `playing()`, `advance(seconds)`, `due(delta, hz) -> float`, `waiting()`, `take_pushes(step_seconds = 0)`, `clear_pushes()`, `clear()`, `flat()`, `set_ground(heights)`, `heights()`, `ground_point(x, z)`, `ground_at(local)`, `ground_range()`, `ground_image()`. Constants `MAX_PUSHES` (16), `MAX_WAITING` (64), `MAX_SPEED` (8 m/s).

## In the editor

Select a field: the «MistKit» menu and the **Mask** brush show on top of the 3D view. While the brush is on, the bar under the view has its size, strength and falloff, an **Erase** box and a line that says which mask it paints.

- **MistKit ▸** New mask over the window, New mask over the ground's colliders (a file `<scene>_<field>_mask.res` next to the scene, a texel every 0.25 m, at most 2048 across: save the scene first), Fill the mask, Clear the mask, Import the mask from an image (its grey, stretched over the mask's area: make a mask first), Show the mask, Shortcuts.
- **Mask**: left button paints where the mist can lie, Ctrl (Cmd) + left button or the **Erase** box erases, `[` `]` change the size, `-` `=` the strength, Esc puts the brush down. A tablet pen's pressure scales the strength. While the brush is on, the mask shows over the ground (red where no mist lies, with **Show the mask** checked) and the mist fills in or clears as you paint. Each stroke is one step of the history; the masks changed since the last save are written when the scene is saved. Undoing a new mask takes it off the field but leaves its file: delete the file by hand if you do not want it.
- The 3D view shows the window over the ground it read and how high the mist reaches, the mask's area (orange), and a stirrer's reach.

## You want → you write

| You want | You write |
|---|---|
| Somebody who shows through the mist in parts | A `MistBanks3D` under the field, and light behind them |
| Mist that parts around the player | A `MistStirrer3D` at the player's feet |
| Mist the wind blows around a body standing still, a rock, a tent | A stirrer on it, `stir_in_wind` on (the default); off where it costs too many of a step's 16 pushes |
| A sword that cuts through it | A stirrer on the blade with `presets/sweep.tres`, `stir_while_moving` on; or `play(SWEEP, tip, tip_velocity)` on the swing |
| A spin attack, a blast, a stomp | `play(GUST, at)` or `play(WHIRL, at)`, or your own `MistPush` |
| A spell that lifts it | `presets/plume.tres`, or `lift` and `thicken` in your own |
| A vehicle that ploughs through | A stirrer with a bigger `radius` and more `heap` and `wake` |
| Banks, not a carpet | `coverage` 0.5 to 0.8, `evolve` above 0 |
| Shapes of your own | `shape_texture`: a tiling grey texture, light where the mist gathers |
| No mist on the road or indoors | A mask, painted (black where none lies) |
| A big world | `follow` = the camera or the player, the scene's fog past the window |
| Mist that knows the time of day | Nothing: the scene's lights and fog light it |
| Mist no shadow falls on (a softer, flatter look) | `receive_shadows` off |
| Wet grass where the mist lies | Read `sim_texture()` in your shader (r is the mist) |

## Tips

- **Cost.** `resolution` sets the simulation's size (128 texels over 24 m: a texel of 19 cm); `steps` the march per pixel; `sim_hz` how often it steps; a bigger `size` covers more of the screen. Lower `resolution` and `steps` for a phone or the web and check the look there.
- **Thin and dense.** `height` is the carpet's top at rest; most of it is in its lower two fifths. A thicker `density` hides the ground and shows the furrows more.
- **The ground has to be on `ground_mask`**, and the bodies that walk through should not be (they are not ground). A level that changes (a bridge falls): `read_ground()`.
- **Keep the field unscaled and upright** (turning it around Y is fine); set `size` and `height`.
- **Do not move the field.** Leave it in the level and set `follow`: a field parented to the player drags the mist and its mask with it.
- **The lowest body wins.** A post that is a shape of the ground's own body is ground, and the mist lies on top of it: give the post its own body. Anything on `ground_mask` under the ground (a floor under a bridge, a kill plane) takes the mist down to it.
- **A hidden stirrer does not stir.**
- **Stirrers on physics ticks.** A stirrer measures its velocity from physics frame to physics frame: it works under any body, an animated prop or a bone.
- **A camera down in the mist** (a small creature, a camera at the ground) sees it all around as thick as it is: white near, as in real fog. Keep the camera over `height`, or lower `density`.
- **Its dither.** Each pixel starts its march a little further or nearer than its neighbours, so a coarse march blends instead of banding. With TAA or FSR 2 on the viewport the dither changes every frame and they smooth it away; without, it shows as a fine pattern where the mist ends: more `steps` make it finer.
- **An orthographic camera** (top-down, isometric) works: its rays are parallel.
- **A dedicated server** draws nothing and steps nothing; the field's `patch` still takes effects (they are dropped each frame).

## Tests

```bash
godot --headless --path mistkit_lab --import
godot --headless --path mistkit_lab --script res://addons/mist_kit/tests/mist_test_runner.gd
```

`MISTKIT TESTS PASS (n)`. In the real editor (a window): `godot --editor --path mistkit_lab -- --mistkit-editor-check`. With a window: `godot --path mistkit_lab --script res://probe/shot.gd -- <folder> [seconds...] [scene=roaming] [turn=<degrees>] [walk=<x>,<z>] [eye=<metres>] [ortho=<metres>] [taa=1] [<property>=<value>]` saves screenshots of an example and prints what its simulation holds; `godot --path mistkit_lab --script res://probe/cost.gd -- [scene=roaming] [size=1920x1080] [<property>=<value>]` times its frames with the mist shown and hidden (`--rendering-driver vulkan` on a Mac for GPU times).
