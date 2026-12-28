---
description: "Adds a state machine to a character or an enemy (Idle, Move, Hurt), by composition (FsmKit)."
---

Add a composition **state machine** to the **game’s Godot project**: `FsmState` children under an `FsmMachine`.

This is **not** a rules feature (`/implement-feature`) unless the new state **is** the scope. **Not** the platformer motor (`/add-platformer-2d`). **Does not** invent HP or score.

Load: `godot-fsm`, `godot-composition-first`. If the actor already moves as a 2D platformer: `godot-platformer-2d` (the motor is **another** child; states call it).

If `addons/fsm_kit/` is missing:

```bash
bash <repo>/install.sh --addon-only /ABS/GODOT_ROOT fsm_kit  # <repo>: the clone of the kits (skill godot-kits, §5)
```

Enable **FsmKit**. If `godot-studio-workflow` is loaded: orchestrator → tree (this chat if 1–3 files; else `studio-tech-lead`) → OK → `studio-developer`. No extra subagent.

## 1. Scope

If missing, ask in one batch:

1. Which actor / scene.
2. Which states (Idle, Move, Hurt, …). Few. Not a diagram of the whole title.
3. Is there already a `match` / enum? Replace it, do not duplicate.

## 2. Plan

```
Actor
└── States          # FsmMachine, actor = Actor
    ├── Idle
    ├── Move
    └── …
```

Each state = a small script extending `FsmState`. Its knobs in its own `@export` (`Move`'s `speed`), or on the `PlatMotor` inspector if there is a motor; not magic numbers in `enter()`.

## 3. Implement

Follow `godot-fsm`. Reference pattern: `addons/fsm_kit/examples/minimal_2d/` (one number per state in its `@export`, the hit as the payload). `transition(&"Hurt")` by node name. The state does not spawn or score.

## 4. Done when

- F6: at least two states are entered and left (one action).
- Removing the `States` child turns the behavior off.
- No parallel `enum` left on the actor.
