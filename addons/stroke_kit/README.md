# <img src="icons/stroke_kit.svg" width="32" height="32" alt=""> StrokeKit

Slashes, claw marks, trails and glowing shapes, with no shader to write for each one. Draw a line, pick a style and play it. The stroke can have an ember edge, bend the picture behind it, split its colours and send out a wave where it hits.

StrokeKit has **no** damage, sound, camera shake, particles, network or autoload: its signals say when it hits and when it is over.

## Install

```bash
./install.sh --addon /path/to/godot-project stroke_kit
```

Enable the **StrokeKit** plugin for the shape buttons in the inspector. The nodes and the preview work without it.

## In 3 steps

1. Add a `Stroke3D` (or a `Stroke2D`). It comes with an arc: move its handles, it is an ordinary `Path3D`.
2. Drag a style from `addons/stroke_kit/styles/` to `style`. The editor shows it as you draw.
3. In the game:

```gdscript
$Stroke3D.play()
```

Try it with the inspector's **Play** button, or scrub it with `preview_at`.

## Where the line comes from

- **Drawn.** The handles of `curve`. The **Arc**, **S**, **Zigzag** and **Circle** buttons, at the top of the inspector, change it to that shape. A line that ends where it starts has no tips: a magic circle, a ring of fire.
- **From one place to another.** It stretches what you drew, facing the camera. It stays there even if the node moves:

```gdscript
$Stroke3D.play_between(claw.global_position, target.global_position)
```

- **Behind something that moves.** Put the tip of the sword, a `BoneAttachment3D` or a bullet in `follows`. Turn `tracing` on and off from the attack's animation; `play()` does it on its own, for as long as the style lasts. `trace_time` says how much of the way it keeps.

In a `Stroke3D`, draw on the node's XY plane: that is the side `play_between()` turns to the camera.

## Where it is drawn

| `draws_on` | What it bends | What hides it |
|---|---|---|
| `Picture` | All you see: fire, glass, hands and particles too | Nothing. It goes on a layer of its own (`layer`, -1: under the HUD) |
| `World` | Only what is opaque. What is transparent behind the bent area goes away while it lasts | Walls and bodies |

In Compatibility (the web), a stroke in the `World` bends nothing: its fill and its edge show. With a split screen use `World`: `Picture` is drawn only in the view the node is in.

A `Stroke2D` is drawn in its place among the other nodes and bends what is under it. To fade it use `strength`, not `modulate`.

## The styles

| File | What it is |
|---|---|
| `claw` | Four black claws with an ember edge; the picture is left in strips and a wave goes out |
| `blade` | A bright sword's slash, with a trail |
| `crescent` | A crescent in solid colour that falls apart |
| `fire_whip` | A whip of fire |
| `magic_circle` | Three lines of light. It stays open until `close()`; draw it on a circle |
| `ink` | A brush stroke |
| `ice_crack` | Cracks that cross each other |
| `gust` | A gust of wind: almost only air |

## Your own effect

Duplicate the style that looks the most like it, save it in the game's folders and move its values. Every length is in widths of the stroke (the node's `width`): the same style works for a knife and for a giant. What is at 0, or empty, is not drawn and costs nothing.

| Group | Values |
|---|---|
| **Shape** | `cuts` (how many), `thickness`, `uneven`, `profile` (how thick it is along the way), `lean` (a crescent), `ragged` and `ragged_size` (bites), `wander`, `wander_size` and `wander_sharp` (waves or cracks) |
| **Fill** | `fill` (from one side of the cut to the other), `fill_light` (0 covers, 1 adds light), `fill_energy`, `streaks` and `streak_length` (the hairs of a brush or of the wind), `tail_fade` |
| **Edge** | `edge` (from its faintest light to its hottest), `edge_energy`, `edge_width`, `edge_glow` and `edge_glow_size`, `edge_flicker`, `edge_side` (only one side) |
| **Air** | `air_reach`, `air_drag` (the picture goes after the stroke), `air_boil`, `air_slip` (strips out of place), `air_part` (it opens), `air_smear` and `air_fringe` (it stretches and splits its colours) |
| **Wave** | `wave_push`, `wave_reach`, `wave_time` |
| **Beat** | `arrive_time` and `arrive_ease`, `hit_at`, `stick_time`, `follow_time`, `stay_time` or `stays_open`, `close_time`, `close_from_tail`, `dissolve`, `flow`, `real_time` |

