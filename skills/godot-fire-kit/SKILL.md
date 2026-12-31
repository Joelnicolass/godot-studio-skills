---
name: godot-fire-kit
description: >-
  Fire in 2D and 3D: a campfire, a torch, an enemy in flames, a burning ring or title; web
  included. FireKit addon: a Flames3D or Flames2D is a small fluid whose flames rise, twist and
  stay behind as it moves; it burns a line, a ring that fills up as a charge, a drawing (letters,
  runes, a logo) or the meshes it hangs from, from the feet up. Six styles (natural, crimson, blue,
  green, black, cartoon) and a preview in the editor. Use to set something on fire, burn an enemy,
  a fuse, a candle, a blaze, a portal or a circle of fire, a charge bar that burns or /add-fire. Not
  the burn damage, nor smoke, sparks or explosions (godot-juicy). A whip or a slash of fire:
  StrokeKit. The air that shimmers over a fire: FilterKit.
---

# Godot — fire (FireKit)

Addon `addons/fire_kit/` in the **game** project. Reference: `addons/fire_kit/README.md`.

If the addon is not there:

```bash
bash <repo>/install.sh --addon-only /path/to/godot-project fire_kit  # <repo>: the clone of the kits (skill godot-kits, §5)
```

There is no plugin to enable. A bounded request: `/add-fire`. Composition: [godot-composition-first](../godot-composition-first/SKILL.md).

## Rules

- **Write neither a shader nor a particle system for the flames.** Choose a `shape` and a `FlameStyle`. A new look is a style copied from `addons/fire_kit/styles/` into the game's folders; never edit the kit's own in place.
- **Size first:** `flame_height`. Everything else grows with it. A big fire asks for less `speed`.
- **`burning` lights it and puts it out; do not hide it.** With `burning = false` the flames die down on their own and then it costs nothing. `visible = false` cuts it at once.
- **`lit` is a charge, not a brightness.** It says how far the fire has gone. For more or less fire, `strength`.
- **A body on fire:** the `Flames3D` hangs from the body with `shape` on `Bodies`. The damage per second, when it catches and when it goes out belong to the game. Lower `covers` if the character stops being readable.
- **The light sells the fire.** An `OmniLight3D` in `light`, with a shadow if it is a campfire. On a phone, without it.
- **What a real campfire still needs:** sparks (`GPUParticles3D`, with no shadow), sound, and the air that shimmers above (FilterKit's `ScreenWarp3D`). The game adds them; the example has the sparks.
- **There is one wind.** If the game has GrassKit or MistKit, give `wind` the same wind.
- **On the web or on a phone:** `resolution` at 128 or 192, and few bodies on fire at once. The first fire compiles its shader: with WarmupKit, warm it up.
- **Burning someone is a moment, not just flames:** what is anticipated, what hits and what stays, in [godot-vfx-direction](../godot-vfx-direction/SKILL.md).
- **In multiplayer** each machine draws its own: sync that it is lit, not the flames.

## Which one

| Request | What |
|---|---|
| A campfire, a torch, a candle, a fuse | `Line`, with `faces` on `Upright` |
| A ring or a portal of fire, a charge that fills | `Ring`; on the interface, `Flames2D` |
| A title, a logo, runes, a sign | `Image` |
| An enemy, a barrel or a sword in flames | `Bodies` |
| A slash or a whip of fire | StrokeKit (`fire_whip`) |
| An explosion, a fireball, smoke | Particles (`godot-juicy`) |
| Hot air with no flames | `ScreenWarp3D` (FilterKit) |

## Tree

```
Campfire (Node3D)
├── Logs (MeshInstance3D …)
├── Flames3D                 # shape: Line; light → Light
├── Light (OmniLight3D)
└── Sparks (GPUParticles3D)
```

```
Enemy (CharacterBody3D)
├── Visual/Skeleton3D/…      # its meshes
└── OnFire (Flames3D)        # shape: Bodies, burning: false, lit: 0
```

```gdscript
func catch_fire() -> void:
	_on_fire.lit = 0.0
	_on_fire.burning = true
	create_tween().tween_property(_on_fire, "lit", 1.0, 2.0)
```

Start from `addons/fire_kit/examples/minimal/minimal.tscn` (campfire, ring, dummy) or `examples/minimal_2d/minimal_2d.tscn`.

## Done when

- No fire shows warnings, and the editor shows it burning when the scene opens.
- It looks right from the game's camera, near and far, and moving.
- Put out, nothing is left: not a flame, nor its light.
