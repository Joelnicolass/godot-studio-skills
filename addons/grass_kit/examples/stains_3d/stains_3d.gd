extends Node3D

## GrassKit's stains: click the grass and it stains there, drag and it splashes the way you dragged.
## Shift + click: a pool that spreads. 1 to 5: paint, oil, snow, mud, blood. Space: clean. The stains are one
## GrassStainMap3D (its area is where they can fall) and a GrassStain per substance; the floor's shader
## has one line more than the minimal example's.

## The substances, by the number keys.
@export var kinds: Array[GrassStain] = []
## How big a click stains.
@export_range(0.1, 5.0, 0.05, "suffix:m") var radius_m := 0.8
## How much longer a splash gets per metre dragged.
@export_range(0.0, 3.0, 0.05) var stretch_per_m := 0.7
## Seconds a pool takes to spread.
@export_range(0.0, 20.0, 0.1, "suffix:s") var pool_grow_s := 4.0

var _kind := 0
var _pressed_at := Vector3.ZERO

@onready var field: GrassField3D = %GrassField3D
@onready var stains: GrassStainMap3D = %Stains


func _ready() -> void:
	# A collider is in the physics space one frame after it enters the tree.
	await get_tree().physics_frame
	field.bake_ground()


func _unhandled_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		var at := _on_the_floor(click.position)
		if click.pressed:
			_pressed_at = at
		elif click.shift_pressed:
			stains.pool(kinds[_kind], _pressed_at, radius_m, pool_grow_s)
		else:
			stains.stain(kinds[_kind], _pressed_at, radius_m, 1.0, (at - _pressed_at) * stretch_per_m)
		return
	if event.is_action_pressed(&"ui_accept"):
		stains.clear()
		return
	var key := event as InputEventKey
	if key != null and key.pressed:
		var index := key.physical_keycode - KEY_1
		if index >= 0 and index < kinds.size():
			_kind = index


## Where the mouse points on the floor (y = 0).
func _on_the_floor(mouse: Vector2) -> Vector3:
	var camera := get_viewport().get_camera_3d()
	var hit: Variant = Plane.PLANE_XZ.intersects_ray(camera.project_ray_origin(mouse), camera.project_ray_normal(mouse))
	return hit if hit != null else _pressed_at
