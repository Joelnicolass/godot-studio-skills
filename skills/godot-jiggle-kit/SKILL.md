---
name: godot-jiggle-kit
description: >-
  Soft meshes that jiggle in a Godot 4 3D game, with the JiggleKit addon: a
  Jiggle3D lays a small lattice of springy particles over a mesh and bends it
  in its shader, so as a character runs, hops, turns or lands its hat lags
  and settles, its ears or tail flop, its belly bounces, and a jelly wobbles
  when poked. One side stays put (a hat's band, an ear's root), spheres keep
  it out of a head or a body, push() for hits, profiles for stiff or soft,
  a Wobble button to see it in the editor; no bones, no physics bodies,
  Compatibility and WebGL 2. Use when the user wants jiggle, wobble, soft
  body, squishy or bouncy meshes, secondary motion on a hat, hair, ears,
  tail, antenna, belly, backpack, cloth that follows a character, a jelly or
  slime, a prop that wobbles when hit, or /add-jiggle. Not cloth that flies
  free or tears, ragdolls, skinned-mesh physics, nor what the hit does in
  the game.
---

# Godot — soft meshes that jiggle (JiggleKit)

Addon `addons/jiggle_kit/` in the **game's** project. Reference: `addons/jiggle_kit/README.md`.

If the addon is missing:

```bash
./install.sh --addon /path/to/godot-project jiggle_kit
```

Enable the **JiggleKit** plugin (`Jiggle3D` and `JiggleSphere3D` in Create Node, the lattice drawn in the 3D view). Scoped request: `/add-jiggle`. Composition: [godot-composition-first](../godot-composition-first/SKILL.md); the motion it reacts to: [godot-animation](../godot-animation/SKILL.md) (secondary action, follow through).

## Rules

- **Presentation only.** A Jiggle3D bends what is drawn: no collision, no gameplay reads it. It runs in every client; on a dedicated server (no display) there is nothing to bend, so leave it out of the server's scene or hide it (hidden, it costs nothing).
- **One Jiggle3D per soft part.** A hat, each ear, a belly: each its own node with its own `held_side` and profile. Its meshes are its children (or listed in `meshes`) and move with it.
- **Pick the held side.** BOTTOM for what sits (a hat, a jelly), TOP for what hangs (ears, a lamp, a tail from above), BACK for what rests against a body (a belly, a backpack). It is in the Jiggle3D's own axes, not the world's. `particles_per_axis.y` runs from the held side to the tip: more there for a long part (`2, 4, 2`).
- **A profile, not numbers in code.** Start from `presets/` (`hat`, `jelly`, `ear`, `belly`), tune with **Wobble** in the inspector, save the profile as a `.tres` of the game if it is shared. One owner per number: the profile.
- **The shader is the game's.** `jiggle_standard.gdshader` for a plain look; for the game's own look, its shader with `#include "res://addons/jiggle_kit/shaders/jiggle.gdshaderinc"` and `jiggle_bend(VERTEX, NORMAL, TANGENT, BINORMAL);` first in `vertex()`; an outline in `next_pass` with the include bends too. A `StandardMaterial3D`: **Convert to ShaderMaterial** first. A mesh whose material lacks it does not bend and is left alone (the node warns).
- **Enough vertices.** Subdivide what bends; a 12-triangle box only moves its corners.
- **Spheres for what it must not go into.** A `JiggleSphere3D` under the head (**Fit to parent mesh**, then a little bigger) in the hat's `colliders`; 4 at most.
- **Hits are `push()`.** `push(direction * speed, hit_point)` from the game's hit; a landing `push(Vector3.UP * speed)`. A teleport or respawn calls `reset()`.
- **Tinting the same material.** The game paints `Jiggle3D.own_material(mesh)`, the copy the Jiggle3D bends, never the shared `.tres`.
- **Not for skinned meshes.** The soft part is a rigid mesh on a `BoneAttachment3D` (or any node); a skinned mesh bends in a pose the lattice does not know.
- **No kit depends on another.** The game calls `push` from its own hit, landing or explosion.

## Tree

```
Player (CharacterBody3D, player.gd)       # calls %Hat.push(...) on a hit, %Hat.reset() on respawn
├── Model (the character)
│   └── HeadAttachment (BoneAttachment3D)
│       ├── HeadBall (JiggleSphere3D)     # fitted to the head, a little bigger
│       └── Hat (Jiggle3D)                # held_side BOTTOM, profile = hat.tres, colliders = [HeadBall]
│           ├── Crown (MeshInstance3D)    # ShaderMaterial with the jiggle include
│           └── Stem (MeshInstance3D)
└── ...
```

Start from `addons/jiggle_kit/examples/minimal/minimal.tscn` (a walker with a hat and hanging ears; a jelly).

## What goes where

| Kit | Game |
|---|---|
| The lattice, its springs, the held side, the spheres, the bend in the shader | Which meshes are soft, their look (its shader with the include) |
| `push`, `reset` | When something hits, lands, teleports |
| `JiggleProfile` and presets | Its own profiles (`.tres`) for its characters |
| Its own copy of each material (`own_material`) | Tints and looks painted on that copy |

## Done when

- Each `Jiggle3D` shows no warnings and its lattice (in the 3D view) covers the soft meshes, the held layer (orange) on the right side.
- **Wobble** in the editor shows the motion the person wants; in play, a run, a turn and a landing make it lag, swing past and settle, and it never goes through the head.
- It looks the same on the slowest target (the web build, a phone) and at 30 and 144 fps.
- `godot --headless --path jigglekit_lab --script res://addons/jiggle_kit/tests/jiggle_test_runner.gd` gives `JIGGLEKIT TESTS PASS` (in the kit's repo).

## Antipatterns

- A `SoftBody3D` or a physics body for a worn hat: it fights the animated parent and costs far more.
- Bones added to a prop only to make it wobble: a Jiggle3D needs none.
- Tweening a wobble by hand on every hit: `push()` reacts to the real hit.
- Painting the shared material: every character with that hat changes; paint `own_material(mesh)`.
- Numbers of the motion in the game's code: they live in a profile.
- A huge `max_offset_m` with a low `tip_hz`: a fast turn folds the mesh into itself.
