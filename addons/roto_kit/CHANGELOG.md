# RotoKit changes

## 0.1.0

First version:

- `Rotoscope` (Node): motion in steps, the rest of the picture smooth. It takes the AnimationPlayers and AnimationTrees under its parent (or the ones in `mixers`), sets their process callback to Manual and calls `advance()` only on its steps, by all the time gone since the step before, so every animation keeps its speed. A mixer that is not `active` or cannot process stays still; mixers and skeletons added under the parent later are found too.
  - `skeletons`: a Skeleton3D's modifiers (IK, look-at, spring bones) step after the mixers, by the same time; with the list empty, every Skeleton3D with a modifier under its parent.
  - `held`: visuals that code or physics moves (a Node3D under a Node3D, a Node2D under a Node2D) keep their place between steps and catch up with their parent on each step; physics interpolation off while held.
  - `root_motion_body`: moved by the root motion of the first mixer with a `root_motion_track`, on the steps, as Godot's docs do it (it turns, then moves along its turned axes; `root_motion_local` respected).
  - `stepped(moved_s)`, `step()`, `found_mixers()`, `found_skeletons()`, `is_stepping()`, `stepper_of(node)`, `clock` (the core).
  - Off (`enabled`), out of the tree or freed, each mixer and skeleton gets its own mode back and each held node is back under its parent. A mixer is stepped by one Rotoscope at a time; nothing is written on the game's nodes but their modes.
  - `rng_seed` (0: a seed of its own, different for each node) or the game's `rng`.
  - Editor: the poses of the next two seconds drawn in the inspector, what it steps, **Another take** for a random beat, **Preview in steps** (what the Animation panel plays on an AnimationPlayer moves in steps; each mixer's own mode back before a save and when it is off), warnings (no beat, nothing to step, a node it cannot hold, a body with no root motion track).
- `RotoBeat` (Resource): `fps`, how long each pose holds (`holds`: by a `pattern` in turn, or by chance with `hold_chance` and `max_hold`) and `jitter`; on twos by default. Presets `on_ones`, `on_twos`, `on_threes`, `hand_drawn` and `stop_motion`.
- `RotoClock` (RefCounted): when the steps fall, as plain data (`tick()`, `step()`, `restart()`, `upcoming_holds_s()`). What a frame overshoots carries to the next pose, so on twos at a steady 60 frames a second every pose holds 5 frames; a frame longer than a hold is one step. `restart()` keeps the time since the last step.
- Example `examples/minimal` (a puppet and a ball in steps, a windmill smooth), `rotokit_lab` with its tests, an editor check and a window probe. Checked with a window in Compatibility, Forward+ and Mobile, and in a web build (WebGL 2).
