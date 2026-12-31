class_name HitCamera
extends Node
## The camera goes with the hit and comes back slowly, instead of shaking. Copy it into the game, add it as a child of
## the Camera3D, and call `hit()`. It adds to the camera's `h_offset`, `v_offset`, `rotation.z` and `fov` after
## everything else has run, and takes it back as soon as the frame is drawn: whatever moves the camera never sees it,
## and neither does the aim. It runs in real seconds, so it still moves while `Engine.time_scale` is low.

## Each pair goes from the weakest hit, one that is repeated all the time, to the strongest. How far it moves, how much
## it leans, how much the lens closes, and how much it shakes.
@export var moves_m := Vector2(0.015, 0.06)
@export var leans := Vector2(1.5, 5.5)
@export var closes := Vector2(2.0, 14.0)
@export var shakes_m := Vector2(0.004, 0.035)
## For the game's options: 0 leaves the camera still.
@export_range(0.0, 1.0, 0.05) var amount := 1.0
@export_group("When")
## How fast it leaves, how long it stays, and how fast it comes back.
@export_range(1.0, 90.0, 0.5) var goes := 34.0
@export_range(0.0, 1.0, 0.01, "suffix:s") var stays_s := 0.09
@export_range(0.5, 30.0, 0.1) var returns := 4.5
@export_range(0.5, 30.0, 0.1) var lens_returns := 5.0
@export_range(0.5, 30.0, 0.1) var shake_calms := 9.0

# To the right, up, and leaning, in radians.
var _at := Vector3.ZERO
var _to := Vector3.ZERO
var _stays := 0.0
var _shake := 0.0
var _closed := 0.0
# What the camera has of it now: the same three, and the lens.
var _added := Vector4.ZERO
# The game's speed on the last frame.
var _speed := 1.0

@onready var _camera: Camera3D = get_parent()


func _ready() -> void:
	process_priority = 1000
	# Input comes right after drawing. The other two are for frames that aren't drawn.
	RenderingServer.frame_post_draw.connect(_take_back)
	get_tree().process_frame.connect(_take_back)
	get_tree().physics_frame.connect(_take_back)


func _exit_tree() -> void:
	_add(-_added)


## `way` is where the blow goes, in the world. Its length doesn't matter. Straight ahead it only sinks: for it to lean,
## add the side the arm swings to. `strength` goes from 0, one that is repeated all the time, to 1.
func hit(way: Vector3, strength := 1.0) -> void:
	var seen := _camera.global_basis.inverse() * way
	var side := seen.x / maxf(maxf(absf(seen.x), absf(seen.z)), 0.001)
	var off := Vector2(side * 0.8, -0.6) * lerpf(moves_m.x, moves_m.y, strength)
	_to = Vector3(off.x, off.y, -side * deg_to_rad(lerpf(leans.x, leans.y, strength))) * amount
	_stays = stays_s
	_shake = lerpf(shakes_m.x, shakes_m.y, strength) * amount
	_closed = lerpf(closes.x, closes.y, strength) * amount


func _process(delta: float) -> void:
	delta = _real(delta)
	_stays -= delta
	if _stays <= 0.0:
		_to *= exp(-delta * returns)
	_at = _at.lerp(_to, 1.0 - exp(-delta * goes))
	_shake *= exp(-delta * shake_calms)
	# The lens closes all of it in this same frame: a hit doesn't ease in.
	var much := Vector4(_at.x, _at.y, _at.z, -_closed)
	much.x += randf_range(-1.0, 1.0) * _shake
	much.y += randf_range(-1.0, 1.0) * _shake
	_closed *= exp(-delta * lens_returns)
	if much.length() > 0.0001:
		_add(much)


func _take_back() -> void:
	if can_process():
		_add(-_added)


func _add(much: Vector4) -> void:
	if much == Vector4.ZERO:
		return
	_added += much
	_camera.h_offset += much.x
	_camera.v_offset += much.y
	_camera.rotation.z += much.z
	_camera.fov += much.w


# The real seconds of this frame. When the hit itself slows the game down, `delta` still comes with the old speed:
# divided by the new one, the whole effect would be over in that frame. With time stopped `delta` is 0 and can't tell.
func _real(delta: float) -> float:
	var speed := maxf(Engine.time_scale, _speed)
	_speed = Engine.time_scale
	return delta / speed if speed > 0.0 else 1.0 / maxf(Engine.get_frames_per_second(), 30.0)
