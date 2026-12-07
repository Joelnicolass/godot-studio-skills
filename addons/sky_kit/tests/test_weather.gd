extends "res://addons/sky_kit/tests/sky_test.gd"

## SkyForecast and SkyWeather: the cover and the storm over time, lightning the same for the same seed
## and seconds, the globals and the flash light, the seed rule. SkyLightning's code.


func storm_forecast(seed: int) -> SkyForecast:
	var f := SkyForecast.new()
	f.strike_seed = seed
	f.set_now(0.9, 1.0)
	return f


func test_cover_and_storm_change_smoothly() -> void:
	var f := SkyForecast.new()
	f.set_now(0.2, 0.0)
	f.time = 100.0
	f.change_to(1.0, 0.8, 20.0)
	check(is_equal_approx(f.cover(), 0.2) and is_equal_approx(f.storm(), 0.0), "it starts where it was")
	f.advance(10.0)
	check(
		is_equal_approx(f.cover(), 0.6) and is_equal_approx(f.storm(), 0.4), "halfway: %s %s" % [f.cover(), f.storm()]
	)
	check(f.cover_at(102.0) < f.cover_at(110.0) and f.cover_at(110.0) < f.cover_at(118.0), "it only goes one way")
	f.advance(15.0)
	check(is_equal_approx(f.cover(), 1.0) and is_equal_approx(f.storm(), 0.8), "and stays there")
	f.change_to(0.0, 0.0, 10.0, 200.0)
	check(is_equal_approx(f.cover_at(150.0), 1.0), "a change set to start later waits: %s" % f.cover_at(150.0))
	check(is_equal_approx(f.cover_at(210.0), 0.0), "then happens")
	f.set_now(0.5, 0.5)
	check(f.cover_at(0.0) == 0.5 and f.cover_at(1e6) == 0.5, "set_now is at once and stays")
	f.time = 300.0
	f.change_to(1.0, 1.0, 20.0)
	f.advance(5.0)
	var ramp := f.cover_at(308.0)
	f.change_to(0.0, 0.0, 4.0, 310.0)
	check(is_equal_approx(f.cover_at(308.0), ramp), "a later change lets the one running go on: %s" % f.cover_at(308.0))
	check(f.cover_at(309.9) > f.cover_at(308.0), "until it starts")
	check(is_equal_approx(f.cover_at(314.0), 0.0) and is_equal_approx(f.storm_at(314.0), 0.0), "then it happens")


func test_lightning_is_the_same_for_the_same_seed() -> void:
	var a := storm_forecast(42)
	var b := storm_forecast(42)
	var c := storm_forecast(43)
	var strikes_a := a.strikes_between(0.0, 600.0)
	var strikes_b := b.strikes_between(0.0, 600.0)
	check(strikes_a.size() > 0, "a full storm throws lightning")
	check(strikes_a == strikes_b, "the same seed, the same strikes")
	check(c.strikes_between(0.0, 600.0) != strikes_a, "another seed, others")
	var minutes := strikes_a.size() / 10.0
	check(minutes > 3.0 and minutes < 9.0, "about strikes_per_minute (6): %s a minute" % minutes)
	var halves := a.strikes_between(0.0, 300.0) + a.strikes_between(300.0, 600.0)
	check(halves == strikes_a, "the strikes of a span do not depend on how it is cut")
	var late := storm_forecast(42)
	late.set_elapsed(250.0)
	check(
		late.flash_at(strikes_a[5]["start"] + 0.02) == a.flash_at(strikes_a[5]["start"] + 0.02),
		"a clock set late sees the same flash"
	)
	var calm := SkyForecast.new()
	calm.strike_seed = 42
	check(calm.strikes_between(0.0, 600.0).is_empty(), "no storm, no lightning")
	calm.set_now(0.9, 0.3)
	check(calm.strikes_between(0.0, 600.0).is_empty(), "nor under lightning_from")


