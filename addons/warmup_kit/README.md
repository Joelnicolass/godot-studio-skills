# <img src="icons/warmup_kit.svg" width="32" height="32" alt=""> WarmupKit

The first time an effect, a bullet, an enemy or a material shows up, the game can hitch while its shader compiles: only that once, and worst on the web and with the Compatibility renderer, which compile a shader the first time it is drawn. WarmupKit draws all of that once, behind a loading screen, before play:

- **`Warmup`** (Node): goes in the level. It lists what will show up later (`scenes`, `materials`, `environments`, or `scan`, which finds it in your exports), draws a copy of each in front of the camera for a couple of frames, and says how far it got (`progressed`) and when it is done (`finished`).
- **`WarmupScreen`** (CanvasLayer): the screen that covers it, with a bar and what it is doing. `WarmupScreen.change_scene` also covers a scene change: it loads the level on a thread and hands itself to the level's Warmup.
- **`WarmupGhost`** and **`WarmupPlan`** (RefCounted): the copy with no code and the list of what to warm, as plain data.

The copies run **none** of your game's code. Only the classes that draw are copied (meshes, sprites, particles, lights, decals, labels, controls), with the values saved in their scenes; anything else (a script, physics, sound, video, a timer, a camera, an animation player) becomes a plain node. There is no autoload and no network: with MpKit, the game connects two Callables (below).

## What Godot does and what the kit adds

| | Godot 4.7 | WarmupKit |
|---|---|---|
| Compatibility (web, older phones) | Compiles a shader the first time it is drawn: the frame waits | Draws each one behind the screen before play |
| Forward+ / Mobile | Compiles the pipelines when meshes and shaders load, and the rest when a node first enters the tree and is drawn | The copies enter the tree and are drawn behind the screen |
| Its advice (docs, "Reducing stutter from shader compilations") | Show each material, shader and particle in view for at least a frame while the level loads | That, done for you: what to draw, where, for how long, a screen on top, and a check that it really compiled |
| Loading screen | `ResourceLoader.load_threaded_request` and your own screen | `WarmupScreen`: loads, swaps, and fills the rest of the bar while it warms |

Measured in `warmupkit_lab` (30 effects with shaders never compiled before, appearing one per frame; the longest frame): Compatibility 225–334 ms cold, 3–8 ms warmed (the same as an idle frame); Forward+ 12–15 s cold, 12 ms warmed and no pipeline compiled during play.

## Install

```bash
./install.sh --addon /path/to/godot-project warmup_kit
```

Enable the **WarmupKit** plugin: it adds `Warmup` and `WarmupScreen` to Create Node.

## In 3 steps

1. Add a `Warmup` to the level. Leave `scan` on: it finds the scenes, materials and environments your scripts' exports point to (a spawner's `@export var bullet: PackedScene`, an `EnemyType` with its scene, the environments of a day cycle) and the nodes that start hidden. What it cannot see (a scene your code loads by path, a material it builds), put in `scenes`, `materials` or `environments`. The **List what it warms** button in the inspector prints the list.
2. Drag `addons/warmup_kit/screen/warmup_screen.tscn` to its `screen`. For your game's look, make an inherited scene of it (**Scene → New Inherited Scene**) and change it there.
3. Start the match on `finished`:

```gdscript
@onready var warmup: Warmup = %Warmup


func _ready() -> void:
	warmup.finished.connect(_start_match)
```

From the menu, cover the whole change with the screen, and load the level on a thread:

```gdscript
func _on_play_pressed() -> void:
	var screen := WarmupScreen.change_scene(get_tree(), "res://levels/forest/forest.tscn")
	screen.failed.connect(func(_path: String) -> void: play_button.disabled = false)
```

The bar fills to half while the files load and the rest while the level warms. The level's own `screen` is not shown twice: a Warmup takes the screen that is already open.

## With MpKit

MpKit already loads the world on a thread (`MpFlow.goto_world`) and has the world say when it is ready. Turn on **`world_reports_loaded`** in your `MpFlow` and hand it the Warmup's two signals, in the world:

