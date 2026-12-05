---
name: godot-post-kit
description: >-
  Post-process for a Godot 4 3D game that also runs on the web, with the
  PostKit addon: one PostStack draws soft far depth of field, a radial speed
  blur, anamorphic glare on the sun and lamps, shockwave rings with a lens
  pulse and colour fringes, god rays from the sun, depth-only ambient
  occlusion and a vignette, in one full-screen pass, in Compatibility
  (WebGL 2), Forward+ and Mobile. Presets low, medium and high, a look
  material with every number, fire() for blasts and hits, shown in the
  editor's 3D view, and Compatibility's tonemapper undone so the colours do
  not shift. Use when the user wants post-process, post-processing, screen
  effects, depth of field, tilt-shift, motion or speed blur, bloom-like
  glare, lens flare streaks, shockwaves, screen distortion on explosions,
  chromatic aberration, god rays, light shafts, SSAO on the web, a vignette,
  quality presets for effects, or /add-post. Not camera shake, hit-stop,
  particles, colour grading LUTs, nor what an explosion does in the game.
---

# Godot — post-process on every renderer (PostKit)

Addon `addons/post_kit/` in the **game's** project. Reference: `addons/post_kit/README.md`.

If the addon is missing:

```bash
./install.sh --addon /path/to/godot-project post_kit
```

Enable the **PostKit** plugin. Scoped request: `/add-post`. Composition: [godot-composition-first](../godot-composition-first/SKILL.md); the rest of the feel (shake, hit-stop, particles): [godot-juicy](../godot-juicy/SKILL.md).

## Rules

- **Presentation only.** The pass reads the screen and draws over it: no gameplay reads it. With no display (a dedicated server) the stack draws nothing.
- **One PostStack per view.** Its `camera` is the view's camera; its `sun` the `DirectionalLight3D` for the god rays. A second camera of the same world (a minimap) leaves the stack's `layers` out of its cull mask, and so does a ReflectionProbe.
- **Ask the renderer first.** On the web or an older phone (Compatibility) PostKit is the only way to get depth of field, AO and god rays. On a computer with Forward+, Godot's own SSAO, glow and depth of field (`Environment`, `CameraAttributes`) look better: turn PostKit's AO and depth of field off there and keep the rest.
- **A preset per quality level.** `presets/high.tres` on a computer, medium or low on a phone or the web; the game's settings menu sets `preset`. God rays and AO are only in high: they read the most depth.
- **The look is the numbers.** `looks/default.tres`, or a copy per level or mood (duplicate it, change the copy, put it in `look`). One owner per number: the look. At runtime, change `material()` (the stack's copy), never the shared `.tres`.
- **Feed it, do not drive it.** `speed_amount` (0 to 1) and `speed_heading` from the player's speed and velocity; `fire(world_point, strength, kick)` from the game's blast or hit; `fire_on_screen(pixel)` for a HUD hit; `clear()` on a cut or a menu; `rays_scale` from a day cycle.
- **Kicks are resources.** `kicks/hit.tres`, `blast.tres`, `boom.tres`, or the game's own `PostKick` per kind of event; `strength` scales one by how big it was. Inside a ring and where colour fringes split the picture, transparent things (an explosion's particles) do not show while the kick plays: a kick with `fringe_px` 0 hides them only inside its ring.
- **Glare needs light over the threshold:** an emissive material (`emission_energy_multiplier` over 2) or the sun's disk; an unshaded material has no emission.
- **Warm it.** The pass compiles the first time it draws (the stack always draws its first frame). In Compatibility that is a hitch: have the stack in the level while it loads, or behind a loading screen that warms shaders (WarmupKit: `/add-warmup`).
- **No kit depends on another.** The game calls `fire()` from its own explosion, and sets `speed_amount` from its own speed.

## Tree

```
Level (Node3D)
├── WorldEnvironment                      # any tonemapper, glow, adjustments: PostKit follows them
├── Sun (DirectionalLight3D)
├── Player (CharacterBody3D, player.gd)   # sets %PostStack.speed_amount and speed_heading
│   └── Camera3D
├── Explosions (Node3D, explosions.gd)    # %PostStack.fire(at, 1.0, BOOM) on each blast
└── PostStack                             # preset from the settings; camera = Camera3D; sun = Sun
```

Start from `addons/post_kit/examples/minimal/minimal.tscn` (a road of pillars toward a low sun; keys turn each effect on and off).

## What goes where

| Kit | Game |
|---|---|
| The pass, its effects, the switches, the presets | Which preset (a settings menu), which effects a level turns off |
| The look (`looks/default.tres`) | Its own looks per level or mood |
| `fire`, `fire_on_screen`, `clear`, the kicks | When something explodes or hits, how big; its own kicks |
| `speed_amount`, `speed_heading`, `sun`, `rays_scale` | Its speed, its velocity, its sun, its day cycle |
| Compatibility's colour (the tonemapper undone) | Its `Environment` |

## Done when

- The `PostStack` shows no warnings, and the 3D view shows the effects as the game will.
- **Fire a kick** in the inspector plays a ring in the 3D view; in play, a blast sends one from where it was, and a run streaks the edges.
- The colours with the stack on match the colours with every effect off (no brighter, no shifted), in the renderer the game ships.
- The preset for the slowest target (the web build, a phone) keeps its frame rate.
- `godot --headless --path postkit_lab --script res://addons/post_kit/tests/post_test_runner.gd` gives `POSTKIT TESTS PASS` (in the kit's repo).

## Antipatterns

- Two full-screen passes that should chain (a blur, then a ring): they read the same copy of the screen; PostKit's effects are one pass for that reason.
- A screen-reading shader of the game's own in Compatibility that writes back what it read: it brightens a tonemapped picture (PostKit's `post_display.gdshaderinc` shows the way back).
- Every effect on for a phone: use a preset.
- Painting the shared look at runtime: change `material()`.
- A camera shake or hit-stop expected from PostKit: that is the game's (godot-juicy).
