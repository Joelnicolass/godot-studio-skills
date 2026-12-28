extends SceneTree

## Opens the example of GroundKit in a window and saves a screenshot of it at a few moments, to look at the ground with
## the eye. From the repo root:
##   godot --path groundkit_lab --script res://probe/shot.gd -- <out_dir> [seconds...] [<property>=<value>...]
##     [from=<x>,<y>,<z> to=<x>,<y>,<z>]
## `<property>=<value>` is set on the SoftGround3D (wetness=2.0). from= and to= put the camera there, looking at that
## point. The moments are seconds of the game. Prints GROUND SHOT <file> for each one, with how many marks there are.

const EXAMPLE := preload("res://addons/ground_kit/examples/surfaces/surfaces.tscn")


func _initialize() -> void:
	var arguments := OS.get_cmdline_user_args()
	var out_dir := arguments[0] if arguments.size() > 0 else OS.get_user_data_dir()
	var moments: Array[float] = []
	var settings: Dictionary[StringName, Variant] = {}
	var from := Vector3.INF
	var to := Vector3.ZERO
	for argument in arguments.slice(1):
		if argument.begins_with("from="):
			from = _vector(argument.trim_prefix("from="))
		elif argument.begins_with("to="):
			to = _vector(argument.trim_prefix("to="))
		elif argument.contains("="):
			settings[argument.get_slice("=", 0)] = str_to_var(argument.get_slice("=", 1))
		else:
			moments.append(float(argument))
	if moments.is_empty():
		moments = [1.0, 8.0]
	root.size = Vector2i(1280, 720)
	var scene := EXAMPLE.instantiate()
	root.add_child(scene)
	await process_frame
	var ground := SoftGround3D.of(scene)
	for property in settings:
		ground.set(property, settings[property])
	if from.is_finite():
		root.get_camera_3d().look_at_from_position(from, to)
	var ticks := 0
	for i in moments.size():
		while ticks < moments[i] * Engine.physics_ticks_per_second:
			await physics_frame
			ticks += 1
		await process_frame
		# A window that is covered draws nothing by itself.
		for again in 3:
			RenderingServer.force_draw(false, 0.02)
		var path := out_dir.path_join("ground_%d.png" % i)
		root.get_texture().get_image().save_png(path)
		print("GROUND SHOT %s: %d marks" % [path, ground.marks.count()])
	quit()


func _vector(text: String) -> Vector3:
	var parts := text.split_floats(",")
	return Vector3(parts[0], parts[1], parts[2])
