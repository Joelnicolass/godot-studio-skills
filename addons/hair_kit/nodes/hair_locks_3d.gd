@tool
@icon("res://addons/hair_kit/icons/hair_locks_3d.svg")
class_name HairLocks3D
extends SpringBoneSimulator3D

## Hair that moves as hair: each lock (a chain of bones in the skeleton) swings on its own, lags
## behind the head, sways and settles, stiff at the root and loose at the tip, and keeps out of the
## head and the shoulders (the SpringBoneCollisionSphere3D or Capsule3D nodes under this one). Each
## lock strays a little from the others (`variation`), so they never move as one; a wind with gusts
## blows through them; `shake()` tosses them. In 3 steps:
## 1. Add it under the Skeleton3D (a model's: Editable Children, or the import's own scene) and set
##    `prefix` to the start of the locks' bone names: it finds every chain, also in the editor.
## 2. Add collision spheres or capsules under it for the head, the neck and the shoulders, each with
##    its `bone` set (it follows that bone), and tune the numbers: the inspector says the locks it
##    found.
## 3. Run: the locks swing as the head moves; `wind` blows; `shake()` tosses them (Shake in the
##    inspector too).
## Godot's SpringBoneSimulator3D does the swinging; this sets one of its settings per lock from the
## numbers here (made again each time it enters the tree; the editor saves none) and owns its
## `external_force` (the wind).

# Hands out the seeds of nodes left at rng_seed 0.
static var _seeds := RandomNumberGenerator.new()

## The start of the locks' bone names (Hair for Hair07.0, Hair07.1…).
@export var prefix := "Hair":
	set(value):
		prefix = value
		find_locks()
## How firmly a lock goes back to its shape at the root; `loose_tip` of it at the tip.
@export_range(0.0, 4.0, 0.01) var stiffness := 0.8:
	set(value):
		stiffness = value
		_apply()
## The share of `stiffness` left at a lock's tip: lower, the tips swing freer.
@export_range(0.0, 1.0, 0.01) var loose_tip := 0.35:
	set(value):
		loose_tip = value
		_apply()
## How fast a swing dies away (0: it never stops; 1: it hardly swings).
@export_range(0.0, 1.0, 0.01) var drag := 0.3:
	set(value):
		drag = value
		_apply()
## How hard the locks hang down (m/s).
@export_range(0.0, 4.0, 0.01, "or_greater", "suffix:m/s") var gravity := 0.4:
	set(value):
		gravity = value
		_apply()
## How thick a lock is where it meets the collisions (m).
@export_range(0.0, 0.1, 0.001, "or_greater", "suffix:m") var thickness_m := 0.012:
	set(value):
		thickness_m = value
		_apply()
## How far each lock strays from these numbers: 0 all alike, 0.5 half again or half as much.
@export_range(0.0, 0.9, 0.01) var variation := 0.4:
	set(value):
		variation = value
		_apply()
## Which way a lock's last bone points, past which its tip also swings. From Parent fits any rig;
## +Y is the bone axis of Blender and glTF rigs.
@export var tip_direction := SkeletonModifier3D.BONE_DIRECTION_FROM_PARENT:
	set(value):
		tip_direction = value
		_apply()
## How far the tip reaches past the last bone (m). 0: as far as the last bone is from its parent.
@export_range(0.0, 1.0, 0.001, "or_greater", "suffix:m") var tip_length_m := 0.0:
	set(value):
		tip_length_m = value
		_apply()

## The locks it found (read only): how many, how many bones, the first and the last.
@export_custom(PROPERTY_HINT_NONE, "", PROPERTY_USAGE_EDITOR | PROPERTY_USAGE_READ_ONLY) var found := "No locks found."
## Tosses the locks, also in the editor (as `shake()`).
@export_tool_button("Shake", "Play") var shake_button := shake
## Finds the locks again, after the skeleton's bones changed.
@export_tool_button("Find locks", "Reload") var find_button := find_locks

@export_group("Wind")
## The wind on the locks, in the world (m/s, as gravity): it blows them and they settle into it.
@export var wind := Vector3.ZERO:
	set(value):
		wind = value
		set_process(true)
## How much the wind gusts: 0 steady, 1 between calm and twice as strong.
@export_range(0.0, 1.0, 0.01) var gust := 0.5
## How often it gusts (a second).
@export_range(0.05, 4.0, 0.01, "suffix:Hz") var gust_hz := 0.4

@export_group("Randomness")
## The seed of its own `rng` (each lock's stray, the gusts, the shakes): the same seed, the same
## locks. 0: a seed of its own each run. Changing it draws the strays again; an `rng` you assigned is
## never touched.
@export var rng_seed := 0:
	set(value):
		rng_seed = value
		if _own_rng:
			_rng = null
			find_locks()

## Where the strays, the gusts and the shakes get their numbers. Built from `rng_seed` the first time
## it is needed. Assign your game's to share it (`rng_seed` then leaves it alone; the strays are drawn
## again from it); null goes back to the node's own.
var rng: RandomNumberGenerator:
	get:
		if _rng == null:
			_rng = RandomNumberGenerator.new()
			_rng.seed = _own_seed()
		return _rng
	set(value):
		_rng = value
		_own_rng = value == null
		find_locks()

## The locks it found (the core, plain data): their bones, names and strays.
var locks := HairLockSet.new()

var _rng: RandomNumberGenerator
var _own_rng := true
var _drawn_seed := 0
var _time := 0.0
var _phases := Vector2.ZERO
var _toss := Vector3.ZERO
var _found_on := 0