func test_a_strike() -> void:
	var f := storm_forecast(7)
	var all := f.strikes_between(0.0, 900.0)
	var ok := true
	for strike in all:
		var toward: Vector3 = strike["toward"]
		var far: float = strike["distance"]
		if not is_equal_approx(toward.length(), 1.0) or toward.y <= 0.0 or far < f.near_m or far > f.far_m:
			ok = false
		if int(strike["pulses"]) < 1 or int(strike["pulses"]) > SkyForecast.MAX_PULSES:
			ok = false
	check(ok, "unit, over the horizon, between near and far, 1 to 4 pulses")
	var one: Dictionary = all[0]
	var start: float = one["start"]
	check(f.brightness(one, start - 0.01) == 0.0, "dark before it")
	check(f.brightness(one, start + 0.015) > 0.3, "bright at once: %s" % f.brightness(one, start + 0.015))
	check(f.brightness(one, start + 1.9) < 0.01, "gone in two seconds")
	var flash := f.flash_at(start + 0.015)
	var toward: Vector3 = one["toward"]
	check(Vector3(flash.x, flash.y, flash.z).normalized().is_equal_approx(toward), "the flash is toward it")
	check(
		is_equal_approx(Vector3(flash.x, flash.y, flash.z).length(), 1.0 + float(one["distance"]) / 1000.0),
		"its length is 1 + km"
	)
	check(is_equal_approx(SkyForecast.thunder_delay(686.0), 2.0), "thunder at the speed of sound")
	var near := f.strike(Vector3(1.0, 0.2, 0.0), 500.0)
	check(
		near["distance"] == 500.0 and (near["toward"] as Vector3).is_equal_approx(Vector3(1.0, 0.2, 0.0).normalized()),
		"a strike of the game's own"
	)
	check(f.flash().w > 0.5, "flashes now: %s" % f.flash())


func test_weather_node() -> void:
	var holder := Node3D.new()
	var light := DirectionalLight3D.new()
	light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	holder.add_child(light)
	var weather := SkyWeather.new()
	weather.rng_seed = 9
	weather.cover = 0.8
	weather.storm = 1.0
	weather.strikes_per_minute = 300.0
	weather.flash_light = light
	holder.add_child(weather)
	tree.root.add_child(holder)
	var heard := []
	weather.struck.connect(
		func(toward: Vector3, distance: float, thunder_in: float) -> void: heard.append([toward, distance, thunder_in])
	)
	var flashed := false
	var start := Time.get_ticks_msec()
	while heard.size() < 2 and Time.get_ticks_msec() - start < 3000:
		await frames(1)
		flashed = flashed or light.visible
	check(heard.size() >= 2, "strikes heard while it runs: %d" % heard.size())
	if not heard.is_empty():
		var toward: Vector3 = heard[0][0]
		check(is_equal_approx(toward.length(), 1.0) and absf(toward.y) < 1e-6, "toward where it fell, level")
		check(is_equal_approx(heard[0][2], heard[0][1] / SkyForecast.SOUND_MPS), "and when its thunder comes")
	check(flashed, "the flash light flashed")
	var weather_global: Vector4 = SkyGlobals.value(&"skykit_weather")
	check(
		is_equal_approx(weather_global.x, 0.8) and is_equal_approx(weather_global.y, 1.0),
		"skykit_weather: %s" % weather_global
	)
	check(weather.forecast.strike_seed == 9, "rng_seed seeds it")
	check(weather._get_configuration_warnings().is_empty(), "no warnings: %s" % weather._get_configuration_warnings())
	weather.running = false
	weather.storm = 0.0
	weather.time += 10.0
	await frames(2)
	check(not light.visible, "the flash light is hidden between flashes")
	weather.strike()
	await frames(1)
	var flash: Vector4 = SkyGlobals.value(&"skykit_flash")
	check(flash.w > 0.0 or heard.size() >= 3, "strike() flashes at once: %s" % flash)
	light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY
	check(not weather._get_configuration_warnings().is_empty(), "a flash light that shows in the sky is warned of")
	holder.get_parent().remove_child(holder)
	weather_global = SkyGlobals.value(&"skykit_weather")
	check(
		weather_global == Vector4(0.5, 0.0, 0.0, 0.0), "out of the tree: calm, every deck as set (%s)" % weather_global
	)
	holder.free()


