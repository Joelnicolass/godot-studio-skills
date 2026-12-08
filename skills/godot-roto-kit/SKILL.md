---
name: godot-roto-kit
description: >-
  Motion in steps, rotoscoped, in a Godot 4 game (2D or 3D) with the RotoKit
  addon: a Rotoscope next to a character's AnimationPlayer or AnimationTree
  plays its smooth animations a few poses a second, each pose held for one
  step or more (on ones, on twos, on threes, by chance or by a pattern, with
  jitter), while the camera and the rest of the picture run smooth and every
  animation keeps its speed. The skeleton's modifiers (IK, look-at, spring
  bones), visuals moved by code or physics (held) and root motion step with
  it; beats are presets (RotoBeat), a strip of the poses and a preview in
  steps in the editor, a stepped signal and a RotoClock to step anything
  else (a shader's time, a light). Use when the user wants rotoscope,
  rotoscoping, animation on twos or on threes, stop motion, choppy or
  limited animation, a hand-drawn or Spider-Verse-like look, a horror
  creature that moves in jerks, a low frame rate for one character, or
  /add-rotoscope. Not the animation itself, the camera, a game-wide frame
  cap, nor what the animation means for the game.
---

# Godot — motion in steps, rotoscoped (RotoKit)

Addon `addons/roto_kit/` in the **game's** project. Reference: `addons/roto_kit/README.md`.

If the addon is missing:

```bash
./install.sh --addon /path/to/godot-project roto_kit
```

Enable the **RotoKit** plugin (the strip of poses and **Preview in steps** in the Rotoscope's inspector; `Rotoscope` is in Create Node without it). Scoped request: `/add-rotoscope`. Composition: [godot-composition-first](../godot-composition-first/SKILL.md); timing and poses: [godot-animation](../godot-animation/SKILL.md) (principle 9, timing).

## Rules

- **Presentation only.** The Rotoscope decides when animations move on, nothing else: no rule reads it. Each client steps its own; on a dedicated server, `enabled = false`.
- **Animate smooth, step with the kit.** The animations keep their smooth keys (Blender, the editor); never bake the steps into the keys (Nearest interpolation, keys on twos): the beat is one setting, the clips stay reusable and blends, root motion and modifiers step too.
- **One Rotoscope per beat.** Next to the character's AnimationPlayer or AnimationTree (it finds every mixer and every skeleton with a modifier under its parent). Several characters that pose together share one Rotoscope above them; each character with its own beat has its own.
- **A beat, not numbers in code.** Start from `presets/` (`on_ones`, `on_twos`, `on_threes`, `hand_drawn`, `stop_motion`); a beat of the game's own is a `.tres` of the game. One owner per number: the beat. Shared by many: make it unique before changing one.
- **What code or physics moves goes in `held`.** A mesh under a CharacterBody3D, a sprite on a projectile: they catch up with their parent only on the steps. Code that moves their parent in `_process` runs before the Rotoscope (a lower `process_priority`).
- **Smooth for a while: `beat = null`.** A step every frame, for a cutscene or a slow-motion moment. Not `enabled = false` and back: Godot starts an AnimationTree over when its callback mode changes.
- **Root motion.** `root_motion_body` for a body that just follows it; through collisions, `root_motion_mover` gets the turn and the motion and moves the body the game's way. The defaults fit rigs from a 3D app and rigs made in Godot (the rotation the root lies at, its skeleton's axes), with the model under the body; `root_motion_rest = NONE` and `root_motion_axes = BODY` only for a root keyed as Godot's docs expect. `root_motion_local = true` on the mixer for a blend of clips or a looping clip that turns.
- **The rest in the same steps.** `stepped(moved_s)` for a material's time, a light, particles; `RotoClock` with no node for anything else.
- **Sounds land on the steps.** Method and audio tracks fire up to a hold late; one that must land on the frame goes on a mixer the Rotoscope does not step.
- **Leave the camera smooth.** A camera in steps reads as a low frame rate, not as animation.
- **No kit depends on another.** The game connects `stepped` or changes `beat` from its own code.

## Tree

```
Doll (CharacterBody3D, doll.gd)              # moves in _physics_process; changes %Rotoscope.beat when it attacks
├── Model (the .glb)
│   └── Skeleton3D
│       └── LookAt (LookAtModifier3D)        # turns to the player, in steps too
├── AnimationPlayer                           # Crawl, Laugh: smooth keys
└── Rotoscope                                 # beat = presets/hand_drawn.tres; held = [Model]
```

Start from `addons/roto_kit/examples/minimal/minimal.tscn` (a puppet and a ball in steps, a windmill smooth).

## What goes where

| Kit | Game |
|---|---|
| When the steps fall (`RotoBeat`, `RotoClock`), advancing the mixers and skeletons, holding visuals, moving a body by root motion | The animations and their keys, which characters step, which beat |
| `stepped(moved_s)`, `step()` | What else moves on the steps (materials, lights, particles), a step forced on a hit |
| Presets | Its own beats (`.tres`) |

## Done when

- Each `Rotoscope` shows no warnings and its inspector names what it steps; **Preview in steps** shows an AnimationPlayer's animation in steps in the editor (an AnimationTree previews smooth).
- In play the character moves in poses at the chosen beat, keeps its speed (a walk covers the same ground), and the camera and the rest stay smooth.
- Off (`enabled = false`), everything plays smooth again.
- `godot --headless --path rotokit_lab --script res://addons/roto_kit/tests/roto_test_runner.gd` gives `ROTOKIT TESTS PASS` (in the kit's repo).

## Antipatterns

- Animations re-keyed on twos, or Nearest interpolation, to fake the steps.
- `Engine.max_fps` or a low physics rate to make one character choppy.
- A timer that calls `advance()` by hand in the game: the beat, the time and the modes back are the kit's.
- Two Rotoscopes listing the same mixer (the second leaves it and warns).
- The camera or the UI in steps.
