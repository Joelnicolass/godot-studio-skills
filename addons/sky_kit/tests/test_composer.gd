extends "res://addons/sky_kit/tests/sky_test.gd"

## SkyComposer: the material it draws, the globals it writes, the reflections it refreshes, bake.


func test_material_and_values() -> void:
	var sun_layer := SkySun.new()
	var composer := composer_in_tree(recipe_of([SkyGradient.new(), sun_layer]))
	await frames(1)
	var material := composer.material()
	check(material.shader != null and material.shader.code.contains("skykit_sun_draw"), "the recipe's shader")
	check(is_equal_approx(material.get_shader_parameter(&"sun_size"), sun_layer.size), "the layers' values")
	var shader := material.shader
	sun_layer.size = 4.5
	await frames(1)
	check(composer.material().shader == shader, "a value keeps the shader")
	check(is_equal_approx(composer.material().get_shader_parameter(&"sun_size"), 4.5), "and sets its parameter")
	composer.recipe.layers = [SkyGradient.new()]
	await frames(1)
	check(
		composer.material().shader != shader and not composer.material().shader.code.contains("skykit_sun_draw"),
		"new layers, a new shader"
	)
	check(composer.layer(SkyGradient) != null and composer.layer(SkySun) == null, "layer() finds by class")
	drop(composer)
	var plain := composer_in_tree()
	var own := plain.drawn_recipe()
	check(
		own != SkyComposer.DEFAULT_RECIPE and own.layers.size() == SkyComposer.DEFAULT_RECIPE.layers.size(),
		"no recipe: a copy of clear_day of its own"
	)
	var size := (SkyComposer.DEFAULT_RECIPE.layer(SkySun) as SkySun).size
	(plain.layer(SkySun) as SkySun).size = size + 2.0
	await frames(1)
	check(is_equal_approx(plain.material().get_shader_parameter(&"sun_size"), size + 2.0), "a change in it shows")
	check(is_equal_approx((SkyComposer.DEFAULT_RECIPE.layer(SkySun) as SkySun).size, size), "the kit's keeps its own")
	drop(plain)


func test_follows_the_sun_light() -> void:
	var composer := composer_in_tree(recipe_of([SkyGradient.new()]))
	composer.reflections_every = 0.05
	await frames(2)
	var sun: Vector4 = SkyGlobals.value(&"skykit_sun")
	check(
		Vector3(sun.x, sun.y, sun.z).is_equal_approx(toward(30.0, 0.0)) and is_equal_approx(sun.w, 1.0),
		"the sun light's direction and energy: %s" % sun
	)
	var moon: Vector4 = SkyGlobals.value(&"skykit_moon")
	check(Vector3(moon.x, moon.y, moon.z).is_equal_approx(-toward(30.0, 0.0)), "no moon light: opposite the sun")
	var refresh: float = composer.material().get_shader_parameter(&"skykit_refresh")
	var light := composer.sun_light()
	light.basis = Basis.looking_at(-toward(10.0, 40.0))
	var start := Time.get_ticks_msec()
	while (
		composer.material().get_shader_parameter(&"skykit_refresh") == refresh and Time.get_ticks_msec() - start < 1000
	):
		await frames(1)
	check(
		composer.material().get_shader_parameter(&"skykit_refresh") != refresh, "a moved sun refreshes the reflections"
	)
	var now: float = composer.material().get_shader_parameter(&"skykit_refresh")
	await frames(10)
	check(composer.material().get_shader_parameter(&"skykit_refresh") == now, "a still one does not")
	composer.reflections_every = 60.0
	light.basis = Basis.looking_at(-toward(25.0, 150.0))
	await frames(2)
	check(
		composer.material().get_shader_parameter(&"skykit_refresh") != now,
		"a sun that jumps refreshes them at once, whatever reflections_every says"
	)
	light.visible = false
	await frames(2)
	sun = SkyGlobals.value(&"skykit_sun")
	check(
		sun.w == 0.0 and Vector3(sun.x, sun.y, sun.z).is_equal_approx(toward(25.0, 150.0)),
		"a hidden light gives no energy, still a direction: %s" % sun
	)
	drop(composer)


## Counts the engine errors that say a node was used out of the tree.
class OutOfTree:
	extends Logger

	var count := 0
	var _lock := Mutex.new()

	func _log_error(
		_function: String,
		_file: String,
		_line: int,
		code: String,
		rationale: String,
		_editor_notify: bool,
		_error_type: int,
		_script_backtraces: Array[ScriptBacktrace],
	) -> void:
		if (code + rationale).contains("is_inside_tree"):
			_lock.lock()
			count += 1
			_lock.unlock()


