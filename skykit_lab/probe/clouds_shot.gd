extends SceneTree

## Saves frames of SkyKit's cloud recipes over a day, to look at:
##   godot --path <lab> --rendering-method gl_compatibility --script res://probe/clouds_shot.gd
##       -- <out_dir> [recipe ...]
##       [--hours=6,9,12,17.8,18.4,0] [--palette=earth] [--eye=<metres>] [--pitch=<degrees>] [--yaw=<degrees>]
##       [--time=<seconds of wind>] [--storm=<0..1>] [--flash=<0..1>] [--without=SkyClouds,SkyRays]
## A SkyComposer draws the recipe (made below, as tools/make_recipes.gd would), a SkyDayCycle turns a sun and a moon
## light, the camera faces the sun's side (yaw turns it). Prints SKY SHOT <file> for each, then SKY SHOTS PASS; quits
## after 240 s whatever happens. --without leaves those layers out (the sky behind them).

const SIZE := Vector2i(640, 360)

var _out := ""
var _recipes: PackedStringArray = []
var _hours: PackedFloat32Array = [12.0]
var _palette := ""
var _eye := 1.6
var _pitch := 14.0
var _yaw := 0.0
var _time := 0.0
var _storm := 0.0
var _flash := 0.0
var _without: PackedStringArray = []
var _makers := {
	"cumulus": cumulus,
	"cirrus_and_cumulus": cirrus_and_cumulus,
	"overcast": overcast,
	"sunbeams": sunbeams,
	"toon_clouds": toon_clouds,
	"painted_clouds": painted_clouds,
	"pixel_clouds": pixel_clouds,
}


func _initialize() -> void:
	create_timer(240.0).timeout.connect(
		func() -> void:
			print("SKY SHOTS TIMEOUT")
			quit(2)
	)
	for arg in OS.get_cmdline_user_args():
		var value := arg.get_slice("=", 1)
		if arg.begins_with("--hours="):
			_hours.clear()
			for h in value.split(","):
				_hours.append(h.to_float())
		elif arg.begins_with("--palette="):
			_palette = value
		elif arg.begins_with("--eye="):
			_eye = value.to_float()
		elif arg.begins_with("--pitch="):
			_pitch = value.to_float()
		elif arg.begins_with("--yaw="):
			_yaw = value.to_float()
		elif arg.begins_with("--time="):
			_time = value.to_float()
		elif arg.begins_with("--storm="):
			_storm = value.to_float()
		elif arg.begins_with("--flash="):
			_flash = value.to_float()
		elif arg.begins_with("--without="):
			_without = value.split(",")
		elif _out.is_empty():
			_out = arg
		else:
			_recipes.append(arg)
	if _out.is_empty():
		print("usage: -- <out_dir> [recipe ...]")
		quit(1)
		return
	if _recipes.is_empty():
		_recipes = PackedStringArray(_makers.keys())
	DirAccess.make_dir_recursive_absolute(_out)
	root.size = SIZE
	_run.call_deferred()


