extends "res://addons/filter_kit/tests/filter_test.gd"

## The minimal example runs as a person would use it: its filter has a style and no warning, Left and Right change
## the style, Up and Down the amount, P keeps the picture's own pixels in every style, 0 draws none.

const EXAMPLE := "res://addons/filter_kit/examples/minimal/minimal.tscn"


func test_minimal_runs() -> void:
	var scene := (load(EXAMPLE) as PackedScene).instantiate() as Node3D
	tree.root.add_child(scene)
	await frames(1)
	var filter := scene.get_node("%ScreenFilter") as ScreenFilter
	check(filter.style == NES, "the example starts with 8-bit")
	check(filter._get_configuration_warnings().is_empty(), "no warning: %s" % [filter._get_configuration_warnings()])
	check(scene.get("styles").size() == 22, "it knows the 22 styles")
	check(scene.get_node("%Help").text.contains(NES.title), "the help shows the style")
	var start_z: float = scene.get_node("%Camera").position.z
	await frames(3)
	check(scene.get_node("%Camera").position.z != start_z, "the camera circles")

	scene.call(&"step", 1)
	check(filter.style != NES and filter.style != null, "Right: the next style")
	scene.call(&"step", -1)
	check(filter.style == NES, "Left: back")

	scene.call(&"toggle_own_pixels")
	check(filter.drawn_style().pixel_size == 0.0, "P: the picture's own pixels")
	scene.call(&"toggle_own_pixels")
	check(filter.drawn_style().pixel_size == NES.pixel_size, "P again: the style's")

	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_DOWN
	scene.call(&"_unhandled_key_input", key)
	check(is_equal_approx(filter.amount, 0.9), "Down lowers the amount")
	key.keycode = KEY_0
	scene.call(&"_unhandled_key_input", key)
	check(filter.style == null, "0: no style")
	check(scene.get_node("%Help").text.contains("No style"), "and the help says so")
	scene.free()
