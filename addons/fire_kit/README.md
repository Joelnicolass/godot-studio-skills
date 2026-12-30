# <img src="icons/fire_kit.svg" width="32" height="32" alt=""> FireKit

Fire that moves like fire: flames that rise, twist with the air and stay behind when something moves. A campfire, a torch, a ring that charges, a title in flames, or an enemy that catches fire from the feet up. In 2D and in 3D, on the web too.

FireKit has **no** damage, sound, sparks, smoke, network or autoload. A light of your scene can follow the flames (`light`).

## Install

```bash
./install.sh --addon /path/to/godot-project fire_kit
```

There is nothing to enable: the nodes and the preview work without the plugin.

## In 3 steps

1. Add a `Flames3D` (or a `Flames2D`). It is already a campfire, and the editor shows it burning.
2. Choose what burns in `shape`, and drag a style from `addons/fire_kit/styles/` to `style`.
3. From the game:

```gdscript
$Flames3D.lit = charge        # how far the fire has gone, from 0 to 1
$Flames3D.burning = false     # it dies down on its own, flame by flame
```

## What burns

| `shape` | What it is | `lit` goes |
|---|---|---|
| `Line` | A line `width` metres long: a campfire, a torch, a fuse | From left to right |
| `Ring` | A ring `width` metres across: a charge, a portal | Like a clock, from the top |
| `Image` | A drawing: letters, a sign, runes | From the bottom up |
| `Bodies` | The meshes of the node it hangs from (3D only) | From the feet up |

`catches` changes which way it goes.

- **A ring that charges:** `lit` is the charge. `unlit` leaves low flames on what is missing, and `unlit_gaps` cuts them in pieces. When it is full, `flare()` stirs it all at once. `tip()` says where the fire is getting: put the sparks or the sound there. For a ring in front of the camera, set `faces` to `Fixed`.
- **An enemy on fire:** hang a `Flames3D` from the enemy, with `shape` on `Bodies`. To set it alight, `burning = true` and `lit` from 0 to 1. If something else burns, put it in `bodies`. It changes neither its materials nor its layers.
- **A drawing:** it burns where it is opaque; if nothing in it is transparent, where it is light. With `catches` on `From Image`, its green says when each place catches, from 0 to 1: that is how a rune is painted stroke by stroke (`examples/minimal/runes.png`). For a text, use the texture of a `SubViewport` with a `Label`.

## Its size

`flame_height` is how tall the flames are, in metres (in pixels in 2D); a loose tongue gets a third higher. Everything grows with it: the swirls, the speed and the room it takes. The same style serves for a candle and for a house. A big fire looks bigger when it is slow: lower `speed` in its style.

## The styles

| File | What it is |
|---|---|
| `campfire` | Natural fire, from red to yellow |
| `crimson` | Blood red, with an ember |
| `blue_gas` | A gas ring, a spirit |
| `witch` | Green, slow and twisted |
| `shadow` | Black flames with a violet heart |
| `cartoon` | Three flat colours |

For one of your own, duplicate the closest one into the game's folders and move its values:

| Group | Values |
|---|---|
| **Flames** | `fuel` (little: loose tongues; a lot: a wall of fire), `steady` (how much always burns), `sway` (how much the air twists it), `speed`, `frays` (frayed edges), `bands` (flat colours) |
| **Colour** | `colors` (from the coolest flame to the hottest; the alpha is how much it hides what is behind), `energy`, `halo` and `halo_color` |
| **Ember** | `ember` (how much what burns glows, under the flames; 0 does not draw it), `ember_width`, `uneven` |
| **Charge** | `tip` (how much more it burns where the fire is getting) |
| **Light** | `flicker` (how much the light trembles) |

## Moving with the game

- **A torch in the hand:** the flames stay behind on their own. `trails` says how much: 1, where they were; 0, they go with the hand.
- **The wind:** give your game's wind to `wind`, in metres a second.
- **They are cut at an edge:** with a strong wind or a fast hand, raise `room`.
- **The light:** put an `OmniLight3D` of the scene in `light`; `light_energy` is its energy with the fire whole.
- **Slow motion:** the fire goes with `Engine.time_scale`.
- **Put out, it costs nothing.** `went_out` tells when no flame is left.

## What it costs

Measured on an M4 at 1600 × 900, in Forward+: 0.1 ms for a campfire or a ring, and 0.3 ms for a body, which is also drawn once more, small. In Compatibility, less than 0.1 ms. Still to be measured on a phone and in a browser.

- `resolution` is how many pixels its texture has: 256 is enough; a drawing with thin lines asks for 512, and a fire far away, for 128.
- Off the screen it does not move on.
- The first time it is drawn, Godot compiles its shader. If the game hitches, draw a fire behind the loading screen.

## Limits

- It is a flat sheet. With a camera from above, set `faces` to `Camera`. A ring lying on the ground does not come out of a single one: use several `Line`.
- The fire of a body hangs in front of it, towards the camera: it also covers what is right next to the body on that side. With a split screen, it draws the outline for one camera only, the one of its view.
- With TAA, FSR 2 or MetalFX it can leave a soft trail, like anything transparent.
- In Compatibility, where it shines a lot it hides a little more of what is behind.

## API

| `Flames3D` / `Flames2D` | |
|---|---|
| `style`, `burning`, `strength`, `lit`, `flame_height` | How it looks and how much it burns. `strength` can be tweened |
| `shape`, `width`, `thickness`, `image`, `bodies`, `catches`, `covers`, `faces` | What burns. `covers`: how much the flames hide the drawing or the body. `bodies` and `faces`, 3D only |
| `unlit`, `unlit_gaps`, `gaps`, `gaps_per_second` | What has not caught yet, and the pieces |
| `trails`, `wind`, `light`, `light_energy` | |
| `resolution`, `steps_per_second`, `room`, `preview_in_editor` | Cost |
| `flare(much, seconds)`, `tip()` | |
| Signal `went_out` | |
| `fluid` | `fluid.texture()`: its red is the heat, for a shader of yours. `fluid.glow()`: how much light it gives now |

`FlameStyle`: the values above and `ramp()`, its colours as a texture. `FlameFluid` and `FlameOutline` are the fluid and the outline of the bodies; the nodes use them.

## Examples

- `examples/minimal/minimal.tscn`: a campfire, a ring that charges with Space (R changes it for runes), a dummy that B sets on fire, wind with W; ← / → change the style.
- `examples/minimal_2d/minimal_2d.tscn`: a torch that follows the mouse, a ring that charges with the button, and a title that burns when it is full.

## Tests

```bash
godot --headless --path <project> --script res://addons/fire_kit/tests/fire_test_runner.gd
```

`FIREKIT TESTS PASS (n)`. The checks that need a window (pixels and editor) are in `firekit_lab/`.