**The beat sells the blow more than the drawing.** The stroke gets to `hit_at`, sticks for an instant (`stick_time`), and only then opens to its end and lets the wave go. It runs in real seconds: a hit-stop with `Engine.time_scale` does not slow it, unless you turn `real_time` off.

**A bigger effect** is several strokes in a scene, each with its style, and an `AnimationPlayer` that calls `play()`.

**So it does not repeat:** change `pattern` at each blow and the bites and the embers come out different.

## By hand

If the blow has a beat of its own, move it yourself with `run`:

```gdscript
stroke.place_between(from, to)
stroke.run.open()         # the air starts to pull
stroke.run.head = 0.6     # how far it got, from 0 to 1; in every frame
stroke.run.strike()       # it hit: the wave leaves from there
stroke.run.close()        # it closes on its own
```

## What it costs

At rest, nothing. Measured on an M4 at 1600 × 900, in Forward+ and over the picture, with strokes half a screen long: `ink` 0.1 ms, `magic_circle` 0.2, `claw` and `crescent` 0.4, `ice_crack` 0.5, and `blade`, `fire_whip` and `gust` 0.7. The same in Compatibility. In the world, up to 1 ms. The script, 0.04 ms a stroke. Not measured on a phone yet.

- You pay for the surface: a narrower stroke, or one farther away, costs less.
- A style with nothing in **Air** or **Wave** does not read the picture, which is the most expensive part on a phone.
- The first time one is drawn, Godot compiles its shader. If the game hitches at the first blow, draw one behind the loading screen.

## Limits

- The line has up to 64 points. A longer curve is simplified.
- In the style's inspector, the left side is the outside of an arc drawn from left to right (`fill`, `lean`, `edge_side`). Draw it the other way and they swap.
- What is less than 5 cm in front of the camera is cut.

## API

| `Stroke3D` / `Stroke2D` | |
|---|---|
| `style`, `width`, `strength`, `pattern`, `stays_behind` | What and how much. `stays_behind`: it stays where it started even if the node goes on |
| `draws_on`, `layer` | Only in `Stroke3D` |
| `autoplay`, `free_when_finished` | For a scene added at each blow |
| `follows`, `trace_time`, `tracing` | Something else draws the line |
| `play()`, `play_between(from, to)`, `close()` | |
| `place_between(from, to)`, `run` | To drive it by hand |
| Signals `struck`, `finished` | When it hits, when nothing is left |

`StrokeRun` (`run`): `play()`, `open()`, `strike()`, `close()`, `stop()`, `step(delta)`, `seek(at)`, `is_on()`, `is_closing()`, `head`, `closed`, `air`. `StrokeShapes`: `arc()`, `circle()`, `ess()`, `zigzag()` and `flat()`, which turns one into 2D. `StrokeStyle`: `beat_time()`, `hit_time()`, `open_time()`, `reach()`, `bends()`, `draws()`.

## Examples

- `examples/minimal/minimal.tscn`: drag to slash; ← / → change the style, W puts it in the world, T slows the game, C opens a circle on the floor.
- `examples/blade/blade.tscn`: a sword whose tip draws its slash; the animation turns `tracing` on.
- `examples/minimal_2d/minimal_2d.tscn`: slashes in 2D and a ball with a trail.

## Tests

```bash
godot --headless --path <project> --script res://addons/stroke_kit/tests/stroke_test_runner.gd
```

`STROKEKIT TESTS PASS (n)`. The checks with a window (pixels and editor) are in `strokekit_lab/`.
