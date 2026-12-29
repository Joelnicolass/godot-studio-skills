---
description: "Adds low fog on the ground that bodies open as they walk; 3D and web (MistKit)."
---

Add **low mist that reacts** to the **game's Godot project** with the MistKit addon:
- a `MistField3D` where the mist lies (or one that follows the camera or the player over a big world), its ground on the level's colliders;
- a `MistStirrer3D` at the feet of the bodies that walk through it, and on blades or vehicles that cut through it;
- the game's attacks, spells and explosions playing effects (`play()`), its wind written to the field;
- where it lies painted as a mask, in banks if the person wants them.

Then the person plays and walks through it; the agent builds and explains.

This is **not** the scene's distance or height fog, a sky's clouds, smoke or fire. It does **not** decide what the mist does in the game (hiding, slowing).

Load: `godot-mist-kit`, `godot-composition-first`.

If `addons/mist_kit/` is missing:

```bash
bash <repo>/install.sh --addon-only /ABS/GODOT_ROOT mist_kit  # <repo>: the clone of the kits (skill godot-kits, §5)
```

Enable **MistKit**. If `godot-studio-workflow` is loaded: orchestrator → tree (this chat if it is 1–3 files; otherwise `studio-tech-lead`) → OK → `studio-developer`. No extra subagent.

## 1. Scope

If missing, ask in one batch:

1. Where the mist lies: one place (a swamp, a graveyard, a field) or all over a big world; where it must not (roads, indoors, water).
2. What it looks like: a thin carpet or a thick one, everywhere or in banks that drift; whether it has to hide somebody in parts (tall mist, Forward+ only); a reference (a video, a game) helps.
3. What stirs it: who walks through it, blades, vehicles; which attacks, spells or explosions push it, and how (clear it, blow it away, swirl it, lift it).
4. The game's wind, if it has one, and its fog and light (an `Environment`, a day cycle).
5. The slowest target (the web, a phone).

## 2. Plan

Show the file tree before touching the game (`[+]` new, `[~]` changed, `[-]` deleted), for example:

```
[~] project.godot                                  # MistKit plugin
[~] levels/swamp/swamp.tscn                        # MistField3D (follow = Player), the ground on layer 1
[+] levels/swamp/swamp_mist_field_3d_mask.res      # MistMap painted with the brush (MistKit ▸ New mask)
[~] characters/player/player.tscn                  # MistStirrer3D at the feet; one on the blade (effect = sweep.tres)
[+] effects/mist/stomp.tres                        # MistPush of the game's own, tuned with Try
[~] characters/player/player.gd                    # %MistField3D.play(STOMP, at) when it stomps
[~] world/wind.gd                                  # writes the field's wind each frame
```

Start from `addons/mist_kit/examples/minimal/minimal.tscn` or `examples/roaming/roaming.tscn`.

## 3. Implement

Follow `godot-mist-kit` and `addons/mist_kit/README.md`.

- The field: `size` for a place, or `follow` for a big world with the scene's fog past the window; `height` and `density` from the scope; `coverage`, `bank_size` and `evolve` for banks. The ground on `ground_mask`, the moving bodies off it.
- Tall mist, if they ask for it and the game uses Forward+: a `MistBanks3D` under the field, `volumetric_fog_enabled` in the Environment, and a light behind what has to stand out.
- The mask: select the field, **MistKit ▸ New mask over the window** (or over the ground's colliders; the scene saved first), paint with **Mask** (Ctrl erases).
- A `MistStirrer3D` at each walking body's feet; on a blade or a vehicle, with `sweep.tres` or a `MistPush` of the game's.
- The game's attacks and spells: `play(effect, at, velocity)`; effects as `.tres`, tuned with **Try** on the field.
- The wind: the game writes `wind` from its own.
- Tell the person how to check it: the mist moves in the 3D view; **Try** and **Play** in the inspector; then play: walk, attack, run across the world.

## 4. Done when

- The field shows no warnings; posts and rocks poke out of the mist.
- In play, walking parts it and it fills back in, the effects push it where they happen, no mist lies where the mask is black, and the window follows without the mist sliding.
- The web build or the phone, if the game has one, looks right with the cost knobs set.
- No game rules inside `addons/mist_kit`.

## Anti-patterns

- One huge field at a high `resolution` instead of `follow`.
- The walking bodies on `ground_mask`.
- Effects as numbers in the game's code instead of `MistPush` resources.
- The mist read for game rules.
