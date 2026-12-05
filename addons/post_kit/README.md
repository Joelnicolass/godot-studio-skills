# <img src="icons/post_kit.svg" width="32" height="32" alt=""> PostKit

Post-process for a 3D game that also runs on the web: the far background blurs a little, the view streaks toward where it is heading at speed, the sun and the lamps glare, a blast sends a ring through the picture, light falls in shafts between trees or pillars, things darken where they meet the ground, and the corners are a little darker. PostKit draws all of it in **one** full-screen pass, in Compatibility (WebGL 2), Forward+ and Mobile:

- **`PostStack`** (Node): goes anywhere in the scene. It draws the pass through the RenderingServer (nothing is added to the scene), feeds it the camera, the sun and the speed, and plays the kicks of `fire()`. It shows in the editor's 3D view too.
- **`PostPreset`** (Resource): which effects run. `presets/` has low, medium and high.
- **`PostKick`** (Resource): one kind of screen kick (a ring, a lens pulse, colour fringes). `kicks/` has a hit, a blast and a boom.
- **`PostWaves`** (RefCounted): the kicks on the screen, as plain data.
- **The look**: a `ShaderMaterial` with `shaders/post.gdshader` (`looks/default.tres`) holds how every effect looks; each effect is a file of its own (`post_*.gdshaderinc`).

An effect that is off costs nothing, and a stack with nothing to draw hides its pass. With no display (a dedicated server), it draws nothing. No autoload, no network.

## What Godot does and what the kit adds

| | Godot 4.7 | PostKit |
|---|---|---|
| `Environment` and `CameraAttributes` | Glow in every renderer; SSAO, volumetric fog and depth of field only in Forward+ (depth of field also in Mobile): not on the web | Depth of field, ambient occlusion, god rays and glare in Compatibility too |
| `CompositorEffect` | Compute passes for Forward+ and Mobile (RenderingDevice): not on the web | One spatial shader on a full-screen quad, which every renderer draws |
| A screen-reading shader on a quad | Works everywhere, but two of them do not chain (they read the same copy of the screen), and in Compatibility what it writes is tonemapped again: a pass that writes back what it read brightens the picture | Every effect in one pass, with a switch each; the stack reads the scene's `Environment` and the pass undoes its tonemapper, so it writes back the same pixel (any tonemapper, exposure, glow, adjustments or 3D scale) |
| Screen shakes and kicks | A camera shake or a tween of your own | `fire(point)`: a refraction ring from where it happened on the screen, a lens pulse and colour fringes, four at once |

## Install

```bash
./install.sh --addon /path/to/godot-project post_kit
```

