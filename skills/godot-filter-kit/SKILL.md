---
name: godot-filter-kit
description: >-
  Screen styles for a Godot 4 game, 2D or 3D, with the FilterKit addon: one
  ScreenFilter draws the finished picture again under the HUD with a palette
  (NEAREST in OKLab, a dithered dark-to-light ramp, or palettes chosen per
  zone), big pixels, ordered dithering, an outline, a colour grade, a blur
  band (miniature), bloom, tube-TV lines, film grain and a vignette, each
  stage off at 0, mixed with the picture by amount. 22 styles (8-bit,
  handhelds, PICO-8, 1 bit, sepia, noir, film, tube TV, diorama), overrides
  over every style (a pixel-art game keeps its own pixels), Load palette from
  a Lospec PNG, .hex, .txt or .gpl, shown in the editor's 2D and 3D views, in
  Compatibility (WebGL 2), Forward+ and Mobile. Use when the user wants a
  retro look, a palette, a colour filter, pixelation, dithering, a CRT or
  scanlines, a Game Boy or NES look, 1-bit, sepia or black and white, film
  grain, a colour grade over a 2D game, a tilt-shift miniature, a screen
  shader over the whole game, look options in a settings menu, or
  /add-filter. Not post-process that reads depth (PostKit: depth of field,
  AO, god rays), nor a game's own art.
---

# Godot — screen styles (FilterKit)

Addon `addons/filter_kit/` in the **game's** project. Reference: `addons/filter_kit/README.md`.

If the addon is missing:

```bash
./install.sh --addon /path/to/godot-project filter_kit
```

Enable the **FilterKit** plugin (only for **Load palette**). Scoped request: `/add-filter`. Composition: [godot-composition-first](../godot-composition-first/SKILL.md).

## Rules

- **Presentation only.** The filter reads the screen and draws over it: no gameplay reads it.
- **One filter per view, on the right layer.** It covers the 3D picture and the canvas layers under its `layer`. 3D game: −1 (the default), the HUD on 0 or more. 2D game: the world is on layer 0, so the filter goes on 1 and the HUD on 2 or more (it warns otherwise).
- **Ask what the game already is.** A pixel-art game has its pixels: `set_override(&"pixel_size", 0.0)` keeps them and the styles only change the colours (and `dither_size` the size of its pixel; with the stretch mode `viewport` the filter already works at the game's size, so 1). A 3D or high-resolution game can take the pixel styles as they are.
- **The picture must still read.** A short palette turns shapes of the same lightness into one colour: raise `palette_keep_light` (0.3 to 0.6), lower `pixel_size` or `amount`. Look at the game's darkest and busiest scene under each style before keeping it.
- **A style is a `.tres`.** One owner per number: the style. The game's own styles are copies of the kit's (or new `FilterStyle`s) in the game's folders; a settings menu lists them and sets `style` (null: none), `title` for the label. Never edit the kit's styles in place.
- **Overrides are the game's choices over every style** (`set_override`, `clear_override`, or assign a new `overrides`): not values written into each style.
- **Palettes from files.** **Load palette** on a style reads a Lospec PNG (any scale), a `.hex`, a paint.net `.txt` or a `.gpl`. Up to 64 colours; ZONES needs at least one full row (`palette_row_size`). NEAREST for many hues, BRIGHTNESS for a ramp (a handheld, ink and paper), ZONES for rows of a ramp each (a handheld's colour palettes).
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

Start from `addons/filter_kit/examples/minimal/minimal.tscn` (← / → styles, ↑ / ↓ amount, P keeps the picture's own pixels).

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
- A screen shader of the game's own for a palette or a grade: FilterKit's stages are each off at 0 and tested in every renderer.
