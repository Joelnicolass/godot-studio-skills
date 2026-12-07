extends "res://addons/sky_kit/tests/sky_test.gd"

## SkyDayCycle: the lights it turns and colours, the globals it writes, its signals.


## A world with a WorldEnvironment, a sun and a moon light and a SkyDayCycle (palette: `palette`, null: none set).
func cycle_in_tree(palette: SkyPalette = null) -> SkyDayCycle:
	var holder := Node3D.new()
	holder.name = "Holder"
	var world := WorldEnvironment.new()
	world.name = "World"
	world.environment = Environment.new()
	holder.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	holder.add_child(sun)
	var moon := DirectionalLight3D.new()
	moon.name = "Moon"
	moon.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	holder.add_child(moon)
	var cycle := SkyDayCycle.new()
	cycle.name = "Day"
	cycle.palette = palette
	cycle.moon = moon
	cycle.running = false
	holder.add_child(cycle)
	tree.root.add_child(holder)
	return cycle


func drop_cycle(cycle: SkyDayCycle) -> void:
	var holder := cycle.get_parent()
	holder.get_parent().remove_child(holder)
	holder.free()


func test_turns_the_lights() -> void:
	var cycle := cycle_in_tree()
	cycle.hour = 10.0
	await frames(2)
	var sun := cycle.sun_light()
	check(sun != null and sun.name == "Sun", "it finds the sun light")
	check(
		sun.global_basis.z.angle_to(cycle.clock.sun_direction()) < 1e-4,
		"the sun light comes from the sun: %s" % sun.global_basis.z
	)
	check(sun.visible and sun.light_energy > 0.5, "lit by day: %s" % sun.light_energy)
	check(not cycle.moon.visible, "the moon light is off by day")
	cycle.hour = 6.3
	await frames(2)
	check(sun.light_color.b < sun.light_color.r * 0.85, "orange low: %s" % sun.light_color)
	cycle.hour = 0.0
	await frames(2)
	check(not sun.visible, "the sun light is off at night")
	check(
		cycle.moon.visible and cycle.moon.light_energy > 0.1,
		"a full moon lights the night: %s" % cycle.moon.light_energy
	)
	check(cycle.moon.global_basis.z.angle_to(cycle.clock.moon_direction()) < 1e-4, "from where the moon is")
	var own := cycle.drawn_palette()
	check(
		own != SkyDayCycle.DEFAULT_PALETTE and own.sun_color == null and own.resource_path.is_empty(),
		"no palette: a copy of the earth's of its own"
	)
	check(own == cycle.drawn_palette(), "the same copy each time")
	drop_cycle(cycle)


func test_writes_the_sky_globals() -> void:
	var palette := SkyPalette.new()
	palette.sky_top = Gradient.new()
	palette.sky_top.colors = PackedColorArray([Color(1.0, 0.0, 0.0), Color(0.0, 0.0, 1.0)])
	var cycle := cycle_in_tree(palette)
	cycle.hour = 18.0
	await frames(2)
	var day: Vector4 = SkyGlobals.value(&"skykit_day")
	check(
		is_equal_approx(day.x, cycle.clock.palette_hour()) and is_equal_approx(day.y, cycle.clock.moon_phase()),
		"the hour and the moon's phase: %s" % day
	)
	var pole: Vector4 = SkyGlobals.value(&"skykit_pole")
	check(
		(
			Vector3(pole.x, pole.y, pole.z).is_equal_approx(cycle.clock.pole())
			and is_equal_approx(pole.w, cycle.clock.stars_turn())
		),
		"the pole and the stars' turn: %s" % pole
	)
	var top: Vector4 = SkyGlobals.value(&"skykit_day_top")
	var want := palette.sky_top.sample(0.75).srgb_to_linear()
	check(
		Vector3(top.x, top.y, top.z).is_equal_approx(Vector3(want.r, want.g, want.b)),
		"the palette's colour, linear: %s" % top
	)
	drop_cycle(cycle)