Enable the **PostKit** plugin (it only refreshes a stack's warnings when you select it; the classes work without it).

## In 3 steps

1. Add a `PostStack` to the level. Set `camera` (empty: the viewport's camera) and `sun` (the `DirectionalLight3D` for the god rays). Drag a preset to `preset` (`addons/post_kit/presets/`): high on a computer, medium or low on a phone.
2. Tune how it looks in its `look` (empty: `looks/default.tres`). To change a value for one level only, duplicate the look, change the copy and put it in `look`. In the editor the 3D view shows it as you change it.
3. Feed it from the game: `speed_amount` (0 to 1) from the speed, `fire(point)` or `fire_on_screen(pixel)` on a blast or a hit, and `clear()` to end every kick at once (a cut, a menu).

```
Level (Node3D)
├── WorldEnvironment
├── Sun (DirectionalLight3D)
├── Player
│   └── Camera3D
└── PostStack                     # preset = presets/high.tres; camera = Camera3D; sun = Sun
```

```gdscript
const BOOM := preload("res://addons/post_kit/kicks/boom.tres")


func _physics_process(_delta: float) -> void:
	%PostStack.speed_amount = inverse_lerp(8.0, 30.0, velocity.length())   # streaks from 8 m/s, full at 30
	%PostStack.speed_heading = velocity                                        # they point where it goes


func _on_exploded(at: Vector3) -> void:
	%PostStack.fire(at, 1.0, BOOM)        # a ring from where it is on the screen, a lens pulse
```

Select the PostStack and press **Fire a kick** in the inspector: the kick plays in the 3D view (nothing is saved). The 3D view shows the effects as the game will (`preview_in_editor` turns it off).

## Minimal example

`examples/minimal/minimal.tscn` (the lab's main scene, F5): a camera runs down a road of pillars toward a low sun, past lamps that glow. The far pillars blur, the lamps and the sun glare, shafts of light fall between the pillars, the pillars darken where they meet the ground. Shift runs (the speed blur), a click on the ground fires a blast there, Space a boom in the middle; 1 to 7 turn each effect on or off, Q / W / E use the presets low, medium and high. `minimal.gd` only moves the camera and feeds the stack.

## How it works

- **One pass.** After the opaque scene, a 2 × 2 quad covers the screen with the look's material (a copy of it, drawn last among the transparent things). It reads the screen and its depth, bends where it is read from (the rings, the lens pulse, colour fringes), blurs (depth of field, speed blur), darkens (ambient occlusion, vignette) and adds light (god rays, glare). It blends with premultiplied alpha: where it does not bend or blur, what was drawn under it stays, transparent things included.
- **Switches.** Each effect has a switch in the shader, set from the preset (and `set_effect()`); an effect that is off skips its taps. A switch changed in the preset itself (in the inspector too) reaches every stack using it at once. The stack hides the pass when nothing would draw: none of the effects that always draw is on (depth of field, glare, ambient occlusion, lens, god rays with a sun), the speed blur is at 0 and no kick plays. It always draws the first frame, so the shader is ready before the first kick.
- **The look.** The stack draws a copy of `look`, last among the transparent things (whatever render priority the look's file has). In the editor, a value changed in the look's file reaches the copy at once; in the game, change the copy (`material()`), for one stack only. The uniforms the stack writes (the switches, the rings, the sun, the speed, the display) are not the look's (`post_feed.gdshaderinc`).
- **The kicks.** `fire(point)` puts a ring where the point is on the screen (none if it is behind the camera, or too far off the screen for the ring to reach it); `fire_on_screen(pixel)` where you say. A kick is drawn from its start. Four rings at once; a fifth takes the oldest. A kick with a lens pulse or fringes replaces the last one's. `strength` scales the bend, the pulse and the fringes. They run on the stack's own time (`_process`), paused with the tree.
- **The sun.** The god rays start where `sun`'s light comes from, projected to the screen. The shafts fade as the sun leaves the screen (`rays_offscreen_margin`) or nears the camera's side, and with no sun or a hidden one there are none. Their colour is the light's colour times `rays_tint` times `rays_scale` (lower it at noon in a day cycle).
- **The camera.** `camera` places the sun, the vanishing point and `fire()`'s point on the screen; empty, the viewport's camera. In the editor, the 3D view's camera. The pass goes into that camera's world (a camera in a SubViewport with a world of its own too, or one set at runtime), and its box moves with the camera, so it draws however far from the origin. `layers` are the visual layers the pass is drawn on: another camera of the same world (a minimap, a mirror) whose cull mask leaves them out gets no post-process, and neither does a ReflectionProbe near the camera.
- **Compatibility's colour.** Compatibility tonemaps and encodes what a spatial shader writes, and its screen copy has already been through that. Each frame the stack reads the camera's `Environment` (else the world's, else its fallback): the tonemapper, its white and contrast, the exposure, and whether glow, SSAO, adjustments, a canvas background or a 3D scale move the tonemapper after the scene. The pass undoes it, adds its light in linear and solves what to write back. Checked in the lab: with every tonemapper, glow, adjustments, a 3D scale, HDR 2D and MSAA, the pass writes back the same pixel as an SDR screen shows it (`checks/display_check.tscn`: 0 or 1 / 255, with a window and in WebGL 2), and the god rays add the same light as in Forward+ (`checks/light_check.tscn`). Forward+ and Mobile keep the screen in linear light, and the pass writes linear light.
- **Glare** streaks the pixels over `glare_threshold` (linear, before tone mapping) where the screen keeps any light: Forward+, HDR 2D, and Compatibility when glow moves the tonemapper after the scene. Where the screen caps the light (Compatibility's tonemapped screen, its screen when only SSAO, adjustments, a canvas background or a 3D scale move the tonemapper after the scene, and Mobile, which keeps light up to 2 unless HDR 2D is on), it streaks the pixels whose weakest channel is over `glare_threshold_display` of the cap: white light, not a sunlit wall. The stack tells the pass which, each frame.

## The numbers (the look)

| Group | Uniform | Default | What it does |
|---|---|---|---|
| Depth of field | `dof_far_start_m`, `dof_far_end_m` | 30, 120 | Where the background starts to blur and where the blur is full |
| | `dof_max_radius_px` | 3 | The full blur, in pixels at 1080 lines (it follows the screen's height) |
| | `dof_tilt` | 0 | More blur toward the top of the screen (a tilt-shift feel) |
| Speed blur | `speed_blur_length` | 0.05 | Length of the streaks at full speed, a share of the way to the vanishing point |
| | `speed_blur_inner`, `speed_blur_outer` | 0.35, 1 | Where the blur starts and where it is full, in screen heights from the vanishing point |
| Glare | `glare_threshold`, `glare_threshold_display` | 1.9, 0.96 | How bright a pixel must be to streak (above) |
| | `glare_strength`, `glare_length_px`, `glare_vertical_ratio` | 0.5, 64, 0.3 | How strong and long the streaks are, and the short vertical arm |
| | `glare_tint` | warm white | Their colour |
| Shockwaves | `ring_width_ratio`, `ring_min_width` | 0.35, 0.03 | How wide a ring is |
| | `ring_chroma` | 0.45 | How far the colours split inside a ring |
| God rays | `rays_strength`, `rays_length`, `rays_decay`, `rays_reach` | 0.8, 0.5, 0.95, 0.7 | How bright and long the shafts are, and how far from the sun the sky counts |
| | `rays_on_sky`, `rays_air_m` | 0.35, 60 | How much falls on the sky itself (a halo), and how much air a near wall has in front of it |
| Ambient occlusion | `ao_radius_m`, `ao_intensity` | 0.6, 1 | The area that darkens, and how dark |
| | `ao_bias`, `ao_max_distance_m` | 0.005, 45 | So flat ground does not darken, and where it fades out |
| Lens | `vignette_strength`, `vignette_start`, `vignette_end` | 0.3, 0.45, 1.1 | The corners |
| | `fringe_px` | 0 | Steady colour fringes at the edges, in pixels at 1080 lines |

A kick (`PostKick`): `ring_radius` (screen heights), `ring_bend`, `ring_s`, `ring_transition` and `ring_ease` (its growth); `lens_pulse` and `lens_s`; `fringe_px` and `fringe_s`.

| Kick | Ring | Lens pulse | Fringes |
|---|---|---|---|
| `kicks/hit.tres` | small (0.25), 0.3 s | — | 2 px |
| `kicks/blast.tres` (the default) | 0.6, 0.45 s | — | 4 px |
| `kicks/boom.tres` | the whole screen, 0.7 s | 0.25 | 8 px |

## What each effect costs

What an effect reads per pixel, where it runs: depth of field 8 colour and 8 depth taps (where it blurs), speed blur 8 colour taps (at speed), glare up to 20 colour taps, shockwaves 3 (while a kick plays), god rays 16 depth taps, ambient occlusion 6 depth taps, lens none. The pass itself reads the screen three times and its depth once. In Compatibility, every pixel the pass changes also goes through the tonemapper and back.

| Preset | Runs |
|---|---|
| `low` | speed blur, shockwaves, lens |
| `medium` | low + depth of field, glare |
| `high` | everything (adds god rays and ambient occlusion) |

The cost grows with the pixels: on a phone or a big screen, lower `scaling_3d_scale` (the pass follows it) or use a lower preset.

## API

### `PostStack` (Node)

| | |
|---|---|
| `preset: PostPreset` | Which effects run (empty: every one). A new preset, or a switch changed in it, resets `set_effect()` |
| `look: ShaderMaterial` | How they look (empty: `looks/default.tres`); the stack draws a copy |
| `kick: PostKick` | What `fire()` plays when it gets none (empty: `kicks/blast.tres`) |
| `camera: Camera3D` | The camera the effects are for (empty: the viewport's) |
| `layers` | The visual layers the pass is drawn on (1) |
| `preview_in_editor` | Shows the effects in the editor's 3D view (true) |
| Speed blur: `speed_amount` (0 to 1), `speed_heading` (world; zero: where the camera looks) | |
| God rays: `sun: DirectionalLight3D`, `rays_tint`, `rays_scale` (1), `rays_offscreen_margin` (0.35 screens) | |
| `waves: PostWaves` | The kicks on the screen (the core) |
| `fire(at, strength = 1, kind = null)` | Plays a kick at a world point (no ring behind the camera or too far off the screen) |
| `fire_on_screen(screen_px, strength = 1, kind = null)` | Plays a kick at a point of the screen, in viewport pixels |
| `clear()` | Ends every kick at once |
| `set_effect(effect, on)`, `is_on(effect)` | Turns one effect on or off over the preset (turning the shockwaves off ends the kicks) |
| `material() -> ShaderMaterial` | The copy of the look it draws with (also before the stack is in a tree) |
| `Effect` | `DOF`, `SPEED_BLUR`, `GLARE`, `SHOCKWAVES`, `GOD_RAYS`, `AO`, `LENS` |
| Constants | `SWITCHES` (the shader switch of each effect), `FED` (the uniforms it writes), `DEFAULT_LOOK`, `DEFAULT_KICK` |
| Editor | Button **Fire a kick**; warnings: a look without PostKit's uniforms, god rays with no sun |

### `PostPreset` (Resource)

`dof`, `speed_blur`, `glare`, `shockwaves`, `god_rays`, `ao`, `lens` (true); `switches() -> Array[bool]` (in `PostStack.Effect` order). Changing a switch emits `changed`.

### `PostKick` (Resource)

`ring_radius`, `ring_bend`, `ring_s`, `ring_transition`, `ring_ease`, `lens_pulse`, `lens_s`, `fringe_px`, `fringe_s` (above).

### `PostWaves` (RefCounted)

`fire(center_uv, strength, kick)` (a center that is not finite: no ring, only the pulse and fringes), `step(delta)`, `is_active()`, `clear()`, `rings() -> PackedVector4Array` (center, radius, bend; `RING_COUNT` = 4), `lens()`, `fringe_px()`.

### Shader

`shaders/post.gdshader` includes one file per effect: `post_shockwave`, `post_lens`, `post_dof`, `post_speed_blur`, `post_ao`, `post_god_rays`, `post_glare`, plus `post_screen` (the screen, depth, position, noise), `post_feed` (what the stack writes) and `post_display` (Compatibility's colour, and back). A copy of the shader works as a look if it keeps `post_feed`'s uniforms.

## You want → you write

| You want | You write |
|---|---|
| Post-process on the web | A `PostStack` with a preset; the renderer is Compatibility |
| Less on a phone | `preset = presets/low.tres` (or medium); a settings menu sets `preset` |
| Streaks at speed | `speed_amount` from the speed, `speed_heading` from the velocity |
| A ring where a blast is | `fire(blast_position)`, or with `kicks/boom.tres` for a big one |
| A hit on the HUD | `fire_on_screen(pixel, 1.0, HIT)` |
| Shafts from the sun | `sun` = the DirectionalLight3D; `rays_scale` from a day cycle |
| Stronger glare, a softer vignette | The look's numbers (a copy of the look per level) |
| One level with no god rays | Its own preset, or `set_effect(PostStack.Effect.GOD_RAYS, false)` |
| A minimap without post-process | Leave the stack's `layers` out of the minimap camera's cull mask (and a ReflectionProbe's) |
| End the kicks on a cut | `clear()` |

## Tips

- **Where it bends or blurs, it draws the opaque scene.** Transparent things (particles, glass) are not in the screen copy: inside a ring, in the blurred background, and where colour fringes (the lens's, or a kick's while it plays) move a channel by a pixel or more, toward the edges, they do not show for that moment. Elsewhere, the middle of the screen included, they stay under the pass as they were. With a kick whose `fringe_px` is 0, an explosion's particles hide only inside its ring.
- **Forward+ has its own.** On a computer with Forward+, Godot's SSAO, glow and depth of field (Environment, CameraAttributes) look better for the same job: turn PostKit's AO and depth of field off there, keep the rest.
- **Glare needs light over the threshold.** An emissive material (`emission_energy_multiplier` over 2) or the sun's disk in the sky. An unshaded material has no emission.
- **Mobile without HDR 2D** keeps light only up to 2, and Compatibility with a 3D scale (or SSAO or adjustments) and no glow keeps it only up to 1: glare uses `glare_threshold_display` there.
- **The first frame** draws the pass with every switch it has on; a game that warms its shaders behind a loading screen should have the stack in the scene then.
- **A dedicated server** draws nothing: the stack does nothing without a display.

## Tests

```bash
godot --headless --path postkit_lab --import
godot --headless --path postkit_lab --script res://addons/post_kit/tests/post_test_runner.gd
```

`POSTKIT TESTS PASS (n)`. With a window: `godot --editor --path postkit_lab -- --postkit-editor-check` checks it in the real editor; `godot --path postkit_lab res://checks/display_check.tscn` checks Compatibility's colour; `checks/light_check.tscn`, run in Forward+ and then in Compatibility, checks the light it adds; `godot --path postkit_lab --script res://probe/shot.gd -- <folder>` saves screenshots of each effect.
