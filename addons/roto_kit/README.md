# <img src="icons/roto_kit.svg" width="32" height="32" alt=""> RotoKit

Motion that looks rotoscoped, drawn pose by pose over film: a character moves in steps, a few poses a second, while the camera, the light and everything else run smooth. Animate as usual, with smooth keys (in Blender, in the editor); RotoKit plays it in steps and keeps its speed:

- **`Rotoscope`** (Node): goes next to the AnimationPlayer or AnimationTree that moves a character. It takes over advancing them and moves them on only on its steps, by all the time gone since the step before. The skeleton's modifiers (IK, look-at, spring bones), visuals that code moves (`held`) and a body moved by root motion step with them.
- **`RotoBeat`** (Resource): the beat. Steps a second (`fps`), how long each pose holds (by chance, or by a pattern such as 2, 2, 1, 3) and `jitter`. `presets/` has on ones, on twos, on threes, hand drawn and stop motion.
- **`RotoClock`** (RefCounted): when the steps fall, as plain data, to step anything else (a shader's time, a sprite, a light).

2D and 3D, every renderer, the web too: it only decides when animations move. No autoload, no network.

## What Godot does and what the kit adds

| | Godot 4.7 | RotoKit |
|---|---|---|
| `AnimationMixer.callback_mode_process` = Manual + `advance()` | Advances an animation when your code says, by the time your code passes | A beat that says when (holds by chance or by a pattern, jitter), the time kept, the mode given back, several mixers and skeletons at once |
| Keys with Nearest interpolation, or fewer keys | Stepped poses baked into each animation: retime every clip, blends and root motion stay smooth | Any animation, untouched; blends, root motion and modifiers step too; a different beat in a second |
| `Engine.max_fps`, a low `physics_ticks_per_second` | The whole game choppy | Only what you pick |
| `floor(TIME * fps)` in a shader | One shader in steps | `stepped` and `RotoClock` give the same steps to anything |

## Install

```bash
./install.sh --addon /path/to/godot-project roto_kit
```

Enable the **RotoKit** plugin: it adds the strip of poses and **Preview in steps** to the Rotoscope's inspector. `Rotoscope` is in Create Node and works without it.

## In 3 steps

1. Add a `Rotoscope` next to the AnimationPlayer or AnimationTree that moves a character (or above it): it takes every one under its parent, and every Skeleton3D there with a modifier. List them in `mixers` and `skeletons` to choose.
2. Pick a `beat`: drag one of `addons/roto_kit/presets/` (on twos, the default, is 12 poses a second), or set your own numbers. The inspector draws the poses of the next two seconds; turn on **Preview in steps** and play the animation from the Animation panel to see it in steps in the 3D view.
3. Run, and play the animations as always: they move on only on the steps. A mesh under a body that physics or code moves goes in `held`; a body that walks by root motion in `root_motion_body`. `stepped(moved_s)` tells each step, to step anything else of the look.

```
Doll (CharacterBody3D)
├── Model (the .glb: Skeleton3D, meshes)
│   └── Skeleton3D
│       └── LookAt (LookAtModifier3D)      # steps too
├── AnimationPlayer                         # smooth keys, as animated
└── Rotoscope                               # beat = presets/hand_drawn.tres; held = [Model]
```

```gdscript
var _pose_time := 0.0


func _ready() -> void:
	%Rotoscope.stepped.connect(_on_pose)


# A material's own clock, in the same steps (a hand-drawn line that boils).
func _on_pose(moved_s: float) -> void:
	_pose_time += moved_s
	%Body.material_override.set_shader_parameter(&"pose_time", _pose_time)
```

## Minimal example

`examples/minimal/minimal.tscn` (the lab's main scene, F5): a puppet dances (an AnimationPlayer with smooth keys) and a ball circles it (code turns its orbit every frame, the ball is `held`); both move in steps while the windmill on the right spins smooth. Space turns the Rotoscope off and on, 1 to 5 pick its beat. `minimal.gd` only turns the orbit and the windmill and reads the keys.

## How it steps

- **The steps.** The first frame steps at once; then a pose holds `hold / fps` seconds, `hold` from the pattern in turn or drawn by chance (one step, plus one more with `hold_chance`, up to `max_hold`), each moved up to `jitter` of itself earlier or later. What a frame overshoots carries to the next pose, so on twos at a steady 60 frames a second every pose holds 5 frames, and at 30 they alternate 2 and 3; a frame that comes a little late or early moves a step by a frame. A frame longer than a whole hold (a hitch, a pause) is one step, and the beat starts again from there.
- **The time is kept.** Each step moves everything on by `moved_s`: all the time gone since the step before. After a second, a walk has walked a second. `rotoscope.clock.restart()` makes the next frame step (a pattern from its first hold) and keeps the time; `rotoscope.step()` steps now. Do not call `tick()` or `step()` on the node's own clock: that uses up time and moves nothing.
- **Mixers.** While it runs, each one's `callback_mode_process` is Manual and the Rotoscope calls `advance(moved_s)` on its steps, if the mixer is `active` and can process (a tree the game turned off stays still). Turned off (`enabled`), out of the tree or freed, each gets back the mode it had (Idle, Physics). A mixer is stepped by one Rotoscope at a time: a second one leaves it and warns.
- **An AnimationTree starts over** when Godot changes its callback mode: its state machine goes back to its start. So to go smooth for a while at runtime (a cutscene, a slow-motion moment), set `beat` to null (a step every frame) rather than `enabled = false`. Changing `mixers`, `skeletons` or `held` while it runs leaves alone what stays in them.
- **What it finds.** With `mixers` empty, every AnimationMixer under its parent, but not those under another Rotoscope's parent (a character scene with its own Rotoscope keeps its own). With `skeletons` empty, every Skeleton3D under its parent that has a `SkeletonModifier3D`. A mixer or skeleton added there later (a weapon, a spawned part) is found too. A Rotoscope moved to another parent takes what is under the new one.
- **Skeletons.** Their `modifier_callback_mode_process` is Manual too and they `advance(moved_s)` on the steps, after the mixers: a look-at, an IK or spring bones move in steps over the stepped pose, by a whole step's time at once. Godot also runs the modifiers, with no time, whenever a bone pose changes: if code or a mixer the Rotoscope does not step writes bones every frame, an IK or a look-at follows them every frame.
- **Held nodes.** Each leaves its parent's motion (`top_level`, physics interpolation off) and, on each step, goes back where it sat under its parent; with physics interpolation on, where the parent is drawn. Off, it is back under its parent as it was. A Node3D under a Node3D, or a Node2D under a Node2D. While held it is `top_level`: an animation track or code that writes its own transform writes global coordinates then.
- **Root motion.** On each step, the first mixer with a `root_motion_track` turns `root_motion_body` as the root turned and moves it as the root moved, before the skeletons and the held nodes: the root keeps its place under the body, and the body walks the clip's own path. Godot gives the root's rotation as keyed, its rest rotation in it, and its motion in the axes of the root's parent; two settings say how to read them:
  - `root_motion_rest`: **Rest** (the default) measures the turn from the rotation the root lies at, which root motion leaves alone: a bone's pose (its rest, unless code posed it) or a node's own rotation. Rigs exported from a 3D app and rigs made in Godot have one, also a root bone that lies turned at rest. **None** takes the keys as the motion alone.
  - `root_motion_axes`: **Parent** (the default) reads the motion in the axes of the root's skeleton (or parent bone, or parent node), turned, scaled or mirrored under the body as they are. The body must be above the root, as it is when the model is under it; a warning says when it is not, or when the track's node is not found. **Body** reads it in the body's own axes.
  - None and Body together are the formula of Godot's docs: right for a root keyed with no rest rotation that only turns round the body's up, and off its path otherwise (a crawl forward comes out as a climb).
  - `root_motion_mover`: a Callable that gets the body, its turn (in its own axes) and its motion (in the world) on each step instead, to move it the game's way (a body that collides). It needs `root_motion_body`. The motion is along the axes as they are once the body has turned, so apply the turn as given. If its object is freed, the body is no longer moved, and a warning says so.
  - The mixer's `root_motion_local` is read too. Turn it on for an AnimationTree that blends clips keyed turned from each other, or for a looping clip that turns: without it, Godot's blended motion comes out short (two clips 90° apart, half and half: 0.71 of the speed) and a turning loop drifts a little at each wrap. Godot drops the root motion of the advance that crosses the end of a clip that does not loop; in steps, that can be a whole step's walk.
- **Order.** It steps in its own `_process`. Physics runs before it each frame, so a body moved in `_physics_process` is caught up the same frame; code that moves a held node's parent in `_process` should run first (a lower `process_priority` than the Rotoscope's). Tweens run after every `_process`: a held node's parent moved by a Tween is caught up a frame late, unless the Tween runs on physics (`set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)`).
- **In the editor** it takes nothing until **Preview in steps**: then what the Animation panel plays on an AnimationPlayer moves in steps, with the skeletons' modifiers (not `held` nor the root motion). An AnimationTree previews smooth: the editor plays it through a player of its own. Before a save it gives each mixer its own mode back and takes them again after; off, it gives everything back. Nothing of the preview is saved; turn it off before you duplicate a mixer or save a branch with one as a scene, which would copy its Manual mode.

## The beat (`RotoBeat`)

| | What it does | on ones | on twos | on threes | hand drawn | stop motion |
|---|---|---|---|---|---|---|
| `fps` | Steps a second | 24 | 24 | 24 | 10 | 12 |
| `holds` | PATTERN (in turn) or RANDOM (by chance) | PATTERN | PATTERN | PATTERN | RANDOM | RANDOM |
| `pattern` | Steps each pose holds, in turn | 1 | 2 | 3 | — | — |
| `hold_chance`, `max_hold` | The chance of one more step, the most | — | — | — | 0.35, 2 | 0.2, 2 |
| `jitter` | Each step up to this share of its hold earlier or later | 0 | 0 | 0 | 0 | 0.15 |
| | Poses a second on average | 24 | 12 | 8 | 7.4 | 10 |

The defaults are on twos. A change shows from the next pose, also while it runs; the inspector shows only the fields of the holds it uses. One beat can be shared by many Rotoscopes: to change one character's alone, make it unique (the beat's menu → **Make Unique**) or save a copy. In code, `beat.poses_per_second()`, `average_hold()` and `is_random()`.

