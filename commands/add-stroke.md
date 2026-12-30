---
description: "Adds a slash, claws, a trail or a shape that glows and bends the screen, 2D or 3D (StrokeKit)."
---

Add a **stroke with effects** to the **game's Godot project** with the StrokeKit addon:
- a `Stroke3D` or `Stroke2D` in the scene of whoever strikes, with its line;
- a `StrokeStyle` of the game's own, copied from the closest one;
- the call that fires it, from the blow that already exists.

Then the person plays and tunes the values in the inspector; the agent builds and explains.

It is **not** the damage or the blow's animation, nor the particles, the sound or the shake (`/add-juicy`).

Load: `godot-stroke-kit`, `godot-composition-first`.

If `addons/stroke_kit/` is missing:

```bash
bash <repo>/install.sh --addon-only /ABS/GODOT_ROOT stroke_kit  # <repo>: the clone of the kits (skill godot-kits, §5)
```

Enable **StrokeKit**. If `godot-studio-workflow` is loaded: orchestrator → tree (this chat if it is 1–3 files; otherwise `studio-tech-lead`) → OK → `studio-developer`. No extra subagent.

## 1. Scope

If missing, ask in one batch:

1. What fires it (an attack, a spell, a dash), and does that event already exist in the game?
2. What should be seen? A reference helps. Offer the eight styles: claws, blade, crescent, fire whip, magic circle, ink, ice crack, gust.
3. Does it follow a weapon or a bone, go from one place to another, or is it a fixed shape?
4. Do walls hide it, or does it go over the whole picture? Does the game ship on the web or on phones?

## 2. Plan

Show the file tree before touching the game (`[+]` new, `[~]` changes, `[-]` deleted), for example:

```
[~] project.godot                          # StrokeKit plugin
[+] actors/ghoul/ghoul_claw.tres           # a copy of styles/claw.tres, tuned
[~] actors/ghoul/ghoul.tscn                # Claw (Stroke3D): style, width
[~] actors/ghoul/ghoul.gd                  # on the hit: claw.play_between(from, to)
```

## 3. Implement

Follow `godot-stroke-kit` and `addons/stroke_kit/README.md`.

- The style, copied to the game's folders: never the kit's own.
- `width` on the node; the beat (`arrive_time`, `stick_time`, `follow_time`) against the animation; the colours after.
- `struck` connected to the sound and the shake the game already has.
- Tell the person where to look at it: the inspector's **Play** button, and the blow in the game.

## 4. Done when

- No stroke shows a warning, and when it is over nothing is left on the screen.
- It looks right with the game's hit-stop, and over the brightest and the darkest scene.
- No game rules inside `addons/stroke_kit`.

## Antipatterns

- A new shader for each slash.
- The damage hanging from `struck` or `finished`.
- The style's numbers in the game's code instead of a `.tres`.
- Following the exact path of a hand that goes behind the camera: two points and `play_between()`.
