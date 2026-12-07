extends SceneTree

## Opens one of MistKit's examples in a window and saves screenshots of it at a few moments, to look
## at the mist with the eye. Usage (from the repo root):
##   godot --path mistkit_lab --script res://probe/shot.gd -- <out_dir> [seconds...] [turn=<degrees>]
##     [scene=roaming] [walk=<x>,<z>] [eye=<metres>] [ortho=<metres>]
## turn= looks from another side: the camera turned around the middle. scene= picks the example
## (minimal by default). walk= moves the node called Walker that many metres a second on x and z.
## eye= looks level from that height, 6 m from the middle (inside the mist when low). ortho= an
## orthographic camera from above at 45°, that many metres across. from=<x>,<y>,<z> to=<x>,<y>,<z>: a
## camera there looking at that point. taa=1 turns on TAA (Forward+).
## Any other <property>=<value> is set on each field (steps=16).
## The moments are the game's seconds (physics frames). Prints MIST SHOT <file> per screenshot and what the field's simulation holds then: the thinnest
## and the thickest mist (0.5 at rest), the most lifted and the fastest (m/s).

const EXAMPLES := "res://addons/mist_kit/examples/%s/%s.tscn"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := args[0] if args.size() > 0 else OS.get_user_data_dir()
	var moments: Array[float] = []
	var turn := 0.0
	var example := "minimal"
	var walk := Vector3.ZERO
	var eye := -1.0
	var ortho := 0.0
	var settings := {}
	var from := Vector3.INF
	var to := Vector3.ZERO
	for i in range(1, args.size()):
		if args[i].begins_with("turn="):
			turn = float(args[i].trim_prefix("turn="))
		elif args[i].begins_with("scene="):
			example = args[i].trim_prefix("scene=")
		elif args[i].begins_with("walk="):
			var parts := args[i].trim_prefix("walk=").split(",")
			walk = Vector3(float(parts[0]), 0.0, float(parts[1]))
		elif args[i].begins_with("eye="):
			eye = float(args[i].trim_prefix("eye="))
		elif args[i].begins_with("ortho="):
			ortho = float(args[i].trim_prefix("ortho="))
		elif args[i].begins_with("from="):
			from = _vector(args[i].trim_prefix("from="))
		elif args[i].begins_with("to="):
			to = _vector(args[i].trim_prefix("to="))
		elif args[i] == "taa=1":
			root.use_taa = true
		elif args[i].contains("="):
			settings[args[i].get_slice("=", 0)] = str_to_var(args[i].get_slice("=", 1))
		else:
			moments.append(float(args[i]))
	if moments.is_empty():
		moments = [0.5, 2.0, 3.4, 5.0]
	root.size = Vector2i(960, 540)
	var scene := (load(EXAMPLES % [example, example]) as PackedScene).instantiate()
	root.add_child(scene)
	for field in scene.find_children("*", "MistField3D", true, false):
		for property in settings:
			field.set(property, settings[property])
	if turn != 0.0:
		# Looks from another side: the camera turned around the middle by `turn` degrees.
		var camera := root.get_camera_3d()
		camera.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), Vector3.ZERO) * camera.global_transform
	if eye >= 0.0 or ortho > 0.0 or from != Vector3.INF:
		# A camera of the probe's own, made current: the example's script keeps moving its own.
		var camera := Camera3D.new()
		root.add_child(camera)
		if ortho > 0.0:
			camera.projection = Camera3D.PROJECTION_ORTHOGONAL
			camera.size = ortho
			camera.look_at_from_position(Vector3(20.0, 20.0, 20.0), Vector3.ZERO)
		elif from != Vector3.INF:
			camera.look_at_from_position(from, to)
		else:
			camera.look_at_from_position(Vector3(0.0, eye, 6.0), Vector3(0.0, eye, 0.0))
		camera.far = 200.0
		camera.make_current()
	# Moments in the game's time (physics frames), not the clock's: a window opens late.
	var ticks := 0
	var frames := 0
	var shot := 0
	var hz := float(Engine.physics_ticks_per_second)
	var walker := scene.find_child("Walker", true, false) as Node3D
	while shot < moments.size():
		await physics_frame
		ticks += 1
		if walker != null and walk != Vector3.ZERO:
			walker.global_position += walk / hz
		var now := ticks / hz
		if now < moments[shot]:
			continue
		await process_frame
		frames = Engine.get_frames_drawn()
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var path := out_dir.path_join("mist_%d.png" % shot)
		image.save_png(path)
		print("MIST SHOT %s at %.2f s (%d frames)" % [path, now, frames])
		for field in scene.find_children("*", "MistField3D", true, false):
			print("  %s %s" % [field.name, _sim_stats(field as MistField3D)])
			_save_sim(field as MistField3D, out_dir.path_join("mist_%d_%s_sim.png" % [shot, field.name]))
		shot += 1
	quit()


# The field's newest simulation step as a picture: r the mist (white as it rests, black where none),
# g how lifted, b how fast it moves.
func _save_sim(field: MistField3D, path: String) -> void:
	var newest: SubViewport = null
	for child in field.get_children(true):
		if child is SubViewport and (child as SubViewport).get_texture() == field.sim_texture():
			newest = child
	if newest == null:
		return
	var image := newest.get_texture().get_image()
	var out := Image.create_empty(image.get_width(), image.get_height(), false, Image.FORMAT_RGB8)
	for y in image.get_height():
		for x in image.get_width():
			var texel := image.get_pixel(x, y)
			var speed := (Vector2(texel.b, texel.a) - Vector2(0.5, 0.5)).length() * 2.0
			out.set_pixel(x, y, Color(texel.r * 2.0 - texel.g * 0.0, texel.r * 2.0 * (1.0 - texel.g), clampf(speed * 4.0, 0.0, 1.0)))
	out.resize(out.get_width() * 3, out.get_height() * 3, Image.INTERPOLATE_NEAREST)
	out.save_png(path)


func _sim_stats(field: MistField3D) -> String:
	var newest: SubViewport = null
	for child in field.get_children(true):
		if child is SubViewport:
			newest = child
	if newest == null:
		return "no simulation"
	var low := 1.0
	var high := 0.0
	var lifted := 0.0
	var fastest := 0.0
	for viewport in field.get_children(true):
		if not viewport is SubViewport:
			continue
		var image := (viewport as SubViewport).get_texture().get_image()
		for y in image.get_height():
			for x in image.get_width():
				var texel := image.get_pixel(x, y)
				low = minf(low, texel.r)
				high = maxf(high, texel.r)
				lifted = maxf(lifted, texel.g)
				fastest = maxf(fastest, (Vector2(texel.b, texel.a) - Vector2(0.5, 0.5)).length() * 2.0 * MistPatch.MAX_SPEED)
	return "density %.3f..%.3f lifted %.3f fastest %.2f m/s (format %d)" % [low, high, lifted, fastest, newest.get_texture().get_image().get_format()]


func _vector(text: String) -> Vector3:
	var parts := text.split(",")
	return Vector3(float(parts[0]), float(parts[1]), float(parts[2]))
