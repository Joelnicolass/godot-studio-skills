class_name HeadShake
extends SkeletonModifier3D

## Shakes a head that has no laugh of its own: while `shaking`, it turns the head bone back and forth
## about the neck by the body's axes (`body`: up to shake it no, ahead to rock it, aside to nod), fast
## and a little ragged, as a laugh shakes a head. It moves on the skeleton's time, so a Rotoscope steps
## it like the rest. Going on and off, it eases in and out.

## Shaking the head now.
@export var shaking := false
## The body: its up, its ahead (+z) and its side.
@export var body: Node3D
@export var head_bone := &"Head"
## How far it turns each way at most (°): shaking no, rocking, nodding.
@export var reach_deg := Vector3(22.0, 14.0, 10.0)
## How many times a second it shakes.
@export_range(0.5, 10.0, 0.1, "suffix:Hz") var shake_hz := 3.2
## How long it takes to come in and to go (s).
@export_range(0.0, 2.0, 0.01, "suffix:s") var fade_s := 0.2

var _clock := 0.0
var _weight := 0.0


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	var bone := skeleton.find_bone(head_bone) if skeleton != null else -1
	if bone < 0 or body == null:
		return
	_weight = move_toward(_weight, 1.0 if shaking else 0.0, delta / maxf(fade_s, 0.001))
	if _weight <= 0.0:
		_clock = 0.0
		return
	_clock += delta
	var t := _clock * TAU * shake_hz
	# Three waves out of step, so it never repeats the same way.
	var turn := Vector3(sin(t), sin(t * 1.37 + 1.1), sin(t * 0.71 + 2.3)) * reach_deg * (deg_to_rad(1.0) * _weight)
	var to_skeleton := skeleton.global_basis.orthonormalized().inverse()
	var up := (to_skeleton * body.global_basis.y).normalized()
	var ahead := (to_skeleton * body.global_basis.z).normalized()
	var side := (to_skeleton * body.global_basis.x).normalized()
	var pose := skeleton.get_bone_global_pose(bone)
	pose.basis = Basis(up, turn.x) * Basis(ahead, turn.y) * Basis(side, turn.z) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)