func test_runs_and_tells() -> void:
	var cycle := cycle_in_tree()
	var heard := {"sunrise": 0, "sunset": 0, "day": -1}
	cycle.sunrise.connect(func() -> void: heard["sunrise"] += 1)
	cycle.sunset.connect(func() -> void: heard["sunset"] += 1)
	cycle.new_day.connect(func(day: int) -> void: heard["day"] = day)
	cycle.hour = 5.0
	await frames(2)
	cycle.hour = 7.0
	await frames(2)
	check(heard["sunrise"] == 1 and heard["sunset"] == 0, "sunrise once: %s" % heard)
	cycle.hour = 19.0
	await frames(2)
	check(heard["sunset"] == 1, "then sunset: %s" % heard)
	cycle.hour = 23.95
	cycle.day_length = 2.0
	cycle.running = true
	var start := Time.get_ticks_msec()
	while heard["day"] < 0 and Time.get_ticks_msec() - start < 2000:
		await frames(1)
	check(heard["day"] == 1 and cycle.day == 1, "a new day past midnight: %s" % heard)
	check(cycle.hour < 12.0, "the hour went on: %s" % cycle.hour)
	cycle.running = false
	cycle.sync(50.0, 6.0)
	check(
		cycle.day == 25 and is_equal_approx(cycle.hour, 6.0),
		"sync counts from the start: %s %s" % [cycle.day, cycle.hour]
	)
	drop_cycle(cycle)


func test_stepped_lights() -> void:
	var cycle := cycle_in_tree()
	cycle.light_step = 5.0
	cycle.hour = 12.2
	await frames(2)
	var shown := cycle.sun_light().global_basis.z
	var exact := cycle.clock.sun_direction()
	check(
		shown.angle_to(exact) > deg_to_rad(1.0) and shown.angle_to(exact) < deg_to_rad(5.0),
		"off by up to a step: %s" % rad_to_deg(shown.angle_to(exact))
	)
	check(shown.angle_to(cycle.clock.direction(5.0, 0.0)) < 1e-4, "on a step of 5 degrees")
	drop_cycle(cycle)


func test_palette_curves_and_the_environment() -> void:
	var palette := SkyPalette.new()
	palette.sun_color = Gradient.new()
	palette.sun_color.colors = PackedColorArray([Color(0.0, 1.0, 0.0), Color(0.0, 1.0, 0.0)])
	palette.sun_energy = Curve.new()
	palette.sun_energy.add_point(Vector2(0.0, 0.5))
	palette.sun_energy.add_point(Vector2(1.0, 0.5))
	palette.ambient_energy = palette.sun_energy
	var cycle := cycle_in_tree(palette)
	cycle.sun_energy = 2.0
	cycle.hour = 12.0
	var env := cycle.environment()
	var before := env.ambient_light_energy
	await frames(2)
	var sun := cycle.sun_light()
	check(sun.light_color == Color(0.0, 1.0, 0.0), "the palette's colour: %s" % sun.light_color)
	check(is_equal_approx(sun.light_energy, 1.0), "its curve times sun_energy: %s" % sun.light_energy)
	cycle.hour = 2.0
	await frames(2)
	check(not sun.visible, "a curve does not light from under the ground")
	check(env.ambient_light_energy == before, "the Environment resource is not touched")
	check(cycle._get_configuration_warnings().is_empty(), "no warnings: %s" % cycle._get_configuration_warnings())
	drop_cycle(cycle)


func test_drives_a_composer() -> void:
	var cycle := cycle_in_tree()
	var composer := SkyComposer.new()
	cycle.get_parent().add_child(composer)
	cycle.hour = 9.0
	await frames(3)
	var sun: Vector4 = SkyGlobals.value(&"skykit_sun")
	check(
		Vector3(sun.x, sun.y, sun.z).angle_to(cycle.clock.sun_direction()) < 1e-3,
		"the sky's sun is the cycle's: %s" % sun
	)
	var moon: Vector4 = SkyGlobals.value(&"skykit_moon")
	check(
		Vector3(moon.x, moon.y, moon.z).angle_to(cycle.clock.moon_direction()) < 1e-3,
		"and its moon, from the moon light"
	)
	var warnings := cycle._get_configuration_warnings()
	check(warnings.is_empty(), "no warnings with a composer: %s" % warnings)
	drop_cycle(cycle)


func test_a_composer_first_in_the_tree() -> void:
	# A composer that enters the tree before the cycle asks it for its sun while the cycle is not in the tree yet:
	# the cycle must still turn and light its sun on its first frame.
	var holder := Node3D.new()
	var sun := DirectionalLight3D.new()
	sun.light_energy = 3.0
	holder.add_child(sun)
	holder.add_child(SkyComposer.new())
	var cycle := SkyDayCycle.new()
	cycle.running = false
	cycle.hour = 10.0
	holder.add_child(cycle)
	tree.root.add_child(holder)
	await frames(2)
	check(not is_equal_approx(sun.light_energy, 3.0), "lit by the cycle at once: %s" % sun.light_energy)
	check(sun.global_basis.z.angle_to(cycle.clock.sun_direction()) < 1e-4, "and turned")
	tree.root.remove_child(holder)
	holder.free()


