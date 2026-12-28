---
name: godot-platformer-2d
description: >-
  2D platformer jumps that feel right: coyote time, jump buffer, corners, Celeste style. PlatKit
  addon: lower gravity at the apex, corner correction and lift memory. Use for a platformer player,
  jumps missed by a hair, coyote, jump buffer or /add-platformer-2d. Not dash or stamina. Not 3D.
---

# Godot — 2D platformer (forgiveness)

2D movement feel that **widens** timing and position windows in the player’s favor. Not a level, not score, not Celeste.

Addon `addons/plat_kit/` (`PlatMotor` child of `CharacterBody2D`). Reference: [Celeste & Forgiveness](https://maddymakesgames.com/articles/celeste_and_forgiveness/index.html) (Maddy Thorson).

If the addon is missing:

```bash
bash <repo>/install.sh --addon-only /path/to/godot-project plat_kit  # <repo>: the clone of the kits (skill godot-kits, §5)
```

Enable **PlatKit**. Bounded request: `/add-platformer-2d`. States: [godot-fsm](../godot-fsm/SKILL.md). Land/jump juicy: `/add-juicy`. Squash motion: [godot-animation](../godot-animation/SKILL.md).

Reference example: `addons/plat_kit/examples/minimal_2d/` (F6), no code: a `CharacterBody2D` with its `PlatMotor`, a floor and two ledges. The addon's tests (`res://addons/plat_kit/tests/plat_test_runner.gd`) play the motor on real physics.

**Do not** copy the addon into a top-down, a 3D fighter, or a menu.

## In the addon (defaults)

| Trick | What it does | Knob |
|-------|----------------|------|
| Coyote time | Jump shortly after leaving a ledge | `coyote_time` |
| Jump buffer | Jump pressed in air is consumed on landing | `jump_buffer` |
| Apex gravity | Jump hold → half gravity near the peak | `apex_gravity_mult` |
| Jump corner | Ceiling clip → horizontal wiggle | `jump_corner_pixels` |
| Lift remember | Platform momentum, once (Godot adds it on leaving; the motor, in coyote time) | `lift_remember` |
| Wall jump window | Extra pixels (off) | `wall_jump_enabled`, `wall_extra_pixels` |

`read_input = false` + `axis` / `request_jump()` / `release_jump()` when a state, an AI or the network feeds the motor (without `release_jump()` the jump stays held forever). With `auto_process = false`, whoever drives it calls `tick(delta)`.

## In the game (not the addon)

Celeste also does **title-specific** tricks. Documented in [forgiveness.md](forgiveness.md): dash corner, one-way pop, super wall-jump, stamina refund. Implement them as children or game code if the product asks. Do not put them in `plat_kit`.

## Tree

```
Player (CharacterBody2D)
├── CollisionShape2D
├── Visual
├── PlatMotor
└── States                 # optional, fsm_kit
    ├── Idle
    ├── Air
    └── Wall               # only if wall jump
```

## MP

The motor runs where physics is simulated (server or 1P); the others draw the synced body. The owner's input reaches the server through the game's network (with MpKit, their `MpInput`) and the server feeds `axis` / `request_jump()` / `release_jump()`. The motor's timers (coyote, buffer, lift) are not part of the pose: a reconciliation does not rewind them.

## Anti-patterns

- `is_on_floor()` + jump **without** coyote/buffer on a precision platformer.
- Copying Madeline (dash, stamina, crystals) “because of the article”.
- Motor on the `CharacterBody2D` script **and** another copy in a state.
- Autoload `PlayerController`.
