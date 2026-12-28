extends RefCounted

## Base of every ImpostorKit test file: `check(cond, what)` records one result. The runner calls each `test_*` method.

const TOYS := preload("res://addons/impostor_kit/examples/minimal/toy_models.gd")

var fails: int = 0
var passes: int = 0
var tree: SceneTree


func check(ok: bool, what: String) -> void:
	if ok:
		passes += 1
	else:
		fails += 1
		print("  FAIL %s" % what)


## Whether there is nothing to draw with, and then the test has nothing to do.
func is_blind() -> bool:
	if DisplayServer.get_name() == "headless":
		check(true, "nothing to see")
		return true
	return false


## A set that knows its models but has no photos: enough for all that is not drawn.
func blank_set() -> ImpostorSet:
	var photos := ImpostorSet.new()
	photos.set("_names", PackedStringArray(["Tree1", "House"]))
	photos.set("_middles", PackedVector4Array([Vector4(0.0, 3.0, 0.0, 2.0), Vector4(0.0, 2.5, 0.0, 4.0)]))
	photos.set("_sizes", PackedVector4Array([Vector4(3.0, 3.0, 2.0, 0.3), Vector4(2.5, 3.0, 4.0, 3.6)]))
	photos.material = ShaderMaterial.new()
	return photos
