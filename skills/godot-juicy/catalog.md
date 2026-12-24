# Recetas juicy (Godot 4)

Perillas `@export`. IDs en inglés. El padre llama `play()` / `play_hit()`.

## Camera shake (2D)

Hijo de `Camera2D`. Trauma 0–1, decay por segundo, ruido en `offset`.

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

3D: mismo trauma sobre `h_offset` / `v_offset` de `Camera3D`, o un `Node3D` pivot padre de la cámara.

## Hit squash

Ver [godot-animation](../godot-animation/SKILL.md). Tween si es un punch de escala; `AnimationPlayer` si el hit mueve varios sprites.

## Partículas one-shot

`GPUParticles2D`: `one_shot = true`, `explosiveness` alta, `emitting = false` en editor. Al hit: `restart()`. Preset de cantidad / lifetime `@export`. No dejes `emitting` infinito en un impacto.

## Estela 3D (Godot 4.8+)

Un `Trail3D` hijo de lo que se mueve (la punta de la hoja, la bala). Se dibuja en todos los renderers, también en el de la web (Compatibility). `emitting` apagado en la escena.

- **Espadazo:** prendé y apagá `emitting` con claves en el `AnimationPlayer` del ataque, o desde el contenedor. Al apagarlo, la estela se consume en `lifetime`; al prenderlo, empieza limpia.
- **Perillas, todas en el inspector:** `lifetime` (0,15 a 0,3 s para un espadazo), `width`, `width_curve` y `color_gradient` (0 es la cabeza, 1 la cola: terminá los dos en 0 para que se afine y se desvanezca), `material_mode` en Add para energía o fuego.
- **En Billboard (el valor por defecto), el eje Y del nodo no puede apuntar hacia donde se mueve.** El ancho se toma cruzado a Y: a lo largo de Y, la estela sale sin ancho y no se ve nada. Una hoja con Y a lo largo está bien; algo que vuela en la dirección de su propio Y necesita el `Trail3D` girado 90°.
- **Huellas de ruedas:** `mesh_alignment` en Local (una cinta plana que mira hacia el Y del nodo, ancha como su X) con `limit_mode` en Max Length.
- **Teletransporte o una bala reciclada:** `clear()` apenas la movés, o la estela se estira desde el lugar viejo hasta el nuevo.
- **El color en la web:** en Compatibility, Godot 4.8 dibuja `color` demasiado oscuro y saturado (un naranja sale rojo; el blanco sale bien). Convertilo una vez, como abajo. Dejá `color_gradient` en blanco, solo para el desvanecido: sus colores tienen el mismo problema.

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

## Sonidos de UI (Godot 4.8+)

En el `Theme` del proyecto, tipo `BaseButton`: `hover_sound`, `focus_sound`, `pressed_sound` y `pressed_disabled_sound`. Una sola entrada cubre `Button`, `CheckBox` y los demás, sin script ni un `AudioStreamPlayer` por botón. El tema por defecto no trae ninguno: no suena nada hasta que los pongas.

- **Bus:** *Project Settings › Audio › Buses › Gui Theme Bus* (`audio/buses/gui_theme_bus`), así el volumen de la UI tiene su propio control. Si ese bus no existe, suenan en `Master`.
- `focus_sound` es para el teclado y el gamepad: `grab_focus()` desde el código no suena, así que abrir un menú es silencioso.
- `pressed_sound` suena cuando el botón se dispara (al soltar, salvo que cambies `action_mode`). Emitir `pressed` desde el código no suena.
- **Un sonido propio** (un panel que se abre): `play_theme_sound(get_theme_sound(&"open_sound", &"MyPanel"))`, con ese ítem en el mismo `Theme`. No es para los sonidos del juego: esos siguen en `AudioStreamPlayer`.

Antes de la 4.8: un `AudioStreamPlayer` en el menú, conectado a las señales de sus botones.

## Flash de pantalla

`CanvasLayer` + `ColorRect` full rect, `mouse_filter = IGNORE`, modulate.a 0. Tween a un `@export flash_alpha` y de vuelta a 0.

## Pass de post

[patterns.md](../godot-composition-first/patterns.md) § PostFx stack. Un efecto = una packed scene. Buscá en [Godot Shaders](https://godotshaders.com/shader/?orderby=date&order=DESC) antes de escribir un `.gdshader`. Gameplay tweenea `shader_parameter` del pass, no copia el shader.

## Hit-stop visual

```gdscript
@export var freeze_duration: float = 0.05

func play_freeze(anim: AnimationPlayer) -> void:
	anim.pause()
	await get_tree().create_timer(freeze_duration).timeout
	anim.play()
```

`Engine.time_scale` solo si es 1P y restaurás en el mismo método. No lo uses como default en MP.

## Cómo llamarlo

El sistema de daño emite `damaged` / el input llama `apply_attack`. Un hijo juicy escucha o el contenedor llama `juicy_hit.play()`. Lo jugoso **no** decide si el golpe es válido.
