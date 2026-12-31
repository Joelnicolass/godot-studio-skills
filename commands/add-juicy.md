---
description: "Add juicy feel (shake, hit-stop, VFX, post) to an event that already exists in the Godot game."
---

Add **juicy** feel to an event that already exists in the **game’s Godot project**: hit, land, jump, death, UI confirm, spawn, etc.

This is **not** a rules feature (`/implement-feature`). **Not** a UI pass vs `VISUAL.md` (`studio-visual`). **Does not** invent new gameplay.

Load: `godot-juicy` (how + `catalog.md` in the skill `godot-juicy`), `godot-animation` (12 principles; Tween or `AnimationPlayer` per clip), `godot-composition-first` (one pass = packed scene). If there is MP: juicy is **local presentation**; the server does not “simulate” shake.

**A whole moment** (a death, a power, a capture, an ending), or an effect that came out flat, cheap or weightless: load `godot-vfx-direction` and show its card with the tree of step 2. Read its `discarded.md` first. **A hit that someone takes** (melee, a parry, "the enemy does not notice"): the same with `godot-impact-direction`, which has the 3D code to copy.

If `godot-studio-workflow` is loaded: orchestrator → juicy piece tree (this chat if 1–3 files; else `studio-tech-lead`) → OK → `studio-developer` → ask playtest. No extra subagent.

## 1. Scope

If missing, ask in one batch:

1. Which **event** (hit, land, UI, idle camera…).
2. Intensity: subtle / medium / a lot (default medium).
3. 2D or 3D. Extra art (VFX sprites): placeholder unless OK + references.

Pick **few** effects that reinforce that verb. Do not stack bloom + grain + CRT + shake + 3 bursts “because juicy”.

## 2. Plan

Tree: one child or packed per effect (`CameraShake`, `JuicyHit`, `ImpactBurst`, a pass in `PostFxStack`). What is Tween, what is `AnimationPlayer`, what is `GPUParticles`, what is a shader (catalog first). Every knob `@export`.

Juicy does not read HP or spawn simulation actors.

## 3. Implement

Follow `godot-juicy`. The container calls `play_*` on the event gameplay **already** validates.

## 4. Done when

- The event feels juicy in F5/F6 (one action).
- Intensity is tuned in the inspector.
- On MP, a guest sees the FX without having simulated the damage.
