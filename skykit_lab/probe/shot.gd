extends SceneTree

## Saves frames of SkyKit's recipes, to look at:
##   godot --path skykit_lab --script res://probe/shot.gd -- <out_dir> [recipe ...] [--sun=<degrees up>]
##       [--yaw=<degrees>] [--hours=6,12,18,0 [--palette=earth]] [--wait=<frames before each shot, 12>]
## Add --rendering-method forward_plus (or mobile). Each frame looks at the sun's side of the sky from the ground,
## with a grey floor and a mirror ball (the reflections). With --hours a SkyDayCycle turns a sun and a moon light
## and the camera faces the sun's side at each hour. Prints SKY SHOT <file> for each, then SKY SHOTS PASS.

const SIZE := Vector2i(640, 360)

var _out := ""
var _recipes: PackedStringArray = []
var _sun_up := 20.0
var _yaw := 0.0
var _hours: PackedFloat32Array = []
var _palette := ""
var _wait := 12


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sun="):
			_sun_up = arg.get_slice("=", 1).to_float()
		elif arg.begins_with("--yaw="):
			_yaw = arg.get_slice("=", 1).to_float()
		elif arg.begins_with("--hours="):
			for h in arg.get_slice("=", 1).split(","):
				_hours.append(h.to_float())
		elif arg.begins_with("--wait="):
			_wait = arg.get_slice("=", 1).to_int()
		elif arg.begins_with("--palette="):
			_palette = arg.get_slice("=", 1)
		elif _out.is_empty():
			_out = arg
		else:
			_recipes.append(arg)
	if _out.is_empty():
		print("usage: -- <out_dir> [recipe ...]")
		quit(1)
		return
	if _recipes.is_empty():
		for file in DirAccess.get_files_at("res://addons/sky_kit/recipes"):
			if file.ends_with(".tres"):
				_recipes.append(file.get_basename())
	DirAccess.make_dir_recursive_absolute(_out)
	root.size = SIZE
	_run.call_deferred()


func _run() -> void:
	var renderer := RenderingServer.get_current_rendering_method()
	var holder := Node3D.new()
	root.add_child(holder)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	world.environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	holder.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-_sun_up, 180.0, 0.0)
	holder.add_child(sun)
	var camera := Camera3D.new()
	camera.fov = 75.0
	camera.position = Vector3(0, 1.6, 0)
	camera.rotation_degrees = Vector3(12.0, _yaw, 0.0)
	holder.add_child(camera)
	var floor := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(120, 120)
	floor.mesh = plane
	holder.add_child(floor)
	var ball := MeshInstance3D.new()
	ball.mesh = SphereMesh.new()
	var mirror := StandardMaterial3D.new()
	mirror.metallic = 1.0
	mirror.roughness = 0.05
	ball.material_override = mirror
	ball.position = Vector3(1.2, 1.2, -3.5)
	holder.add_child(ball)
	var composer := SkyComposer.new()
	holder.add_child(composer)
	var cycle: SkyDayCycle = null
	if not _hours.is_empty():
		var moon := DirectionalLight3D.new()
		moon.shadow_enabled = false
		holder.add_child(moon)
		cycle = SkyDayCycle.new()
		cycle.sun = sun
		cycle.moon = moon
		cycle.running = false
		if not _palette.is_empty():
			cycle.palette = load("res://addons/sky_kit/palettes/%s.tres" % _palette)
		holder.add_child(cycle)
	camera.make_current()
	# The first sky compiles while the first frames draw: its reflections would lag one shot behind.
	for i in 60:
		await process_frame
	for name in _recipes:
		composer.recipe = load("res://addons/sky_kit/recipes/%s.tres" % name)
		var hours: Array = Array(_hours) if cycle != null else [NAN]
		for hour: float in hours:
			var tag := ""
			if cycle != null:
				cycle.hour = hour
				await process_frame
				var toward := cycle.clock.sun_direction()
				camera.rotation_degrees = Vector3(12.0, rad_to_deg(atan2(-toward.x, -toward.z)) + _yaw, 0.0)
				ball.position = (
					camera.position + Basis.from_euler(Vector3(0.0, camera.rotation.y, 0.0)) * Vector3(1.2, -0.4, -3.5)
				)
				tag = "_%05.2f" % hour
			composer.refresh_reflections()
			for i in _wait:
				await process_frame
			await RenderingServer.frame_post_draw
			var file := _out.path_join("%s%s_%s.png" % [name, tag, renderer])
			root.get_texture().get_image().save_png(file)
			print("SKY SHOT %s" % file)
	print("SKY SHOTS PASS")
	quit()
