---
name: godot-filter-kit
description: >-
  Retro look over the whole screen, 2D or 3D: pixelated, palette, Game Boy, CRT, sepia, film,
  miniature, body cam. FilterKit addon: a ScreenFilter redraws the picture under the HUD with a palette (from
  Lospec, for instance), big pixels, dithering, an outline, colour grading, glow, TV lines, grain
  and a vignette; 22 ready styles, seen in the editor, and it runs on the web; a ScreenWarp3D warps
  the picture around something; a clear round spot makes a scope or a torch; the whole picture can sway and be seen double. Use for a colour filter, a LUT, dithering, 1 bit, noir, black and white,
  tilt-shift, heat haze over a fire, a portal that distorts, a daze, a dream, a screen shader, look options in a menu or
  /add-filter. It does not read depth: background blur, occlusion and god rays are PostKit.
---

# Godot — screen styles (FilterKit)

Addon `addons/filter_kit/` in the **game's** project. Reference: `addons/filter_kit/README.md`.

If the addon is missing:

```bash
bash <repo>/install.sh --addon-only /path/to/godot-project filter_kit  # <repo>: the clone of the kits (skill godot-kits, §5)
```

Enable the **FilterKit** plugin (only for **Load palette** and the handle of a `ScreenWarp3D`). Scoped request: `/add-filter`. Composition: [godot-composition-first](../godot-composition-first/SKILL.md).

## Rules

