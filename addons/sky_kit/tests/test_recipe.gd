extends "res://addons/sky_kit/tests/sky_test.gd"

## The shader a recipe writes: its includes, uniforms and lines, what changes it and what does not.


func test_code_of_layers() -> void:
	var recipe := recipe_of([SkyGradient.new(), SkySun.new()])
	var code := recipe.shader_code("forward_plus")
	check(code.begins_with("shader_type sky;"), "a sky shader")
	check(code.contains('#include "res://addons/sky_kit/shaders/sky_common.gdshaderinc"'), "the common include first")
	check(code.contains("sky_gradient.gdshaderinc") and code.contains("sky_sun.gdshaderinc"), "each layer's include")
	check(code.contains("uniform vec4 gradient_top : source_color;"), "a colour is a source_color vec4: %s" % code)
	check(code.contains("uniform float gradient_horizon_size : hint_range(0.05, 4.0);"), "a range keeps its hint")
	check(code.contains("uniform bool sun_below_horizon;"), "a bool")
	check(
		code.contains("skykit_gradient_draw(sk, skykit_rgb(gradient_top.rgb)"),
		"the gradient's line, colours made linear"
	)
	check(code.contains("skykit_sun_draw(sk, sk.sun_color, sun_size"), "the sun takes its light's colour")
	check(code.contains("COLOR = skykit_end(sk);"), "ends through skykit_end")


func test_prefixes_count_repeats() -> void:
	var recipe := recipe_of([SkyGradient.new(), SkySun.new(), SkySun.new()])
	check(
		recipe.prefixes("forward_plus") == PackedStringArray(["gradient_", "sun_", "sun_2_"]),
		"a second sun is sun_2_: %s" % recipe.prefixes("forward_plus")
	)
	var values := recipe.values("forward_plus")
	check(values.has(&"sun_2_size") and values.has(&"sun_size"), "both suns' values")


func test_values_only_change_values() -> void:
	var sun := SkySun.new()
	var recipe := recipe_of([SkyGradient.new(), sun])
	var code := recipe.shader_code("forward_plus")
	var changes := [0]
	recipe.changed.connect(func() -> void: changes[0] += 1)
	sun.size = 5.0
	check(changes[0] == 1, "a layer's change is the recipe's")
	check(recipe.shader_code("forward_plus") == code, "a value does not change the code")
	check(recipe.values("forward_plus")[&"sun_size"] == 5.0, "it changes the value")
	sun.colors_from = SkySun.Colors.OWN
	check(recipe.shader_code("forward_plus") != code, "a switch that changes what it draws changes the code")
	check(recipe.values("forward_plus").has(&"sun_color"), "and brings its colour")


func test_disabled_and_detail() -> void:
	var sun := SkySun.new()
	var recipe := recipe_of([SkyGradient.new(), sun])
	sun.enabled = false
	var code := recipe.shader_code("forward_plus")
	check(not code.contains("sky_sun"), "a layer switched off is not compiled")
	check(recipe.prefixes("forward_plus") == PackedStringArray(["gradient_"]), "nor named")
	check(not code.contains("if (!sk.cubemap)"), "smooth layers draw in the reflections too")


func test_day_colors() -> void:
	var gradient := SkyGradient.new()
	gradient.colors_from = SkyGradient.Colors.DAY
	var recipe := recipe_of([gradient])
	var code := recipe.shader_code("forward_plus")
	check(
		code.contains("skykit_day_top.rgb") and not code.contains("gradient_top"),
		"the day palette's colours, not its own"
	)
	check(not recipe.values("forward_plus").has(&"gradient_top"), "no uniform for them")


func test_gradient_and_curve_become_textures() -> void:
	var layer := SkyLayer.new()
	check(layer.sky_name() == "layer", "the base class's name")
	var gradient := SkyGradient.new()
	check(gradient.sky_name() == "gradient", "a layer's name drops Sky")
	check(gradient.uniform_line("top", "x_") == "uniform vec4 x_top : source_color;", "a uniform line")
	check(gradient.uniform_line("colors_from", "x_") == "uniform int x_colors_from;", "an enum is an int")


func test_add_remove_and_let_go() -> void:
	var recipe := recipe_of([SkyGradient.new()])
	var heard := [0]
	recipe.changed.connect(func() -> void: heard[0] += 1)
	var sun := SkySun.new()
	recipe.add_layer(sun)
	check(recipe.layers.back() == sun and heard[0] == 1, "add_layer: on top, and heard")
	var haze := SkyHaze.new()
	recipe.add_layer(haze, 0)
	check(recipe.layers.front() == haze, "add_layer at a place")
	sun.size = 5.0
	check(heard[0] == 3, "an added layer's changes are heard: %d" % heard[0])
	recipe.remove_layer(haze)
	check(not recipe.layers.has(haze) and heard[0] == 4, "remove_layer")
	haze.height = 20.0
	check(heard[0] == 4, "a removed layer is no longer heard: %d" % heard[0])
	# Used from another script (this one), then let go: nothing kept alive.
	recipe.shader_code("forward_plus")
	recipe.drawn("gl_compatibility")
	var gone_recipe := weakref(recipe)
	var gone_layer := weakref(sun)
	recipe = null
	sun = null
	check(gone_recipe.get_ref() == null and gone_layer.get_ref() == null, "a recipe and its layers are freed when let go")


func test_layers_put_in_place_are_heard() -> void:
	# The editor's Make Unique (Recursive) copies a recipe, then puts copies of its layers in the copy's array in place.
	var kit_sun := SkySun.new()
	var recipe := recipe_of([SkyGradient.new(), kit_sun])
	check(not recipe._sky_hear_layers(), "an array set through the setter is already heard")
	var heard := [0]
	recipe.changed.connect(func() -> void: heard[0] += 1)
	var copy := SkySun.new()
	recipe.layers[1] = copy
	copy.size = 5.0
	check(heard[0] == 0, "a layer put in place is not heard by itself")
	check(recipe._sky_hear_layers(), "the array changed since it was last heard")
	check(heard[0] == 1, "and the recipe says so (every composer that draws it): %d" % heard[0])
	check(not recipe._sky_hear_layers() and heard[0] == 1, "once")
	copy.size = 6.0
	check(heard[0] == 2, "then its changes are the recipe's: %d" % heard[0])
	kit_sun.size = 7.0
	check(heard[0] == 2, "and the layer it replaced is no longer heard: %d" % heard[0])
	recipe.layers = recipe.layers.duplicate()
	kit_sun.size = 8.0
	copy.size = 9.0
	check(heard[0] == 4, "a new array after it: the same layers heard once each: %d" % heard[0])
	# A layer taken out in place is not kept alive by the recipe.
	recipe.layers.erase(copy)
	recipe._sky_hear_layers()
	var gone := weakref(copy)
	copy = null
	check(gone.get_ref() == null, "a layer taken out in place is freed when let go")
	recipe.layers.append(null)
	check(recipe._sky_hear_layers() and not recipe._sky_hear_layers(), "a null in the array is heard once")
