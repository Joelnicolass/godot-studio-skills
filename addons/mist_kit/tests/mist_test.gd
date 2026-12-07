extends RefCounted

## Base of every MistKit test file: `check(cond, what)` records one result. The runner calls each
## `test_*` method. The builders make what a game has: a ground of colliders, a MistField3D over it,
## in the tree. Headless, the field does not draw: its window, its ground and its effects (the core)
## work the same.

var fails: int = 0
var passes: int = 0
var tree: SceneTree


func check(ok: bool, what: String) -> void:
	if ok:
		passes += 1
	else:
		fails += 1
		print("  FAIL %s" % what)


## A holder in the tree with a flat ground (a box collider on layer 1, its top at `ground_y`, 200 m
## across) under it.
func world(ground_y := 0.0) -> Node3D:
	var holder := Node3D.new()
	holder.name = "World"
	holder.add_child(box_body(Vector3(200.0, 1.0, 200.0), Vector3(0.0, ground_y - 0.5, 0.0)))
	tree.root.add_child(holder)
	return holder


## A StaticBody3D with a box of `size` at `at` (its middle), on collision layer `layer`.
func box_body(size: Vector3, at: Vector3, layer := 1) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.position = at
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	return body


## A MistField3D under `holder`, `setup(field)` run before it enters the tree, its ground read.
func field_in(holder: Node3D, setup := Callable()) -> MistField3D:
	var field := MistField3D.new()
	field.name = "MistField3D"
	if setup.is_valid():
		setup.call(field)
	holder.add_child(field)
	await physics_frames(2)
	field.read_ground()
	return field


## Frees `holder` (what world() added).
func drop(holder: Node) -> void:
	holder.get_parent().remove_child(holder)
	holder.free()


func frames(count: int) -> void:
	for i in count:
		await tree.process_frame


func physics_frames(count: int) -> void:
	for i in count:
		await tree.physics_frame
