---
name: godot-ground-kit
description: >-
  Footprints that sink in mud, snow or sand: a 3D ground for Forward+ and Mobile, not for the web.
  GroundKit addon: a SoftGround3D draws up to four layers with lumps that move the mesh, puddles in
  the low spots and footprints that stay; a GroundSteps3D on the character leaves them as it walks
  and press() marks with anything else (a barrel, a wheel). The terrain comes from two images, the
  wetness changes with rain. Use for tracks, a deformable ground, a muddy path, puddles, trails or
  /add-ground. Not grass (GrassKit), not blood stains (SpillKit), and not a terrain editor.
---

# Godot — a ground that gives way (GroundKit)

Addon `addons/ground_kit/` in the **game** project. Reference: `addons/ground_kit/README.md`.

If the addon is missing:

```bash
bash <repo>/install.sh --addon-only /path/to/godot-project ground_kit  # <repo>: the clone of the kits (skill godot-kits, §5)
```

There is nothing to enable. Bounded request: `/add-ground`. Composition: [godot-composition-first](../godot-composition-first/SKILL.md).

## Rules

- **Look at the renderer before anything else.** It is for Forward+. Mobile draws it too. In Compatibility it does not show up, so a web game cannot use it: say so before starting.
- **One node for the ground and one for the feet.** `SoftGround3D` with a layer in `layers`, and a `GroundSteps3D` on the character at the height of the feet, with its `mark`. Walking already leaves footprints.
- **Anything else that rests calls `press`.** `ground.press(mark, where, angle, strength)`: a barrel, a wheel, a blow. The game decides when.
- **A tremor or a stomp that runs over the ground is `show_wave`.** `ground.show_wave(center, radius, height, width)` in every frame while it runs. It moves nothing that stands on it. The grass and the trees go up with GrassKit's own `GrassWind.show_wave`, with the same numbers.
- **Each material is a `.tres`.** Start from a copy of `layers/mud.tres`, `sand.tres` or `snow.tres` in the game's folders. `softness` says how far it sinks, `rim` whether it raises an edge, `holds_shape` whether it keeps the shape, `wetness` how much it shines. Up to four layers; the first is the one where no image says otherwise.
- **Each mark is another.** A `GroundMark` is an image seen from above, **with the front pointing up** and of the right foot: middle grey is the level of the ground, black the deep part, white what rises around it.
- **The terrain is two images.** `set_shape(heights, cover, area)`: metres in the red of one, and how much of each layer there is in the four channels of the other. The game generates or loads them; the kit brings no terrain editor.
- **The collision follows the heights, not the footprints.** They are centimetres, and that way the camera does not shake. Do not use it to make somebody sink: that belongs to the game's movement.
- **Puddles that reflect what is around them are one checkbox.** `water_reflections`, off by default: trees, walls, whoever walks by. Do not turn on the reflections of the `Environment` (`ssr_enabled`) just for the puddles: the whole screen pays for them. For a graphics option, `reflection_steps` (24; with 10 it costs less and loses what is thin).
- **Rain is two values of the ground:** `wetness` wets it little by little, and `rain` makes the rings of the drops in the puddles. Move them together, from the game's weather. The falling drops are particles.
- **Presentation only.** No rule reads the footprints. What slows down in the mud is asked with `layers_at(where)`.
- **It neither saves them nor sends them over the network.** Each peer draws its own from its own characters; they are not saved with the game.
- **The shade of what stands on it comes in as an image.** `set_shade(image)` takes any image (red, from 0 to 1) and `shade_feet(places, radii)` darkens the foot of trees and posts. With GrassKit, the game joins them: `ground.set_shade(grass_ground.shade_image())`. Neither kit names the other.
- **One ground per scene, if that will do.** With several, pick in `ground` which one each `GroundSteps3D` treads.

## Tree

```
World (Node3D)
├── SoftGround3D            # layers = [mud.tres, leaves.tres]; set_shape from the level
├── Player (CharacterBody3D)
│   └── GroundSteps3D       # at the height of the feet; mark = boot.tres; stepped → sound
└── Barrel                  # when it falls: ground.press(round, global_position)
```

Start from `addons/ground_kit/examples/surfaces/surfaces.tscn` (mud, sand and snow, with two walkers).

## What goes where

| Kit | Game |
|---|---|
| The mesh, the lumps, the water, the footprints and how they appear | Where each material is and what heights it has (`heights`, `cover`) |
| `GroundSteps3D`: when each foot comes down | The sound of the step (`stepped`), the movement, who treads |
| `layers_at(where)` | How much the mud slows down |
| `wetness` | When it rains |

## Done when

- The ground shows no warnings and is seen in the editor.
- Walking, the toes point where the character goes, and the left foot stays on the left.
- No footprints show up in a jump, and the camera does not shake.
- The cost fits the budget of the target hardware (if not: fewer `cells`, or `fine_shadows`, `cast_shadows` and `water_reflections` off, or fewer `reflection_steps`).
- `godot --headless --path groundkit_lab --script res://addons/ground_kit/tests/ground_test_runner.gd` gives `GROUNDKIT TESTS PASS` (in the kit's repo).

## Anti-patterns

- Offering it for a web game: Compatibility does not draw it.
- Decals for the footprints on this ground: they do not sink it, and they look stuck on.
- Editing the kit's layers or marks in place: copy them to the game's folders.
- A mark with its front pointing down to "fix" a footprint the wrong way round: the front points up.
- Turning or scaling the `SoftGround3D`: it only moves.
- Blood or paint with `press`: a mark sinks, it does not colour. On the floor that is SpillKit, and on the grass GrassKit.
