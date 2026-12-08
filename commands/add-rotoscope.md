---
description: "Motion in steps, rotoscoped (RotoKit addon): a Rotoscope plays a character's smooth animations a few poses a second (on twos, on threes, hand drawn, stop motion) while the rest of the picture runs smooth; modifiers, held visuals and root motion step with it."
---

Add **motion in steps** to the **game's Godot project** with the RotoKit addon:
- a `Rotoscope` next to the AnimationPlayer or AnimationTree of each character (or group of characters) that steps, with a beat (a preset or the game's own);
- the visuals that code or physics moves in `held`, a root-motion body in `root_motion_body`;
- what else of the look moves on the steps connected to `stepped`.

Then the person plays and watches; the agent builds and explains.

This is **not** the animation itself, a camera, a game-wide frame cap, or what the animation means for the game.

Load: `godot-roto-kit`, `godot-composition-first`, `godot-animation`.

If `addons/roto_kit/` is missing:

```bash
./install.sh --addon /ABS/GODOT_ROOT roto_kit
```

Enable **RotoKit**. If `godot-studio-workflow` is loaded: orchestrator → tree (this chat if it is 1–3 files; otherwise `studio-tech-lead`) → OK → `studio-developer`. No extra subagent.

## 1. Scope

If missing, ask in one batch:

1. Which characters or things move in steps, and what stays smooth (the camera, the player, the rest).
2. The feel: steady like film on twos or on threes, uneven like hand drawing or stop motion; how many poses a second. A reference (a film, a game, a video) helps.
3. Do they pose together, or each on its own beat? Does the beat change (faster on an attack)?
4. How each moves: its own AnimationPlayer or AnimationTree, root motion, a body that code or physics moves, modifiers on its skeleton (look-at, IK, spring bones).
5. What else should move on the same steps: a material that boils, a light, particles, sounds.

## 2. Plan

Show the file tree before touching the game (`[+]` new, `[~]` changed, `[-]` deleted), for example:

```
[~] project.godot                                  # RotoKit plugin
[~] characters/doll/doll.tscn                      # Rotoscope next to its AnimationPlayer; held = [Model]
[+] characters/doll/doll_beat.tres                 # RotoBeat from presets/hand_drawn.tres, tuned
[~] characters/doll/doll.gd                        # beat = attack beat while it attacks
[~] characters/doll/doll_material.gd               # pose_time moved on in stepped
```

Start from `addons/roto_kit/examples/minimal/minimal.tscn`.

## 3. Implement

Follow [godot-roto-kit](../skills/godot-roto-kit/SKILL.md) and `addons/roto_kit/README.md`.

- A `Rotoscope` next to each stepping character's mixer (one above a group that poses together); a preset in `beat`, or the game's `.tres`.
- `held` for meshes under bodies that code or physics moves; `root_motion_body` for a body that follows root motion (`root_motion_mover` for one that collides).
- The game's other stepped things connected to `stepped(moved_s)`.
- Tell the person how to check it: select the Rotoscope, look at the strip, turn on **Preview in steps** and play the animation from the Animation panel (an AnimationPlayer's; an AnimationTree previews smooth); then play the game (with a debug key that switches its `beat` to null and back, if the game has one, to compare).

## 4. Done when

- No `Rotoscope` shows warnings, and each names what it steps.
- In play the characters move in poses at their beat, keep their speed, and the camera and the rest stay smooth.
- No game rules inside `addons/roto_kit`.

## Anti-patterns

- Re-keying the animations on twos instead of a beat.
- `Engine.max_fps` for one character.
- The camera or the UI in steps.
- A beat's numbers in the game's code instead of a `.tres`.
