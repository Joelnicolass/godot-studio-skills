class_name LensJolt
extends Node

## A jolt of the lens: the middle of the picture swells and the colours part toward its edges, then
## it settles. `kick` adds to it, as CameraShake's kicks do to the shake, and it fades on its own. It
## drives `distort` on a full-screen material (film.gdshader, whose `bulge` and `fringe` say how far
## a full jolt goes).

## The full-screen rect whose material has `distort`.
@export var screen: CanvasItem
## How much of it fades in a second.
@export_range(0.1, 10.0, 0.05) var fade_per_s := 2.2

## How jolted the lens is now, 0 to 1.
var jolt := 0.0


## A jolt: adds `amount` (0 to 1).
func kick(amount: float) -> void:
	jolt = clampf(jolt + amount, 0.0, 1.0)


func _process(delta: float) -> void:
	if screen == null or jolt <= 0.0:
		return
	jolt = maxf(jolt - fade_per_s * delta, 0.0)
	# Eased out: a hard hit that settles softly.
	(screen.material as ShaderMaterial).set_shader_parameter(&"distort", jolt * jolt * (3.0 - 2.0 * jolt))
