class_name HitRecoil
extends SkeletonModifier3D
## How a body takes a hit, on top of whatever pose it is in: it sticks for an instant, is thrown the way the blow goes
## and folds over the wound, stays folded, and slowly pulls itself together. The head and the arms arrive late, like a
## whip. It never bounces back. Copy it into the game, add it as a child of the Skeleton3D, and call `hit()`.
##
## The skeleton must look towards +Z, as an imported .glb does, and hang from its first bone. Bones that don't exist are
## skipped. It runs in real seconds, so it still moves while `Engine.time_scale` is low. It moves what is seen, and
## brings it back: if the hit really pushes the body, that is the game's.

# How much of the hit shows while it sticks, how fast the head and the arms catch up, and the longest step they take.
const STICKS := 0.16
const WHIP := TAU * 4.2
const STEP_S := 0.034

## The bone in the middle of the body, and the ones that arrive late.
@export var chest := &"chest"
@export var heads: Array[StringName] = [&"head"]
@export var arms: Array[StringName] = [&"upper_arm.L", &"upper_arm.R"]
@export_group("How far")
## How much of all this the weakest hit does, and the strongest.
@export var strengths := Vector2(0.5, 1.35)
## How far a hit from the front moves it: aside, up and forward. One from the side moves it aside as far as that.
@export_custom(PROPERTY_HINT_NONE, "suffix:m") var moves_m := Vector3(0.12, -0.05, -0.32)
## How much it folds forward (x) and leans to the side of the hit (y), in degrees: the whole body, and the chest, the
## head and the arms on top of that.
@export var folds := Vector2(10.0, 3.0)
@export var chest_folds := Vector2(24.0, 4.0)
@export var head_folds := Vector2(26.0, 20.0)
@export var arm_folds := Vector2(-30.0, 26.0)
## How much it turns on its own axis. Seen from the front it looks like a spinning top: leave it at 0 in first person.
@export_range(0.0, 120.0, 1.0, "suffix:°") var turns := 0.0
## A body that was already bent this much is straightened instead: folded further, it would end up upside down.
@export var already_bent := Vector2(18.0, 50.0)
## Hit from behind it arches back instead of folding, and a back gives less: this much of it.
@export_range(0.0, 1.0, 0.05) var arches := 0.5
@export_group("When")
## How long it sticks at the contact, and how fast it leaves.
@export_range(0.0, 0.5, 0.005, "suffix:s") var sticks_s := 0.045
@export_range(1.0, 90.0, 0.5) var throws := 30.0
## Until when it stays folded, from the contact, and how fast it comes back, after the weakest hit and the strongest: a
## light one has to be over before the next.
@export var stays_s := Vector2(0.1, 0.42)
@export var returns := Vector2(10.0, 3.2)

# To its side (x) and backwards (y): where it goes, where the body is, and where what arrives late is.
var _to := Vector2.ZERO
var _body := Vector2.ZERO
var _whip := Vector2.ZERO
var _whip_speed := Vector2.ZERO
var _since := INF
# How long this one stays (x) and how fast it comes back (y).
var _pace := Vector2.ZERO
# Whether it folds (1) or straightens (less than 0), and whether the hit came from the front or the back (1) or from the
# side (0): what it is, and what it is on its way to.
var _how := Vector2.ONE
var _how_to := Vector2.ONE
var _rests := true
# The game's speed on the last frame.
var _speed := 1.0


## `way` is where the blow goes, in the world: from whoever hits to this body, plus the side the arm swings to. Its
## length doesn't matter. `strength` goes from 0, one that is repeated all the time, to 1.
func hit(way: Vector3, strength := 1.0) -> void:
	var mine := get_skeleton().global_basis.inverse() * way
	var most := maxf(absf(mine.x), absf(mine.z))
	_to = Vector2(mine.x, -mine.z) / most if most > 0.0 else Vector2(0.0, 1.0)
	_how_to.y = absf(_to.y)
	_to *= lerpf(strengths.x, strengths.y, strength)
	_pace = Vector2(lerpf(stays_s.x, stays_s.y, strength), lerpf(returns.x, returns.y, strength))
	_rests = _since == INF
	_body = _body.lerp(_to, STICKS)
	_since = 0.0


