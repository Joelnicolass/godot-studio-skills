extends "res://addons/post_kit/tests/post_test.gd"

## The minimal example runs as a person would use it: its stack has its camera and its sun and no warning, the
## camera runs down the road and feeds the speed blur, keys 1-7 and Q / W / E change the effects, Space booms, and a
## click on the ground fires a blast there (a click on the sky fires none).

const EXAMPLE := "res://addons/post_kit/examples/minimal/minimal.tscn"


func test_minimal_runs() -> void:
	var scene := (load(EXAMPLE) as PackedScene).instantiate() as Node3D
	tree.root.add_child(scene)
	await frames(1)
	var stack := scene.get_node("%PostStack") as PostStack
	var camera := scene.get_node("%Camera") as Camera3D
	check(stack.camera == camera, "the stack has the example's camera")
	check(stack.sun == scene.get_node("Sun"), "and its sun")
	check(stack.preset == HIGH, "preset high")
	check(stack._get_configuration_warnings().is_empty(), "no warning: %s" % [stack._get_configuration_warnings()])
	var start_z := camera.position.z
	await frames(5)
	check(camera.position.z < start_z, "the camera runs down the road: %f -> %f" % [start_z, camera.position.z])
	check(scene.get_node("%Help").text.contains("Preset high"), "the help shows the preset")

	scene.toggle(PostStack.Effect.DOF)
	check(not stack.is_on(PostStack.Effect.DOF), "1 turns the depth of field off")
	scene.toggle(PostStack.Effect.DOF)
	check(stack.is_on(PostStack.Effect.DOF), "and on again")
	scene.use_preset(0)
	check(stack.preset == LOW and not stack.is_on(PostStack.Effect.GOD_RAYS), "Q uses low")
	scene.use_preset(2)
	check(stack.preset == HIGH and stack.is_on(PostStack.Effect.GOD_RAYS), "E uses high")

	scene.boom()
	check(stack.waves.lens() > 0.0, "Space booms: the lens pulses")
	var ring := stack.waves.rings()[0]
	check(Vector2(ring.x, ring.y).is_equal_approx(Vector2(0.5, 0.5)), "from the middle of the screen: %s" % ring)
	stack.clear()

	var size := PostStack._size_of(camera)
	scene.blast_at(size * Vector2(0.5, 0.9))
	ring = stack.waves.rings()[0]
	check(ring.w > 0.0, "a click on the ground fires a blast")
	check(Vector2(ring.x, ring.y).distance_to(Vector2(0.5, 0.9)) < 0.01, "where it was clicked: %s" % ring)
	stack.clear()
	scene.blast_at(size * Vector2(0.5, 0.05))
	check(not stack.waves.is_active(), "a click on the sky fires nothing")

	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_3
	scene._unhandled_input(key)
	check(not stack.is_on(PostStack.Effect.GLARE), "the key 3 turns the glare off")
	key.keycode = KEY_W
	scene._unhandled_input(key)
	check(stack.preset == MEDIUM, "the key W uses medium")
	scene.queue_free()
	await frames(1)
