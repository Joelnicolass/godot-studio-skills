# <img src="icons/post_kit.svg" width="32" height="32" alt=""> PostKit

Post-process for a 3D game that also runs on the web: the far background blurs a little, the view streaks toward where it is heading at speed, the sun and the lamps glare, a blast sends a ring through the picture, light falls in shafts between trees or pillars, things darken where they meet the ground and cast thin contact shadows toward the sun, and the corners are a little darker. PostKit draws it in three full-screen passes, in Compatibility (WebGL 2), Forward+ and Mobile: the **shade pass** only darkens (ambient occlusion, contact shadows), the **blur pass** moves and blurs the picture (depth of field, speed blur, the kicks' rings) under the transparent things, and the **main pass** is the lens over everything (vignette, colour fringes, glare, god rays).

- **`PostStack`** (Node): goes anywhere in the scene. It draws the passes through the RenderingServer (nothing is added to the scene), feeds them the camera, the sun and the speed, and plays the kicks of `fire()`. It shows in the editor's 3D view too.
- **`PostPreset`** (Resource): which effects run. `presets/` has low, medium and high.
- **`PostKick`** (Resource): one kind of screen kick (a ring, a lens pulse, colour fringes). `kicks/` has a hit, a blast and a boom.
- **`PostWaves`** (RefCounted): the kicks on the screen, as plain data.
- **The look**: a `ShaderMaterial` with `shaders/post.gdshader` (`looks/default.tres`) holds how every effect looks, every pass's included; each effect is a file of its own (`post_*.gdshaderinc`).

An effect that is off costs nothing, and a pass with nothing to draw hides. With no display (a dedicated server), it draws nothing. No autoload, no network.

## What Godot does and what the kit adds

| | Godot 4.8 | PostKit |
|---|---|---|
| `Environment` and `CameraAttributes` | Glow in every renderer; SSAO, volumetric fog and depth of field only in Forward+ (depth of field also in Mobile): not on the web | Depth of field, ambient occlusion, god rays and glare in Compatibility too |
| Ambient occlusion | SSAO in Forward+ only. It looks better, but it needs a normal pass that draws every opaque thing again | A cheaper one from the depth alone, in every renderer. Like SSAO with `light_affect` 0, it darkens the light other than the sun's (`ao_light_affect`); in Forward+ and Mobile it reads the sun's own shadow to tell them apart |
| `CompositorEffect` | Compute passes for Forward+ and Mobile (RenderingDevice): not on the web | One spatial shader on a full-screen quad, which every renderer draws |
| A screen-reading shader on a quad | Works everywhere, but two of them do not chain (they read the same copy of the screen), and in Compatibility what it writes is tonemapped again: a pass that writes back what it read brightens the picture | The effects in three passes (one that darkens, one that blurs under the transparent things, one for the lens over them), with a switch each; the stack reads the scene's `Environment` and the pass undoes its tonemapper, so it writes back the same pixel (any tonemapper, exposure, glow, adjustments or 3D scale) |
| Screen shakes and kicks | A camera shake or a tween of your own | `fire(point)`: a refraction ring from where it happened on the screen, a lens pulse and colour fringes, four at once |
| Contact shadows | Since 4.8, only in Forward+ (`rendering/lights_and_shadows/contact_shadow/enabled`, off by default; use one or the other). None in Mobile, in Compatibility or in 4.7: where things touch the ground the shadow map's bias leaves a gap, and small things (grass, pebbles) often cast no shadow | Screen-space shadows toward the sun, a short reach, that take only the sun's share of the light: in Forward+ and Mobile the shade pass reads the sun's own shadow, so what it shades never darkens twice |
| Leaving some things out | — | `shade_skip_stencil`: the shade pass skips the pixels the game marks with that stencil value (grass that shades itself, a face) |

## Install

```bash
./install.sh --addon /path/to/godot-project post_kit
```

Enable the **PostKit** plugin (it only refreshes a stack's warnings when you select it; the classes work without it).

## In 3 steps

1. Add a `PostStack` to the level. Set `camera` (empty: the viewport's camera) and `sun` (the `DirectionalLight3D` for the god rays and the contact shadows) in the scene, so the passes compile while the level loads. Drag a preset to `preset` (`addons/post_kit/presets/`): high on a computer, medium or low on a phone.
2. Tune how it looks in its `look` (empty: `looks/default.tres`). To change a value for one level only, duplicate the look, change the copy and put it in `look`. In the editor the 3D view shows it as you change it; in the game, `set_look_value(name, value)` changes it for this stack.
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

`examples/minimal/minimal.tscn` (the lab's main scene, F5): a camera runs down a road of pillars toward a low sun, past lamps that glow. The far pillars blur, the lamps and the sun glare, shafts of light fall between the pillars, the pillars darken where they meet the ground, and the pebbles along the road, which cast no shadow of their own, get contact shadows. Shift runs (the speed blur), a click on the ground fires a blast there, Space a boom in the middle; 1 to 8 turn each effect on or off, Q / W / E use the presets low, medium and high. `minimal.gd` only moves the camera and feeds the stack.

## How it works

- **Three passes.** After the opaque scene, three 2 × 2 quads cover the screen. They read the screen and its depth: Godot copies the screen once, after the opaque scene and before every transparent thing.
  - **The shade pass** (`shaders/post_shade.gdshader`), first among the transparent things, only darkens: ambient occlusion and contact shadows. It writes black with a share of the light to take away (premultiplied alpha), which blends the same in every renderer.
  - **The blur pass** (`shaders/post_blur.gdshader`), right after it, bends where the screen is read from (the rings, the lens pulse) and blurs (depth of field, speed blur). Where it does, it draws the screen copy, which was taken before the shade pass: the shade does not show there. Elsewhere it draws nothing. The transparent things (mist, particles, glass) are drawn after it, over what it blurs or bends, as they are.
  - **The main pass** (`shaders/post.gdshader`), last among the transparent things, is the lens over everything: it darkens the corners (vignette), adds light (god rays, glare) and adds the colour fringes' difference from the copy over what is there, so what was drawn under them stays (a little dimmer only where a fringe darkens a channel, at sharp edges). It skips what the blur pass replaced.
- **Switches.** Each effect has a switch in the shader, set from the preset (and `set_effect()`); an effect that is off skips its taps. A switch changed in the preset itself (in the inspector too) reaches every stack using it at once. Each pass hides when it would draw nothing. The main pass draws when glare, the lens or god rays (with a sun) are on, or a kick plays. The blur pass draws when depth of field is on, the speed blur is over 0, or a kick plays. The shade pass draws when ambient occlusion is on, or contact shadows with a sun. All three always draw the first frame, so the shaders are ready before the first kick.
- **The look.** The stack draws a copy of `look` per pass (their shaders have the same uniforms): the shade and blur passes at the lowest render priority, sorted before any other transparent thing within 100 km (`FIRST_M`), the main pass at the highest, sorted 100 m nearer than the camera (`LAST_M`), after any other transparent thing around it (whatever render priority the look's file has). In the editor, a value changed in the look's file reaches every copy at once. In the game, `set_look_value(name, value)` changes them all, for this stack only; a new `look` starts from its own values. The uniforms the stack writes (the switches, the rings, the sun, the speed, the display) are not the look's (`post_feed.gdshaderinc`).
- **The kicks.** `fire(point)` puts a ring where the point is on the screen (none if it is behind the camera, or too far off the screen for the ring to reach it); `fire_on_screen(pixel)` where you say. A kick is drawn from its start. Four rings at once; a fifth takes the oldest. A kick with a lens pulse or fringes replaces the last one's. `strength` scales the bend, the pulse and the fringes. They run on the stack's own time (`_process`), paused with the tree.
- **The sun.** The god rays start where `sun`'s light comes from, projected to the screen. The shafts fade as the sun leaves the screen (`rays_offscreen_margin`) or nears the camera's side, and with no sun or a hidden one there are none. Their colour is the light's colour times `rays_tint` times `rays_scale` (lower it at noon in a day cycle).
- **The sun's share.** Contact shadows take only the sun's light, and ambient occlusion the rest of it (and `ao_light_affect` of the sun's). In Forward+ and Mobile, while the stack has a `sun`, the shade pass is lit by it (`shaders/post_shade_lit.gdshader`): each pixel is lit where the picture is, so the sun's `light()` gets the sun's own shadow and light there. From those and `scene_albedo` the pass judges the sun's share of the pixel's light. A point the shadow map already shades does not darken again (checked: 99.9 % of those pixels within 1 / 255). Under a weak sun, at dawn or under clouds, contact shadows take little and ambient occlusion spares little; under a hidden or dark one, contact shadows take nothing and ambient occlusion spares nothing. The shader is picked by the sun being set, not by the sun shining or by which effects are on, so neither a sunset nor a settings menu swaps it. Compatibility cannot read the sun's shadow (its shadow lookup is per vertex), and neither can forced vertex shading: there a pixel at least `sunlit_floor` bright counts as out of the sun's shadow, and the light the sun gives it there tells its share, an estimate. That light is the sun's colour (linear) times its energy (with physical light units, its lux over π), times the camera's exposure, times `scene_albedo` and the pixel's facing. Compatibility adds a sun with shadows in a pass of its own, in sRGB (Godot's docs, "3D lights and shadows"): there the share is of the screen's value. The sun's `light_cull_mask` must keep the stack's `layers`.
- **Contact shadows.** From each point the shade pass steps toward the sun (`contact_length_m`, `contact_steps` steps from a jittered start) against the depth buffer. A step that falls behind the picture by less than `contact_thickness_m` is inside something, and the point loses the sun's light (`contact_strength`, softer the further along the step, faded out by `contact_max_distance_m`).
- **Ambient occlusion.** Six depth taps in a disk `ao_radius_m` wide around each point, with a normal from the depth (four more taps for a sharper one where it shades with a sun); flat ground stays open (`ao_bias`). It darkens the light other than the sun's: a sunlit field stays bright, the shade under a ledge darkens. `ao_light_affect` 1 darkens all of it, as 0.1.0 did.
- **Stencil.** With `shade_skip_stencil` at a value (1 to 255), the shade pass skips the pixels whose stencil holds it: the game marks what it wants left out (grass whose shader shades itself, a character's face) with that value, in a `StandardMaterial3D` (`stencil_mode` Custom, flags Write, compare Always, the value as reference) or a shader (`stencil_mode write, compare_always, 128;`). The stack builds a copy of the shade shader with the test (`stencil_mode read, compare_not_equal, N;` in place of the line `//postkit:stencil`), once per value. Checked in every renderer and in WebGL 2.
- **The camera.** `camera` places the sun, the vanishing point and `fire()`'s point on the screen; empty, the viewport's camera. In the editor, the 3D view's camera. The passes go into that camera's world (a camera in a SubViewport with a world of its own too, or one set at runtime), and their box moves with the camera, so they draw however far from the origin. `layers` are the visual layers the passes are drawn on: another camera of the same world (a minimap, a mirror) whose cull mask leaves them out gets no post-process, and neither does a ReflectionProbe near the camera.
- **Compatibility's colour.** Compatibility tonemaps and encodes what a spatial shader writes, and its screen copy has already been through that. Each frame the stack reads the camera's `Environment` (else the world's, else its fallback): the tonemapper, its white and contrast, the exposure, and whether glow, SSAO, adjustments, a canvas background or a 3D scale move the tonemapper after the scene. The pass undoes it, adds its light in linear and solves what to write back. Checked in the lab: with every tonemapper, glow, adjustments, a 3D scale, HDR 2D and MSAA, the pass writes back the same pixel as an SDR screen shows it (`checks/display_check.tscn`: 0 or 1 / 255, with a window and in WebGL 2), and the god rays add the same light as in Forward+ (`checks/light_check.tscn`). Forward+ and Mobile keep the screen in linear light, and the pass writes linear light.
- **Glare** streaks the pixels over `glare_threshold` (linear, before tone mapping) where the screen keeps any light: Forward+, HDR 2D, and Compatibility when glow moves the tonemapper after the scene. Where the screen caps the light (Compatibility's tonemapped screen, its screen when only SSAO, adjustments, a canvas background or a 3D scale move the tonemapper after the scene, and Mobile, which keeps light up to 2 unless HDR 2D is on), it streaks the pixels whose weakest channel is over `glare_threshold_display` of the cap: white light, not a sunlit wall. The stack tells the pass which, each frame. Each tap of a streak is moved per pixel along the arm and across it, so the copies of a light grow wider and softer the farther they are from it (`glare_blur`), the streak is one piece and not a row of copies, and it fades to nothing at its end. `glare_taps` sets how many taps an arm takes: more, a smoother streak at a higher cost.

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
| | `glare_blur` | 0.25 | How much a copy of the light spreads across the streak, as a share of its distance from the light (0: copies as sharp and as tall as the light) |
| | `glare_taps` | 8 | Taps on each side of the horizontal arm (the vertical one takes fewer): more, a smoother streak; a long one from a small light wants 12 to 16 |
| Shockwaves | `ring_width_ratio`, `ring_min_width` | 0.35, 0.03 | How wide a ring is |
| | `ring_chroma` | 0.45 | How far the colours split inside a ring |
| God rays | `rays_strength`, `rays_length`, `rays_decay`, `rays_reach` | 0.8, 0.5, 0.95, 0.7 | How bright and long the shafts are, and how far from the sun the sky counts |
| | `rays_on_sky`, `rays_air_m` | 0.35, 60 | How much falls on the sky itself (a halo), and how much air a near wall has in front of it |
| Ambient occlusion | `ao_radius_m`, `ao_intensity` | 0.6, 1 | The area that darkens, and how dark |
| | `ao_bias`, `ao_max_distance_m` | 0.005, 45 | So flat ground does not darken, and where it fades out |
| | `ao_light_affect` | 0 | How much it darkens the sun's light too (0: only the rest of the light, as Godot's SSAO by default; 1: all of it) |
| Contact shadows | `contact_length_m`, `contact_strength` | 0.4, 0.7 | How far toward the sun an occluder still shades, and how much of the sun's light it takes |
| | `contact_thickness_m` | 0.05 | How thick things are taken to be behind what the camera sees: thicker than them, their contact shadows widen away from the camera |
| | `contact_max_distance_m`, `contact_steps` | 40, 8 | Where they fade out, and how many steps they take toward the sun (4 to 16; more find thinner things) |
| Sunlight | `scene_albedo` | 0.4 | How light the surfaces are on average (0.2 dark soil, 0.8 snow): the shade pass judges the sun's share of a pixel's light from it |
| | `sunlit_floor` | 0.25 | Compatibility and forced vertex shading only: how bright (linear) a pixel must be to count as out of the sun's shadow (half as bright: in it) |
| Lens | `vignette_strength`, `vignette_start`, `vignette_end` | 0.3, 0.45, 1.1 | The corners |
| | `fringe_px` | 0 | Steady colour fringes at the edges, in pixels at 1080 lines |

A kick (`PostKick`): `ring_radius` (screen heights), `ring_bend`, `ring_s`, `ring_transition` and `ring_ease` (its growth); `lens_pulse` and `lens_s`; `fringe_px` and `fringe_s`.

| Kick | Ring | Lens pulse | Fringes |
|---|---|---|---|
| `kicks/hit.tres` | small (0.25), 0.3 s | — | 2 px |
| `kicks/blast.tres` (the default) | 0.6, 0.45 s | — | 4 px |
| `kicks/boom.tres` | the whole screen, 0.7 s | 0.25 | 8 px |

## What each effect costs

What an effect reads per pixel, where it runs: depth of field 8 colour and 8 depth taps (where it blurs), speed blur 8 colour taps (at speed), glare 2 colour taps per `glare_taps` on the horizontal arm and fewer on the vertical one (26 at the look's 8), shockwaves 3 (while a kick plays), god rays 16 depth taps, lens none. The main pass itself reads the screen four times and its depth once; the blur pass reads the depth once, and the screen three times only where it moves or blurs the picture. In Compatibility, every pixel they change also goes through the tonemapper and back. The shade pass reads the depth once (and the screen where it shades), plus 6 depth taps for ambient occlusion, 4 for a sharper normal where it shades with a sun, and one per step for contact shadows (`contact_steps`, within `contact_max_distance_m`). In Forward+ and Mobile it is lit: every pixel reads the sun's shadow (as a lit material does) and goes through the scene's other lights.

Measured on an Apple M4 at 1600 × 900, the example's view, over the main pass with only the lens (`probe/cost.gd`, Vulkan for the GPU times; PostKit 0.4.0). One run: a row can move by 0.3 ms from one run to the next, so compare rows of the same run, not of different tables. Not measured in Compatibility nor on a phone (no GPU times there):

| | Forward+ | Mobile |
|---|---|---|
| Contact shadows, 8 steps | +0.75 ms | +0.51 ms |
| Contact shadows, 6 steps | +0.65 ms | +0.47 ms |
| Contact shadows unlit (as Compatibility draws them) | +0.24 ms | +0.31 ms |
| Ambient occlusion | +0.66 ms | +0.45 ms |
| Ambient occlusion and contact shadows | +0.97 ms | +0.68 ms |
| Glare, 5 taps | +0.44 ms | +0.36 ms |
| Glare, 8 taps (the look's) | +0.70 ms | +0.56 ms |
| Glare, 12 taps | +0.96 ms | +0.80 ms |
| Glare, 16 taps | +1.25 ms | +1.01 ms |
| Depth of field (the blur pass) | +0.08 ms | +0.25 ms |
| Speed blur at full speed (the blur pass) | under 0.05 ms | under 0.05 ms |
| Everything (`high`) | +2.5 ms | +2.0 ms |

| Preset | Runs |
|---|---|
| `low` | speed blur, shockwaves, lens |
| `medium` | low + depth of field, glare, contact shadows |
| `high` | everything (adds god rays and ambient occlusion) |

The cost grows with the pixels: on a phone or a big screen, lower `scaling_3d_scale` (the passes follow it) or use a lower preset.

## API

### `PostStack` (Node)

| | |
|---|---|
| `preset: PostPreset` | Which effects run (empty: every one). A new preset, or a switch changed in it, resets `set_effect()` |
| `look: ShaderMaterial` | How they look (empty: `looks/default.tres`); the stack draws a copy |
| `kick: PostKick` | What `fire()` plays when it gets none (empty: `kicks/blast.tres`) |
| `camera: Camera3D` | The camera the effects are for (empty: the viewport's) |
| `layers` | The visual layers the passes are drawn on (1) |
| `shade_skip_stencil` | The stencil value whose pixels the shade pass skips, 1 to 255 (0: none). Set it in the scene: each value compiles a copy of the shade shader |
| `preview_in_editor` | Shows the effects in the editor's 3D view (true) |
| Speed blur: `speed_amount` (0 to 1), `speed_heading` (world; zero: where the camera looks) | |
| `sun: DirectionalLight3D` | The god rays come from it, the contact shadows fall away from it, and the shade pass reads its light; hidden or dark, no rays or contact shadows. Its `light_cull_mask` must keep `layers`. Set it in the scene: set later, the lit shade pass (Forward+, Mobile) compiles then |
| God rays: `rays_tint`, `rays_scale` (1), `rays_offscreen_margin` (0.35 screens) | |
| `waves: PostWaves` | The kicks on the screen (the core) |
| `fire(at, strength = 1, kind = null)` | Plays a kick at a world point (no ring behind the camera or too far off the screen) |
| `fire_on_screen(screen_px, strength = 1, kind = null)` | Plays a kick at a point of the screen, in viewport pixels |
| `clear()` | Ends every kick at once |
| `set_effect(effect, on)`, `is_on(effect)` | Turns one effect on or off over the preset (turning the shockwaves off ends the kicks) |
| `set_look_value(name, value)` | Changes a look value for this stack, in every pass (not the look's file; not the uniforms in `FED`). A new `look` starts from its own values; in the editor, the look's file wins |
| `material() -> ShaderMaterial` | The main pass's copy of the look (also before the stack is in a tree) |
| `blur_material() -> ShaderMaterial` | The blur pass's copy: `post_blur.gdshader` |
| `shade_material() -> ShaderMaterial` | The shade pass's copy: `post_shade.gdshader`, lit by the sun `post_shade_lit.gdshader`, or a copy of either with the stencil test |
| `Effect` | `DOF`, `SPEED_BLUR`, `GLARE`, `SHOCKWAVES`, `GOD_RAYS`, `AO`, `LENS`, `CONTACT_SHADOWS` |
| Constants | `SWITCHES` (the shader switch of each effect), `FED` (the uniforms it writes), `SHADE_FED` (those only the shade pass reads), `DEFAULT_LOOK`, `DEFAULT_KICK`, `PASS_SHADER`, `BLUR_SHADER`, `BLUR_EFFECTS` (the effects of the blur pass, whose switches the main pass also reads), `SHADE_SHADER`, `SHADE_LIT_SHADER`, `STENCIL_MARK`, `FAR_M`, `FIRST_M`, `LAST_M` |
| Editor | Button **Fire a kick**; warnings: a look without PostKit's uniforms, god rays or contact shadows with no sun, a sun whose `light_cull_mask` leaves out the passes' `layers`, emissive decals that reach the lit shade pass |

### `PostPreset` (Resource)

`dof`, `speed_blur`, `glare`, `shockwaves`, `god_rays`, `ao`, `lens`, `contact_shadows` (true); `switches() -> Array[bool]` (in `PostStack.Effect` order). Changing a value emits `changed`.

### `PostKick` (Resource)

`ring_radius`, `ring_bend`, `ring_s`, `ring_transition`, `ring_ease`, `lens_pulse`, `lens_s`, `fringe_px`, `fringe_s` (above).

### `PostWaves` (RefCounted)

`fire(center_uv, strength, kick)` (a center that is not finite: no ring, only the pulse and fringes), `step(delta)`, `is_active()`, `clear()`, `rings() -> PackedVector4Array` (center, radius, bend; `RING_COUNT` = 4), `lens()`, `fringe_px()`.

### Shader

`shaders/post.gdshader` (the main pass), `shaders/post_blur.gdshader` (the blur pass), `shaders/post_shade.gdshader` and `shaders/post_shade_lit.gdshader` (the shade pass, unlit and lit by the sun) all include `post_pass` (the passes' body), which includes one file per effect: `post_shockwave`, `post_lens`, `post_dof`, `post_speed_blur`, `post_ao`, `post_sun` (the sun's share), `post_contact`, `post_god_rays`, `post_glare`, plus `post_screen` (the screen, depth, position, normal, noise), `post_feed` (what the stack writes) and `post_display` (Compatibility's colour, and back). So the four have the same uniforms, and a look holds the numbers of every pass. A copy of `post.gdshader` works as a look if it keeps `post_feed`'s uniforms: the main pass draws it, and the shade and blur passes stay the kit's.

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
| Softer glare streaks, or sharper ones | A higher `glare_blur` (and `glare_taps` for a long streak), or 0 |
| A look value from the game (a day cycle, a settings menu) | `set_look_value(&"glare_strength", 0.8)` |
| One level with no god rays | Its own preset, or `set_effect(PostStack.Effect.GOD_RAYS, false)` |
| Things that sit on the ground, not float | `sun` set and contact shadows on (medium or high) |
| Blades of grass or pebbles that cast no shadow, grounded | The same: contact shadows find them in the depth buffer |
| Contact shadows too wide on thin things | A lower `contact_thickness_m` |
| Corners and feet darker, the sunlit ground left bright | Ambient occlusion on (high), `ao_light_affect` 0 |
| Leave the grass (or a face) out of the shade | Its material writes a stencil value; `shade_skip_stencil` = that value |
| A minimap without post-process | Leave the stack's `layers` out of the minimap camera's cull mask (and a ReflectionProbe's) |
| End the kicks on a cut | `clear()` |
| Particles, glass or mist over the blurred background | Nothing: they are drawn over the blur pass |
| Something drawn after the lens (no vignette, no glare over it) | Its material at `render_priority` 127, and a `sorting_offset` larger than its distance to the camera plus 100 m (`LAST_M`) |

## Tips

- **Transparent things are drawn over the blur, sharp.** The blur pass (depth of field, speed blur, rings) is drawn before them, so mist, particles and glass are drawn over what it blurs or bends, as they are: neither blurred nor bent. The main pass (vignette, fringes, glare, god rays) is drawn over them. Checked in every renderer: a mixed and an added quad over a blurred, bent or shaded background are that quad over it, within 2.4 / 255 (`checks/transparent_check.tscn`). So is what Godot draws among the transparent things though it writes depth or reads the screen: alpha with a depth pre-pass (foliage, hair), water, refraction. The shade pass does not darken those either: ambient occlusion worked out at their depth lands on what is behind them, where they let it show. Colour fringes keep them too: they add their difference from the copy over what is there, and only where a fringe darkens a channel at a sharp edge does what is under it show a little less (checked: a transparent quad over the whole view shows 0.99 of itself under 4 px fringes, in every renderer).
- **The shade pass darkens the opaque scene only.** It is drawn before the transparent things, so it never darkens them (as Godot's SSAO). Where the blur pass blurs or bends, the shade does not show (the screen copy was taken before it).
- **Another transparent thing at the lowest render priority** is drawn after the shade and blur passes unless it is more than 100 km away (`FIRST_M`); another at the highest, before the main pass unless its `sorting_offset` is larger than its distance to the camera plus 100 m (`LAST_M`). Another kit's full-screen pass that follows the camera is drawn before it, so the vignette darkens it; with an orthogonal camera, only if that pass is sorted by its origin (`sorting_use_aabb_center` false). The passes are sorted by the camera's position, so the same holds with an orthogonal camera and with a camera that moves up to 100 m between the stack's `_process` and the frame.
- **Forward+ has its own.** On a computer with Forward+, Godot's SSAO, glow and depth of field (Environment, CameraAttributes) look better for the same job (PostKit's depth of field only blurs the far background, never what is near): turn PostKit's AO and depth of field off there, keep the rest. Godot has no contact shadows: PostKit's work with its SSAO. PostKit's AO costs much less (it draws nothing again): keep it where SSAO is too slow.
- **Many shadowed lamps.** Lit, the shade pass goes through every light that reaches its `layers` (their shadows are read before the pass's `light()` can skip them). Put `layers` on a layer the lamps leave out of their `light_cull_mask` and the sun keeps.
- **Emissive decals.** The lit shade pass is lit where the picture is, so a decal lands on it there too, and an emissive decal's emission shows twice: leave the stack's `layers` out of an emissive decal's `cull_mask` (the stack warns, naming them).
- **Compatibility and a sun with shadows.** Compatibility adds a light with shadows in a pass of its own, in sRGB: where there is ambient light too, the ground is brighter than in Forward+ (measured in 4.7: twice as bright, with a low sun and a blue sky's ambient). Godot's docs say to lower the light's energy there. The shade pass follows it.
- **Contact shadows without TAA** show the steps' per-pixel jitter at their soft end; TAA or FSR 2 smooth it.
- **Glare needs light over the threshold.** An emissive material (`emission_energy_multiplier` over 2) or the sun's disk in the sky. An unshaded material has no emission.
- **A small light with a long streak is grainy** at the look's 8 taps (a streak more than about ten times as long as the light is wide, as a spark's): raise `glare_taps` to 12 or 16, or shorten the streak. Each tap costs about as much as the next (see the costs). TAA or FSR 2 smooth the grain too.
- **Mobile without HDR 2D** keeps light only up to 2, and Compatibility with a 3D scale (or SSAO or adjustments) and no glow keeps it only up to 1: glare uses `glare_threshold_display` there.
- **The first frame** draws every pass with every switch they have on (the shade pass lit when the stack has a sun, in Forward+ and Mobile); a game that warms its shaders behind a loading screen should have the stack in the scene then, with its `sun`.
- **A dedicated server** draws nothing: the stack does nothing without a display.

## Tests

```bash
godot --headless --path postkit_lab --import
godot --headless --path postkit_lab --script res://addons/post_kit/tests/post_test_runner.gd
```

`POSTKIT TESTS PASS (n)`. With a window: `godot --editor --path postkit_lab -- --postkit-editor-check` checks it in the real editor (add `--rendering-method forward_plus` for the lit shade pass); `godot --path postkit_lab res://checks/display_check.tscn` checks Compatibility's colour; `checks/light_check.tscn`, run in Forward+ and then in Compatibility, checks the light it adds; `checks/contact_check.tscn`, in each renderer, checks the shade pass (contact shadows at things that cast no shadow, away from the sun, none on open sunlit ground, none inside the sun's shadow, none at night, none where the blur pass blurs over them; a stencil value skipped; ambient occlusion that leaves the sun's light); `checks/transparent_check.tscn`, in each renderer, checks that the transparent things are drawn over the blur pass and under the main pass, that the shade pass leaves them alone, and the draw order against another pass of the highest priority (a frame late, with an orthogonal camera, and the recipe for drawing after the lens); `godot --path postkit_lab --script res://probe/shot.gd -- <folder>` saves screenshots of each effect; `probe/cost.gd` measures them.
