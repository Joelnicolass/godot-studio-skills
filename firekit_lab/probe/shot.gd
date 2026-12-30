extends SceneTree

## Opens an example in a window and saves pictures of it, to look at it with the eye:
##   godot --path firekit_lab --script res://probe/shot.gd -- <folder> [scene=minimal_2d] [seconds:key ...]
## `seconds` is a moment to take a picture. `2.0:B` presses B then, `2.0:+SPACE` holds it and `3.0:-SPACE` lets it go.
## `turn=<degrees>` looks from another side.


func _initialize() -> void:
	var arguments := OS.get_cmdline_user_args()
	var folder := arguments[0]
	var example := "minimal"
	var moments: Array[Array] = []
	var turn := 0.0
	for argument in arguments.slice(1):
		if argument.begins_with("scene="):
			example = argument.trim_prefix("scene=")
		elif argument.begins_with("turn="):
			turn = float(argument.trim_prefix("turn="))
		else:
			moments.append([float(argument.get_slice(":", 0)), argument.get_slice(":", 1) if ":" in argument else ""])
	var scene := (load("res://addons/fire_kit/examples/%s/%s.tscn" % [example, example]) as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	if turn != 0.0:
		var camera := root.get_camera_3d()
		camera.global_transform = (
			Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), Vector3.ZERO) * camera.global_transform
		)
	var spent := 0.0
	var count := 0
	for moment in moments:
		while spent < moment[0]:
			await process_frame
			RenderingServer.force_draw(false, 1.0 / 60.0)
			spent += root.get_process_delta_time()
		var key: String = moment[1]
		if key == "":
			root.get_texture().get_image().save_png(folder.path_join("%s_%d.png" % [example, count]))
			count += 1
		elif key == "CLICK":
			_click(scene, true)
		elif key == "-CLICK":
			_click(scene, false)
		elif key.contains(","):
			var motion := InputEventMouseMotion.new()
			motion.position = Vector2(float(key.get_slice(",", 0)), float(key.get_slice(",", 1)))
			scene.call(&"_unhandled_input", motion)
		else:
			_press(scene, OS.find_keycode_from_string(key.lstrip("+-")), not key.begins_with("-"))
	print("FIRE SHOT %d pictures" % count)
	quit()


func _click(scene: Node, pressed: bool) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = pressed
	scene.call(&"_unhandled_input", click)


func _press(scene: Node, code: Key, pressed: bool) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.pressed = pressed
	scene.call(&"_unhandled_input", key)
