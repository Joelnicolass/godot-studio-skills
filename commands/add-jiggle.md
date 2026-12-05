---
description: "Soft meshes that jiggle (JiggleKit addon): a Jiggle3D bends a hat, ears, a tail, a belly or a jelly in its shader as it moves, with springs, a held side and spheres to keep it out of the body; push() for hits."
---

Add **soft parts that jiggle** to the **game's Godot project** with the JiggleKit addon:
- a `Jiggle3D` per soft part, with its `held_side`, a profile (a preset or the game's own) and, for something worn, a `JiggleSphere3D` for what it must not go into;
- the meshes drawn with the jiggle shader (the ready one or the game's own with the include);
- the game's hits, landings and teleports calling `push()` and `reset()`.

Then the person plays and runs, hops, turns and gets hit; the agent builds and explains.

This is **not** cloth that flies free or tears, ragdolls, or physics. It does **not** decide what a hit does in the game.

Load: `godot-jiggle-kit`, `godot-composition-first`.

If `addons/jiggle_kit/` is missing:

```bash
./install.sh --addon /ABS/GODOT_ROOT jiggle_kit
```

Enable **JiggleKit**. If `godot-studio-workflow` is loaded: orchestrator → tree (this chat if it is 1–3 files; otherwise `studio-tech-lead`) → OK → `studio-developer`. No extra subagent.

## 1. Scope

If missing, ask in one batch:

1. Which parts are soft, on which characters or props: a hat, hair, ears, a tail, a belly, a backpack, a jelly.
2. How each is held: sitting on something (a hat), hanging (ears, a tail), resting against a body (a belly).
3. How soft: barely (felt, a backpack), a lot (a jelly), floppy (ears). A reference (a video, a game) helps.
4. What it must not go into (the head under a hat, the body under a belly).
5. The meshes: are they separate from the character (not skinned), and subdivided enough to bend? Their material: a `StandardMaterial3D`, or a shader of the game's.
6. What should shake it besides motion: hits, landings, explosions; and when it teleports or respawns.

## 2. Plan

Show the file tree before touching the game (`[+]` new, `[~]` changed, `[-]` deleted), for example:

```
[~] project.godot                                  # JiggleKit plugin
[~] characters/player/player.tscn                  # Hat (Jiggle3D) and HeadBall (JiggleSphere3D) on the head's BoneAttachment3D
[+] characters/player/hat_profile.tres             # JiggleProfile from presets/hat.tres, tuned
[~] characters/player/hat_material.tres            # ShaderMaterial: the game's shader with the jiggle include
[~] shaders/toon.gdshader                          # #include jiggle.gdshaderinc + jiggle_bend() first in vertex()
[~] characters/player/player.gd                    # %Hat.push(...) on a hit and a landing, %Hat.reset() on respawn
```

Start from `addons/jiggle_kit/examples/minimal/minimal.tscn`.

## 3. Implement

Follow [godot-jiggle-kit](../skills/godot-jiggle-kit/SKILL.md) and `addons/jiggle_kit/README.md`.

- One `Jiggle3D` per soft part, its meshes under it; `held_side` from the scope; a preset in `profile`, tuned with **Wobble** and saved as the game's `.tres` if shared.
- The meshes' material: the game's shader with the include and `jiggle_bend()`, or `jiggle_standard.gdshader`. Subdivide a mesh that only has a few vertices.
- A `JiggleSphere3D` under the head or body (**Fit to parent mesh**, a little bigger), in `colliders`.
- The game's hit calls `push(direction * speed, hit_point)`; a landing `push(Vector3.UP * speed)`; a teleport or respawn `reset()`.
- A tint: on `Jiggle3D.own_material(mesh)`, never the shared material.
- Tell the person how to check it: select each Jiggle3D, press **Wobble**; then play: run, turn, hop, get hit.

## 4. Done when

- No `Jiggle3D` shows warnings; its lattice covers the soft meshes with the held layer on the right side.
- In play it lags, swings past and settles, and never goes through the head or the body.
- The web build or the phone, if the game has one, looks the same.
- No game rules inside `addons/jiggle_kit`.

## Anti-patterns

- A `SoftBody3D` or bones only to make a prop wobble.
- A skinned mesh as the soft part: split it off and attach it.
- Painting the shared material instead of `own_material(mesh)`.
- The motion's numbers in the game's code instead of a profile.