func test_each_strike_told_once() -> void:
	var weather := SkyWeather.new()
	weather.rng_seed = 4
	tree.root.add_child(weather)
	var heard: Array[float] = []
	weather.struck.connect(func(_toward: Vector3, distance: float, _in: float) -> void: heard.append(distance))
	weather.strike(Vector3.FORWARD, 900.0)
	await frames(3)
	check(heard == [900.0], "strike(): told once, at once: %s" % [heard])
	# The clock moved by hand (running off) and told as _process does.
	weather.running = false
	weather.storm = 1.0
	weather.strikes_per_minute = 600.0
	var f := weather.forecast
	var natural := func(from: float, to: float) -> int:
		return f.strikes_between(from, to).filter(func(s: Dictionary) -> bool: return int(s["key"]) >= 0).size()
	heard.clear()
	f.time = 0.0
	weather._heard = 0.0
	f.time = 1.5  # a sync a little ahead
	f.advance(0.1)
	weather._tell_strikes(1.5)
	check(heard.size() == natural.call(0.0, 1.6), "a sync a little ahead tells what it jumped: %d" % heard.size())
	f.time = 1.0  # a sync a little back
	f.advance(0.1)
	weather._tell_strikes(1.0)
	check(heard.size() == natural.call(0.0, 1.6), "a sync back tells nothing twice: %d" % heard.size())
	f.advance(2.0)
	weather._tell_strikes(1.1)
	check(heard.size() == natural.call(0.0, 3.1), "and goes on from where it told: %d" % heard.size())
	var before := heard.size()
	f.time = 100.0  # a loaded game
	f.advance(0.1)
	weather._tell_strikes(100.0)
	check(heard.size() - before == natural.call(100.0, 100.1), "a far jump starts over: %d" % (heard.size() - before))
	weather.free()


func test_seed_rule() -> void:
	var a := SkyWeather.new()
	var b := SkyWeather.new()
	check(a.forecast.strike_seed != b.forecast.strike_seed, "rng_seed 0: a seed of its own each")
	var match_rng := RandomNumberGenerator.new()
	match_rng.seed = 1234
	var expected := RandomNumberGenerator.new()
	expected.seed = 1234
	a.rng = match_rng
	check(a.forecast.strike_seed == expected.randi(), "the match's rng gives the seed")
	var state := match_rng.state
	a.rng_seed = 77
	check(match_rng.state == state and a.forecast.strike_seed != 77, "rng_seed does not touch an assigned rng")
	a.rng = null
	check(a.forecast.strike_seed == 77, "back to rng_seed")
	a.free()
	b.free()


func test_lightning_layer_code() -> void:
	var recipe := recipe_of([SkyGradient.new(), SkyLightning.new()])
	var code := recipe.shader_code("gl_compatibility")
	check(code.contains("sky_lightning.gdshaderinc"), "its include")
	check(code.contains("uniform int lightning_branches"), "an int")
	check(
		code.contains("skykit_lightning_draw(sk, skykit_rgb(lightning_color.rgb), lightning_energy"),
		"its line, the colour linear"
	)
	check(SkyLightning.new()._sky_kind() == SkyLayer.Kind.EFFECT, "an effect")
	check(not SkyLightning.new()._sky_in_radiance(), "not in the reflections")


func test_overcast() -> void:
	check(SkyForecast.overcast(0.0) == 0.0 and SkyForecast.overcast(0.5) == 0.0, "a cover of 0.5 or less: none")
	check(is_equal_approx(SkyForecast.overcast(0.75), 0.5), "half way at 0.75")
	check(SkyForecast.overcast(1.0) == 1.0 and SkyForecast.overcast(2.0) == 1.0, "1 at a cover of 1")
