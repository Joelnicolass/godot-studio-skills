extends Node3D
## MistKit's minimal example: a carpet of morning mist around a post, carried by a light wind. The
## walker (the game's own body, a CharacterBody3D) circles the post and hops now and then: its
## MistStirrer3D (the walk effect) opens a furrow that fills back in, heaps the mist at its sides and
## leaves eddies. Two effects of the kit's own are played from here: a gust where you click, a whirl
## around the walker.
## Keys: Space hops, a click plays a gust, E a whirl, W turns the wind around.

const GUST := preload("res://addons/mist_kit/presets/gust.tres")
const WHIRL := preload("res://addons/mist_kit/presets/whirl.tres")

## How fast the walker goes round, in metres a second.
@export var walk_speed := 3.0
## Seconds between its hops.
@export var hop_every := 3.0
## How high it hops, in metres a second upward.
@export var hop_speed := 5.5

var _angle := 0.0
var _until_hop := 0.0

@onready var _walker: CharacterBody3D = %Walker
@onready var _mist: MistField3D = %MistField3D
@onready var _camera: Camera3D = %Camera3D


func _ready() -> void:
	_until_hop = hop_every


func _physics_process(delta: float) -> void:
	var radius := Vector2(_walker.position.x, _walker.position.z).length()
	_angle += walk_speed / maxf(radius, 1.0) * delta
	var around := Vector3(-sin(_angle), 0.0, cos(_angle)) * walk_speed
	var toward := Vector3(cos(_angle), 0.0, sin(_angle)) * 5.0 - Vector3(_walker.position.x, 0.0, _walker.position.z)
	_walker.velocity.x = around.x + toward.x
	_walker.velocity.z = around.z + toward.z
	_walker.velocity.y -= 9.8 * delta
	_until_hop -= delta
	if _walker.is_on_floor() and (_until_hop <= 0.0 or Input.is_physical_key_pressed(KEY_SPACE)):
		_walker.velocity.y = hop_speed
		_until_hop = hop_every
	_walker.move_and_slide()


func _unhandled_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		var from := _camera.project_ray_origin(click.position)
		var hit := get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(from, from + _camera.project_ray_normal(click.position) * 100.0)
		)
		if not hit.is_empty():
			_mist.play(GUST, hit["position"])
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.physical_keycode == KEY_E:
		_mist.play(WHIRL, _walker.global_position - Vector3(0.0, 0.85, 0.0))
	elif key.physical_keycode == KEY_W:
		_mist.wind = -_mist.wind
