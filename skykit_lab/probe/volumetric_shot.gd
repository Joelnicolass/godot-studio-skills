extends SceneTree

## Saves frames of SkyKit's volumetric clouds (SkyVolumetric, SkyCloudPass) and times them:
##   godot --path skykit_lab --rendering-method forward_plus --script res://probe/volumetric_shot.gd -- <out_dir>
##       <look: day | sunset | cb> [--hours=9,12,17.8,18.4] [--fly] [--pass] [--pass-steps=64/3] [--taa] [--fallback]
##       [--novol] [--quality=low|medium|high|ultra] [--size=1280x720] [--set=...] [--tonemap=...] [--fog=...]
##       [--tag=...] [--buffer[=full|half|quarter]] [--turn=<degrees a second>] [--pace=1] [--wind=12,4]
##       [--evolution=1]
## From the ground the camera looks toward the sun's side; --fly puts it over the deck (5.2 km up), looking down past
## a row of mountains. --pass adds a SkyCloudPass (--pass-steps: its steps / light_steps), --taa turns on the
## viewport's TAA and the pass's vary_each_frame, --fallback draws 2D clouds in Compatibility instead
## (on_compatibility FALLBACK), --novol leaves them out (the cost without them). Times are the median
## frame of 90 without vsync (the GPU's
## own timer reads 0 on macOS). Prints VOL SHOT <file> ..., then VOL SHOTS PASS. The looks are the recipes
## volumetric_day, volumetric_sunset and cumulonimbus (addons/sky_kit/recipes/).
## To try numbers: --set=prop=value;prop=#rrggbb (on the SkyVolumetric), --tonemap=agx|aces|filmic, --white=,
## --exposure=, --fog=<density per metre> (exponential, aerial perspective 1), --adapt= (SkyAtmosphere's), --tag=
## (added to the file's name). --mirror puts a mirror ball in front of the camera: what the reflections hold.
## --only=<n> keeps only the recipe's n-th SkyVolumetric deck (from 0): what each deck costs. --buffer adds a
## SkyCloudBuffer (=full, half or quarter: its resolution; its viewports' GPU time is added to the viewport's).
## --turn turns the camera while the frames are timed (a frame is 1/60 s) and saves the last one, then the
## same view still (_still): what a turn leaves behind. --pace=<time scale> moves the sky's time while the frames
## are timed, a 60th of a second times the pace a frame (0: still, the default), with --wind=<x>,<z> (m/s, 12,4)
## and --evolution=<cloud_evolution> (1): clouds that move and change.

var _out := ""
var _look := "day"
var _hours: PackedFloat32Array = [12.0]
var _fly := false
var _pass := false
var _novol := false
var _fallback := false
var _quality := ""
var _pass_steps := Vector2i.ZERO
var _taa := false
var _size := Vector2i(960, 540)
var _camera: Camera3D
var _sets := {}
var _tonemap := ""
var _white := 0.0
var _exposure := 0.0
var _fog := 0.0
var _tag := ""
var _adapt := -1.0
var _mirror := false
var _only := -1
var _buffer := false
var _buffer_resolution := SkyCloudBuffer.Resolution.HALF
var _turn := 0.0
var _pace := 0.0
var _wind := Vector2(12.0, 4.0)
var _evolution := 1.0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--hours="):
			_hours.clear()
			for h in arg.get_slice("=", 1).split(","):
				_hours.append(h.to_float())
		elif arg.begins_with("--set="):
			for kv in arg.trim_prefix("--set=").split(";"):
				_sets[kv.get_slice("=", 0)] = kv.get_slice("=", 1)
		elif arg.begins_with("--tonemap="):
			_tonemap = arg.get_slice("=", 1)
		elif arg.begins_with("--white="):
			_white = arg.get_slice("=", 1).to_float()
		elif arg.begins_with("--exposure="):
			_exposure = arg.get_slice("=", 1).to_float()
		elif arg.begins_with("--fog="):
			_fog = arg.get_slice("=", 1).to_float()
		elif arg.begins_with("--adapt="):
			_adapt = arg.get_slice("=", 1).to_float()
		elif arg.begins_with("--tag="):
			_tag = arg.get_slice("=", 1)
		elif arg.begins_with("--only="):
			_only = arg.get_slice("=", 1).to_int()
		elif arg == "--mirror":
			_mirror = true
		elif arg == "--buffer" or arg.begins_with("--buffer="):
			_buffer = true
			if arg.contains("="):
				_buffer_resolution = (
					["full", "half", "quarter"].find(arg.get_slice("=", 1)) as SkyCloudBuffer.Resolution
				)
		elif arg.begins_with("--turn="):
			_turn = arg.get_slice("=", 1).to_float()
		elif arg.begins_with("--pace="):
			_pace = arg.get_slice("=", 1).to_float()
		elif arg.begins_with("--wind="):
			var parts := arg.get_slice("=", 1).split(",")
			_wind = Vector2(parts[0].to_float(), parts[1].to_float() if parts.size() > 1 else 0.0)
		elif arg.begins_with("--evolution="):
			_evolution = arg.get_slice("=", 1).to_float()
		elif arg == "--fly":
			_fly = true
		elif arg == "--pass":
			_pass = true
		elif arg == "--novol":
			_novol = true
		elif arg == "--fallback":
			_fallback = true
		elif arg == "--taa":
			_taa = true
		elif arg.begins_with("--pass-steps="):
			var n := arg.get_slice("=", 1).split("/")
			_pass_steps = Vector2i(n[0].to_int(), n[1].to_int())
		elif arg.begins_with("--quality="):
			_quality = arg.get_slice("=", 1)
		elif arg.begins_with("--size="):
			var s := arg.get_slice("=", 1).split("x")
			_size = Vector2i(s[0].to_int(), s[1].to_int())
		elif _out.is_empty():
			_out = arg
		else:
			_look = arg
	DirAccess.make_dir_recursive_absolute(_out)
	root.size = _size
	_run.call_deferred()


