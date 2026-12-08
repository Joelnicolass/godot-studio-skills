extends RefCounted

## Base of every HairKit test file: `check(cond, what)` records one result. The runner calls each `test_*` method.
## The builders make what a game has: strand kinds and a small atlas of them, a skeleton whose locks of hair hang
## from its head among its other bones with a HairLocks3D under it, and a mesh with a HairShells3D under it, both
## in the tree.

## The frame length the tests drive with.
const DT := 1.0 / 60.0
## The skeleton the lock tests build: each bone's name and its parent's ("" for none). Two locks start with
## "Hair" (4 and 3 bones); the rest are a body's.
const BONES := [
	["Root", ""],
	["Spine", "Root"],
	["Head", "Spine"],
	["Hair00.0", "Head"],
	["Hair00.1", "Hair00.0"],
	["Hair00.2", "Hair00.1"],
	["Hair00.3", "Hair00.2"],
	["Hair01.0", "Head"],
	["Hair01.1", "Hair01.0"],
	["Hair01.2", "Hair01.1"],
	["Arm.L", "Spine"],
	["Hand.L", "Arm.L"],
	["Jaw", "Head"],
	["Tail.0", "Root"],
	["Tail.1", "Tail.0"],
]
## How far each hair bone hangs below its parent (m).
const HAIR_STEP := 0.06

var fails: int = 0
var passes: int = 0
var tree: SceneTree
## The runner's error counter (hair_test_errors.gd), or null before Godot 4.5.
var errors: Object


func check(ok: bool, what: String) -> void:
	if ok:
		passes += 1
	else:
		fails += 1
		print("  FAIL %s" % what)


func near(a: float, b: float, tolerance := 1e-4) -> bool:
	return absf(a - b) <= tolerance


func near_v(a: Vector3, b: Vector3, tolerance := 1e-4) -> bool:
	return a.distance_to(b) <= tolerance


## The engine's errors (not a script's or a shader's) logged since the last call; -1 with no logger.
func logged_errors() -> int:
	return errors.call(&"take_others") if errors != null else -1


## The shader compile errors logged since the last call; -1 with no logger.
func logged_shader_errors() -> int:
	return errors.call(&"take_shaders") if errors != null else -1


## A fresh RandomNumberGenerator with `seed_value`.
func rng_of(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


## A strand kind with these numbers, the rest a plain straight strand (no wave, no lean, no curl).
func kind_with(numbers: Dictionary) -> HairStrandKind:
	var kind := HairStrandKind.new()
	kind.wave = 0.0
	for key: String in numbers:
		kind.set(key, numbers[key])
	return kind


## An atlas of `kinds` in small columns, quick to paint.
func strands_of(kinds: Array[HairStrandKind], seed_value := 1, column_width := 32, height := 128) -> HairStrands:
	var strands := HairStrands.new()
	strands.columns = kinds
	strands.column_width = column_width
	strands.height = height
	strands.rng_seed = seed_value
	return strands


## A Skeleton3D with `bones` (as BONES): each hair bone HAIR_STEP below its parent, the others 0.2 m above.
func skeleton_with(bones: Array = BONES) -> Skeleton3D:
	var skeleton := Skeleton3D.new()
	skeleton.name = "Skeleton3D"
	for bone: Array in bones:
		var index := skeleton.add_bone(String(bone[0]))
		var parent := String(bone[1])
		if not parent.is_empty():
			skeleton.set_bone_parent(index, skeleton.find_bone(parent))
		var down := String(bone[0]).begins_with("Hair")
		skeleton.set_bone_rest(index, Transform3D(Basis(), Vector3(0.0, -HAIR_STEP if down else 0.2, 0.0)))
	skeleton.reset_bone_poses()
	return skeleton


## Holder (Node3D) > Skeleton3D (`bones`) > HairLocks3D, in the tree. `setup(locks)` runs before it enters.
func locks_in_tree(setup := Callable(), bones: Array = BONES) -> HairLocks3D:
	var holder := Node3D.new()
	holder.name = "Holder"
	var skeleton := skeleton_with(bones)
	holder.add_child(skeleton)
	var locks := HairLocks3D.new()
	locks.name = "HairLocks3D"
	skeleton.add_child(locks)
	if setup.is_valid():
		setup.call(locks)
	tree.root.add_child(holder)
	return locks


## Holder (Node3D) > Body (MeshInstance3D showing `mesh`) > HairShells3D, in the tree. `setup(shells)` runs
## before it enters.
func shells_in_tree(mesh: Mesh, setup := Callable()) -> HairShells3D:
	var holder := Node3D.new()
	holder.name = "Holder"
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = mesh
	holder.add_child(body)
	var shells := HairShells3D.new()
	shells.name = "HairShells3D"
	body.add_child(shells)
	if setup.is_valid():
		setup.call(shells)
	tree.root.add_child(holder)
	return shells


## Frees the holder `node` hangs from (the node right under the root).
func drop(node: Node) -> void:
	var top := node
	while top.get_parent() != null and top.get_parent() != tree.root:
		top = top.get_parent()
	if top.get_parent() != null:
		top.get_parent().remove_child(top)
	top.free()


## A mesh's surface arrays.
func arrays_of(mesh: Mesh, surface := 0) -> Array:
	return mesh.surface_get_arrays(surface)


## The vertices of every surface of `mesh`.
func vertex_count(mesh: Mesh) -> int:
	var total := 0
	for surface in mesh.get_surface_count():
		total += (mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	return total


func frames(count: int) -> void:
	for i in count:
		await tree.process_frame
