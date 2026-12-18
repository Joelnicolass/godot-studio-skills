---
name: godot-post-kit
description: >-
  Post-process for a Godot 4 3D game that also runs on the web, with the
  PostKit addon: one PostStack draws soft far depth of field, a radial speed
  blur, anamorphic glare on the sun and lamps, shockwave rings with a lens
  pulse and colour fringes, god rays from the sun, depth-only ambient
  occlusion and contact shadows toward the sun that leave the sunlit
  ground bright, and a vignette, in three full-screen passes (the blurs
  under mist, particles and glass, the lens over them), in
  Compatibility (WebGL 2), Forward+ and Mobile. Presets low, medium and high, a look
  material with every number, fire() for blasts and hits, shown in the
  editor's 3D view, and Compatibility's tonemapper undone so the colours do
  not shift. Use when the user wants post-process, post-processing, screen
  effects, depth of field, tilt-shift, motion or speed blur, bloom-like
  glare, lens flare streaks, shockwaves, screen distortion on explosions,
  chromatic aberration, god rays, light shafts, SSAO on the web, contact
  shadows (things that float, grass or pebbles with no shadow), a vignette,
  quality presets for effects, or /add-post. Not camera shake, hit-stop,
  particles, colour grading LUTs, nor what an explosion does in the game;
  nor a whole-screen style that reads no depth (a palette, big pixels,
  dithering, a tube TV, film, a grade over a 2D game): that is FilterKit
  (/add-filter).
---

# Godot — post-process on every renderer (PostKit)

Addon `addons/post_kit/` in the **game's** project. Reference: `addons/post_kit/README.md`.

If the addon is missing:

```bash
./install.sh --addon /path/to/godot-project post_kit
```

Enable the **PostKit** plugin. Scoped request: `/add-post`. Composition: [godot-composition-first](../godot-composition-first/SKILL.md); the rest of the feel (shake, hit-stop, particles): [godot-juicy](../godot-juicy/SKILL.md).

## Rules

