---
name: godot-impostor-kit
description: >-
  Thousands of distant trees, rocks or houses, cheap: photos instead of models; 3D, Forward+ only.
  ImpostorKit addon: an ImpostorSet takes photos of each model by itself from every angle, and a
  shader blends them as the camera moves, with the light and shadows of the moment. Impostor3D swaps
  a model for its photo at a distance and make_field() draws thousands. Use for a forest up to the
  horizon, a game that gets slow because of distant models, impostors, billboards, far LOD or
  /add-impostors. Up close it shows. It does not animate, does not run on the web and does not plant
  the trees (PropKit).
---

# Godot — photos in place of distant models (ImpostorKit)

Addon `addons/impostor_kit/` in the **game**'s project. Reference: `addons/impostor_kit/README.md`.

If the addon is not there:

```bash
bash <repo>/install.sh --addon-only /path/to/godot-project impostor_kit  # <repo>: the clone of the kits (skill godot-kits, §5)
```

There is nothing to enable. Scoped request: `/add-impostors`. Composition: [godot-composition-first](../godot-composition-first/SKILL.md).

## Rules

- **Look at the renderer first.** It is only for Forward+. It does not run on the web: use levels of detail there (skill [godot-meshoptimizer](../godot-meshoptimizer/SKILL.md)).
- **Measure first.** It helps when the cost is many distant models. If the game is slow for another reason, it does not fix it.
- **It is for far away.** Up close you can tell they are photos. `from_m` is the distance of the change and `fade_m` how many meters it takes.
- **The photos are taken once and saved with the game.** An `ImpostorSet` resource with the scenes in `models`, and the button **Take the photos**. If a model changes, take them again.
- **Without opening the editor, with a tiny window.** `tools/take_photos.gd` with `--resolution 64x64`. With `--headless` nothing is drawn. Close the editor first if it has the project open.
- **One, or thousands.** `Impostor3D` goes in the model's scene, in the same place, with `real_model`. `make_field(places, which)` draws thousands that are never near, or whose models leave with `hide_far(model)`.
- **The far levels the model already had stay out:** their names in `skip_nodes` (`*LOD1`).
- **The photo's size is the height the model takes on screen at `from_m`.** More does not show and costs memory; with less, the leaves blur away.
- **A model much bigger than the rest goes in another set**, with bigger photos or the change further away. Up to 32 models per set.
- **Shadows cost the most.** Shorten `directional_shadow_max_distance`, or turn off `cast_shadow` on the field's nodes.
- **A model with a shader of its own** needs `impostor_fade.gdshaderinc` to leave when the photo arrives; a `StandardMaterial3D` leaves by itself. For the trees of TreeKit, the skill [godot-vegetation](../godot-vegetation/SKILL.md) brings both shaders, the one of the model and the one of its photos.
- **Presentation only.** Collisions and rules stay in the model or in the game's data.
- **The game joins the data.** `places` are the `Transform3D` of whoever planted, whichever kit it is. With PropKit's trees, `far_m` in `trees/levels.tres` goes at the same distance as `from_m`. No kit names the other.

## Tree

```
content/impostors/trees.tres     # ImpostorSet: models, from_m, photo_px; the four photos beside it
actors/house/house.tscn
├── Model
└── Impostor3D                   # photos = houses.tres, model = "house", real_model = Model
Level (Node3D)
└── (on load)                    # add_child(trees.make_field(places, which))
```

Start from `addons/impostor_kit/examples/minimal/minimal.tscn` (F6): a tree and a house beside their photos, and 4000 behind.

## What goes where

| Kit | Game |
|---|---|
| Taking the photos, saving them and blending them as the camera moves | Which models, and when to take them again |
| The light, the shadows and the gradual change | At what distance (`from_m`) and on what budget |
| Drawing thousands in cells | Where each one is (`places`, `which`) |

## Done when

- The change does not show when you walk up to the model and away from it.
- The frame is shorter than with the models, measured in the same place, with and without shadows.
- The four photos are in the game's repo, beside their `ImpostorSet`.
- `godot --resolution 64x64 --path impostorkit_lab --script res://addons/impostor_kit/tests/impostor_test_runner.gd` prints `IMPOSTORKIT TESTS PASS` (in the kit's repo).

## Anti-patterns

- Offering it for a web game, or on Mobile.
- Using it for what is seen up close or moves: photos do not animate.
- Taking the photos at the start of every match, as the example does: take them once and save them.
- Things thinner than a pixel of the photo (vines, cables, loose twigs): they are lost.
- Promising it works in an exported game without trying it: measure it in the build.
