class_name HourDread
extends Node

## A horror beat on the clock: the hour strikes, the camera lunges closer and the picture jolts; again
## and again, each strike sooner and harder, until the face fills the screen. A tremor stays between
## strikes and grows with them. Each strike brings the camera the same share closer (the distance
## shrinks by the same ratio), and the eye rises from the clock's body to its face as it nears.
## It moves the camera and the shake only: `struck` tells the scene, which moves the hour. It aims
## the camera while it lunges, before the camera places itself: give this node a lower
## process_priority than it. Between lunges the camera holds where it was put.

## Each strike, from 1 up to `strikes`.
signal struck(strike: int, strikes: int)
## The last strike.
signal finished

@export var camera: OrbitCamera
@export var shake: CameraShake
## It plays as soon as it is ready.
@export var autostart := true
@export_range(1, 24) var strikes := 7
## How long it waits before the first strike (s).
@export_range(0.0, 10.0, 0.1, "suffix:s") var wait_s := 2.0
## The time from the first strike to the second (s); each next gap is this much shorter.
@export_range(0.1, 5.0, 0.05, "suffix:s") var first_gap_s := 1.8
@export_range(0.3, 1.0, 0.01) var gap_shrink := 0.85
## Where the camera starts and where the last strike leaves it: yaw (°), pitch (°), distance (m),
## field of view (°), as OrbitCamera's views.
@export var start_view := Vector4(0.0, 5.0, 10.0, 36.0)
@export var end_view := Vector4(0.0, 1.0, 0.8, 36.0)
## The height the camera looks at above the clock's foot, at the start and at the end (the face, m).
@export var look_m := Vector2(1.3, 1.73)
## How long each lunge takes (s): fast, then slowing. 0: a cut.
@export_range(0.0, 1.0, 0.01, "suffix:s") var lunge_s := 0.2
## The jolt of the first strike and of the last (trauma, 0 to 1).
@export var strike_kick := Vector2(0.45, 0.9)
## The tremor kept after the first strike and after the last (trauma, 0 to 1).
@export var tremor := Vector2(0.06, 0.28)
## How long the tremor takes to die away after the last strike (s).
@export_range(0.0, 30.0, 0.1, "suffix:s") var settle_s := 4.0

var _playing := false
var _strike := 0
var _clock := 0.0
var _next := 0.0
var _lunge := 0.0
var _from := Vector4.ZERO
var _to := Vector4.ZERO
var _from_look := 0.0
var _to_look := 0.0
var _view := Vector4.ZERO
var _look := 0.0
var _settling := 0.0
var _landed := true
var _last_hit := 0.0


func _ready() -> void:
	if autostart:
		play()


## Plays it from the start: the camera cuts to `start_view`.
func play() -> void:
	_playing = true
	_strike = 0
	_clock = 0.0
	_next = wait_s
	_settling = 0.0
	_from = start_view
	_to = start_view
	_from_look = look_m.x
	_to_look = look_m.x
	_lunge = lunge_s
	_landed = true
	_last_hit = 0.0
	if shake != null:
		shake.hold = 0.0
	if camera != null:
		camera.set_process_unhandled_input(false)
		_aim(start_view, look_m.x)


## How far it has gone: 0 as it starts, 1 at the last strike, growing steadily from one strike to
## the next (faster as the strikes come sooner). For what climbs with it (the mist).
func progress() -> float:
	if _strike >= strikes:
		return 1.0
	var gap := maxf(_next - _last_hit, 0.001)
	return (_strike + clampf((_clock - _last_hit) / gap, 0.0, 1.0)) / strikes


## Stops where it is: the camera stays where it was put, without the mouse, and the shake as it is,
## for whatever comes next.
func stop() -> void:
	_playing = false


func _process(delta: float) -> void:
	if not _playing:
		return
	_clock += delta
	if _strike < strikes and _clock >= _next:
		_hit()
	_lunge += delta
	if not _landed:
		var t := 1.0 if lunge_s <= 0.0 else ease(clampf(_lunge / lunge_s, 0.0, 1.0), 0.2)
		_aim(_from.lerp(_to, t), lerpf(_from_look, _to_look, t))
		_landed = t >= 1.0
	if _strike == strikes:
		_settling += delta
		if shake != null:
			shake.hold = tremor.y * (1.0 - clampf(_settling / maxf(settle_s, 0.001), 0.0, 1.0))
		if _settling >= settle_s and _lunge >= lunge_s:
			_playing = false
			if camera != null:
				camera.set_process_unhandled_input(true)


func _hit() -> void:
	_strike += 1
	var share := float(_strike) / strikes
	# From where it is now, even mid-lunge.
	_from = _view
	_from_look = _look
	_to = start_view.lerp(end_view, share)
	# The distance shrinks by the same ratio each strike.
	_to.z = start_view.z * pow(end_view.z / start_view.z, share)
	# The eye rises late, as the face comes near.
	_to_look = lerpf(look_m.x, look_m.y, share * share)
	_lunge = 0.0
	_landed = false
	_last_hit = _next
	_next += first_gap_s * pow(gap_shrink, _strike - 1)
	if shake != null:
		shake.kick(lerpf(strike_kick.x, strike_kick.y, share))
		shake.hold = lerpf(tremor.x, tremor.y, share)
	struck.emit(_strike, strikes)
	if _strike == strikes:
		finished.emit()


func _aim(view: Vector4, look: float) -> void:
	_view = view
	_look = look
	if camera == null:
		return
	camera.look_height_m = look
	camera.cut_to_view(view.x, view.y, view.z, view.w)