func test_the_weather_dims_the_lights() -> void:
	var cycle := cycle_in_tree()
	var composer := SkyComposer.new()
	cycle.get_parent().add_child(composer)
	cycle.hour = 12.0
	await frames(3)
	var sun := cycle.sun_light()
	var energy := sun.light_energy
	var color := sun.light_color
	var sky: Vector4 = SkyGlobals.value(&"skykit_sun")
	check(is_equal_approx(sky.w, energy), "the sky's sun is the light's: %s %s" % [sky.w, energy])
	var sky_color: Vector4 = SkyGlobals.value(&"skykit_sun_color")
	var weather := SkyWeather.new()
	weather.running = false
	cycle.get_parent().add_child(weather)
	weather.cover = 1.0
	await frames(2)
	check(is_equal_approx(sun.light_energy, energy), "a weather nobody gave the cycle changes nothing")
	cycle.weather = weather
	weather.cover = 0.3
	await frames(2)
	check(is_equal_approx(sun.light_energy, energy), "a cover of 0.5 or less leaves the light: %s" % sun.light_energy)
	weather.cover = 0.5
	await frames(2)
	check(
		is_equal_approx(cycle.overcast(), 0.0) and is_equal_approx(sun.light_energy, energy),
		"a cover of 0.5 too: %s" % sun.light_energy
	)
	weather.cover = 1.0
	await frames(2)
	check(
		is_equal_approx(sun.light_energy, energy * cycle.overcast_light),
		"a covered sky leaves overcast_light of it: %s of %s" % [sun.light_energy, energy]
	)
	check(sun.light_color.is_equal_approx(cycle.overcast_color), "and greys it: %s" % sun.light_color)
	sky = SkyGlobals.value(&"skykit_sun")
	check(is_equal_approx(sky.w, energy), "the sky keeps the clear sun: %s" % sky.w)
	var color_now: Vector4 = SkyGlobals.value(&"skykit_sun_color")
	check(color_now.is_equal_approx(sky_color), "and its colour: %s, clear %s" % [color_now, sky_color])
	check(
		cycle.clear_color(sun).is_equal_approx(color) and is_equal_approx(cycle.clear_energy(sun), energy),
		"clear_color and clear_energy give it"
	)
	weather.cover = 0.75
	await frames(2)
	check(
		is_equal_approx(sun.light_energy, energy * lerpf(1.0, cycle.overcast_light, 0.5)),
		"half way at 0.75: %s" % sun.light_energy
	)
	check(
		sun.light_color.is_equal_approx(color.lerp(cycle.overcast_color, 0.5)),
		"and half greyed: %s" % sun.light_color
	)
	var env := cycle.environment()
	env.fog_enabled = true
	env.fog_density = 0.01
	cycle.storm_fog = 4.0
	weather.storm = 0.5
	check(is_equal_approx(cycle.fog_density(), 0.025), "a storm thickens the fog: %s" % cycle.fog_density())
	cycle.get_parent().remove_child(weather)
	await frames(2)
	check(is_equal_approx(sun.light_energy, energy), "a weather out of the tree changes nothing: %s" % sun.light_energy)
	check(is_equal_approx(cycle.fog_density(), 0.01), "nor the fog")
	check(is_equal_approx(env.fog_density, 0.01), "the Environment resource is not touched")
	weather.free()
	drop_cycle(cycle)


## A SkyWeather that does not move by itself, at `cover`, given to `cycle`.
func weather_of(cycle: SkyDayCycle, cover: float) -> SkyWeather:
	var weather := SkyWeather.new()
	weather.running = false
	cycle.get_parent().add_child(weather)
	weather.cover = cover
	cycle.weather = weather
	return weather


func test_the_moon_under_cover() -> void:
	var cycle := cycle_in_tree()
	cycle.get_parent().add_child(SkyComposer.new())
	cycle.hour = 0.0
	weather_of(cycle, 1.0)
	await frames(3)
	var moon := cycle.moon
	var clear := cycle.clear_energy(moon)
	check(
		clear > 0.01 and is_equal_approx(moon.light_energy, clear * cycle.overcast_light),
		"a covered sky dims the moon too: %s of %s" % [moon.light_energy, clear]
	)
	check(moon.light_color.is_equal_approx(cycle.overcast_color), "and greys it: %s" % moon.light_color)
	var sky: Vector4 = SkyGlobals.value(&"skykit_moon")
	check(is_equal_approx(sky.w, clear), "the sky's moon keeps its clear light: %s" % sky.w)
	drop_cycle(cycle)
	# A palette with no moon colour: the moon keeps its own colour and only dims.
	var palette := SkyDayCycle.DEFAULT_PALETTE.duplicate(true) as SkyPalette
	palette.moon_color = null
	cycle = cycle_in_tree(palette)
	var own := Color(0.5, 0.6, 1.0)
	cycle.moon.light_color = own
	cycle.hour = 0.0
	weather_of(cycle, 1.0)
	await frames(3)
	check(cycle.moon.light_color.is_equal_approx(own), "with no moon_color, its own colour: %s" % cycle.moon.light_color)
	check(
		is_equal_approx(cycle.moon.light_energy, cycle.clear_energy(cycle.moon) * cycle.overcast_light),
		"dimmed: %s" % cycle.moon.light_energy
	)
	drop_cycle(cycle)