func _ready() -> void:
	find_locks()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_ENTER_TREE:
			# Back in the tree (the first time, _ready finds them): the same locks under the same
			# skeleton, found again under another.
			if is_node_ready():
				var skeleton := get_skeleton()
				if skeleton != null and skeleton.get_instance_id() == _found_on:
					_make_settings()
				else:
					find_locks()
		NOTIFICATION_EXIT_TREE:
			# Out of the tree no settings: none points at another skeleton's bones on the way.
			clear_settings()
		NOTIFICATION_EDITOR_PRE_SAVE:
			# The settings are made from the numbers here: the scene file never holds them.
			clear_settings()
		NOTIFICATION_EDITOR_POST_SAVE:
			_make_settings()


func _process(delta: float) -> void:
	_time += delta
	_toss *= exp(-delta / 0.12)
	if _toss.length_squared() < 1e-6:
		_toss = Vector3.ZERO
	var blowing := (
		wind
		* (
			1.0
			+ gust * (0.6 * sin(TAU * gust_hz * _time + _phases.x) + 0.4 * sin(TAU * gust_hz * 2.7 * _time + _phases.y))
		)
	)
	external_force = blowing + _toss
	set_process(wind != Vector3.ZERO or _toss != Vector3.ZERO)


## Finds the locks again (the skeleton or its bone names changed) and makes one setting for each.
## It runs by itself when it enters the tree, and when `prefix` or the randomness change.
func find_locks() -> void:
	var skeleton := get_skeleton() if is_inside_tree() else null
	if skeleton == null:
		return
	# Its own rng starts again from its seed each time: the same seed, the same strays, however
	# often the locks are found. An rng you gave it goes on (its strays are drawn again from it).
	if _own_rng:
		rng.seed = _own_seed()
	locks.find_in(skeleton, prefix, rng)
	_found_on = skeleton.get_instance_id()
	_phases = Vector2(rng.randf() * TAU, rng.randf() * TAU)
	_make_settings()
	found = describe()
	set_process(true)
	update_configuration_warnings()
	notify_property_list_changed()


## Tosses the locks, as a shake of the head would, `strength` times a firm toss (a hit, a jump, a
## turn of the head).
func shake(strength := 1.0) -> void:
	var way := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(0.2, 1.0), rng.randf_range(-1.0, 1.0))
	_toss += way.normalized() * 6.0 * strength
	set_process(true)


## The locks' names, one a line, with their bones: what the inspector shows.
func describe() -> String:
	var skeleton := get_skeleton() if is_inside_tree() else null
	if skeleton == null or locks.count() == 0:
		return "No locks found."
	var bones := 0
	for chain in locks.chains:
		bones += chain.size()
	var first := locks.names[0]
	var last := locks.names[locks.count() - 1]
	return (
		"%d locks, %d bones: %s … %s" % [locks.count(), bones, first, last]
		if locks.count() > 1
		else "1 lock, %d bones: %s" % [bones, first]
	)


# The seed its own rng starts from: rng_seed, or one drawn once for this node.
func _own_seed() -> int:
	if rng_seed != 0:
		return rng_seed
	while _drawn_seed == 0:
		_drawn_seed = (_seeds.randi() << 32) | _seeds.randi()
	return _drawn_seed


# One setting per lock, for the locks already found (their strays kept).
func _make_settings() -> void:
	clear_settings()
	setting_count = locks.count()
	_apply()


# One setting per lock from the numbers here: its bones, stiff at the root and looser to the tip,
# its stiffness, drag and gravity strayed, its thickness as set, every collision under this node.
func _apply() -> void:
	var skeleton := get_skeleton() if is_inside_tree() else null
	if skeleton == null or get_setting_count() != locks.count():
		return
	var tip := Curve.new()
	tip.add_point(Vector2(0.0, 1.0))
	tip.add_point(Vector2(1.0, loose_tip))
	for i in locks.count():
		var chain := locks.chains[i]
		var end := chain[chain.size() - 1]
		set_root_bone(i, chain[0])
		set_end_bone(i, end)
		set_extend_end_bone(i, true)
		set_end_bone_direction(i, tip_direction)
		var reach := tip_length_m
		if reach <= 0.0:
			reach = skeleton.get_bone_rest(end).origin.length()
		set_end_bone_length(i, maxf(reach, 0.001))
		set_stiffness(i, locks.number(i, HairLockSet.Stray.STIFFNESS, stiffness, variation))
		# Looser to the tip along a chain; one bone has no tip of its own (Godot would sample the curve at 0/0).
		set_stiffness_damping_curve(i, tip if chain.size() > 1 else null)
		set_drag(i, clampf(locks.number(i, HairLockSet.Stray.DRAG, drag, variation), 0.0, 1.0))
		set_gravity(i, locks.number(i, HairLockSet.Stray.GRAVITY, gravity, variation))
		set_radius(i, thickness_m)
		set_enable_all_child_collisions(i, true)


# The settings are made from the numbers here each time: not edited by hand, and the editor saves
# none (they are cleared around a save). A scene packed some other way (in a game) keeps their count
# with them, so it loads with no error; they are made again when it enters the tree. The wind owns
# the external force.
func _validate_property(property: Dictionary) -> void:
	var name: String = property["name"]
	if name == "setting_count":
		property["usage"] = PROPERTY_USAGE_STORAGE
	elif name.begins_with("settings/") or name == "external_force":
		property["usage"] = PROPERTY_USAGE_NONE


func _get_configuration_warnings() -> PackedStringArray:
	var warnings := PackedStringArray()
	if get_parent() is not Skeleton3D:
		warnings.append("Put it under the Skeleton3D whose bones are the locks.")
	elif locks.count() == 0:
		warnings.append("No bone chain starts with «%s»: set `prefix` to the start of the locks' bone names." % prefix)
	return warnings