func _layers() -> Array:
	var name: String = {"sunset": "volumetric_sunset", "cb": "cumulonimbus"}.get(_look, "volumetric_day")
	var recipe := (load("res://addons/sky_kit/recipes/%s.tres" % name) as SkyRecipe).duplicate(true) as SkyRecipe
	return recipe.layers


func _run() -> void:
	var renderer := RenderingServer.get_current_rendering_method()
	var holder := Node3D.new()
	root.add_child(holder)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	world.environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	if _tonemap == "agx":
		world.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	elif _tonemap == "aces":
		world.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	if _white > 0.0:
		world.environment.tonemap_white = _white
	if _exposure > 0.0:
		world.environment.tonemap_exposure = _exposure
	if _fog > 0.0:
		world.environment.fog_enabled = true
		world.environment.fog_mode = Environment.FOG_MODE_EXPONENTIAL
		world.environment.fog_density = _fog
		world.environment.fog_aerial_perspective = 1.0
		world.environment.fog_sky_affect = 0.0
	holder.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	holder.add_child(sun)
	var moon := DirectionalLight3D.new()
	holder.add_child(moon)
	var cycle := SkyDayCycle.new()
	cycle.sun = sun
	cycle.moon = moon
	cycle.running = false
	holder.add_child(cycle)
	_camera = Camera3D.new()
	_camera.fov = 70.0
	_camera.far = 200000.0
	holder.add_child(_camera)
	if _mirror:
		var ball := MeshInstance3D.new()
		ball.mesh = SphereMesh.new()
		var chrome := StandardMaterial3D.new()
		chrome.metallic = 1.0
		chrome.roughness = 0.0
		ball.material_override = chrome
		ball.position = Vector3(0.0, -0.35, -2.2)
		_camera.add_child(ball)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(400000, 400000)
	ground.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.32, 0.38, 0.28)
	ground.material_override = mat
	holder.add_child(ground)
	# Mountains, for the pass.
	for i in 7:
		var peak := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 2500.0 + i * 300.0
		cone.height = 2600.0 + (i % 3) * 600.0
		peak.mesh = cone
		peak.material_override = mat
		peak.position = Vector3(-9000.0 + i * 3000.0, cone.height * 0.5, -14000.0 - (i % 2) * 4000.0)
		holder.add_child(peak)
	var recipe := SkyRecipe.new()
	var layers: Array[SkyLayer] = []
	var deck := -1
	for layer: SkyLayer in _layers():
		if layer is SkyVolumetric:
			deck += 1
		if layer is SkyVolumetric and (_novol or (_only >= 0 and deck != _only)):
			continue
		if _fallback and layer is SkyVolumetric:
			(layer as SkyVolumetric).on_compatibility = SkyVolumetric.OnCompatibility.FALLBACK
		if not _quality.is_empty() and layer is SkyVolumetric:
			(layer as SkyVolumetric).quality = SkyVolumetric.Quality.get(_quality.to_upper())
		if layer is SkyAtmosphere and _adapt >= 0.0:
			(layer as SkyAtmosphere).adapt = _adapt
		if layer is SkyVolumetric:
			for k: String in _sets:
				var v: String = _sets[k]
				if v.begins_with("#"):
					layer.set(k, Color(v))
				else:
					layer.set(k, v.to_float())
		layers.append(layer)
	recipe.layers = layers
	var composer := SkyComposer.new()
	composer.recipe = recipe
	composer.time_scale = 0.0
	composer.wind = _wind
	composer.cloud_evolution = _evolution
	holder.add_child(composer)
	if _pass:
		var pass_node := SkyCloudPass.new()
		if _pass_steps.x > 0:
			pass_node.steps = _pass_steps.x
			pass_node.light_steps = _pass_steps.y
		pass_node.vary_each_frame = _taa
		holder.add_child(pass_node)
	var buffer: SkyCloudBuffer = null
	if _buffer:
		buffer = SkyCloudBuffer.new()
		buffer.resolution = _buffer_resolution
		holder.add_child(buffer)
	_camera.make_current()
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	root.use_taa = _taa
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	# The shaders compile and the reflections render in the first frames.
	for i in 30:
		await process_frame
	var measured: Array[RID] = [root.get_viewport_rid()]
	if buffer != null:
		for viewport: SubViewport in [buffer._march, buffer._resolve, buffer._history]:
			RenderingServer.viewport_set_measure_render_time(viewport.get_viewport_rid(), true)
			measured.append(viewport.get_viewport_rid())
		print(
			(
				"VOL BUFFER drawing %s, %s px, march %s px"
				% [buffer.is_drawing(), buffer._resolve.size, buffer._march.size]
			)
		)
	for hour: float in _hours:
		cycle.hour = hour
		await process_frame
		var toward := cycle.clock.sun_direction()
		var yaw := rad_to_deg(atan2(-toward.x, -toward.z))
		if _fly:
			# Over the deck, looking down past the mountains' tops.
			_camera.position = Vector3(0.0, 5200.0, 6000.0)
			_camera.rotation_degrees = Vector3(-14.0, yaw, 0.0)
		else:
			_camera.position = Vector3(0.0, 2.0, 0.0)
			_camera.rotation_degrees = Vector3(14.0, yaw, 0.0)
		composer.refresh_reflections()
		for i in 12:
			await process_frame
		# The GPU's time for the viewport, and the frame's (no vsync: what the GPU takes), as medians:
		# other programs share the GPU.
		var gpu: Array[float] = []
		var wall: Array[float] = []
		var last := Time.get_ticks_usec()
		for i in 90:
			_camera.rotation_degrees.y += _turn / 60.0
			# The sky's time moves a 60th of a second (times the pace) a frame, whatever the frame takes.
			composer.time += _pace / 60.0
			await process_frame
			var now := Time.get_ticks_usec()
			wall.append((now - last) / 1000.0)
			last = now
			var time := 0.0
			for rid in measured:
				time += RenderingServer.viewport_get_measured_render_time_gpu(rid)
			gpu.append(time)
		gpu.sort()
		wall.sort()
		await RenderingServer.frame_post_draw
		var tag := ("_fly" if _fly else "") + ("_pass" if _pass else "") + ("_fallback" if _fallback else "")
		tag += ("_novol" if _novol else "") + ("_" + _quality if not _quality.is_empty() else "")
		tag += ("_p%d-%d" % [_pass_steps.x, _pass_steps.y]) if _pass_steps.x > 0 else ""
		tag += "_taa" if _taa else ""
		if _buffer:
			var half := _buffer_resolution == SkyCloudBuffer.Resolution.HALF
			tag += "_buf" if half else "_buf%d" % _buffer_resolution
		tag += ("_turn%d" % _turn) if _turn != 0.0 else ""
		tag += ("_pace%s_wind%d_ev%s" % [_pace, _wind.length(), _evolution]) if _pace > 0.0 else ""
		tag += _tag
		var file := _out.path_join("%s%s_%05.2f_%s.png" % [_look, tag, hour, renderer])
		root.get_texture().get_image().save_png(file)
		print("VOL SHOT %s gpu %.2f ms frame %.2f ms" % [file, gpu[gpu.size() / 2], wall[wall.size() / 2]])
		if _turn != 0.0:
			for i in 12:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(file.trim_suffix(".png") + "_still.png")
		if buffer != null:
			for viewport: SubViewport in [buffer._march, buffer._resolve]:
				print("VOL BUFFER %s %s" % [viewport.name, _stats(viewport.get_texture().get_image())])
	print("VOL SHOTS PASS")
	quit()


# The light and cover an image of the buffer holds: the largest, the mean, how many pixels are not numbers.
func _stats(image: Image) -> String:
	var top := Color(0.0, 0.0, 0.0, 0.0)
	var sum := Color(0.0, 0.0, 0.0, 0.0)
	var bad := 0
	var n := 0
	for y in range(0, image.get_height(), 4):
		for x in range(0, image.get_width(), 4):
			var c := image.get_pixel(x, y)
			if is_nan(c.r) or is_nan(c.a) or is_inf(c.r):
				bad += 1
				continue
			top = Color(maxf(top.r, c.r), maxf(top.g, c.g), maxf(top.b, c.b), maxf(top.a, c.a))
			sum += c
			n += 1
	return "format %d max %s mean %s bad %d of %d" % [image.get_format(), top, sum / maxf(n, 1.0), bad, n + bad]