func _run() -> void:
	var renderer := RenderingServer.get_current_rendering_method()
	SkyGlobals.declare()
	# Until a SkyComposer writes where the camera is.
	if not ProjectSettings.has_setting("shader_globals/skykit_camera"):
		RenderingServer.global_shader_parameter_add(
			&"skykit_camera", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO
		)
	var holder := Node3D.new()
	root.add_child(holder)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_SKY
	world.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	world.environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	holder.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	holder.add_child(sun)
	var moon := DirectionalLight3D.new()
	holder.add_child(moon)
	var camera := Camera3D.new()
	camera.fov = 75.0
	camera.far = 4000.0
	holder.add_child(camera)
	var floor := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(400, 400)
	floor.mesh = plane
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color(0.32, 0.34, 0.3)
	floor.material_override = grey
	holder.add_child(floor)
	var ball := MeshInstance3D.new()
	ball.mesh = SphereMesh.new()
	var mirror := StandardMaterial3D.new()
	mirror.metallic = 1.0
	mirror.roughness = 0.05
	ball.material_override = mirror
	holder.add_child(ball)
	var composer := SkyComposer.new()
	composer.time_scale = 0.0
	composer.time = _time
	holder.add_child(composer)
	var cycle := SkyDayCycle.new()
	cycle.sun = sun
	cycle.moon = moon
	cycle.running = false
	if not _palette.is_empty():
		cycle.palette = load("res://addons/sky_kit/palettes/%s.tres" % _palette)
	holder.add_child(cycle)
	RenderingServer.global_shader_parameter_set(&"skykit_weather", Vector4(0.45, _storm, 0.0, 0.0))
	RenderingServer.global_shader_parameter_set(&"skykit_flash", Vector4(0.3, 0.5, -0.8, _flash))
	camera.make_current()
	for name in _recipes:
		if not _makers.has(name):
			print("FAIL no recipe %s" % name)
			continue
		var recipe := SkyRecipe.new()
		var layers: Array[SkyLayer] = []
		for layer: SkyLayer in (_makers[name] as Callable).call():
			if not (layer.get_script() as Script).get_global_name() in _without:
				layers.append(layer)
		recipe.layers = layers
		composer.recipe = recipe
		for hour in _hours:
			cycle.hour = hour
			await process_frame
			var toward := cycle.clock.sun_direction()
			camera.position = Vector3(0.0, _eye, 0.0)
			camera.rotation_degrees = Vector3(_pitch, rad_to_deg(atan2(-toward.x, -toward.z)) + _yaw, 0.0)
			ball.position = (
				camera.position + Basis.from_euler(Vector3(0.0, camera.rotation.y, 0.0)) * Vector3(1.2, -0.4, -3.5)
			)
			floor.position = Vector3(camera.position.x, 0.0, camera.position.z)
			RenderingServer.global_shader_parameter_set(
				&"skykit_camera", Vector4(camera.position.x, camera.position.y, camera.position.z, 0.0)
			)
			composer.refresh_reflections()
			for i in 12:
				await process_frame
			await RenderingServer.frame_post_draw
			var file := _out.path_join("%s_%05.2f_%s.png" % [name, hour, renderer])
			root.get_texture().get_image().save_png(file)
			print("SKY SHOT %s" % file)
	print("SKY SHOTS PASS")
	quit()


## Fair-weather cumulus over the air's sky, casting shadows.
func cumulus() -> Array:
	var air := SkyAtmosphere.new()
	air.ozone = 2.0
	return [air, SkyStars.new(), SkyMoon.new(), SkySun.new(), SkyClouds.new()]


## High cirrus streaks over low cumulus.
func cirrus_and_cumulus() -> Array:
	var air := SkyAtmosphere.new()
	air.ozone = 2.0
	var cirrus := SkyClouds.new()
	cirrus.resource_name = "cirrus"
	cirrus.height = 8000.0
	cirrus.thickness = 300.0
	cirrus.size = 5000.0
	cirrus.stretch = 6.0
	cirrus.cover = 0.4
	cirrus.softness = 0.9
	cirrus.detail = 0.35
	cirrus.opacity = 0.55
	cirrus.drift = 1.6
	cirrus.reach = 120000.0
	cirrus.casts_shadows = false
	cirrus.light_steps = 1
	cirrus.translucency = 0.9
	cirrus.silver = 1.5
	var cumulus := SkyClouds.new()
	cumulus.resource_name = "cumulus"
	cumulus.cover = 0.35
	return [air, SkyStars.new(), SkyMoon.new(), SkySun.new(), cirrus, cumulus]