- **Presentation only.** The filter reads the screen and draws over it: no gameplay reads it.
- **One filter per view, on the right layer.** It covers the 3D picture and the canvas layers under its `layer`. 3D game: −1 (the default), the HUD on 0 or more. 2D game: the world is on layer 0, so the filter goes on 1 and the HUD on 2 or more (it warns otherwise).
- **Ask what the game already is.** A pixel-art game has its pixels: `set_override(&"pixel_size", 0.0)` keeps them and the styles only change the colours (and `dither_size` the size of its pixel; with the stretch mode `viewport` the filter already works at the game's size, so 1). A 3D or high-resolution game can take the pixel styles as they are.
- **The picture must still read.** A short palette turns shapes of the same lightness into one colour: raise `palette_keep_light` (0.3 to 0.6), lower `pixel_size` or `amount`. Look at the game's darkest and busiest scene under each style before keeping it.
- **A style is a `.tres`.** One owner per number: the style. The game's own styles are copies of the kit's (or new `FilterStyle`s) in the game's folders; a settings menu lists them and sets `style` (null: none), `title` for the label. Never edit the kit's styles in place.
- **Overrides are the game's choices over every style** (`set_override`, `clear_override`, or assign a new `overrides`): not values written into each style.
- **Palettes from files.** **Load palette** on a style reads a Lospec PNG (any scale), a `.hex`, a paint.net `.txt` or a `.gpl`. Up to 64 colours; ZONES needs at least one full row (`palette_row_size`). NEAREST for many hues, BRIGHTNESS for a ramp (a handheld, ink and paper), ZONES for rows of a ramp each (a handheld's colour palettes).
- **A film's colour is a LUT.** `lut_picture` in the style: a 1024 × 32 strip made in a photo editor from `luts/neutral.png` (the steps are in the README). Do not write a shader for it, and do not make one up: ask for it, or use the grade. For a blow or a death, `dramatic_lut.py` of [godot-vfx-direction](../godot-vfx-direction/SKILL.md) makes one.
- **A body camera, a phone's or a security one** is the lens, shutter and compression stages of a style of the game's own (the recipe is in the README). The smear follows the turn of the `Camera3D` by itself: do not wire it. With `lens_curve`, open the camera with `style.lens_fov(fov, aspect)`. Offer to turn the smear and the lens off in the options, for people who get motion sick.
- **What warps the picture around something is `ScreenWarp3D`**: hot air, a portal, an apparition. It goes inside the thing's own scene (`radius`, its size); the look is set once, in the `ScreenFilter`'s style (`warp_bend`, `warp_smear`, `warp_fringe`) or in its `overrides`, and is the same for all of them. The game moves only `strength`, with a tween. If a circle can be read, raise the node's `fray` (0.5 to 0.9); if it is also seen from afar, `warp_full` 60 in the style. Up to 8 at once. It does not read depth: behind a wall it warps the wall. The ring that grows out of an explosion is PostKit's, and a slash that tears the screen, StrokeKit's.
- **Looking through a spot (a scope, a spyglass, a torch, a lens that charges) is the Spot group.** The look goes in the style (`spot_dim`, `spot_blur`, `spot_soft`, `spot_warp`); the game moves, in every frame and after the camera, the `ScreenFilter`'s `spot_strength`, `spot_center` and `spot_radius`. A charge or a tension that grows is `spot_stir` (how hard the air boils) and `spot_reach` (how far it gets). To follow something in 3D copy `follow()` from `examples/spot/spot.gd`. Do not write another shader or put a texture with a hole in the HUD. It is an effect of the screen, not a light: a torch that lights the world is a `SpotLight3D`.
- **A daze, a dream, a blow, a place that changes: the whole picture is `adrift` and `echoes`**, on the `ScreenFilter`. `adrift` takes the push, the streaks and the colours of the style's Warp group (without them it does nothing, and warns); `echoes` (seeing double) works with any style. The game moves them with a tween that always comes back to 0. Do not use a huge `ScreenWarp3D` for that, nor write another shader. They cost more than anything else in the kit (about 1.5 ms for both on an M4): they are for a moment. Offer an option that turns them off, for those who get motion sick.
- **Not PostKit.** FilterKit reads only the finished picture (2D too); depth of field, AO, god rays and glare that read depth are PostKit's (`/add-post`). Both can run: the filter draws over PostKit's passes.
- **No kit depends on another.** The game sets `style` from its own menu.

## Tree

```
Level (Node3D)
├── WorldEnvironment
├── Player
│   └── Camera3D
├── ScreenFilter                      # style from the settings; layer −1
└── Hud (CanvasLayer)                 # layer 1: never filtered
```

```
Level (Node2D)
├── World …                           # layer 0
├── ScreenFilter                      # layer 1; pixel art: overrides = {pixel_size = 0}
└── Hud (CanvasLayer)                 # layer 2
```

Start from `addons/filter_kit/examples/minimal/minimal.tscn` (← / → styles, ↑ / ↓ amount, P keeps the picture's own pixels). The warp: `examples/warp/warp.tscn` (with 3, the whole picture). The spot: `examples/spot/spot.tscn`.

## What goes where

| Kit | Game |
|---|---|
| The pass, its stages, the 22 styles | Which styles it offers, its own copies and palettes |
| `style`, `amount`, `enabled`, `overrides`, `layer` | The settings menu, which style a level or mood uses, fading one in, hiding it for a photo mode |
| **Load palette**, the palette readers | Its palette files |

## Done when

- The `ScreenFilter` shows no warnings and the 2D or 3D view shows the style.
- The HUD is never filtered (unless the game wants it).
- Under every style the game offers, its darkest and busiest scene still reads (figures against the ground, text in the world).
- `godot --headless --path filterkit_lab --script res://addons/filter_kit/tests/filter_test_runner.gd` gives `FILTERKIT TESTS PASS` (in the kit's repo).

## Antipatterns

- Pixelating a pixel-art game again: a second grid over its own. Use `pixel_size` 0.
- The filter on layer −1 in a 2D game: the world is drawn over it.
- Changing a kit style at runtime to tweak one filter: it changes every filter using it, and its file in the editor. Use `overrides` or a copy.
- A screen shader of the game's own for a palette, a grade or heat haze: FilterKit's stages are each off at 0 and tested in every renderer.