func test_a_light_dimmed_to_nothing() -> void:
	var cycle := cycle_in_tree()
	cycle.get_parent().add_child(SkyComposer.new())
	cycle.hour = 12.0
	cycle.overcast_light = 0.0
	weather_of(cycle, 1.0)
	await frames(3)
	var sun := cycle.sun_light()
	var sky: Vector4 = SkyGlobals.value(&"skykit_sun")
	check(not sun.visible, "a light dimmed to nothing is hidden")
	check(
		sky.w > 0.5 and is_equal_approx(sky.w, cycle.clear_energy(sun)), "the sky's sun is still there: %s" % sky.w
	)
	# A hidden parent is the game's: the sky's sun goes with it.
	(cycle.get_parent() as Node3D).visible = false
	await frames(2)
	sky = SkyGlobals.value(&"skykit_sun")
	check(sky.w == 0.0, "a light whose parent the game hid lights no sky: %s" % sky.w)
	drop_cycle(cycle)


func test_no_overcast_the_sky_follows_the_light() -> void:
	# With no overcast the sky reads the light itself: the game may light it or hide it.
	var cycle := cycle_in_tree()
	cycle.get_parent().add_child(SkyComposer.new())
	cycle.hour = 12.0
	weather_of(cycle, 0.3)
	await frames(3)
	var sun := cycle.sun_light()
	sun.light_energy = 3.0
	await frames(2)
	var sky: Vector4 = SkyGlobals.value(&"skykit_sun")
	check(is_equal_approx(sky.w, 3.0), "the light the game set: %s" % sky.w)
	sun.visible = false
	await frames(2)
	sky = SkyGlobals.value(&"skykit_sun")
	check(sky.w == 0.0, "a light the game hid: %s" % sky.w)
	drop_cycle(cycle)


func test_the_lights_come_back() -> void:
	var cycle := cycle_in_tree()
	cycle.hour = 12.0
	var weather := weather_of(cycle, 1.0)
	await frames(3)
	var sun := cycle.sun_light()
	var energy := cycle.clear_energy(sun)
	var color := cycle.clear_color(sun)
	check(is_equal_approx(sun.light_energy, energy * cycle.overcast_light), "dimmed under cover")
	cycle.weather = null
	await frames(2)
	check(
		is_equal_approx(sun.light_energy, energy) and sun.light_color.is_equal_approx(color),
		"no weather: the clear light again: %s %s" % [sun.light_energy, sun.light_color]
	)
	cycle.weather = weather
	await frames(2)
	# Another sun: the one it turned before gets its clear light back.
	var other := DirectionalLight3D.new()
	cycle.get_parent().add_child(other)
	cycle.sun = other
	await frames(2)
	check(
		is_equal_approx(sun.light_energy, energy) and sun.light_color.is_equal_approx(color),
		"the sun it no longer turns is not dimmed: %s" % sun.light_energy
	)
	var other_energy := cycle.clear_energy(other)
	var other_color := cycle.clear_color(other)
	check(is_equal_approx(other.light_energy, other_energy * cycle.overcast_light), "the new one is")
	# The cycle leaves the tree: the weather's dimming goes with it.
	var holder := cycle.get_parent()
	holder.remove_child(cycle)
	check(
		is_equal_approx(other.light_energy, other_energy) and other.light_color.is_equal_approx(other_color),
		"out of the tree, its lights get their clear light back: %s" % other.light_energy
	)
	holder.add_child(cycle)
	await frames(2)
	check(is_equal_approx(other.light_energy, other_energy * cycle.overcast_light), "back in, dimmed again")
	drop_cycle(cycle)