## API

### `Rotoscope` (Node)

| | |
|---|---|
| `enabled: bool` | Off: everything moves every frame, as without it (each mixer and skeleton its own mode, the held nodes under their parents) |
| `beat: RotoBeat` | The beat (default: on twos). Null: a step every frame |
| `mixers: Array[AnimationMixer]` | The animations it steps; empty: every one under its parent (not under another Rotoscope's parent) |
| `skeletons: Array[Skeleton3D]` | The skeletons whose modifiers it steps; empty: every one with a `SkeletonModifier3D` under its parent |
| `held: Array[Node]` | Visuals that keep their place between steps (Node3D or Node2D) |
| `root_motion_body: Node3D` | Moved by the root motion of the first mixer with a `root_motion_track`; empty: the root motion is the game's |
| `root_motion_rest: RootRest` | `REST` (default: measured from the rotation the root lies at) or `NONE` (its keys alone) |
| `root_motion_axes: RootAxes` | `PARENT` (default: the root's skeleton or parent node, as it lies under the body) or `BODY` (the body's own) |
| `root_motion_mover: Callable` | `func(body, turn: Quaternion, motion: Vector3)` on each step instead of the Rotoscope turning (in the body's axes) and moving (in the world) the body; needs `root_motion_body` |
| `rng_seed: int`, `rng: RandomNumberGenerator` | Its own randomness from `rng_seed` (0: a seed of its own each run), or the game's in `rng` (`rng_seed` then leaves it alone; null: its own again) |
| `clock: RotoClock` | The core: `moved_s`, `since_step_s`, `steps_taken`, `upcoming_holds_s()`, `restart()` (the next frame steps, the time kept). Read it; step with the node's `step()` |
| `signal stepped(moved_s)` | A step: everything moved on by `moved_s` |
| `step()` | A step now (while it runs); the next one a whole hold later |
| `found_mixers()`, `found_skeletons()` | What it steps (the lists, or what it finds) |
| `is_stepping() -> bool` | In a tree, on, and running (or previewing) |
| `static stepper_of(node) -> Rotoscope` | The Rotoscope that steps a mixer or skeleton now, or null |
| `preview_in_editor: bool` | Editor only: **Preview in steps** (not saved) |
| Editor | Strip of the poses of the next two seconds and what it steps (in the inspector); **Another take** for a random beat; warnings: no beat, nothing to step, a held node it cannot hold, a body with no root motion track, a root motion track whose node is not found, a body not above the root |

### `RotoBeat` (Resource)

`fps`, `holds` (`Holds.RANDOM`, `Holds.PATTERN`), `hold_chance`, `max_hold`, `pattern`, `jitter`; `average_hold()`, `poses_per_second()`, `is_random()`.

### `RotoClock` (RefCounted)

`RotoClock.new(beat, rng)`; `beat`, `rng`, `moved_s`, `since_step_s`, `steps_taken`; `tick(delta) -> bool` (true when a step falls: move on by `moved_s`), `step() -> float` (a step now), `restart()` (the next tick steps; the time since the last step is kept), `next_hold() -> int` (moves the pattern on, draws by chance), `upcoming_holds_s(count, rng = null) -> PackedFloat32Array` (the seconds of the next poses, without moving on). A beat that draws numbers needs `rng`; with none it holds 1 step, no jitter, and says so once. Constant `EARLY_S`.

## You want → you write

| You want | You write |
|---|---|
| A character in steps, the rest smooth | A `Rotoscope` next to its AnimationPlayer |
| Animation on twos (on threes) | `beat = presets/on_twos.tres` (`on_threes.tres`) |
| Uneven, hand-made | `presets/hand_drawn.tres` or `stop_motion.tres`, or `jitter` |
| A beat of its own | `pattern = [2, 2, 1, 3]`, or RANDOM with `hold_chance` |
| Several characters on one beat | One Rotoscope above them all (or each listed in `mixers`) |
| Each character its own beat | A Rotoscope per character, each its beat |
| The head turns to the player in steps too | The `LookAtModifier3D` on its skeleton: found with the skeleton |
| A mesh under a body that physics moves | `held = [Model]` |
| A walk by root motion | `root_motion_track` on the mixer, `root_motion_body = the body` |
| Root motion through collisions | `root_motion_mover = func(body, turn, motion): body.quaternion *= turn; body.move_and_collide(motion)` |
| Root motion keyed as Godot's docs expect (no rest rotation, a turn round the body's up only) | `root_motion_rest = NONE`, `root_motion_axes = BODY` |
| Root motion of a blend of clips, or of a looping clip that turns | `root_motion_local = true` on the mixer |
| A material, a light or particles in the same steps | `stepped.connect(...)` and move them on by `moved_s` |
| A shader's time in steps with no Rotoscope | `RotoClock.new(beat, rng)`; `if clock.tick(delta): time += clock.moved_s` |
| Faster action on ones, slower on twos | Change `beat` in the game (on ones while it attacks) |
| Smooth for a while (a cutscene) | `beat = null`, then the beat back |
| The same steps every run | `rng_seed`, or the match's `rng` |

## Tips

- **Sounds and method tracks** play on the steps, up to one hold late (at 12 poses a second, under a twelfth of a second). A sound that must land on the frame goes on a mixer the Rotoscope does not step.
- **Particles and sprites.** An `AnimatedSprite2D`/`3D` already draws in poses (its SpriteFrames' speed); a `GPUParticles` gets a steady beat with its own `fixed_fps` and `interpolate` off. For the exact same steps, drive them from `stepped`.
- **Animate smooth.** Key as usual: stepping a smooth animation gives clean poses. An animation keyed on twos and stepped on twos may land between its keys.
- **The camera stays smooth.** A camera in steps looks like a broken frame rate, not like animation.
- **Pause.** The Rotoscope follows its `process_mode`: paused, its mixers stop too. A mixer meant to run while paused is not one to step. An AnimationPlayer paused with `pause()` (or stopped) stays still, as Godot leaves it.
- **Network.** The steps are only how it looks: each client steps its own. The game's state (positions, the time of an animation) stays where the game keeps it.
- **A dedicated server** draws nothing: leave the Rotoscope off there (`enabled = false`) and the animations run as always.

## Tests

```bash
godot --headless --path rotokit_lab --import
godot --headless --path rotokit_lab --script res://addons/roto_kit/tests/roto_test_runner.gd
```

`ROTOKIT TESTS PASS (55)`. In the real editor: `godot --headless --editor --path rotokit_lab -- --rotokit-editor-check` (`ROTOKIT EDITOR CHECK PASS (44)`). With a window: `godot --path rotokit_lab --script res://probe/steps.gd -- <folder>` watches the example's picture for two seconds (the puppet changes on its steps only, the windmill every frame).
