class_name CrawlJolts
extends Node

## The camera moves in the doll's steps while it crawls: on each of the Rotoscope's steps it takes a
## small turn and slide at random and holds it to the next step, as the doll holds its poses, and the
## lens bends a little more or less. Every so many steps a stumble turns it further and bends the
## lens hard for that step. Standing still, it holds steady. It turns the camera after the camera
## aims itself: give it a higher process_priority than the camera.

@export var player: DollPlayer
@export var rotoscope: Rotoscope
@export var camera: Camera3D
@export var lens: LensJolt
## The most a step turns it (yaw, pitch, roll, degrees) and slides it in its own plane (m).
@export var turn_deg := Vector3(0.5, 0.5, 1.2)
@export_range(0.0, 0.1, 0.001, "suffix:m") var slide_m := 0.008
## Hurrying, the steps turn it this many times more.
@export_range(1.0, 4.0, 0.05) var hurry_scale := 1.6
## The lens bent on each step, at random between the two (0 to 1).
@export var bend := Vector2(0.1, 0.25)
## A stumble every this many steps, at random between the two; it turns the camera this many times
## more, and bends the lens this much.
@export var stumble_every := Vector2i(8, 20)
@export_range(1.0, 8.0, 0.1) var stumble_scale := 2.5
@export_range(0.0, 1.0, 0.01) var stumble_bend := 0.6

var _rng := RandomNumberGenerator.new()
var _turn := Vector3.ZERO
var _slide := Vector2.ZERO
var _to_stumble := 0


func _ready() -> void:
	_rng.randomize()
	_to_stumble = _rng.randi_range(stumble_every.x, stumble_every.y)
	rotoscope.stepped.connect(_on_stepped)


func _process(_delta: float) -> void:
	if not player.crawling:
		_turn = Vector3.ZERO
		_slide = Vector2.ZERO
		lens.hold = 0.0
	camera.rotate_object_local(Vector3.UP, deg_to_rad(_turn.x))
	camera.rotate_object_local(Vector3.RIGHT, deg_to_rad(_turn.y))
	camera.rotate_object_local(Vector3.BACK, deg_to_rad(_turn.z))
	camera.h_offset = _slide.x
	camera.v_offset = _slide.y


func _on_stepped(_moved_s: float) -> void:
	if not player.crawling:
		return
	var scale := hurry_scale if player.hurrying else 1.0
	var lens_bend := _rng.randf_range(bend.x, bend.y)
	_to_stumble -= 1
	if _to_stumble <= 0:
		_to_stumble = _rng.randi_range(stumble_every.x, stumble_every.y)
		scale *= stumble_scale
		lens_bend = stumble_bend
	_turn = Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0)) * turn_deg * scale
	_slide = Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0)) * slide_m * scale
	lens.hold = lens_bend