func _process_modification_with_delta(delta: float) -> void:
	delta = _real(delta)
	if _since == INF:
		return
	var skeleton := get_skeleton()
	var middle := skeleton.find_bone(chest)
	var root := skeleton.get_bone_global_pose(0)
	var around := root.origin
	if middle >= 0:
		var pose := skeleton.get_bone_global_pose(middle)
		around = pose.origin
		if _since == 0.0:
			_how_to.x = _folds_for(pose.basis * skeleton.get_bone_global_rest(middle).basis.inverse())
		# Hit again while it is folded, it can't change its mind at once.
		if _since == 0.0 and _rests:
			_how = _how_to
	_go(delta)
	var turn := Basis(Vector3.UP, deg_to_rad(turns) * _body.x) * _bend(folds, _body)
	var off := Vector3(
		lerpf(absf(moves_m.z), moves_m.x, _how.y) * _body.x, moves_m.y * absf(_body.y), moves_m.z * _body.y
	)
	# Many models come with their bones in centimetres, inside a node that makes them small.
	off /= skeleton.global_basis.get_scale()
	skeleton.set_bone_global_pose(0, Transform3D(turn, around + off - turn * around) * root)
	_twist(chest, chest_folds, _body)
	for bone in heads:
		_twist(bone, head_folds, _whip)
	for bone in arms:
		_twist(bone, arm_folds, _whip)


# 1 folds it forward and less than 0 straightens it. `stands` is its chest compared with standing.
func _folds_for(stands: Basis) -> float:
	var bent := rad_to_deg(stands.y.angle_to(Vector3.UP))
	return remap(clampf(bent, already_bent.x, already_bent.y), already_bent.x, already_bent.y, 1.0, -0.8)


func _go(delta: float) -> void:
	_since += delta
	if _since > sticks_s:
		if _since > _pace.x:
			_to *= exp(-delta * _pace.y)
		_body = _body.lerp(_to, 1.0 - exp(-delta * throws))
		_how = _how.lerp(_how_to, 1.0 - exp(-delta * throws))
	var left := minf(delta, 0.5)
	while left > 0.0:
		var step := minf(left, STEP_S)
		_whip_speed += ((_body - _whip) * WHIP * WHIP - _whip_speed * WHIP) * step
		_whip += _whip_speed * step
		left -= step
	if _since > _pace.x and _body.length() < 0.004 and _whip.length() < 0.004:
		_since = INF


func _bend(degrees: Vector2, how: Vector2) -> Basis:
	var over := degrees.x * how.y * (_how.x if how.y > 0.0 else arches)
	var aside := lerpf(absf(degrees.x), degrees.y, _how.y) * how.x
	return Basis.from_euler(Vector3(over, 0.0, -aside) * (PI / 180.0))


func _twist(bone: StringName, degrees: Vector2, how: Vector2) -> void:
	var id := get_skeleton().find_bone(bone)
	if id < 0:
		return
	var pose := get_skeleton().get_bone_global_pose(id)
	get_skeleton().set_bone_global_pose(id, Transform3D(_bend(degrees, how) * pose.basis, pose.origin))


# The real seconds of this frame. When the hit itself slows the game down, `delta` still comes with the old speed:
# divided by the new one, the whole effect would be over in that frame. With time stopped `delta` is 0 and can't tell.
func _real(delta: float) -> float:
	var speed := maxf(Engine.time_scale, _speed)
	_speed = Engine.time_scale
	return delta / speed if speed > 0.0 else 1.0 / maxf(Engine.get_frames_per_second(), 30.0)
