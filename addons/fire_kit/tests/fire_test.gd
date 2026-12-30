extends RefCounted

## Base of every FireKit test file: `check(cond, what)` records one result. The runner calls each `test_*` method.

const STYLES := "res://addons/fire_kit/styles/"
const NAMES: Array[String] = ["campfire", "crimson", "blue_gas", "witch", "shadow", "cartoon"]
const STEP := 1.0 / 60.0

var fails: int = 0
var passes: int = 0
var tree: SceneTree


func check(ok: bool, what: String) -> void:
	if ok:
		passes += 1
	else:
		fails += 1
		print("  FAIL %s" % what)


func near(a: float, b: float, by := 0.0001) -> bool:
	return absf(a - b) <= by


## A fire in the tree, with `values`.
func fire_3d(values := {}, parent: Node = null) -> Flames3D:
	var fire := Flames3D.new()
	for key: String in values:
		fire.set(key, values[key])
	(parent if parent != null else tree.root).add_child(fire)
	return fire


func fire_2d(values := {}) -> Flames2D:
	var fire := Flames2D.new()
	for key: String in values:
		fire.set(key, values[key])
	tree.root.add_child(fire)
	return fire


func box(size: Vector3, at := Vector3.ZERO) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	(mesh.mesh as BoxMesh).size = size
	mesh.position = at
	return mesh


func frames(count: int) -> void:
	for i in count:
		await tree.process_frame
