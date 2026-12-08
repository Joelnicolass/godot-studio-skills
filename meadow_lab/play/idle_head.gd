class_name IdleHead
extends SkeletonModifier3D

## While the doll holds still (its animations stopped), only its head moves: it turns to look aside,
## tilts, nods, holds the look a while, then turns to the next, now and then with a jerk, there at
## once. It turns the head bone about the neck by the body's own axes (`body`: up to look aside, ahead
## to tilt, aside to nod), so the hair under it goes with it: keep it before the hair's springs
## among the skeleton's modifiers. It moves on the skeleton's time, so a Rotoscope steps it like the
## rest of the doll. As it crawls the head goes back to the animation's, and comes in again when it
## stops.

## Playing: the doll moves, and the head is the animation's.
@export var animations: AnimationPlayer
## The doll: its up, its ahead (+z, where it crawls) and its side.
@export var body: Node3D
@export var head_bone := &"Head"
## How far it turns at most (°): to look aside, to tilt, to nod.
@export var reach_deg := Vector3(50.0, 35.0, 15.0)
## How long it holds each look (s): at least, at most.
@export var hold_s := Vector2(0.6, 2.8)
## How long a turn to the next look takes (s).
@export_range(0.0, 2.0, 0.01, "suffix:s") var turn_s := 0.45
## The share of the turns that jerk: there at once, and farther.
@export_range(0.0, 1.0, 0.01) var jerk_share := 0.3
## How long the head takes to come in once it stops, and to go once it crawls (s).
@export_range(0.0, 2.0, 0.01, "suffix:s") var fade_s := 0.3

var _rng := RandomNumberGenerator.new()
var _weight := 0.0
var _was_idle := false
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _look := Vector3.ZERO
# Since the turn began, and how long it takes (0: a jerk).
var _clock := 0.0
var _turn := 0.0
var _hold := 0.0


func _ready() -> void:
	_rng.randomize()


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	var bone := skeleton.find_bone(head_bone) if skeleton != null else -1
	if bone < 0 or body == null:
		return
	var idle := animations == null or not animations.is_playing()
	if idle and not _was_idle:
		# It starts from the animation's head, and holds it a moment first.
		_from = Vector3.ZERO
		_to = Vector3.ZERO
		_look = Vector3.ZERO
		_clock = 0.0
		_turn = 0.0
		_hold = _rng.randf_range(hold_s.x, hold_s.y) * 0.5
	_was_idle = idle
	_weight = move_toward(_weight, 1.0 if idle else 0.0, delta / maxf(fade_s, 0.001))
	if idle:
		_clock += delta
		if _clock >= _turn + _hold:
			_next_look()
		var u := 1.0 if _turn <= 0.0 else clampf(_clock / _turn, 0.0, 1.0)
		_look = _from.lerp(_to, smoothstep(0.0, 1.0, u))
	if _weight <= 0.0:
		return
	var to_skeleton := skeleton.global_basis.orthonormalized().inverse()
	var up := (to_skeleton * body.global_basis.y).normalized()
	var ahead := (to_skeleton * body.global_basis.z).normalized()
	var side := (to_skeleton * body.global_basis.x).normalized()
	var turn := _look * (deg_to_rad(1.0) * _weight)
	var pose := skeleton.get_bone_global_pose(bone)
	pose.basis = Basis(up, turn.x) * Basis(ahead, turn.y) * Basis(side, turn.z) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)


func _next_look() -> void:
	_from = _look
	var jerk := _rng.randf() < jerk_share
	var reach := reach_deg * (1.0 if jerk else 0.75)
	_to = Vector3(
		_rng.randf_range(-reach.x, reach.x),
		_rng.randf_range(-reach.y, reach.y),
		_rng.randf_range(-reach.z, reach.z)
	)
	_clock = 0.0
	_turn = 0.0 if jerk else turn_s
	_hold = _rng.randf_range(hold_s.x, hold_s.y)