func test_lights_and_camera_after_it() -> void:
	# A scene whose camera and lights come after the sky's nodes: they enter the tree later.
	var errors := OutOfTree.new()
	OS.add_logger(errors)
	var holder := Node3D.new()
	var composer := SkyComposer.new()
	var cycle := SkyDayCycle.new()
	var weather := SkyWeather.new()
	var camera := Camera3D.new()
	var sun := DirectionalLight3D.new()
	var moon := DirectionalLight3D.new()
	var flash := DirectionalLight3D.new()
	flash.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	composer.camera = camera
	composer.sun = sun
	composer.moon = moon
	cycle.sun = sun
	cycle.moon = moon
	cycle.running = false
	weather.flash_light = flash
	for node: Node in [composer, cycle, weather, camera, sun, moon, flash]:
		holder.add_child(node)
	tree.root.add_child(holder)
	await frames(3)
	OS.remove_logger(errors)
	check(errors.count == 0, "a camera and lights later in the scene: no error (%d)" % errors.count)
	var written: Vector4 = SkyGlobals.value(&"skykit_sun")
	check(
		Vector3(written.x, written.y, written.z).is_equal_approx(sun.global_basis.z.normalized()),
		"then it follows them: %s" % written
	)
	tree.root.remove_child(holder)
	holder.free()


func test_time_runs() -> void:
	var composer := composer_in_tree(recipe_of([SkyGradient.new()]))
	composer.time_scale = 2.0
	await frames(5)
	check(composer.time > 0.0, "the sky's time runs: %s" % composer.time)
	check(is_equal_approx(SkyGlobals.value(&"skykit_time") as float, composer.time), "into skykit_time")
	var evolved: float = SkyGlobals.value(&"skykit_evolution")
	check(is_equal_approx(evolved, composer.time), "the clouds change shape with it: %s" % evolved)
	composer.cloud_evolution = 3.0
	await frames(1)
	var later: float = SkyGlobals.value(&"skykit_evolution")
	check(later >= evolved and later - evolved < 0.5, "a new pace goes on from the shapes they have: %s" % later)
	await frames(3)
	check(SkyGlobals.value(&"skykit_evolution") > later, "three times as fast")
	composer.sync(100.0)
	check(is_equal_approx(composer.time, 200.0), "sync: the seconds since a shared start, at its pace")
	drop(composer)


func test_refresh_sync_and_leave() -> void:
	var composer := composer_in_tree(recipe_of([SkyGradient.new(), SkyClouds.new()]))
	composer.reflections_every = 0.0
	await frames(2)
	var before: float = composer.material().get_shader_parameter(&"skykit_refresh")
	composer.refresh_reflections()
	await frames(1)
	var after: float = composer.material().get_shader_parameter(&"skykit_refresh")
	check(after > before, "refresh_reflections() with reflections_every 0 too")
	# A new shader may draw its first frames before it is compiled: the reflections again a moment later,
	# with the sun still and no cadence.
	composer.recipe = recipe_of([SkyGradient.new()])
	await frames(1)
	var at_new: float = composer.material().get_shader_parameter(&"skykit_refresh")
	composer._write_globals(1.0)
	var again: float = composer.material().get_shader_parameter(&"skykit_refresh")
	check(again > at_new, "a new shader: the reflections again a moment later")
	composer._write_globals(5.0)
	var settled: float = composer.material().get_shader_parameter(&"skykit_refresh")
	composer._write_globals(5.0)
	check(
		is_equal_approx(composer.material().get_shader_parameter(&"skykit_refresh"), settled),
		"then no more until something changes"
	)
	composer.recipe = recipe_of([SkyGradient.new(), SkyClouds.new()])
	await frames(1)
	composer.wind = Vector2(30.0, 0.0)
	await frames(3)
	composer.wind = Vector2(12.0, 4.0)
	composer.sync(100.0)
	await frames(1)
	var wind: Vector4 = SkyGlobals.value(&"skykit_wind")
	check(
		Vector2(wind.x, wind.y).is_equal_approx(composer.wind * composer.time),
		"sync: the clouds where the wind of now takes them, whatever blew before: %s" % wind
	)
	check((SkyGlobals.value(&"skykit_deck") as Vector4).x > 0.0, "its clouds' deck")
	var holder := composer.get_parent()
	holder.remove_child(composer)
	check(SkyGlobals.value(&"skykit_deck") == Vector4.ZERO, "out of the tree: no deck")
	SkyGlobals.write(&"skykit_deck", Vector4(9.0, 9.0, 9.0, 9.0), {})
	holder.add_child(composer)
	await frames(1)
	check((SkyGlobals.value(&"skykit_deck") as Vector4).x != 9.0, "back in, it writes its own again")
	drop(composer)


func test_bake() -> void:
	var composer := composer_in_tree(recipe_of([SkyGradient.new(), SkySun.new()]))
	await frames(1)
	var path := "user://skykit_bake_test.gdshader"
	check(composer.bake(path) == OK, "bakes")
	check(FileAccess.get_file_as_string(path) == composer.material().shader.code, "the shader as it draws")
	var baked := (
		ResourceLoader.load(path.get_basename() + ".tres", "", ResourceLoader.CACHE_MODE_IGNORE) as ShaderMaterial
	)
	check(
		(
			baked != null
			and is_equal_approx(
				baked.get_shader_parameter(&"sun_size"), composer.material().get_shader_parameter(&"sun_size")
			)
		),
		"the material keeps the values"
	)
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(path.get_basename() + ".tres")
	drop(composer)
