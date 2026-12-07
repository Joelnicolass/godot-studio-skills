extends Node3D
## MistKit's roaming example: banks of mist over a field far bigger than the mist's window. The
## MistField3D follows the walker (its `follow`), so only the 48 m around it are simulated and drawn,
## and the mist stays where it is in the world as the window moves. Its banks drift with the wind and
## change shape as they go (`coverage`, `evolve`), and its mask (roaming_mask.res, painted with the
## field selected) keeps the road clear. The scene's fog takes over past the window.
## Keys: WASD or the arrows walk, Shift runs, a click plays a gust, C turns the coverage up and down.

const GUST := preload("res://addons/mist_kit/presets/gust.tres")

## How fast the walker walks and runs, in metres a second.
@export var walk_speed := 3.5
@export var run_speed := 7.0
## How far behind and above the walker the camera stays, in metres.
@export var camera_offset := Vector3(0.0, 4.5, 9.0)

var _heading := 0.0

@onready var _walker: CharacterBody3D = %Walker
@onready var _mist: MistField3D = %MistField3D
@onready var _camera: Camera3D = %Camera3D
@onready var _help: Label = %Help


func _ready() -> void:
	_place_camera(1.0)
	_show_help()


func _physics_process(delta: float) -> void:
	var input := Vector2(
		_axis(KEY_D, KEY_RIGHT) - _axis(KEY_A, KEY_LEFT), _axis(KEY_S, KEY_DOWN) - _axis(KEY_W, KEY_UP)
	)
	var speed := run_speed if Input.is_physical_key_pressed(KEY_SHIFT) else walk_speed
	var flat := Vector3(input.x, 0.0, input.y).limit_length(1.0) * speed
	_walker.velocity.x = flat.x
	_walker.velocity.z = flat.z
	_walker.velocity.y = 0.0 if _walker.is_on_floor() else _walker.velocity.y - 9.8 * delta
	_walker.move_and_slide()
	if flat.length() > 0.1:
		_heading = lerp_angle(_heading, atan2(-flat.x, -flat.z), minf(delta * 8.0, 1.0))
		_walker.rotation.y = _heading
	_place_camera(minf(delta * 4.0, 1.0))


func _unhandled_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		var from := _camera.project_ray_origin(click.position)
		var hit := get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(from, from + _camera.project_ray_normal(click.position) * 200.0)
		)
		if not hit.is_empty():
			_mist.play(GUST, hit["position"])
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode == KEY_C:
		_mist.coverage = 1.0 if _mist.coverage < 0.95 else 0.6
		_show_help()


func _place_camera(weight: float) -> void:
	var target := _walker.global_position + camera_offset
	_camera.global_position = _camera.global_position.lerp(target, weight)
	_camera.look_at(_walker.global_position + Vector3(0.0, 0.8, 0.0))


func _show_help() -> void:
	_help.text = "WASD / arrows: walk    Shift: run    Click: a gust    C: coverage %d %%" % roundi(_mist.coverage * 100.0)


static func _axis(a: Key, b: Key) -> float:
	return 1.0 if Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b) else 0.0
