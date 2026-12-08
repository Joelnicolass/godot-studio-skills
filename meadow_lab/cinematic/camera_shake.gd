class_name CameraShake
extends Node

## Shakes a camera by «trauma», 0 to 1: each `kick` adds to it and it fades on its own (`fade_per_s`),
## and the shake grows with its square, so a small kick hardly shows and a big one jolts. `hold` keeps
## a least trauma, a tremor that does not fade. The camera turns a little (yaw, pitch, roll) and slides
## in its own plane (Camera3D.h_offset, v_offset) along smooth noise, not a random jitter.
## The turn is laid on top of the camera's own aim each frame, so the camera must aim itself every
## frame (OrbitCamera does) and this must run after it: give this node a higher process_priority.

## Each kick, as it lands (0 to 1): for what goes with a jolt (a flash, the lens).
signal kicked(amount: float)

@export var camera: Camera3D
## The most the camera turns at full trauma (°).
@export_range(0.0, 20.0, 0.1, "suffix:°") var max_yaw_deg := 2.5
@export_range(0.0, 20.0, 0.1, "suffix:°") var max_pitch_deg := 2.5
@export_range(0.0, 30.0, 0.1, "suffix:°") var max_roll_deg := 6.0
## The most it slides in its own plane at full trauma (m).
@export_range(0.0, 1.0, 0.005, "suffix:m") var max_slide_m := 0.03
## How much trauma fades in a second.
@export_range(0.1, 10.0, 0.05) var fade_per_s := 1.2
## How fast the shake moves (noise per second).
@export_range(0.5, 60.0, 0.5, "suffix:Hz") var frequency_hz := 14.0
## The least trauma, kept until it is set lower: a tremor.
@export_range(0.0, 1.0, 0.01) var hold := 0.0

var trauma := 0.0
var _noise := FastNoiseLite.new()
var _time := 0.0


func _ready() -> void:
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_noise.frequency = 1.0


## A jolt: adds `amount` of trauma (0 to 1).
func kick(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)
	kicked.emit(amount)


func _process(delta: float) -> void:
	if camera == null:
		return
	_time += delta * frequency_hz
	trauma = maxf(trauma - fade_per_s * delta, 0.0)
	var shake := pow(maxf(trauma, hold), 2.0)
	if shake <= 0.0:
		camera.h_offset = 0.0
		camera.v_offset = 0.0
		return
	camera.rotate_object_local(Vector3.UP, deg_to_rad(max_yaw_deg * shake * _wave(0)))
	camera.rotate_object_local(Vector3.RIGHT, deg_to_rad(max_pitch_deg * shake * _wave(1)))
	camera.rotate_object_local(Vector3.BACK, deg_to_rad(max_roll_deg * shake * _wave(2)))
	camera.h_offset = max_slide_m * shake * _wave(3)
	camera.v_offset = max_slide_m * shake * _wave(4)


# Smooth noise, about -1 to 1, one strand per `strand`.
func _wave(strand: int) -> float:
	return clampf(_noise.get_noise_2d(_time, strand * 37.0) * 1.5, -1.0, 1.0)
