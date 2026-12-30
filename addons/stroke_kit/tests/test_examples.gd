extends "res://addons/stroke_kit/tests/stroke_test.gd"

## The examples run as a person would use them.

const EXAMPLES := "res://addons/stroke_kit/examples/"


func _open(path: String) -> Node:
	var scene := (load(EXAMPLES + path) as PackedScene).instantiate()
	tree.root.add_child(scene)
	return scene


func _click(scene: Node, at: Vector2, pressed: bool) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = at
	click.pressed = pressed
	scene.call(&"_unhandled_input", click)


func _press(scene: Node, code: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.pressed = true
	scene.call(&"_unhandled_input", key)


func test_minimal() -> void:
	var scene := _open("minimal/minimal.tscn")
	await frames(2)
	var stroke := scene.get_node("%Stroke3D") as Stroke3D
	check(stroke._get_configuration_warnings().is_empty(), "no warning")
	check((scene.get("styles") as Array).size() == 8, "it knows the eight styles")
	_click(scene, Vector2(100, 100), true)
	_click(scene, Vector2(500, 300), false)
	await frames(1)
	check(stroke.run.is_on(), "a drag slashes")
	var first := stroke.style
	_press(scene, KEY_RIGHT)
	check(stroke.style != first and scene.get_node("%Help").text.contains(stroke.style.title), "Right: the next style")
	_press(scene, KEY_LEFT)
	check(stroke.style == first, "Left: back")
	_press(scene, KEY_W)
	check(stroke.draws_on == Stroke3D.DrawsOn.WORLD, "W: in the world")
	_press(scene, KEY_T)
	check(Engine.time_scale < 1.0, "T: slow motion")
	_press(scene, KEY_T)
	check(Engine.time_scale == 1.0, "and back")
	var circle := scene.get_node("%MagicCircle") as Stroke3D
	_press(scene, KEY_C)
	circle.run.step(5.0)
	check(circle.run.is_on() and circle.run.closed == 0.0, "C: the circle stays open")
	_press(scene, KEY_C)
	circle.run.step(5.0)
	check(not circle.run.is_on(), "and closes")
	scene.free()


func test_blade() -> void:
	var scene := _open("blade/blade.tscn")
	await frames(2)
	var stroke := scene.get_node("%Stroke3D") as Stroke3D
	var animation := scene.get_node("%AnimationPlayer") as AnimationPlayer
	check(stroke._get_configuration_warnings().is_empty(), "no warning")
	animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	scene.call(&"swing")
	for i in 14:
		animation.advance(STEP)
		await frames(1)
	check(stroke.tracing and stroke.run.is_on(), "the animation turns the trace on")
	check((stroke.get(&"_line") as StrokeLine).length() > 0.5, "and the tip draws it")
	animation.advance(0.4)
	await frames(1)
	check(not stroke.tracing, "and off")
	_press(scene, KEY_3)
	check(stroke.style == (scene.get("styles") as Array)[2], "3: another style")
	scene.free()


func test_minimal_2d() -> void:
	var scene := _open("minimal_2d/minimal_2d.tscn")
	await frames(12)
	var trail := scene.get_node("Trail") as Stroke2D
	check(trail.run.is_on() and trail.tracing, "the ball leaves a trail from the start")
	var slash := scene.get_node("%Slash") as Stroke2D
	check(slash._get_configuration_warnings().is_empty(), "no warning")
	scene.call(&"strike", Vector2(100, 100), Vector2(400, 200))
	check(slash.run.is_on(), "a slash")
	_press(scene, KEY_LEFT)
	check(slash.style.title == "Gust of wind", "Left from the first: the last")
	scene.free()
