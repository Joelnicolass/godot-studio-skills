extends SkeletonModifier3D

## A modifier that counts how often it runs and the time it is given, and turns the first bone by
## that time (a stand-in for a spring bone or a look-at).

var runs := 0
var given_s := 0.0


func _process_modification_with_delta(delta: float) -> void:
	runs += 1
	given_s += delta
	var skeleton := get_skeleton()
	if skeleton != null and skeleton.get_bone_count() > 0:
		skeleton.set_bone_pose_rotation(0, Quaternion(Vector3.UP, given_s))
