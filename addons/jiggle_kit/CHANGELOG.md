# JiggleKit changes

## 0.1.0

First version:

- `Jiggle3D` (Node3D): makes meshes soft. A lattice of particles (`particles_per_axis`, 3 × 3 × 3 by default, up to 64) over the meshes' box; each chases its place with a spring and pulls on its neighbours. The held side (`held_side`: bottom, top, back, front, left or right) stays put, the rest is softer and its tip softest; gravity and air drag act more the farther from the held side; `max_offset_m` caps it.
  - Fixed steps of 1 / `step_hz` (more when a stiff pull between neighbours needs them, up to `max_steps_per_frame` a frame), what is left of a frame carried to the next: the same motion gives the same result at 30, 60, 144 or 240 fps. Each particle's own spring is solved implicitly, so any stiffness is stable; the neighbours' damping leaves a rigid turn alone.
  - `push(velocity, at, reach)` (right after `reset()`, it waits for the next step), `reset()`, `rebuild()`, `lattice` (the core).
  - Hidden (or every mesh hidden), it does not step; still, it sleeps until something moves; back in a tree, it starts from rest; scaled to nothing, it waits for a size.
  - Each Jiggle3D bends its own copy of each material with the jiggle shader, and of its `next_pass` materials with it; `own_material(mesh)` gives the game that copy. Other materials are left alone. The meshes' cull margin grows by the cap and comes back when it lets a mesh go, which then draws as modeled.
  - Editor: the lattice drawn in the 3D view (the held layer orange), warnings (a mesh without the shader, a skinned mesh, one bent by two Jiggle3D, flat meshes, an uneven scale, a shape too stiff to keep up, too many particles), and a **Wobble** button that shakes it for a few seconds without saving anything.
- `JiggleSphere3D` (Node3D): a ball it never goes into (a head under a hat); a part that rests inside may stay as deep as it rests. **Fit to parent mesh**.
- `JiggleProfile` (Resource): the numbers (the defaults are a hat), and presets `hat`, `jelly`, `ear` and `belly`.
- `JiggleLattice` (RefCounted): the math, plain data.
- `jiggle.gdshaderinc` (`jiggle_bend()`: the trilinear bend, its normals and tangents, the spheres per vertex) and `jiggle_standard.gdshader`.
- Example `examples/minimal` (a walker with a hat and hanging ears, a jelly), `jigglekit_lab` with its tests, an editor check and a screenshot probe. Checked on Compatibility, Forward+ and Mobile with a window, and in a web build (WebGL 2).
