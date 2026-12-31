---
name: godot-juicy
description: >-
  Makes a Godot 4 game juicy: camera shake, hit-stop, impact squash,
  particles, 3D trails, post-process, screen flash, knockback visuals, SFX
  hooks, UI sounds.
  Packed scenes, @export knobs, presentation only. Use when the user wants
  juicy, feel, camera shake, VFX, GPUParticles, hit feedback, post-process,
  or /add-juicy. Not score, not UI visual QA.
---

# Godot — juicy

Presentation that makes a hit, a jump, or UI **feel juicy**. Not gameplay (lives, spawn, score) and not a UI fidelity pass ([godot-visual-qa](../godot-visual-qa/SKILL.md)).

Composition: [godot-composition-first](../godot-composition-first/SKILL.md). Scale/pose motion: [godot-animation](../godot-animation/SKILL.md) (12 principles; Tween **or** `AnimationPlayer` per clip). Shaders: [assets.md](../godot-composition-first/assets.md). Recipes: [catalog.md](catalog.md). Bounded request: command `/add-juicy`.

**A whole moment** (a death, a power, a capture, an ending), or an effect that came out flat, cheap or weightless: first [godot-vfx-direction](../godot-vfx-direction/SKILL.md), which says what is anticipated, what hits and what stays. **A hit that is not felt** (the enemy does not even notice, the weapon goes right through): [godot-impact-direction](../godot-impact-direction/SKILL.md), with 3D code for the body's reaction and the camera. The pieces are here.

**No** extra subagent: `studio-developer` implements (or this chat if 1–3 files) with this skill.

## What it is / is not

| Yes | No |
|-----|----|
| Camera shake, flash, particles, post pass, squash, **visual** hit-stop, SFX whoosh | Mutate HP, spawn, score, net authority |
| One packed scene / child per effect | A `World.gd` that emits particles **and** scores |
| `@export` knobs (trauma, decay, amount, duration) | Magic numbers in the `.gd` |
| Each peer paints juicy locally | Put juicy in `addons/mp_kit` or in the rules snapshot |

On MP: the server decides **whether** a hit happened; the client (and listen host) paint the FX. Same 1P code (`OfflineMultiplayerPeer`). A dedicated server paints nothing.

## Pick a tool (per effect)

No default. Evaluate the clip, same as animation.

| Effect | Typical tool |
|--------|----------------|
| Squash, punch, fade, **visual** knockback | Tween + `@export`, or `AnimationPlayer` if several tracks |
| A soft part that wobbles where it is hit (3D: a hat, a belly, a jelly) | JiggleKit's `push(direction * speed, hit_point)` (`godot-jiggle-kit`) |
| Camera | Child `CameraShake` on `Camera2D`/`Camera3D` (`offset` / `h_offset`, do not fight follow) |
| Impact / dust / sparks | `GPUParticles2D` / `GPUParticles3D` one-shot (CPU if budget is low) |
| A trail behind a sword, a projectile, a wheel (3D) | `TrailFx` ([trail_fx.gd](trail_fx.gd): Godot 4.8's `Trail3D` with two of its faults put right), emitting only while it moves fast: [catalog](catalog.md#3d-trail-godot-48). 2D has none: a `Line2D` you feed points |
| A slash, claws, a trail with a fiery edge or that bends what is behind, a magic circle (2D or 3D) | StrokeKit: skill [godot-stroke-kit](../godot-stroke-kit/SKILL.md), `/add-stroke`. Do not write another shader |
| Fire that burns for a while: a campfire, a torch, an enemy or a title in flames (2D or 3D) | FireKit: skill [godot-fire-kit](../godot-fire-kit/SKILL.md), `/add-fire`. The sparks, the smoke and the sound go here |
| Flash / vignette / hit tint | `ColorRect` + modulate, or a pass |
| Bloom, grain, chromatic, freeze-frame look | Packed pass (`BackBufferCopy` + `ColorRect` + shader). Godot Shaders catalog / Shadertoy port |
| 3D: a shockwave ring where a blast is, glare, speed blur, depth of field, god rays, vignette (also on the web) | PostKit's `PostStack` (`fire(point, strength, kick)`; `godot-post-kit`, `/add-post`) |
| Hit-stop | Short and **local to the visual** (pause `AnimationPlayer` / particles). `Engine.time_scale` only in 1P and restore; dangerous on MP |
| Audio | Sibling `AudioStreamPlayer`, not inside the shader |
| Button and menu sounds | The `Theme`'s own sounds (Godot 4.8+), once for every button: [catalog](catalog.md#ui-sounds-godot-48) |

Combining is fine: shake + particles + squash on the same event, each a node.

## Tree

```
Actor
├── Visual
├── JuicyHit.tscn      # local squash / flash
└── ImpactBurst.tscn   # GPUParticles one-shot

World
├── Camera2D
│   └── CameraShake    # offset
└── PostFxStack        # CanvasLayer; one child = one pass
```

The actor **orchestrates** (`play_hit()` calls children). The child does not read HP.

## Intensity

If the user does not say how much: ask **subtle / medium / a lot**. Default **medium**. Do not stack 8 passes “because juicy”.

## Anti-patterns

- `Engine.time_scale = 0.2` on dedicated or on every peer with no policy.
- Moving the camera `global_position` for shake (breaks follow).
- A shader from another title (CRT, wrap) copied from memory.
- FX that spawns gameplay or adds score.
- An autoload `JuicyManager` for *this* actor’s hit.
- A flash or a tint that tweens the sky or the `Environment`: a tween writes every frame, and every sky change recomputes its light. Use a `ColorRect` or a pass.
- An effect that holds the input (a long hit-stop, a cutscene) with no cap: it always gives it back, with a time cap and a `release_now()`.
- Notices and animations that step on each other: a [presentation queue](../godot-composition-first/patterns.md#presentation-queue).

Playtest: juicy is **played** (skill `godot-playtest`, [godot-studio-playtest](https://github.com/Joelnicolass/godot-studio-playtest) module), not unit-tested.
