---
description: "Adds a 3D ground of mud, snow or sand with footprints that sink and puddles; not for the web (GroundKit)."
---

Add a **ground that gives way** to the **game's Godot project** with the GroundKit addon:
- a `SoftGround3D` with the game's layers and its shape;
- a `GroundSteps3D` on each character that leaves footprints;
- `press()` for anything else that rests on it (a barrel, a wheel, a blow).

This is **not** grass (`/add-grass`), **not** blood on the floor (`/add-spill`), and **not** a terrain editor. It does **not** decide how much the mud slows down.

Load: `godot-ground-kit`, `godot-composition-first`.

**Before going on, look at `rendering/renderer/rendering_method`.** With Compatibility (and always on the web) this ground is not drawn: say so and stop there.

If `addons/ground_kit/` is missing:

```bash
bash <repo>/install.sh --addon-only /ABS/GODOT_ROOT ground_kit  # <repo>: the clone of the kits (skill godot-kits, §5)
```

If `godot-studio-workflow` is loaded: orchestrator → tree (this chat if 1–3 files; else `studio-tech-lead`) → OK → `studio-developer`. No extra subagent.

## 1. Scope

If missing, ask in one batch:

1. Which materials are there (mud, snow, sand, leaf litter, rock) and where does each go? Are there textures of their own?
2. Where do the heights come from: a flat ground, an image, or the game's generator? What area does it take?
3. Who leaves footprints, with which foot (boot, bare foot, other), and what else marks the ground?
4. Are there puddles or rain? Should the puddles reflect what is around them (`water_reflections`)?
5. Is there grass or trees on top? Then, the contact shade (`set_shade`, `shade_feet`).

## 2. Plan

Show the file tree before touching the game (`[+]` new, `[~]` changed, `[-]` removed), for example:

```
[~] levels/swamp/swamp.tscn           # SoftGround3D: layers, detail and cost
[~] levels/swamp/swamp.gd             # set_shape(heights, cover, area)
[+] content/ground/mud.tres           # a copy of layers/mud.tres, adjusted for the game
[~] actors/player/player.tscn         # GroundSteps3D at the height of the feet, with its mark
[~] actors/player/player_audio.gd     # stepped(where, is_left) → the sound of the step
```

Start from `addons/ground_kit/examples/surfaces/surfaces.tscn`.

## 3. Implement

Follow `godot-ground-kit` and `addons/ground_kit/README.md`.

- Layers and marks: copies of the kit's in the game's folders, adjusted in the inspector while they are seen in the editor.
- A mark of your own: seen from above, the front pointing up, the right foot.
- Rain raises `wetness` little by little, and `rain` makes the rings of the drops; a puddle in an exact place is the fourth image of `set_shape`.
- Tell the person how to check it: walk on each material, and see that the toes point ahead.

## 4. Done when

- The ground shows no warnings and is seen in the editor.
- Each character leaves its footprints where it walks, and none in a jump.
- The cost fits the budget of the target hardware.
- No game rules inside `addons/ground_kit`.

## Anti-patterns

- Using it in a web game.
- Editing the kit's layers or marks in place.
- Footprint decals on this ground.
