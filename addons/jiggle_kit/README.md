# <img src="icons/jiggle_kit.svg" width="32" height="32" alt=""> JiggleKit

Soft meshes that react to how they move: as a character runs, hops, turns or lands, its hat lags behind, swings past and settles, its ears flop, its belly bounces; a jelly wobbles when it is poked. JiggleKit does it with no bones and no physics bodies:

- **`Jiggle3D`** (Node3D): goes above the meshes (or next to them). It lays a small lattice of particles over their box (up to 64), lets each one chase its place with a spring, and bends the meshes in their shader. One side stays put (`held_side`: a hat's band, an ear's root).
- **`JiggleSphere3D`** (Node3D): a ball the soft part never goes into: a head under a hat, a body under a belly.
- **`JiggleProfile`** (Resource): how it moves (how stiff, how soft, how heavy). `presets/` has a hat, a jelly, an ear and a belly.
- **`JiggleLattice`** (RefCounted): the math, as plain data.
- **`jiggle.gdshaderinc`**: the bend, for any spatial shader of yours (one include, one call); **`jiggle_standard.gdshader`** is a ready material with it.

It works on Compatibility, Forward+ and Mobile, and in a web build (WebGL 2). Each Jiggle3D costs a few dozen particles on the CPU a frame; a hidden one, or a still one (it sleeps until it moves), next to nothing. No autoload, no network.

## What Godot does and what the kit adds

| | Godot 4.7 | JiggleKit |
|---|---|---|
| `SoftBody3D` | A physics soft body: every vertex is simulated by the physics server, collides with the world, needs a closed mesh, and does not follow an animated parent like a worn hat | A lattice of 8 to 64 particles that follows its parent; the mesh bends in its vertex shader, any mesh |
| `SpringBoneSimulator3D` (4.4+) | Springy bones: needs a skeleton with bones along the soft part | No skeleton: a hat, a prop or a jelly with no bones |
| Tweens / AnimationPlayer | A wobble keyed by hand, the same every time | A reaction to the real motion: speed, turns, landings, hits |

## Install

```bash
./install.sh --addon /path/to/godot-project jiggle_kit
```

Enable the **JiggleKit** plugin: it adds `Jiggle3D` and `JiggleSphere3D` to Create Node and draws their lattice and ball in the 3D view.

## In 3 steps

1. Add a `Jiggle3D` above the meshes that are soft (or next to them, listed in `meshes`). Pick its `held_side`: BOTTOM for a hat or a jelly on the floor, TOP for an ear or a lamp that hangs. Drag a preset to `profile` (`addons/jiggle_kit/presets/`).
2. Give those meshes the jiggle shader: a `ShaderMaterial` with `jiggle_standard.gdshader`, or your own shader with the include (below).
3. Run: it follows its parent on its own. For a hit, `push()`; after a teleport, `reset()`. For a hat on a head, add a `JiggleSphere3D` under the head (**Fit to parent mesh**) and put it in the hat's `colliders`.

```
Head (MeshInstance3D)
├── HeadBall (JiggleSphere3D)        # Fit to parent mesh, then a little bigger
└── Hat (Jiggle3D)                   # profile = presets/hat.tres; colliders = [HeadBall]
    ├── Crown (MeshInstance3D)       # ShaderMaterial: jiggle_standard.gdshader
    └── Stem (MeshInstance3D)
```

```gdscript
func _on_hit(at: Vector3, direction: Vector3) -> void:
	%Hat.push(direction * 2.0, at)       # wobbles where it was hit


func _on_respawned() -> void:
	%Hat.reset()                          # back at rest where it is now
```

In the editor, select a `Jiggle3D` and press **Wobble** in the inspector: it shakes for a few seconds as it would in the game, and you can drag its parent meanwhile. Nothing is saved. Change the profile's numbers and press it again.

## Your own shader

Any spatial shader bends with two lines:

