---
name: godot-rapier
description: >-
  Swaps a Godot 4 project's physics engine for Godot Rapier, 2D or 3D: ghost
  collisions between tiles, stacks that shake, liquids with particles, saving
  and restoring the exact physics state, and the same simulation on different
  machines. Use when one of those problems shows up, for rollback or rewind,
  or when the user names Rapier. Do not offer it for a game whose physics
  already work. Ask before installing.
---

# Godot — physics with Rapier

[Godot Rapier](https://godot.rapier.rs) (MIT) replaces the project's physics engine with [Rapier](https://github.com/dimforge/rapier). The nodes (`CharacterBody2D`, `RigidBody3D`, `Area2D`…) and your code stay the same. It runs on desktop, phones and the web. **0.36.2** is the first version with Godot 4.8 support.

## When to offer it

| Problem | First, try | Rapier |
|---|---|---|
| A 2D character catches on the seam between two tiles | A single collision shape for the floor | Yes |
| A stack of boxes shakes or falls on its own | More **Solver Iterations** in Project Settings; in 3D, Jolt | Yes |
| Water, lava or slime that collides with the world | Particles or a shader, if it is only decoration | Yes: `Fluid2D`, `Fluid3D` |
| Rewinding or going back to an exact checkpoint | Saving positions and velocities, if that is enough | Yes |
| The same simulation on different machines | Let the host decide and send the result | Yes, physics only |

A multiplayer game where the host decides does **not** need deterministic physics: [godot-mp-kit](../godot-mp-kit/SKILL.md).

## Before (mandatory)

1. Say the cost: it changes **all** the physics. Jumps, friction and bounces feel different and get tuned again.
2. Say the size: the 2D addon is about 110 MB and the 3D one 125 MB, with every platform.
3. Check whether the game uses something Rapier does not have:
   - There is no `SoftBody3D`.
   - **There are no one-sided collisions.** If A's mask includes B's layer, both collide, even if B does not scan A.
   - It does not work with a Godot built in double precision.
   - 3D is less complete than 2D ([progress](https://godot.rapier.rs/docs/progress/)).
4. Do it on a branch, with the game already playable, to compare.

## Install (only with OK)

1. The editor's **Asset Store** tab: *Rapier Physics 2D* or *Rapier Physics 3D*. Or the [latest release](https://github.com/appsinacup/godot-rapier-physics/releases/latest): copy only its `addons` folder.
2. Restart the editor.
3. Project Settings, with **Advanced Settings** › Physics › 2D or 3D › **Physics Engine**: `Rapier2D` or `Rapier3D`.
4. Play what already worked before touching anything else.

To go back: `DEFAULT` in that option, and delete the addon.

Stacks that creep: Project Settings › Physics › Rapier › Solver, raise **Num Internal Pgs Iterations** and **Num Internal Stabilization Iterations** together (4 and 4), for a bit more time per step.

## Liquids

1. A `Fluid2D` node with the script `addons/godot-rapier2d/fluid_2d_rectangle.gd` (or `fluid_2d_circle.gd`). The points appear when you **change** the size in the inspector. In 3D: `addons/godot-rapier3d/fluid_3d_box.gd` and `fluid_3d_sphere.gd`. A tap: `faucet_2d.gd`, `faucet_3d.gd`.
2. **Density** at 1000, and in **Effects** the surface tension, viscosity (slime) or elasticity (jelly). Go up slowly: a very high value makes the liquid explode.
3. Drawing it: `Fluid2DRenderer` or `Fluid3DRenderer` (fast), or `Fluid2DShaderRenderer`, which needs a `Camera2D`. To see the points, **Debug Draw**.

Every particle costs: few and large. The size is in Project Settings › Physics › Rapier › Fluid.

## Saving and going back

A `RapierStateManager2D` (or `3D`) node. It saves the physics, not the nodes: **the scene must have the same bodies** as when it was saved. If something was spawned or freed in between, reload the scene and then import.

```gdscript
@onready var _states: RapierStateManager2D = $RapierStateManager2D


func save_physics() -> Variant:
	return _states.export_state(get_world_2d().space, "RustBincode")


func load_physics(state: Variant) -> void:
	_states.import_state(get_world_2d().space, state)
```

For frequent checkpoints, with no file: `cache_state(space, "checkpoint")` and `load_cached_state(space, index)`, with the index from `ordered_cache_tags().find("checkpoint")`. Each copy holds the whole world: set a cap in **Max Cache Length**.

## Determinism

The physics give the same result on every platform **if they receive the same thing**. Input, animations, scripts and node order are still up to you. To test it: [godot-determinism](../godot-determinism/SKILL.md). To step by hand (rollback): `PhysicsServer2D.space_set_active(space, false)`, `RapierPhysicsServer2D.space_step(space, delta)` and `RapierPhysicsServer2D.space_flush_queries(space)`.

## Anti-patterns

- Swapping the engine to fix a jump that feels bad: that is [the jump's knobs](../godot-platformer-2d/SKILL.md).
- Swapping it close to release.
- Promising lockstep because "Rapier is deterministic".
- Using `Fluid2D` for a decorative puddle.

Not tested in this kit: it comes from the 0.36.2 documentation.