```gdscript
func _ready() -> void:
	var flow := MpFlow.find_in_tree(self)
	if flow != null:
		%Warmup.progressed.connect(flow.report_world_progress)
		%Warmup.finished.connect(flow.report_world_loaded)
```

Each player counts as loaded at the start gate once their world is warm. The gate pauses the tree while it waits: the Warmup and its screen keep going. On a dedicated server (no display) the Warmup finishes at once. If your loading screen already listens to `world_load_progressed`, leave the Warmup's `screen` empty; if not, the kit's covers the warmup.

## Minimal example

`examples/minimal/menu.tscn` (the lab's main scene): **Play** calls `WarmupScreen.change_scene` with `minimal.tscn`. The level has a `Warmup` with the kit's screen and scans its root, where `minimal.gd` exports `burst` (sparks with their own process material, a flash with its own shader and a light). Once warm, Space fires a burst, with no hitch the first time. F6 on `minimal.tscn` alone shows the same, with the level's own screen.

## How it warms

- **What:** each scene in `scenes`, each material in `materials`, each environment in `environments`, and what `scan` finds under `scan_root` (empty: the Warmup's parent): the `PackedScene`s, `Material`s and `Environment`s in your scripts' exported values, followed into your own `Resource` types and into the scenes they name (6 deep), and the nodes that draw but start hidden or do not emit. Each thing once. Left out: what is already on screen (it is drawn on the first frame anyway), the Warmup and its screen, and a scene with its own Warmup (another level).
- **The copy:** `WarmupGhost` rebuilds the scene from what it saved (`PackedScene.get_state()`, inherited scenes and placed scenes included), without instancing it. The classes that draw come with their saved values, shown at full alpha and emitting (4 particles: the shader is the same); the rest become plain `Node3D` / `Node2D` that keep the layout. A loose material is drawn on a sphere (3D), a rectangle (2D) or particles (a process material).
- **Where:** 3D copies in front of the camera at `distance_m`, in a grid that fits what the camera sees (also a narrow or orthogonal one). With no camera yet (the player's spawns later), a camera of its own while it warms. Each 2D copy twice: on the level's canvas (with its 2D lights) and on a layer just under the screen (like a HUD). An environment is put on the camera for a batch, then the camera's own comes back.
- **How long:** `per_batch` copies at a time, each batch drawn `frames_per_batch` frames, then freed. It goes over the whole list again while the last pass had a slow frame (`max_passes`, 3): a driver can drop the frame after a long compile, and a batch drawn then would never compile. Once compiled, a pass costs a few frames.
- **Without a display** (a dedicated server, headless tests) it lists and finishes at once.

## API

### `Warmup` (Node)

| | |
|---|---|
| `scenes: Array[PackedScene]`, `materials: Array[Material]`, `environments: Array[Environment]` | What to warm, besides what `scan` finds |
| `auto_start` (true) | Starts after every `_ready` of the level; off: call `start()` |
| Scan: `scan` (true), `scan_root` (empty: the parent) | Finds what to warm (`WarmupPlan.scan`) |
| Screen: `screen: PackedScene` | `warmup_screen.tscn` or a scene inherited from it. An open screen is used instead |
| Pace: `per_batch` (8), `frames_per_batch` (2), `max_passes` (3) | How many at a time, for how long, how many passes at most |
| Where: `distance_m` (3), `camera` (empty: the viewport's, or one of its own) | Where the 3D copies go |
| `plan: WarmupPlan` | The list and how far it got |
| `start()`, `is_running()`, `is_done()` | `start()` once done warms everything again and shows the screen again |
| `progressed(ratio)`, `finished` | 0 at the start, then up after each batch (the first pass to 90 %), 1 once at the end; then `finished` |
| Editor | Warnings: nothing to warm, no screen, a sky or fog material in `materials`. Button **List what it warms** |

### `WarmupScreen` (CanvasLayer)

| | |
|---|---|
| `static change_scene(tree, path, screen_scene = null) -> WarmupScreen` | Covers a change to `path`: shows itself, loads the scene on a thread, swaps, follows its Warmup or closes after `handover_frames`. A second call while one is on its way returns that screen |
| `static current(tree) -> WarmupScreen` | The open screen (not a closing one), or null |
| `failed(path)` | The scene did not load: it closes and the game stays where it was |
| `follow(warmup)`, `show_progress(ratio, text)`, `close()` | A Warmup calls `follow`; your own load can drive it with the other two |
| `loading_text`, `warming_text`, `fade_s` (0.25), `handover_frames` (3), `frames_before_load` (2) | Texts (translation keys work), the fade out, the wait for a Warmup, the frames it is drawn before the load starts (on the web without threads the load blocks) |
| Nodes: `bar: Range`, `status: Label`, `cover: CanvasItem` | Set in the scene |
| `phase` | `SHOWN`, `LOADING`, `HANDING_OVER`, `WARMING`, `CLOSING` |

### `WarmupPlan` (RefCounted)

`add_scene(scene)`, `add_material(material)` (a sky or fog one is left out), `add_environment(environment)`, `add_hidden(node)`, `scan(root)`, `size()`, `taken()`, `progress()`, `is_done()`, `next(count) -> Array[Object]`, `rewind()`, `clear()`, `items()`. A hidden node the level freed meanwhile is skipped by `next` and `items` (it counts as given).

### `WarmupGhost` (RefCounted, static)

`of_scene(scene) -> Node`, `of_material(material) -> Node`, `of_node(node) -> Node` (null when it draws nothing), `kind_of(material)` (`Shader.MODE_SPATIAL`, `MODE_CANVAS_ITEM`, `MODE_PARTICLES` or -1), `copies(type)` (copied as it is), `paints(type)` (draws something itself), `is_2d(ghost)`.

## You want → you write

| You want | You write |
|---|---|
| A bullet that hitches the first time it is fired | Nothing: `scan` finds the spawner's `@export var bullet: PackedScene` |
| A scene your code loads by path | Add it to `scenes` (or export it as a `PackedScene` where it is used) |
| A material your code puts on later (a hit flash) | Add it to `materials` |
| A day cycle that switches environments | Nothing if they are exports; otherwise add them to `environments` |
| A menu → level change with a bar | `WarmupScreen.change_scene(get_tree(), path)`, and `failed` to give the button back |
| Your own screen look | An inherited scene of `warmup_screen.tscn`, in `screen` and in `change_scene` |
| Your own load drives the screen | `show_progress(ratio, text)` and `close()` |
| A level that waits for the warmup | Connect `finished`, or `progressed` for your own bar |
| Warm again (after loading new content) | `start()` once it is done (everything again, with the screen) |

## Tips

- **Warm in the real level.** The shaders that compile depend on the lights, shadows, fog and environment around them: a warmup in an empty scene can miss the variants play needs. The 3D copies are lit by what reaches the spot in front of the camera; an effect that plays next to a lamp in another room may still compile that lamp's light pass the first time.
- **A scene by path is invisible to `scan`.** `load("res://fx/" + name + ".tscn")` cannot be found; export the scene, or list it.
- **Save in the scene what your code sets.** A material your script assigns in `_ready`, or a mesh it builds, is not in the copy (no script runs); save it in the scene, or add the material to `materials`.
- **Fewer per batch keeps the bar moving.** One frame may compile several shaders; with `per_batch` at 2 or 4 the screen stays smooth on a slow phone.
- **Forward+ / Mobile.** Godot 4.4+ already compiles much at load time; the Warmup covers the rest (what enters the tree later). Turn on what changes shader variants (MSAA, shadow quality, GI) before the warmup, not during play.
- **What it leaves out:** CSG, soft bodies, reflection probes, GI, occluders, tile maps, video and a `ViewportTexture` are not copied (they would bake, collide, cull or point at a viewport the copy lacks). A hidden skinned mesh of the level is copied without its skeleton; list its scene instead. A sky or fog material is drawn through `environments`.

## Tests

```bash
godot --headless --path warmupkit_lab --import
godot --headless --path warmupkit_lab --script res://addons/warmup_kit/tests/warmup_test_runner.gd
```

`WARMUPKIT TESTS PASS (n)`. The hitch itself, with a window: `warmupkit_lab/run/stutter.sh` (see the lab's README).