```glsl
shader_type spatial;
#include "res://addons/jiggle_kit/shaders/jiggle.gdshaderinc"

void vertex() {
	jiggle_bend(VERTEX, NORMAL, TANGENT, BINORMAL);
	// ... the rest of your vertex()
}
```

From a `StandardMaterial3D`: in the inspector, the material's menu → **Convert to ShaderMaterial**, then add the include at the top and the call first in `vertex()`. The `jiggle_*` uniforms are written by the Jiggle3D; leave them at their defaults (the mesh as modeled). For thin cloth seen from both sides, add `render_mode cull_disabled`. An outline in the material's `next_pass` bends too when its shader has the include.

## Minimal example

`examples/minimal/minimal.tscn` (the lab's main scene, F5): a walker crosses back and forth, hops as it arrives and turns round. Its hat (held at the bottom, kept out of its head by a `JiggleSphere3D`) and its hanging ears (held at the top, a 2 × 4 × 2 lattice) lag, swing past and settle; each landing shakes the jelly on the floor with `push()`, and a click pokes the jelly where it hits. `minimal.gd` only moves the walker and calls `push`.

## How it moves

- **The lattice.** `particles_per_axis` (3 × 3 × 3 by default; 2 to 8 per axis, 64 in all) over the box of the meshes: y runs from the held side to the far one, x and z across it. `margin_m` is room on the sides, in the Jiggle3D's own space (none at the held side or the far one). The held side is the bottom layer of the lattice; the lattice is turned so that layer faces `held_side`.
- **Springs.** Each particle chases its place (where it would be if it were rigid) with a spring: the held layer at `held_hz`, the rest at `soft_hz`, and the tip (the middle of the far side) at `tip_hz`. Neighbours pull on each other (`shape_hz`), so it bends as one piece; their damping acts only on how they move against their places, so a rigid turn does not twist it. Gravity and air drag act more the farther a particle is from the held side; no particle strays more than `max_offset_m`, and one that reaches it loses the speed that took it there. Gravity and the cap are in the world (m/s², m), whatever the scale.
- **Steps.** It steps in fixed steps of 1 / `step_hz` seconds, more a second when a stiff `shape_hz` needs them (up to `max_steps_per_frame` a frame; past it, that frame runs shorter: slow motion, never unstable, and the node warns when 60 fps would need more). What is left of a frame carries to the next, so the same motion gives the same result at 30, 60, 144 or 240 fps. Each particle's own spring is solved implicitly, so any `held_hz` is stable. The step's length is part of the feel: change `step_hz` and retune.
- **Spheres.** A particle is pushed back out of each `JiggleSphere3D` (4 at most), and loses the speed that took it in. One that rests inside a ball (a hat's band around the head) may stay as deep as it rests, no deeper. The shader does the same per vertex.
- **The bend.** The offsets of the particles go to the meshes' materials (only when they changed); each vertex moves by the trilinear blend of the eight particles around it, and its normal and tangents turn with the bend. Shadows bend too. Each mesh's box grows by `max_offset_m` (`extra_cull_margin`, following the mesh's scale), so a bent part is not culled at the edge of the screen.
- **Copies.** Each Jiggle3D bends its own copy of each material that has the jiggle shader (a surface override, or its `material_override`, with the `next_pass` materials that have it too), made once at `_ready`: two characters with the same hat do not bend each other's. A material without the shader is left alone. `Jiggle3D.own_material(mesh)` gives the game that same copy (to tint it), before or after `_ready`. A mesh it lets go (`rebuild()` without it, or the Jiggle3D freed) draws as modeled again, with its cull margin back.
- **Hidden** (the node, a parent, or every one of its meshes), it does not step and starts again from rest when shown. **Still** and settled, it sleeps until it moves, is pushed, a sphere moves or its profile changes. **Back in a tree** (a pool, another parent), it starts from rest. **Scaled to nothing** (a pop-in from 0), it waits until it has a size.

## The numbers (`JiggleProfile`)

| | What it does | Hat | Jelly | Ear | Belly |
|---|---|---|---|---|---|
| `held_hz`, `held_damping` | How firmly the held side stays put (1 = no overshoot) | 12, 1 | 9, 0.8 | 14, 1 | 10, 0.9 |
| `soft_hz`, `tip_hz` | How soft the rest is, and its tip: lower = slower, bigger wobble | 1.8, 1.5 | 2.6, 2.2 | 3.2, 2.4 | 4, 3.5 |
| `soft_damping` | How fast the soft part settles (lower = more wobbles) | 0.3 | 0.1 | 0.22 | 0.18 |
| `shape_hz`, `shape_damping` | How much it bends as one piece | 2.5, 0.15 | 3.5, 0.08 | 4, 0.2 | 5, 0.2 |
| `gravity_m_s2` | How much it droops or hangs | 2 | 0.5 | 3 | 1 |
| `air_drag_per_s` | How much it sags back at speed | 0.8 | 0.2 | 1.2 | 0.3 |
| `max_offset_m` | The farthest a part strays | 0.3 | 0.25 | 0.2 | 0.08 |

A change shows at once, also while it moves. One profile can be shared by many Jiggle3D. The defaults are the hat (`presets/hat.tres` stores none of its own).

## API

### `Jiggle3D` (Node3D)

| | |
|---|---|
| `profile: JiggleProfile` | How it moves (empty: the defaults, a hat) |
| `meshes: Array[MeshInstance3D]` | The meshes that bend; empty: every MeshInstance3D under it |
| `held_side` | `BOTTOM`, `TOP`, `BACK`, `FRONT`, `LEFT`, `RIGHT` (in its own axes; Godot's front is -Z) |
| `colliders: Array[JiggleSphere3D]` | Balls it never goes into (4 at most) |
| Lattice: `particles_per_axis` (3, 3, 3: across, from the held side, across), `margin_m` (0.04, its own space), `step_hz` (120), `max_steps_per_frame` (8) | |
| `lattice: JiggleLattice` | The particles: their positions, offsets, speed |
| `push(velocity_m_s, at = Vector3.INF, reach_m = 0.25)` | Adds speed (world): with no `at`, to all, more the farther from the held side; with `at`, to the particles within `reach_m` of it. Right after `reset()`, it waits for the next step |
| `reset()` | Back at rest at once (a teleport, a respawn) |
| `rebuild()` | Lays the lattice again after changing `meshes`, `held_side` or the lattice numbers in the game; a mesh no longer listed draws as modeled |
| `lattice_to_world() -> Transform3D`, `mesh_list()`, `rest_box() -> AABB` | Where the lattice is (in the world, interpolated), what it bends (not the meshes under another Jiggle3D), the box it spans (lattice space) |
| `static own_material(mesh, surface = 0) -> ShaderMaterial` | The copy this mesh draws with, made once; the one a Jiggle3D bends |
| `static uses_jiggle(material) -> bool` | Whether a material's shader has the jiggle uniforms |
| `static held_basis(side) -> Basis` | The turn from the lattice's axes to the node's |
| Editor | Lattice drawn (held layer orange), again on each selection; warnings: no mesh, a mesh without the jiggle shader, a skinned mesh, a mesh another Jiggle3D bends too, flat meshes, an uneven scale, a shape too stiff to keep up at 60 fps, too many particles, an empty collider. Button **Wobble** (a new lattice stops it) |

### `JiggleSphere3D` (Node3D)

`radius_m` (scaled with the node), `world_center()`, `world_radius()`, `fit_to(mesh) -> bool`, `static fit_of(mesh) -> Array` (`[center, radius]` in the world), `static mean_scale(basis)`. Button **Fit to parent mesh** (one step of the history).

### `JiggleLattice` (RefCounted)

`profile`, `step_hz`, `max_steps_per_frame`; `build(box, dims) -> bool`, `static dims_ok(dims)`, `step(delta, to_world)`, `reset()`, `is_started()`, `is_sleeping()`, `wake()`, `push(velocity, at, reach)`, `set_spheres(centers, radii)` (world), `offsets() -> PackedVector3Array` (lattice space), `position_of(i)` (world, as drawn), `rest_of(i)`, `height_of(i)` (0 held, 1 far side), `index(x, y, z)`, `count()`, `dims()`, `box()`, `max_speed()`, `needed_step_hz()`, `static stable_step_hz(profile, dims)`, `static most_neighbours(dims)`. Constants `MAX_PARTICLES` (64), `MAX_PER_AXIS` (8), `MAX_SPHERES` (4), `DEFAULT_STEP_HZ` (120), `DEFAULT_MAX_STEPS` (8), `DEFAULT_REACH_M` (0.25).

### Shader

`jiggle.gdshaderinc`: `jiggle_bend(inout vertex, inout normal, inout tangent, inout binormal)`; uniforms `jiggle_mesh_to_lattice`, `jiggle_lattice_to_mesh`, `jiggle_min`, `jiggle_size`, `jiggle_dims`, `jiggle_offsets[64]`, `jiggle_spheres[4]`, `jiggle_sphere_count`. `jiggle_standard.gdshader`: `albedo_color`, `albedo_texture`, `roughness`, `metallic`, `normal_texture`, `normal_strength`, `uv_scale`.

## You want → you write

| You want | You write |
|---|---|
| A hat that lags and settles on a running character | `Jiggle3D` above the hat's meshes, `presets/hat.tres`, a `JiggleSphere3D` for the head in `colliders` |
| Floppy ears, a tail, a hanging lamp | `held_side = TOP`, more particles from the held side to the tip (`2, 4, 2`) |
| A jelly, a slime, a pudding | `presets/jelly.tres` on a well subdivided mesh |
| A belly or a backpack that bounces | `held_side = BACK` (against the body), `presets/belly.tres` |
| It wobbles when hit | `push(direction * speed, hit_point)` |
| A landing shakes it | `push(Vector3.UP * speed)` (or down) |
| It does not jump after a teleport | `reset()` |
| Tint the same material it bends | `Jiggle3D.own_material(mesh).set_shader_parameter(...)` |
| Your own look | Your shader with the include and `jiggle_bend()` |
| Stiffer or softer | Another profile, or its numbers (a change shows at once) |

## Tips

- **Enough vertices.** The bend moves vertices: a box with no subdivisions bends only at its corners. Subdivide what is soft (a `BoxMesh` with `subdivide_*`, a sphere with rings).
- **For rigid meshes that ride a bone or a node.** A hat on a head, an ear, a prop, a jelly. A skinned mesh bends in its skinned pose, which the lattice does not know: keep the soft part a separate mesh, attached with a `BoneAttachment3D`.
- **The meshes move with the Jiggle3D.** Its children, or siblings under the same parent. Scale it the same on every axis.
- **Motion on physics ticks.** If the character moves in `_physics_process` and the screen runs faster, turn on physics interpolation (Project Settings → Physics → Common) so the lattice follows a smooth path.
- **Softer is not always better.** A low `tip_hz` with little damping wobbles for long; a high `max_offset_m` lets a fast turn fold the mesh into itself. Start from a preset.
- **Many of them.** Each moving Jiggle3D steps 8 to 64 particles a frame in GDScript: dozens are fine; a still one sleeps; for a crowd, hide the far ones (a hidden one costs nothing).
- **A dedicated server** draws nothing: leave the Jiggle3D out of its scene, or hide it.

## Tests

```bash
godot --headless --path jigglekit_lab --import
godot --headless --path jigglekit_lab --script res://addons/jiggle_kit/tests/jiggle_test_runner.gd
```

`JIGGLEKIT TESTS PASS (n)`. In the real editor: `godot --headless --editor --path jigglekit_lab -- --jigglekit-editor-check`. With a window: `godot --path jigglekit_lab --script res://probe/shot.gd -- <folder>` saves screenshots of the example.
