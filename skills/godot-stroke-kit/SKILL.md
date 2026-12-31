---
name: godot-stroke-kit
description: >-
  Slashes, claw marks, sword swings, trails and shapes that glow or tear the screen; 2D and 3D, web
  included. StrokeKit addon: a Stroke3D or Stroke2D draws a line (with Godot's own handles, between
  two places, or behind a weapon or a bone) in a StrokeStyle: cuts, fill, ember edge, air that bends
  with its colours apart, the wave of the hit and its beat; eight styles ready and a preview in the
  editor. Use for a slash, claws, a rip in the screen, a crescent, a fire whip, a magic circle, a
  brush stroke, a crack, a gust, a trail with an effect or /add-stroke. It has no particles, sound,
  camera shake or damage (godot-juicy). Hot air or a portal: FilterKit. An explosion's wave alone:
  PostKit.
---

# Godot — strokes with effects (StrokeKit)

Addon `addons/stroke_kit/` in the **game** project. Reference: `addons/stroke_kit/README.md`.

If the addon is missing:

```bash
bash <repo>/install.sh --addon-only /path/to/godot-project stroke_kit  # <repo>: the clone of the kits (skill godot-kits, §5)
```

Enable the **StrokeKit** plugin (only for the shape buttons). Bounded request: `/add-stroke`. Composition: [godot-composition-first](../godot-composition-first/SKILL.md).

## Rules

- **Do not write a shader for a slash.** A new effect is a new `StrokeStyle`: copy the closest one from `addons/stroke_kit/styles/` to the game's folders and move its values. Never edit the kit's own.
- **Choose where the line comes from.** A blow that goes from one place to another: `play_between(from, to)`. A weapon you see: `follows` on its tip and `tracing` turned on by the animation. A fixed shape: the handles. If the hand's real path comes out broken or goes behind the camera, use `play_between()` with two points you choose: it looks better than the exact path.
- **Choose where it is drawn.** `Picture` bends all you see and nothing hides it: a first-person blow, a claw across the screen. `World`, if walls have to hide it: the sword of a third-person character. On the web, `World` does not bend.
- **The beat first.** Before touching colours, set `arrive_time`, `stick_time` and `follow_time` against the animation. A blow arrives, sticks, and only then opens.
- **Enrich without covering.** Thin cuts (low `thickness`), and let the air do the work: `air_drag`, `air_slip`, `air_fringe`. A flat, wide fill across the whole screen covers the scene.
- **Presentation only.** The damage does not wait for the stroke: the game decides the blow and calls `play()`. The `struck` signal is for the sound, the shake and the particles (skill [godot-juicy](../godot-juicy/SKILL.md)); making the body take it, [godot-impact-direction](../godot-impact-direction/SKILL.md); the whole attack, with its warning and what stays, [godot-vfx-direction](../godot-vfx-direction/SKILL.md). In multiplayer, each machine draws its own.
- **One `width` per node, the rest in the style.** The style's lengths are in widths: if it comes out big or small, change `width`, not the values one by one.
- **The same blow many times:** `pattern += 1` before each `play()`.
- **With a beat of its own** (the hand sticks in the piece until the player lets go): `place_between()`, `run.open()`, `run.head` in every frame, `run.strike()` and `run.close()`.
- **On a phone**, prefer styles with no air: they do not read the picture. The first stroke compiles its shader: with WarmupKit, warm it up.

## Which one

| Request | What |
|---|---|
| A plain coloured trail that bends nothing | `TrailFx` of `godot-juicy`: cheaper |
| A slash, claws, a crescent, a brush stroke | StrokeKit |
| Hot air or a portal around something that stays | `ScreenWarp3D` (FilterKit) |
| Only the ring of an explosion | PostKit |
| The blood the slash leaves | SpillKit |
| Something that goes on burning: a body, a ring, a campfire | FireKit |

## Tree

```
Enemy (CharacterBody3D)
├── Visual/…/Hand (BoneAttachment3D)
├── Claw (Stroke3D)                   # style: the game's own claw; play_between() on the hit
└── AnimationPlayer
```

```
Player
├── Arm/Sword/Tip (Marker3D)
├── Slash (Stroke3D)                  # follows = Tip; draws_on World
└── AnimationPlayer                   # "attack": keys on Slash:tracing
```

Start from `addons/stroke_kit/examples/minimal/minimal.tscn` (a drag slashes), `examples/blade/blade.tscn` (a sword) or `examples/minimal_2d/minimal_2d.tscn`.

## Done when

- No stroke shows a warning, and the editor draws it when the scene opens.
- It looks right at normal speed and with the game's hit-stop.
- When it is over nothing is left on the screen, and in the `World` a wall hides it.