- **Presentation only.** The passes read the screen and draw over it: no gameplay reads it. With no display (a dedicated server) the stack draws nothing.
- **Not FilterKit.** A style of the whole screen that reads no depth (a palette, big pixels, dithering, a tube TV, film grain, a grade, also over a 2D game) is FilterKit's (`/add-filter`). Both can run: the filter draws over the stack's passes.
- **One PostStack per view.** Its `camera` is the view's camera; its `sun` the `DirectionalLight3D` for the god rays and the contact shadows. A second camera of the same world (a minimap) leaves the stack's `layers` out of its cull mask, and so does a ReflectionProbe. The sun's `light_cull_mask` keeps them.
- **Ask the renderer first.** On the web or an older phone (Compatibility) PostKit is the only way to get depth of field, AO and god rays. On a computer with Forward+, Godot's own SSAO, glow and depth of field (`Environment`, `CameraAttributes`) look better: turn PostKit's AO and depth of field off there and keep the rest. Godot has no contact shadows: keep PostKit's with Godot's SSAO.
- **Three passes.** The shade pass darkens the opaque scene (ambient occlusion, contact shadows); the blur pass moves and blurs it (depth of field, speed blur, the kicks' rings) before the transparent things are drawn, so mist, particles and glass stay over the blur, sharp; the main pass is the lens over everything (vignette, colour fringes, glare, god rays). To draw something after the lens (no vignette over it), its material goes at `render_priority` 127 with a `sorting_offset` larger than its distance to the camera plus 100 m. Contact shadows take only the sun's light, and ambient occlusion the rest of it (`ao_light_affect` 0, as Godot's SSAO by default). In Forward+ and Mobile the shade pass reads the sun's own shadow at each pixel (no double darkening, none at night); in Compatibility it guesses from how bright a pixel is (`sunlit_floor`) and the sun's light, and follows Compatibility's own pass for a sun with shadows. Thin things (grass, rods) want a small `contact_thickness_m`. In a scene with many shadowed lamps, put the stack's `layers` on a layer the lamps leave out of their `light_cull_mask`.
- **Emissive decals** land on the lit shade pass too: leave the stack's `layers` out of their `cull_mask` (the stack warns).
- **Leave out what shades itself.** Grass with its own shading, a face: its material writes a stencil value (`StandardMaterial3D`: stencil Custom, Write, Always; a shader: `stencil_mode write, compare_always, 128;`) and the stack's `shade_skip_stencil` is that value.
- **A preset per quality level.** `presets/high.tres` on a computer, medium or low on a phone or the web; the game's settings menu sets `preset`. God rays and AO are only in high: they read the most depth. Contact shadows are in medium and high (`contact_steps` in the look).
- **The look is the numbers.** `looks/default.tres`, or a copy per level or mood (duplicate it, change the copy, put it in `look`). One owner per number: the look. At runtime, `set_look_value(name, value)` (every copy the stack draws), never the shared `.tres`.
- **Feed it, do not drive it.** `speed_amount` (0 to 1) and `speed_heading` from the player's speed and velocity; `fire(world_point, strength, kick)` from the game's blast or hit; `fire_on_screen(pixel)` for a HUD hit; `clear()` on a cut or a menu; `rays_scale` from a day cycle.
- **Kicks are resources.** `kicks/hit.tres`, `blast.tres`, `boom.tres`, or the game's own `PostKick` per kind of event; `strength` scales one by how big it was. An explosion's particles are drawn over the ring, not bent by it.
- **Glare needs light over the threshold:** an emissive material (`emission_energy_multiplier` over 2) or the sun's disk; an unshaded material has no emission.
- **Glare's copies blur with the distance** (`glare_blur`, 0.25; 0 for sharp copies). A small light with a long streak (more than about ten times as long as the light is wide) is grainy at the look's 8 `glare_taps`: 12 to 16 smooth it, each tap costing about 0.1 ms at 1600 × 900 on an M4 (the README's costs).
- **Warm it.** The passes compile the first time they draw (the stack always draws its first frame, the shade pass lit when it has a sun): set `sun` and `shade_skip_stencil` in the scene, not later. In Compatibility that is a hitch: have the stack in the level while it loads, or behind a loading screen that warms shaders (WarmupKit: `/add-warmup`).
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

Start from `addons/post_kit/examples/minimal/minimal.tscn` (a road of pillars toward a low sun, pebbles with no shadow of their own; keys 1 to 8 turn each effect on and off).

## What goes where

| Kit | Game |
|---|---|
| The pass, its effects, the switches, the presets | Which preset (a settings menu), which effects a level turns off |
| The look (`looks/default.tres`) | Its own looks per level or mood |
| `fire`, `fire_on_screen`, `clear`, the kicks | When something explodes or hits, how big; its own kicks |
| `speed_amount`, `speed_heading`, `sun`, `rays_scale` | Its speed, its velocity, its sun (also for the contact shadows), its day cycle |
| Compatibility's colour (the tonemapper undone) | Its `Environment` |

## Done when

- The `PostStack` shows no warnings, and the 3D view shows the effects as the game will.
- **Fire a kick** in the inspector plays a ring in the 3D view; in play, a blast sends one from where it was, and a run streaks the edges.
- The colours with the stack on match the colours with every effect off (no brighter, no shifted), in the renderer the game ships.
- The preset for the slowest target (the web build, a phone) keeps its frame rate.
- `godot --headless --path postkit_lab --script res://addons/post_kit/tests/post_test_runner.gd` gives `POSTKIT TESTS PASS` (in the kit's repo).

## Antipatterns

- Two full-screen passes that should chain (a blur, then a ring): they read the same copy of the screen; PostKit's blur pass has every effect that moves or blurs the picture for that reason, its shade pass only darkens, and its main pass only darkens the corners and adds (light, the fringes' difference).
- A screen-reading shader of the game's own in Compatibility that writes back what it read: it brightens a tonemapped picture (PostKit's `post_display.gdshaderinc` shows the way back).
- Every effect on for a phone: use a preset.
- Painting the shared look at runtime, or `material()` for ambient occlusion, contact shadows, depth of field or the speed blur (the shade and blur passes have their own copies, `shade_material()` and `blur_material()`): use `set_look_value()`.
- A camera shake or hit-stop expected from PostKit: that is the game's (godot-juicy).
