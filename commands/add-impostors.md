---
description: "Adds photos in place of distant models: thousands of cheap trees or houses; 3D, Forward+ (ImpostorKit)."
---

Swap the **distant models for photos** in the **game's Godot project** with the ImpostorKit addon:
- an `ImpostorSet` with the models and their photos;
- an `Impostor3D` in each model's scene, or `make_field()` for thousands.

It does **not** plant the trees (`/add-props`), it is **not** grass (`/add-grass`), and it does **not** fix a game that is slow for another reason.

Load: `godot-impostor-kit`, `godot-composition-first`.

**Before going on, look at `rendering/renderer/rendering_method`.** If it is not Forward+ (the web never is), say so and stop there.

If `addons/impostor_kit/` is missing:

```bash
bash <repo>/install.sh --addon-only /ABS/GODOT_ROOT impostor_kit  # <repo>: the clone of the kits (skill godot-kits, §5)
```

If `godot-studio-workflow` is loaded: orchestrator → tree (this chat if it is 1–3 files; if not, `studio-tech-lead`) → OK → `studio-developer`. No extra subagent.

## 1. Scope

If missing, ask in a single batch:

1. Which models are seen far away, how many are there and how tall are they?
2. From how many meters can they change? Does the camera see them on foot, from above, from a plane?
3. What plants them today (a scene, a scatter, code)? The places come from there.
4. Do they cast shadows far away?

## 2. Plan

Show the file tree before touching the game (`[+]` new, `[~]` changes, `[-]` deleted), for example:

```
[+] content/impostors/trees.tres      # ImpostorSet: models, from_m, photo_px
[+] content/impostors/trees_*         # the four photos, taken with the button
[~] levels/forest/forest.gd           # add_child(trees.make_field(places, which))
[~] actors/house/house.tscn           # Impostor3D beside the model, with real_model
```

Start from `addons/impostor_kit/examples/minimal/minimal.tscn`.

## 3. Implement

Follow the skill `godot-impostor-kit` and `addons/impostor_kit/README.md`.

- Measure the frame first, in the busiest place, with and without shadows.
- Take the photos with the button **Take the photos**, or with `tools/take_photos.gd` and a tiny window.
- With thousands, the real model leaves with `hide_far()` or at the distance its far level already has.
- Measure again in the same place and give both numbers.

## 4. Done when

- The change does not show when you come closer or walk away.
- The frame got shorter, with both numbers in sight.
- The photos are in the game's repo.
- No game rules inside `addons/impostor_kit`.

## Anti-patterns

- Using it in a web game or on Mobile.
- Photos of something that moves or is seen up close.
- Taking the photos in every match.
