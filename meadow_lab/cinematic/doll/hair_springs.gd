@tool
class_name HairSprings
extends SpringBoneSimulator3D

## The doll's hair moves as hair: each lock (a chain of bones in the skeleton named like Hair07.0,
## Hair07.1… made in Blender, tools/build_doll.py) swings on its own, lags behind the head, sways
## and settles, stiff at the root and loose at the tip, and keeps out of the head (the
## SpringBoneCollisionSphere3D under this node). Each lock is a little stiffer or looser, heavier or
## lighter than the next (`variation`), so they never move as one. It finds the locks when it is
## ready, also in the editor: change the chains in Blender and they are swung as they come.

## The start of the locks' bone names.
@export var prefix := "Hair":
	set(value):
		prefix = value
		_find_locks()
## How firmly a lock goes back to its shape (at the root; `loose_tip` of it at the tip).
@export_range(0.0, 4.0, 0.01) var stiffness := 0.8:
	set(value):
		stiffness = value
		_find_locks()
## The share of `stiffness` left at a lock's tip: lower, the tips swing freer.
@export_range(0.0, 1.0, 0.01) var loose_tip := 0.35:
	set(value):
		loose_tip = value
		_find_locks()
## How fast a swing dies away (0: it never stops; 1: it hardly swings).
@export_range(0.0, 1.0, 0.01) var drag := 0.3:
	set(value):
		drag = value
		_find_locks()
## How hard it hangs down (m/s).
@export_range(0.0, 2.0, 0.01, "suffix:m/s") var gravity := 0.4:
	set(value):
		gravity = value
		_find_locks()
## How thick a lock is when it meets the head (m).
@export_range(0.0, 0.05, 0.001, "suffix:m") var thickness_m := 0.012:
	set(value):
		thickness_m = value
		_find_locks()
## How far each lock strays from those numbers (0: all alike; 0.5: half again or half as much).
@export_range(0.0, 0.8, 0.01) var variation := 0.4:
	set(value):
		variation = value
		_find_locks()


func _ready() -> void:
	_find_locks()


func _find_locks() -> void:
	var skeleton := get_skeleton()
	if skeleton == null or not is_inside_tree():
		return
	# Each lock's bones by number: {"Hair07": ["Hair07.0", ...]}.
	var locks := {}
	for bone in skeleton.get_bone_count():
		var bone_name := skeleton.get_bone_name(bone)
		if not bone_name.begins_with(prefix) or not bone_name.contains("."):
			continue
		var lock := bone_name.get_slice(".", 0)
		if not locks.has(lock):
			locks[lock] = []
		locks[lock].append(bone_name)
	var names := locks.keys()
	names.sort()
	var tip := Curve.new()
	tip.add_point(Vector2(0.0, 1.0))
	tip.add_point(Vector2(1.0, loose_tip))
	clear_settings()
	setting_count = names.size()
	for i in names.size():
		var bones: Array = locks[names[i]]
		bones.sort_custom(func(a: String, b: String) -> bool: return int(a.get_slice(".", 1)) < int(b.get_slice(".", 1)))
		var end := skeleton.find_bone(bones[-1])
		set_root_bone_name(i, bones[0])
		set_end_bone_name(i, bones[-1])
		# Its tip moves too: the last bone's own length past it.
		set_extend_end_bone(i, true)
		set_end_bone_direction(i, SkeletonModifier3D.BONE_DIRECTION_PLUS_Y)
		set_end_bone_length(i, skeleton.get_bone_rest(end).origin.length())
		set_stiffness(i, stiffness * _stray(i, 0))
		set_stiffness_damping_curve(i, tip)
		set_drag(i, clampf(drag * _stray(i, 1), 0.0, 1.0))
		set_gravity(i, gravity * _stray(i, 2))
		set_radius(i, thickness_m)
		set_enable_all_child_collisions(i, true)


# 1 ± variation, the same for a lock every time.
func _stray(lock: int, what: int) -> float:
	var r := fposmod(sin(lock * 12.9898 + what * 78.233) * 43758.5453, 1.0)
	return 1.0 + variation * (r * 2.0 - 1.0)
