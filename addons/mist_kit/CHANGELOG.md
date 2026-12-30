# MistKit changes

## 0.4.0

- **Billows:** the carpet can roll as a sea of mist. In `MistField3D`, group Billows: `billows` (how much its top rises and sinks), `billow_size`, `billow_stretch` and `billow_turn` (how big, how long and which way they run), and `hollow` (how much thinner and darker it is between two). The wind carries them.
- `shadow_depth` (1): how dark the sun's shadows fall on the mist. On a thick carpet, 1 looks like snow. `OmniLight3D` and `SpotLight3D` do not change.
- **Tests:** 52. In the lab, `probe/billows_check.gd` looks at what is drawn.

What to update: nothing. All of it is off.

## 0.3.0

- **Tall mist: `MistBanks3D`**, a child of `MistField3D`. A `FogVolume` with a shader of its own (`mist_banks.gdshader`): thick at the ground, each bank as high as it wants, and torn into veils higher up, so whoever stands in it shows in parts that change with the wind. It takes the ground, the window, the wind, the mask and the furrows from the field. `height`, `density`, `color`, `coverage`, `torn`, `bank_size`, `evolve`, `clear_near`. Forward+ only, with the volumetric fog on. Measured in a game (M4, 1600 × 900 at scale 0.75): less than 0.5 ms over a volumetric fog that was already on. It warns in the editor when it is moved off its field, when the renderer is another one or when the Environment's volumetric fog is off; the 3D view shows how high it climbs.
- New example: `examples/banks/banks.tscn`.
- `MistField3D.direct_light` (1): how much direct light the carpet takes.
- `MistField3D.ground_texture()` and `drift()`: the field's ground and wind, for another shader.
- **Tests:** 50. `mistkit_lab/probe/banks_check.gd` looks at what the tall mist draws.

What to update: nothing.

## 0.2.0

- **The box the mist is drawn in stays out of global illumination** (asked for in the meadow lab, with SDFGI). `MistField3D.gi_mode` (a `GeometryInstance3D.GIMode`, in Look) sets how SDFGI, VoxelGI and LightmapGI take it, at once. **Disabled by default:** in 0.1.0 the box was Static, the engine's default, and SDFGI took its faces as surfaces, a lid over what lies under the mist (in the meadow lab everything under it went dark and cold). Disabled, the mist's own light is the Environment's ambient light (what shows through it still takes the GI's); Dynamic lights it with SDFGI's light without SDFGI taking the box (a VoxelGI takes it every frame). Static gives the old behaviour back. Measured in Forward+ with SDFGI: an opaque lid set Static darkens what is under it, set Dynamic or Disabled it does not; the mist set Dynamic or Static takes SDFGI's light, set Disabled the light it has with SDFGI off.

## 0.1.0

First version:

- `MistField3D` (Node3D): low mist over the ground that reacts. A simulation on the GPU (two `SubViewport`s that take turns, a texture of `resolution` texels) holds how much mist lies at each spot, how far it is lifted and its velocity; it carries them with their velocity and the wind, fills furrows back in (`refill_seconds`), settles lifted mist (`settle_seconds`) and calms pushes (`calm_seconds`). Steps at `sim_hz` (a frame a little early still steps), none off screen; up to 16 effects a step, the newest, each weighed by the share of the step its frame stood for.
  - The draw: a box around the window, each pixel marching its ray through the carpet (`steps`) up to the scene's depth; a carpet thick at the bottom that thins to its top, wisps from a noise the wind carries, the window round (an ellipse in its box) with its edge frayed inward over `edge_fade`. A ray stops marching once the mist is opaque; with TAA or FSR 2 the march's dither changes every frame. Perspective and orthographic cameras. Godot lights it like any material (the sun and its shadows, the ambient light, the scene's fog), at the middle of the mist the ray crossed and facing the slope of its top; in Compatibility the box's lower faces are raised onto the mist, where that renderer looks the sun's shadow up. `receive_shadows` off: no shadow falls on it (a second shader, `mist_draw_unshadowed.gdshader`, that looks none up; the code is in `mist_draw.gdshaderinc`).
  - The ground: rays onto the colliders of `ground_mask`, the lowest hit under each cell, so a post or a rock pokes out of the mist (or `ground_from = FLAT`). **Read ground**.
  - A window that follows (`follow`: the camera, the player) in whole cells, the mist staying where it is in the world; the ground it moves onto is read a few hundred cells a frame (a jump of the whole window reads it at once), the cells with no ground taking the nearest found height.
  - Banks: `coverage`, `shape_texture` (the kit's noise by default), `bank_size`, `evolve` (they change shape as the wind carries them), `breakup`.
  - A mask (`mask`, a `MistMap`; `mask_outside` off its area).
  - `stir()` (one frame), `play()` (for an effect's seconds), `read_ground()`, `sim_texture()`, `is_drawing()`, `patch` (the core). **Try** plays an effect in the editor.
  - Warnings: scaled, tilted, no collider under the window, a mask with no image. Nothing drawn or stepped headless or on a dedicated server.
- `MistStirrer3D` (Node3D): applies its effect while it moves through the mist (its velocity measured each physics frame, any body; with `stir_in_wind`, standing still in the wind too, so the mist flows around it), and once with `play()` / **Play**.
- `MistPush` (Resource): one effect: `clear`, `thicken`, `lift`, `drag`, `outward`, `swirl`, and while it moves `heap` and `wake`; `seconds` when played. Its heaps and eddies follow how it moves through the mist (its motion less the wind). Presets `walk`, `sweep`, `gust`, `whirl`, `plume`.
- `MistMap` (Resource): where the mist can lie, a grey image over an area; `MistMap.new(area, metres, level)`, `grey_of(image)`, `paint()`, `fill()`, `value_at()`.
- `MistPatch` (RefCounted): the window, its ground and the effects waiting, as plain data.
- Editor: the «MistKit» menu (a new mask over the window or the ground's colliders, fill, clear, import an image, show the mask, shortcuts) and the **Mask** brush (Ctrl or the **Erase** box erases, `[` `]` size, `-` `=` strength, a pen's pressure), each stroke one step of the history, the masks changed saved next to the scene with it; the window, the mask's area and a stirrer's reach in the 3D view.
- Examples `minimal` (a carpet around a post, a walker that circles and hops, a gust and a whirl) and `roaming` (banks over a 160 m field, the window following the walker, a road kept clear by the mask); `mistkit_lab` with the tests, an editor check, a screenshot probe (any camera height, orthographic, TAA) and a cost probe.
