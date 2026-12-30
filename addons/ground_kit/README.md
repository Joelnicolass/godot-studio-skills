# <img src="icons/ground_kit.svg" width="32" height="32" alt=""> GroundKit

A ground that gives way: mud, snow, sand, leaf litter or whatever you want. Footprints really sink it, the lumps move the mesh and the water gathers in the low spots. Each material says how far it sinks, whether it raises a rim and whether it keeps the shape.

GroundKit has **no** game rules, network or autoload.

It is for **Forward+**. Mobile draws it too. Compatibility (the web) does not: the ground is not drawn, and the node says so in the editor.

## Install

```bash
./install.sh --addon /path/to/godot-project ground_kit
```

There is nothing to set up.

## With a node

1. Add a `SoftGround3D` to your scene and put a layer in `layers`: `layers/mud.tres`, `layers/sand.tres` or `layers/snow.tres`.
2. Add a `GroundSteps3D` to your character, at the height of the feet, and pick in `mark` what treads: `marks/boot.tres`, `marks/bare_foot.tres` or `marks/round.tres`.

Walk: the footprints stay.

## With a function

Anything else that rests on the ground leaves its mark with `press`:

```gdscript
ground.press(preload("res://addons/ground_kit/marks/round.tres"), barrel.global_position)
ground.press(paw, where, angle, 1.5)  # turned, and one and a half times as deep
ground.height_at(where)               # where the ground is
```

And the terrain comes from two images:

```gdscript
ground.set_shape(heights, cover, Rect2(-50, -50, 100, 100))
```

`heights` has metres in the red (`FORMAT_RF`). In `cover`, red, green, blue and alpha say how much of each layer there is.

`examples/surfaces/surfaces.tscn` (F6): mud, sand and snow, with two walkers. A click leaves a round mark.

## Your own layer

A `GroundLayer` is a resource: three textures and a few numbers.

| To make it | `softness` | `rim` | `holds_shape` | `wetness` | `pressed_tint` |
| --- | --- | --- | --- | --- | --- |
| Mud | 1 | 1.2 | 1 | 0.8 | dark |
| Snow | 2.6 | 0.5 | 0.8 | 0 | light blue |
| Dry sand | 1.3 | 1.4 | 0.25 | 0 | almost the same |
| Rock | 0 | – | – | 0 | – |

`lumps_m` is how tall the lumps are. They also bend the edges between layers and the banks: if something looks straight or square, raise it.

With a scanned material, this tool makes the three textures at the size you want:

```bash
godot --headless --path <project> --script res://addons/ground_kit/tools/pack_layer.gd -- --out=res://mud --size=2048 --color=… --normal=… --height=… --roughness=… --ao=…
```

Import them compressed for the GPU (*VRAM Compressed*) and with mipmaps.

## Your own mark

A `GroundMark` is an image seen from above, with the front pointing up: middle grey is the level of the ground, black the deepest and white what rises around it. `size_m`, `depth_m` and `rim_m` give it its measures.

## Worth knowing

- **Up to four layers** per ground. The first is the one where no image says otherwise.
- **The collision follows `heights`**, not the lumps or the footprints: they are centimetres, and that way the camera does not shake.
- **Puddles.** Water shows up on its own in the low spots of a very wet layer. For a puddle in an exact place, give `set_shape` a fourth image with the height of the water, and `SoftGround3D.NO_WATER` where there is none.
- **Reflections.** `water_reflections` makes the puddles reflect what is seen around them. What is out of the picture is not there, nor what is see-through (smoke, mist, glass): there they reflect the sky. Farther than 40 m, and with an orthogonal camera, they reflect only the sky. It works along with a `ReflectionProbe` and with SDFGI. If you already use the reflections of the `Environment` (`ssr_enabled`), leave it off: it would be paying twice. `reflection_steps` (24) says in how many steps it looks: with 10 it costs less, thin far trunks are lost and the edges get grainy. It changes at once: good for a graphics option.
- **The node's `wetness`** wets or dries everything at once: it serves for rain.
- **The footprints appear little by little**, in noise patches, over `appear_s` seconds (0.5). With 0 they appear at once.
- **The footprints stay.** The last `max_marks` (8192) are remembered and the ones nearby are drawn. They are not saved with the game.
- **The node moves, but it is not turned or scaled.**
- **With several grounds in the scene**, pick in `ground` which one each `GroundSteps3D` treads. Empty, it uses the first.
- **One camera per ground**: the detail follows the active camera.
- **Rain.** `rain` (from 0 to 1) makes rings in the puddles nearby. They are read by what they reflect: under a plain sky with no direct light they hardly show. The game adds the falling drops.
- **The wave is only to look at.** `show_wave` moves neither the collision, nor the footprints, nor what stands on it: the game lifts the characters, if it needs to. With TAA, FSR 2 or MetalFX it may leave a soft trail where it goes by, as Godot does not know that ground moved.
- **Cost.** On an Apple M4, at 1600×900 and with four layers, about 3.3 ms of GPU plus the light's shadow. To lower it: fewer `cells`, or turn off `fine_shadows` (0.8 ms) or `cast_shadows` (0.5 ms). `water_reflections` adds between 1.4 and 1.6 ms, measured inside a game with the forest on both sides; those of the `Environment`, in the same scene, 5.3. With water over all the ground in view, 3.1 ms.

## API

| `SoftGround3D` | |
| --- | --- |
| `layers`, `wetness` | What it is made of |
| `set_shape(heights, cover, area, water)` | The shape |
| `set_shade(image)` | How much light whatever stands on it takes away (red, 0 to 1): the contact shade |
| `shade_feet(places, radii)` | The same at the foot of each tree, post or rock |
| `press(mark, where, angle, strength, is_mirrored)` | Leaves a mark |
| `show_wave(center, radius, height, width)` | A wave that lifts it as it goes by. Called in every frame while it runs |
| `marks.count()`, `marks.clear()`, `marks.near(at)` | The ones there are |
| `height_at(where)`, `layers_at(where)` | What there is at a place |
| `SoftGround3D.of(node)` | The scene's ground |
| `finest_cell_m`, `cells`, `reach_m`, `detail_reach_m`, `fine_shadows`, `cast_shadows`, `water_reflections`, `reflection_steps`, `rain`, `appear_s`, `max_marks`, `collision_layer` | Detail and cost |

| The rest | |
| --- | --- |
| `GroundSteps3D` | `mark`, `ground`, `stride_m`, `width_m`, `toes_out`, `weight`, `reach_down_m`, signal `stepped(where, is_left)` for the sound |
| `GroundLayer` | A material of the ground |
| `GroundMark` | What something leaves when it rests |

## Tests

```bash
godot --path <project> --script res://addons/ground_kit/tests/ground_test_runner.gd
```

With `--headless` they all run, but the ones that look at what is drawn check nothing: they need a window.