func test_a_composer_first_reads_the_clear_sun() -> void:
	# A scene saved while the sky was covered keeps the dimmed light: a composer that runs before the cycle still
	# lights the sky with the clear sun on the first frame.
	var holder := Node3D.new()
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	holder.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 0.01
	sun.light_color = Color(0.8, 0.84, 0.9)
	holder.add_child(sun)
	var composer := SkyComposer.new()
	holder.add_child(composer)
	var weather := SkyWeather.new()
	weather.running = false
	holder.add_child(weather)
	var cycle := SkyDayCycle.new()
	cycle.running = false
	cycle.hour = 12.0
	cycle.weather = weather
	holder.add_child(cycle)
	tree.root.add_child(holder)
	weather.cover = 1.0
	# The composer's first frame, before the cycle has had one.
	composer._process(0.016)
	var sky: Vector4 = SkyGlobals.value(&"skykit_sun")
	check(
		sky.w > 0.5 and is_equal_approx(sky.w, cycle.clear_energy(sun)),
		"the sky's sun is the clear one on the first frame: %s" % sky.w
	)
	check(is_equal_approx(sun.light_energy, sky.w * cycle.overcast_light), "and the light dimmed")
	tree.root.remove_child(holder)
	holder.free()


func test_a_composer_with_a_sun_of_its_own() -> void:
	var cycle := cycle_in_tree()
	var lamp := DirectionalLight3D.new()
	lamp.light_energy = 2.0
	cycle.get_parent().add_child(lamp)
	var composer := SkyComposer.new()
	composer.sun = lamp
	cycle.get_parent().add_child(composer)
	cycle.hour = 12.0
	weather_of(cycle, 1.0)
	await frames(3)
	check(not cycle.turns(lamp) and is_equal_approx(lamp.light_energy, 2.0), "a light the cycle does not turn is left")
	var sky: Vector4 = SkyGlobals.value(&"skykit_sun")
	check(is_equal_approx(sky.w, 2.0), "and the sky reads it as it is: %s" % sky.w)
	drop_cycle(cycle)


func test_the_storm_fog() -> void:
	var cycle := cycle_in_tree()
	var weather := weather_of(cycle, 0.5)
	var env := cycle.environment()
	env.fog_enabled = true
	env.fog_density = 0.01
	cycle.storm_fog = 3.0
	check(is_equal_approx(cycle.fog_density(), 0.01), "no storm: the Environment's own")
	weather.storm = 1.0
	check(is_equal_approx(cycle.fog_density(), 0.03), "a full storm: storm_fog times: %s" % cycle.fog_density())
	cycle.storm_fog = 1.0
	check(is_equal_approx(cycle.fog_density(), 0.01), "storm_fog 1 leaves it")
	cycle.storm_fog = 3.0
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_density = 0.5
	check(is_equal_approx(cycle.fog_density(), 1.0), "depth fog stops at 1: %s" % cycle.fog_density())
	weather.storm = 0.0
	check(is_equal_approx(cycle.fog_density(), 0.5), "back to its own after the storm")
	await frames(2)
	check(is_equal_approx(env.fog_density, 0.5), "the Environment resource is not touched")
	var empty := WorldEnvironment.new()
	cycle.world_environment = empty
	check(cycle.fog_density() == 0.0, "no Environment: 0")
	cycle.world_environment = null
	empty.free()
	drop_cycle(cycle)


func test_a_kit_palette_in_a_game_scene() -> void:
	var kit_palette := load("res://addons/sky_kit/palettes/earth.tres") as SkyPalette
	var cycle := cycle_in_tree(kit_palette)
	var warned := cycle._get_configuration_warnings()
	check(
		warned.size() == 1 and warned[0].contains("earth.tres") and warned[0].contains("leave palette empty"),
		"a game's scene with the kit's palette is warned: %s" % [warned]
	)
	cycle.palette = kit_palette.duplicate(false)
	warned = cycle._get_configuration_warnings()
	check(
		warned.size() == 1 and warned[0].contains("earth.tres"),
		"made unique without its curves, they are the kit's: %s" % [warned]
	)
	cycle.palette = load("res://addons/sky_kit/palettes/toon.tres") as SkyPalette
	warned = cycle._get_configuration_warnings()
	check(
		warned.size() == 1 and warned[0].contains("toon.tres") and not warned[0].contains("leave palette empty"),
		"another palette of the kit's: no word of leaving it empty (that is earth): %s" % [warned]
	)
	cycle.palette = kit_palette.duplicate(true)
	check(cycle._get_configuration_warnings().is_empty(), "a whole copy is not warned")
	cycle.palette = null
	check(cycle._get_configuration_warnings().is_empty(), "nor its own copy of earth")
	drop_cycle(cycle)
