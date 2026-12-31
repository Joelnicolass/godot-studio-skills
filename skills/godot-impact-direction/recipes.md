# Recipes

The numbers are to start with, for something the size of a person seen from 1 to 4 metres: they go in `@export` and are tuned by playing. All the code is 3D and runs in real seconds.

The three nodes take the same:

- **`way`: where the blow goes, in the world.** From whoever hits to whoever takes it, plus the side the arm swings to: `(target - attacker).normalized() + camera.global_basis.x * side`. The length does not matter. With that each one sorts itself out, from the front, the side or behind.
- **`strength`, from 0 to 1.** 0 is the one thrown all the time; a series of strong hits goes from 0.5 to 1.

1. [Whoever takes it](#1-whoever-takes-it) · 2. [The camera](#2-the-camera) · 3. [Time](#3-time) · 4. [The hands](#4-the-hands) · 5. [The light](#5-the-light) · 6. [The edges of the screen](#6-the-edges-of-the-screen) · 7. [All together](#7-all-together) · 8. [In third person, or with two on the screen](#8-in-third-person-or-with-two-on-the-screen)

**What each hit has:**

| | Body | Camera | Time | Hands | Light and edges |
|---|---|---|---|---|---|
| A strong one, with a weapon or a fist | Yes | Yes. With no light to help it can do more: up to 15° in the second number of `leans` | Yes | In first person | No |
| Burning with light, a power | Yes | Yes | Yes | In first person | Yes |
| One that is thrown all the time | `strength` 0: about 15 cm, and back before the next | `strength` 0: barely | No | A nudge | No: a few sparks or dust from [godot-juicy](../godot-juicy/SKILL.md) |

## 1. Whoever takes it

[hit_recoil.gd](code/hit_recoil.gd): a `SkeletonModifier3D`, child of the `Skeleton3D`. It goes on top of any pose, so it works in the middle of an attack or a jump.

A strong one (`strength` 1), counting from the contact:

| Stretch | Until | What it does |
|---|---|---|
| Stuck | 0.045 s | It barely moves: the weapon is still inside |
| Leaves | 0.13 s | Folded over the wound; the chest, about 45 cm backwards |
| **Stays** | 0.42 s | Folded. This is what makes it read |
| Pulls itself together | 1.5 s | Slowly, without going past. At one second it is still about 7 cm away |

With `strength` 0 it moves the chest about 15 cm and by 0.3 s it is back: that way the next hit is seen too.

- The head and the arms arrive later and go past only once, like a whip.
- **The bones** are named differently in each model: `chest`, `heads` and `arms` are in the inspector. One that does not exist is skipped with no warning: if it does not fold, look at the names first.
- **Facing the camera it does not turn on its own axis.** Seen from the side, turning 90° is a hit; in first person, a spinning top. That is why `turns` starts at 0: raise it only with the camera to the side.
- **If it was already bent, the hit straightens it.** Bending it further turns it upside down (`already_bent`).
- **From behind** it goes forward and arches instead of folding, half as much (`arches`).
- **It is only what is seen.** It comes back to its place, and the collider does not move. If the hit really pushes, that is the game's, and `moves_m` goes down by as much.
- **Between one hit and the next it does not recover completely:** a small tremble that grows with the damage says how much is left. That belongs to the enemy's animation, not to this piece.

**It is ruined** with a hit animation that replaces the one that was playing: it cuts the attack and the jump shows. Or with a spring: it bounces.

## 2. The camera

[hit_camera.gd](code/hit_camera.gd): a node that is a child of the `Camera3D`. In a series of strong hits, from the first to the last:

| What | How much | When |
|---|---|---|
| The lens closes | 8 to 14° | **On that frame**, and comes back in about 0.3 s |
| It moves | 3.5 to 6 cm, to the side of the hit and slightly down | Gets there in 0.06 s, waits 0.09 and comes back in half a second |
| It leans | 3.5 to 5.5° to that side | The same |
| It vibrates | 2 to 3.5 cm | Gone in 0.2 s. It is the seasoning |

- **It is added before drawing and taken away after.** Whatever moves the camera (running, aiming, the mouse, a shoulder in third person) never sees it, and neither does the aim: a shot in the middle of the hit lands where it was pointing.
- **A straight blow does not lean it**, it only sinks it. For it to lean, `way` has to carry the side of the arm.
- **With another piece that does the same:** if there is already a `CameraShake`, turn one of them down. Two shakes at once are noise.
- `amount` is the knob for the options menu: some people get sick.

**It is ruined** by writing the lens without taking away what was added before: if the game sets the `fov` on every frame, the effect comes to nothing, or goes backwards.

## 3. Time

Everything almost stopped for 0.1 s on a strong one, once per hit. How it is given back without leaving the game slowed down is in [Camera and time](../godot-vfx-direction/recipes.md#8-camera-and-time). `Engine.time_scale` slows everyone down: it works if a single person plays, or if the ones fighting are the only ones on the screen. Otherwise, slow only the two that collide: `speed_scale` at 0 on their `AnimationPlayer`, or `active` at `false` on their `AnimationTree`. Not with `process_mode`: it freezes `HitRecoil` too.

The hit runs in **real seconds** while the game is slowed down. There are two traps there:

- **With the slowed `delta`** the lens moves a tenth of a degree, and it looks as if there were no effect. It is divided by `Engine.time_scale`.
- **On the frame that slows it down, `delta` still comes with the old speed.** Divided by 0.02 it is almost a second: the whole effect is spent on that frame, which is the one of the hit. It is divided by the higher of the two speeds, the one now and the one on the frame before: that is `_real()`, in the three files. In code of your own, copy it.

The particles, with `speed_scale = 1.0 / Engine.time_scale` while it lasts. A `Tween`, with `set_ignore_time_scale()`.

**Two hits in a row:** count the freezes and let go only on the last one, as in [All together](#7-all-together). Otherwise the first one's clock cuts the second one's.

**It is ruined** by freezing on every small hit: the game seems to hitch.

## 4. The hands

In first person they are half of the weight. Whatever is in the hands **hits it**: it goes forward about 15 cm in two frames, sticks for 0.13 s and comes back with the camera.

- **From below.** If it goes up towards the enemy it covers them right on the hit: lower it about 8 cm while it goes forward.
- **Without taking control away from anyone.** If the player is using those hands, let the aim depend on the mouse's movement and not on where the object ended up on the screen.

In third person it is the weapon or the fist: [recipe 8](#8-in-third-person-or-with-two-on-the-screen).

**It is ruined** if the hands go on with their animation as if they had touched nothing.

## 5. The light

For what burns. [hit_burst.gd](code/hit_burst.gd), with [hit_burst_front.gdshader](code/hit_burst_front.gdshader) and [hit_burst_behind.gdshader](code/hit_burst_behind.gdshader) in the same folder:

| From the contact | What is seen | Where |
|---|---|---|
| 0 | A white ball with spikes, never round | On the wound, 0.24 m in front |
| 0.03 to 0.13 s | A star of strands, a column going up and two pools at the sides | **Behind the middle of the body**, 0.4 m |
| up to 0.4 s | The strands of the column are left | Behind |
| 0.1 to 0.75 s | A grinder's jet that goes somewhere else every 0.09 s, and cools down | On the wound |

- **The colours split only at the edges:** the same drawing three times, barely shifted, one per channel. The middle stays white.
- **The rest goes down:** `glare` says how much, from 0 to 1. On what glows on the enemy, `energy = 1.0 - 0.85 * burst.glare`.
- **The same size on the screen, not in metres.** Up close, a 2 m star is the whole screen. `HitBurst` shrinks and grows with the distance (`full_at_m`, `sizes`).
- **With glow on, half the energy it seems to need** (`energy`, in the shaders). With more, the strands melt into a ball and the screen goes white.
- **Against something bright** the burst is not seen: [Against something bright](../godot-vfx-direction/recipes.md#9-against-something-bright).

**It is ruined** by putting it on the wound: it is a white stain, and taking the other flashes away does not fix it.

## 6. The edges of the screen

[struck_screen.gdshader](code/struck_screen.gdshader), on a `ColorRect` that fills the screen, in a `CanvasLayer` **below the interface**. The edges are dragged outwards and split into colours, what does not glow goes dark, and the point of the hit stays sharp. `much` comes in at 1 and goes down in half a second; at 0, hide the `ColorRect` and it costs nothing.

If the game already uses PostKit, the split colours and the lens pulse come from its `fire()`: choose one, not both.

**It is ruined** if it covers the health bar, or if it stays on between hits: then it is a filter, not a hit.

## 7. All together

The game emits the hit, from physics or an ordinary `_process`; a presentation node listens and passes it on. An example, for a single person:

```gdscript
@export var recoil: HitRecoil
@export var burst: HitBurst
@export var hit_camera: HitCamera
@export var struck: ColorRect
## Where it was hit and the middle of the body: two BoneAttachment3D on the enemy.
@export var wound: Node3D
@export var chest: Node3D
@export_range(0.0, 1.0, 0.01, "suffix:s") var freeze_s := 0.1

var _fading: Tween
var _freezes := 0


## `way`: where the blow goes, in the world. `strength`: from 0 to 1.
func _on_hit(way: Vector3, strength: float) -> void:
	recoil.hit(way, strength)
	hit_camera.hit(way, strength)
	burst.strike(wound, chest, way, strength)
	_strike_screen()
	_freezes += 1
	Engine.time_scale = 0.02
	await get_tree().create_timer(freeze_s, true, false, true).timeout
	_freezes -= 1
	if _freezes == 0:
		Engine.time_scale = 1.0


func _strike_screen() -> void:
	var at := get_viewport().get_camera_3d().unproject_position(wound.global_position)
	var look := struck.material as ShaderMaterial
	look.set_shader_parameter(&"at", at / get_viewport().get_visible_rect().size)
	look.set_shader_parameter(&"much", 1.0)
	struck.show()
	if _fading:
		_fading.kill()
	_fading = create_tween().set_ignore_time_scale()
	_fading.tween_property(look, "shader_parameter/much", 0.0, 0.5)
	_fading.tween_callback(struck.hide)


func _exit_tree() -> void:
	Engine.time_scale = 1.0
```

**It is ruined** if the damage waits for it to end: the game already applied it when it emitted the hit.

## 8. In third person, or with two on the screen

The numbers come from measuring a dummy. Nobody has played it yet: they are somewhere to start.

- **The feet are seen.** With the starting numbers they go about 70 cm with the body, and they skate. Let the game do the knockback, really pushing and with a step, and let `HitRecoil` only fold: `folds` at 0 and `moves_m` at a third. The feet move about 15 cm.
- **Let them stay locked.** Both bodies are seen: `sticks_s` the same as the freeze (0.1 s). The fist and the chest stay together, and only then does it leave. With 0.045 the body goes away while the fist is still in mid-air.
- **One camera for both:** only on strong hits, and with half the lens. Closing it by 14° makes the picture 30% bigger, also for the one who did nothing.
- **Split screen:** each camera with its `HitCamera`. The one of whoever takes it, in full; the one of whoever hits, with less `strength`.
- **If whoever takes it is someone who plays**, the body folds and their buttons go on working. How long they cannot move is a rule of the game, not of this.
- **The second hit of a series:** if the game pushes, the rival ended up farther away. Let whoever hits step forward, or they hit the air.

**It is ruined** if the game's push and `HitRecoil`'s add up: the body goes twice as far and comes back halfway.
