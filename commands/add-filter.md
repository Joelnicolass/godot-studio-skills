---
description: "Screen styles (FilterKit addon): one ScreenFilter draws the picture again under the HUD with a palette, big pixels, dithering, an outline, a grade, a blur band, bloom, tube-TV lines, grain or a vignette; 22 styles, overrides over every style, Load palette, 2D and 3D."
---

Add **screen styles** to the **game's Godot project** with the FilterKit addon:
- a `ScreenFilter` in each view, on the right layer (under the HUD);
- the styles the game offers (the kit's, copies of them, or its own palettes);
- the game setting `style` from a menu or a level, and its overrides (a pixel-art game keeps its own pixels).

Then the person plays and switches styles; the agent builds and explains.

This is **not** post-process that reads depth (`/add-post`), nor the game's own art. It does **not** decide which look a level should have.

Load: `godot-filter-kit`, `godot-composition-first`.

If `addons/filter_kit/` is missing:

```bash
./install.sh --addon /ABS/GODOT_ROOT filter_kit
```

Enable **FilterKit**. If `godot-studio-workflow` is loaded: orchestrator → tree (this chat if it is 1–3 files; otherwise `studio-tech-lead`) → OK → `studio-developer`. No extra subagent.

## 1. Scope

If missing, ask in one batch:

1. 2D or 3D? Is the art pixel art (then the styles should not pixelate it again)?
2. Which looks: a console's palette, a handheld's, 1 bit, sepia or noir, film, a tube TV, a miniature, a grade. A reference (a screenshot, a palette from Lospec) helps.
3. Fixed per level, or chosen by the player in a settings menu?
4. Where the HUD is (a CanvasLayer? which layer?), and whether it should be filtered.

## 2. Plan

Show the file tree before touching the game (`[+]` new, `[~]` changed, `[-]` deleted), for example:

```
[~] project.godot                                  # FilterKit plugin
[~] main/main.tscn                                 # ScreenFilter: layer, a default style
[+] content/looks/dungeon.tres                     # a copy of styles/nes.tres, tuned for the game
[+] content/looks/palettes/dungeon.png             # the palette Load palette read
[~] ui/settings.gd                                 # look → ScreenFilter.style; pixel art: set_override(&"pixel_size", 0.0)
```

Start from `addons/filter_kit/examples/minimal/minimal.tscn`.

## 3. Implement

Follow [godot-filter-kit](../skills/godot-filter-kit/SKILL.md) and `addons/filter_kit/README.md`.

- One `ScreenFilter` per view: `layer` −1 in 3D, 1 in 2D with the HUD on 2 or more.
- Styles: the kit's, or copies in the game's folders tuned in the inspector while the view shows them; palettes with **Load palette**.
- A pixel-art game: `set_override(&"pixel_size", 0.0)` (and `dither_size` the size of its pixel).
- A style that hides the picture: `palette_keep_light`, a smaller `pixel_size`, or `amount` under 1.
- A settings menu sets `style` (null: none) and shows `title`.
- Tell the person how to check it: switch styles in the menu, in the darkest and busiest scene.

## 4. Done when

- No `ScreenFilter` shows warnings; the view shows the style; the HUD is not filtered.
- The game's darkest and busiest scene reads under every style it offers.
- No game rules inside `addons/filter_kit`.

## Anti-patterns

- Pixelating pixel art again.
- The kit's styles edited in place: copies in the game's folders.
- A style's numbers in the game's code instead of a `.tres`.
