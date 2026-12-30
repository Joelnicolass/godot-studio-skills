extends "res://addons/fire_kit/tests/fire_test.gd"

## The examples run as a person would use them.

const EXAMPLES := "res://addons/fire_kit/examples/"


func _open(path: String) -> Node:
	var scene := (load(EXAMPLES + path) as PackedScene).instantiate()
	tree.root.add_child(scene)
	return scene


func _press(scene: Node, code: Key, pressed := true) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.pressed = pressed
	scene.call(&"_unhandled_input", key)


func _go(scene: Node, seconds: float) -> void:
	for i in roundi(seconds / STEP):
		scene.call(&"_process", STEP)


func test_minimal() -> void:
	var scene := _open("minimal/minimal.tscn")
	await frames(2)
	for name: String in ["%Campfire", "%Ring", "%Runes", "%OnFire"]:
		check((scene.get_node(name) as Flames3D)._get_configuration_warnings().is_empty(), "%s: no warning" % name)
	var ring := scene.get_node("%Ring") as Flames3D
	_press(scene, KEY_SPACE)
	_go(scene, 0.8)
	check(ring.lit > 0.4 and ring.lit < 0.7, "Space fills the ring: %.2f" % ring.lit)
	_go(scene, 1.0)
	check(ring.lit == 1.0 and ring.fluid.heat() > 1.5, "full, it flares")
	_press(scene, KEY_SPACE, false)
	_go(scene, 1.0)
	check(ring.lit < 0.2, "and it empties")
	var on_fire := scene.get_node("%OnFire") as Flames3D
	_press(scene, KEY_B)
	_go(scene, 1.0)
	check(on_fire.burning and on_fire.lit > 0.2, "B: the dummy catches fire")
	_press(scene, KEY_B)
	check(not on_fire.burning, "and B again puts it out")
	_press(scene, KEY_R)
	check((scene.get_node("%Runes") as Flames3D).visible and not ring.visible, "R: the runes")
	_press(scene, KEY_W)
	check(ring.wind != Vector3.ZERO, "W: wind")
	var first := ring.style
	_press(scene, KEY_RIGHT)
	check(ring.style != first and (scene.get_node("%Help") as Label).text.contains("crimson"), "Right: the next style")
	_press(scene, KEY_LEFT)
	check(ring.style == first, "Left: back")
	scene.free()


func test_minimal_2d() -> void:
	var scene := _open("minimal_2d/minimal_2d.tscn")
	await frames(2)
	for name: String in ["%TorchFlames", "%Ring", "%Title"]:
		check((scene.get_node(name) as Flames2D)._get_configuration_warnings().is_empty(), "%s: no warning" % name)
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(300.0, 200.0)
	scene.call(&"_unhandled_input", motion)
	check((scene.get_node("%Torch") as Node2D).position == motion.position, "the torch follows the mouse")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	scene.call(&"_unhandled_input", click)
	_go(scene, 1.4)
	var title := scene.get_node("%Title") as Flames2D
	check((scene.get_node("%Ring") as Flames2D).lit == 1.0, "the button fills the ring")
	check(title.burning and title.lit > 0.0 and title.lit < 1.0, "and full, it lights the title")
	scene.free()
