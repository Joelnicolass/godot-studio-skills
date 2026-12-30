---
description: "Adds fire in 2D or 3D: a campfire, a torch, an enemy in flames, a ring that charges, a burning title (FireKit)."
---

Add **fire** to the **game's Godot project** with the FireKit addon:
- a `Flames3D` or `Flames2D` in the scene of what burns;
- one of the kit's `FlameStyle`, or one of the game's copied from the closest;
- what lights it and puts it out, from the event that is already there.

Then the person plays and tunes the values in the inspector; the agent builds and explains.

It is **not** the burn damage, nor smoke, sparks or explosions (`/add-juicy`), nor a slash of fire (`/add-stroke`).

Load: `godot-fire-kit`, `godot-composition-first`.

If `addons/fire_kit/` is missing:

```bash
bash <repo>/install.sh --addon-only /ABS/GODOT_ROOT fire_kit  # <repo>: the clone of the kits (skill godot-kits, §5)
```

If `godot-studio-workflow` is loaded: orchestrator → tree (this chat for 1–3 files; otherwise `studio-tech-lead`) → OK → `studio-developer`. No extra subagent.

## 1. Scope

If it is missing, ask in a single batch:

1. What burns: something still (a campfire, a torch), a ring or a charge, a drawing or a title, or a character or an object?
2. What lights it and what puts it out, and is that event already in the game?
3. Which look? Offer the six: natural, crimson, blue gas, witch green, black with violet, cartoon.
4. Does it light what is near? Does the game ship on the web or on phones?

## 2. Plan

Show the file tree before touching the game (`[+]` new, `[~]` changes, `[-]` deleted), for example:

```
[+] actors/ghoul/ghoul_fire.tres           # a copy of styles/crimson.tres, tuned
[~] actors/ghoul/ghoul.tscn                # OnFire (Flames3D): shape Bodies, burning off
[~] actors/ghoul/ghoul.gd                  # when it burns: burning = true and lit from 0 to 1
```

## 3. Implement

Follow `godot-fire-kit` and `addons/fire_kit/README.md`.

- `flame_height` first; then the style, copied into the game's folders if you tune it.
- `burning` to light it and put it out; `lit` for how far it has gone; `strength` for how much.
- A light of the scene in `light`, if it lights anything.
- Tell the person where to look: the preview in the editor, and the event in the game.

## 4. Done when

- No fire shows warnings, and put out it leaves neither a flame nor its light.
- It looks right from the game's camera and moving.
- No game rules inside `addons/fire_kit`.

## Antipatterns

- A new shader or new particles for the flames.
- Hiding the node to put it out.
- The burn damage hung from `went_out`.
- A fire for each bone: one `Flames3D` with `shape` on `Bodies` burns the whole body.