## A grey sky: thick, low, nearly closed.
func overcast() -> Array:
	var air := SkyAtmosphere.new()
	air.ozone = 2.0
	var deck := SkyClouds.new()
	deck.cover = 0.9
	deck.height = 1200.0
	deck.thickness = 2000.0
	deck.size = 3000.0
	deck.softness = 0.8
	deck.detail = 0.6
	deck.translucency = 0.15
	deck.silver = 0.4
	deck.shade_color = Color(0.5, 0.52, 0.56)
	deck.sky_tint = 0.3
	return [air, SkyStars.new(), SkyMoon.new(), SkySun.new(), deck]


## Broken clouds and rays of sunlight through them.
func sunbeams() -> Array:
	var air := SkyAtmosphere.new()
	air.ozone = 2.0
	var deck := SkyClouds.new()
	deck.cover = 0.6
	deck.thickness = 1200.0
	return [air, SkyStars.new(), SkyMoon.new(), SkySun.new(), deck, SkyRays.new()]


## Flat bands and an outline over the day palette's colours.
func toon_clouds() -> Array:
	var gradient := SkyGradient.new()
	gradient.colors_from = SkyGradient.Colors.DAY
	gradient.horizon_size = 0.45
	var stars := SkyStars.new()
	stars.shape = SkyStars.Shape.SPARKLE
	var sun := SkySun.new()
	sun.size = 7.0
	sun.energy = 1.6
	sun.edge = 0.0
	sun.rim = 0.0
	sun.halo = 0.25
	var clouds := SkyClouds.new()
	clouds.style = SkyClouds.Style.TOON
	clouds.cover = 0.4
	clouds.size = 1400.0
	clouds.softness = 0.0
	clouds.detail = 0.25
	clouds.shade_color = Color(0.62, 0.68, 0.85)
	clouds.sky_tint = 0.4
	var hills := SkyHills.new()
	hills.color = Color(0.32, 0.5, 0.42)
	hills.rows = 2
	hills.height = 4.0
	hills.rim = 0.0
	return [gradient, stars, SkyMoon.new(), sun, clouds, hills]


## Soft brushy clouds in wide bands over the day palette's colours.
func painted_clouds() -> Array:
	var gradient := SkyGradient.new()
	gradient.colors_from = SkyGradient.Colors.DAY
	gradient.horizon_size = 0.8
	var sun := SkySun.new()
	sun.size = 5.0
	sun.energy = 3.0
	sun.edge = 0.25
	var clouds := SkyClouds.new()
	clouds.style = SkyClouds.Style.PAINTED
	clouds.cover = 0.5
	clouds.size = 2400.0
	clouds.softness = 0.7
	clouds.stretch = 2.0
	clouds.detail = 0.3
	clouds.bands = 4
	clouds.shade_color = Color(0.6, 0.55, 0.7)
	clouds.sky_tint = 0.5
	var haze := SkyHaze.new()
	haze.height = 6.0
	haze.density = 0.35
	return [gradient, SkyStars.new(), SkyMoon.new(), sun, clouds, haze]


## Big pixels, few colours and a dither, over the day palette's colours.
func pixel_clouds() -> Array:
	var gradient := SkyGradient.new()
	gradient.colors_from = SkyGradient.Colors.DAY
	gradient.horizon_size = 0.35
	var stars := SkyStars.new()
	stars.shape = SkyStars.Shape.SQUARE
	stars.size = 3.0
	stars.colors = 0.0
	var sun := SkySun.new()
	sun.size = 8.0
	sun.energy = 1.4
	sun.edge = 0.0
	sun.rim = 0.0
	sun.halo = 0.0
	var clouds := SkyClouds.new()
	clouds.style = SkyClouds.Style.PIXEL
	clouds.cover = 0.42
	clouds.size = 1600.0
	clouds.softness = 0.3
	clouds.detail = 0.3
	clouds.bands = 3
	clouds.pixel_size = 4.0
	clouds.shade_color = Color(0.55, 0.6, 0.8)
	clouds.sky_tint = 0.5
	return [gradient, stars, SkyMoon.new(), sun, clouds]
