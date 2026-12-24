# Juicy recipes (Godot 4)

`@export` knobs. IDs in English. The parent calls `play()` / `play_hit()`.

## Camera shake (2D)

Child of `Camera2D`. Trauma 0–1, decay per second, noise on `offset`.

```gdscript
class_name CameraShake
extends Node

@export var decay: float = 1.6
@export var max_offset: Vector2 = Vector2(12, 10)
@export var max_roll: float = 0.04

var trauma: float = 0.0
var _noise := FastNoiseLite.new()
var _cam: Camera2D


func _ready() -> void:
	_cam = get_parent() as Camera2D
	_noise.seed = randi()
	_noise.frequency = 18.0


func add_trauma(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)


func _process(delta: float) -> void:
	if _cam == null:
		return
	if trauma <= 0.0:
		_cam.offset = Vector2.ZERO
		_cam.rotation = 0.0
		return
	trauma = maxf(trauma - decay * delta, 0.0)
	var t := trauma * trauma
	var n := Time.get_ticks_msec() * 0.001
	_cam.offset = Vector2(
		max_offset.x * t * _noise.get_noise_2d(n, 0.0),
		max_offset.y * t * _noise.get_noise_2d(0.0, n)
	)
	_cam.rotation = max_roll * t * _noise.get_noise_2d(n, n)
```

3D: same trauma on `Camera3D` `h_offset` / `v_offset`, or a `Node3D` pivot parent of the camera.

## Hit squash

See [godot-animation](../godot-animation/SKILL.md). Tween for a scale punch; `AnimationPlayer` if the hit moves several sprites.

## One-shot particles

`GPUParticles2D`: `one_shot = true`, high `explosiveness`, `emitting = false` in the editor. On hit: `restart()`. `@export` amount / lifetime. Do not leave `emitting` infinite on an impact.

## 3D trail (Godot 4.8+)

A `Trail3D` as a child of what moves (the blade's tip, the bullet). It draws in every renderer, the web's (Compatibility) too. `emitting` off in the scene.

- **Swing:** key `emitting` on and off in the attack's `AnimationPlayer`, or set it from the container. Turned off, the trail runs out in `lifetime`; turned on, it starts clean.
- **Knobs, all in the inspector:** `lifetime` (0.15–0.3 s for a swing), `width`, `width_curve` and `color_gradient` (0 is the head, 1 the tail: end both at 0 so it tapers and fades), `material_mode` Add for energy or fire.
- **In Billboard (the default), the node's Y axis must not point along the motion.** The width is taken across Y: along it, the trail comes out with no width and nothing shows. A blade with Y up its length is fine; something that flies along its own Y needs the `Trail3D` turned 90°.
- **Tyre tracks:** `mesh_alignment` Local (a flat strip facing the node's Y, as wide as its X) with `limit_mode` Max Length.
- **Teleport or a pooled bullet:** `clear()` right after moving it, or the trail stretches from the old place to the new one.
- **Colour on the web:** in Compatibility, Godot 4.8 draws `color` too dark and saturated (an orange comes out red; white is right). Convert it once, as below. Keep `color_gradient` white, only for the fade: its colours have the same problem.

```gdscript
@export var trail: Trail3D


func _ready() -> void:
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		trail.color = trail.color.linear_to_srgb()


func launch(from: Transform3D) -> void:
	global_transform = from
	trail.clear()
	trail.emitting = true
```

## UI sounds (Godot 4.8+)

In the project's `Theme`, type `BaseButton`: `hover_sound`, `focus_sound`, `pressed_sound` and `pressed_disabled_sound`. One entry covers `Button`, `CheckBox` and the rest, with no script and no `AudioStreamPlayer` per button. The default theme has none, so nothing sounds until you set them.

- **Bus:** *Project Settings › Audio › Buses › Gui Theme Bus* (`audio/buses/gui_theme_bus`), so UI volume has its own slider. If that bus does not exist, they play on `Master`.
- `focus_sound` is for the keyboard and the gamepad: `grab_focus()` from code makes no sound, so opening a menu is silent.
- `pressed_sound` plays when the button fires (on release, unless you change `action_mode`). Emitting `pressed` from code makes no sound.
- **A sound of your own** (a panel that opens): `play_theme_sound(get_theme_sound(&"open_sound", &"MyPanel"))`, with that item in the same `Theme`. Not for the game's sounds: those stay in `AudioStreamPlayer`.

Before 4.8: one `AudioStreamPlayer` in the menu, connected to its buttons' signals.

## Screen flash

`CanvasLayer` + full-rect `ColorRect`, `mouse_filter = IGNORE`, modulate.a 0. Tween to `@export flash_alpha` and back to 0.

## Post pass

[patterns.md](../godot-composition-first/patterns.md) PostFx stack. One effect = one packed scene. Search [Godot Shaders](https://godotshaders.com/shader/?orderby=date&order=DESC) before writing a `.gdshader`. Gameplay tweens the pass `shader_parameter`; it does not copy the shader.

## Visual hit-stop

```gdscript
@export var freeze_duration: float = 0.05

func play_freeze(anim: AnimationPlayer) -> void:
	anim.pause()
	await get_tree().create_timer(freeze_duration).timeout
	anim.play()
```

`Engine.time_scale` only in 1P, restore in the same method. Not the MP default.

## How to call it

Damage emits `damaged` / input calls `apply_attack`. A juicy child listens, or the container calls `juicy_hit.play()`. Juicy does **not** decide whether the hit is valid.
