extends "res://addons/sky_kit/tests/sky_test.gd"

## SkyClouds and SkyRays: the code each style writes, the uniforms it asks for, the deck it casts and
## what the composer does with it. (How they look is the window check: skykit_lab/probe/clouds_shot.gd.)

const CLOUDS_INCLUDE := "res://addons/sky_kit/shaders/layers/sky_clouds.gdshaderinc"
const RAYS_INCLUDE := "res://addons/sky_kit/shaders/layers/sky_rays.gdshaderinc"


func test_each_style_writes_its_own_call() -> void:
	var clouds := SkyClouds.new()
	var calls := {
		SkyClouds.Style.REALISTIC: "skykit_clouds_realistic(",
		SkyClouds.Style.TOON: "skykit_clouds_toon(",
		SkyClouds.Style.PAINTED: "skykit_clouds_painted(",
		SkyClouds.Style.PIXEL: "skykit_clouds_pixel(",
	}
	for style: int in calls:
		clouds.style = style
		var code := clouds._sky_code("clouds_")
		check(code.contains(calls[style]), "style %d calls %s: %s" % [style, calls[style], code])
		for other: int in calls:
			if other != style:
				check(not code.contains(calls[other]), "style %d does not call %s" % [style, calls[other]])
		check(code.contains("skykit_camera.xyz"), "from where the camera is (a global, not POSITION)")
		check(not code.contains("POSITION"), "no POSITION: moving the camera does not re-render the reflections")
		check(not code.contains("{p}") and not code.contains("{cover}"), "every placeholder filled: %s" % code)
		check(
			code.contains("SkyCloudShape(clouds_height, clouds_thickness, clouds_size, (-1.0 - clouds_cover)"),
			"the deck's shape from its uniforms"
		)
	clouds.style = SkyClouds.Style.PIXEL
	check(clouds._sky_code("clouds_").contains("SCREEN_UV"), "pixel snaps to screen pixels")
	check(clouds._sky_include() == CLOUDS_INCLUDE, "its include")
	check(clouds._sky_kind() == SkyLayer.Kind.CLOUDS, "a cloud layer")


func test_uniforms_follow_the_style() -> void:
	var clouds := SkyClouds.new()
	var shared := [
		"height",
		"thickness",
		"size",
		"cover",
		"softness",
		"detail",
		"stretch",
		"drift",
		"pattern",
		"opacity",
		"reach",
		"lit_color",
		"shade_color",
		"sky_tint"
	]
	var only := {
		SkyClouds.Style.REALISTIC: ["light_steps", "silver", "translucency"],
		SkyClouds.Style.TOON: ["bands", "outline", "outline_color"],
		SkyClouds.Style.PAINTED: ["bands", "brush"],
		SkyClouds.Style.PIXEL: ["bands", "pixel_size", "dither"],
	}
	var every := [
		"light_steps", "silver", "translucency", "bands", "outline", "outline_color", "brush", "pixel_size", "dither"
	]
	for style: int in only:
		clouds.style = style
		var uniforms := clouds._sky_uniforms()
		for name: String in shared:
			check(name in uniforms, "style %d has %s" % [style, name])
		for name: String in every:
			check((name in uniforms) == (name in only[style]), "style %d: %s only where it is used" % [style, name])
		var code := clouds._sky_code("clouds_")
		for name: String in uniforms:
			check(code.contains("clouds_" + name), "style %d uses its uniform %s" % [style, name])


func test_cover_from_the_weather() -> void:
	var clouds := SkyClouds.new()
	check(clouds.cover_from == SkyClouds.Cover.WEATHER, "the weather moves its cover unless told not to")
	clouds.cover = 0.3
	check("cover" in clouds._sky_uniforms(), "its own cover is still a uniform: what the weather moves")
	var code := clouds._sky_code("clouds_")
	check(
		code.contains("clouds_size, (-1.0 - clouds_cover), clouds_softness"),
		"-1 - its cover: the weather moves it: %s" % code
	)
	check(is_equal_approx(clouds._sky_deck()[0].z, -1.3), "and so does the deck it casts")
	clouds.cover_from = SkyClouds.Cover.OWN
	clouds.cover = 0.7
	check(clouds._sky_code("clouds_").contains("clouds_size, clouds_cover, clouds_softness"), "its own cover")
	check(is_equal_approx(clouds._sky_deck()[0].z, 0.7), "in the deck too")
	check(is_equal_approx(SkyLayer.deck_cover(0.0, true), -1.0), "a clear deck the weather moves is -1")


func test_deck_it_casts() -> void:
	var clouds := SkyClouds.new()
	clouds.height = 2000.0
	clouds.size = 900.0
	clouds.cover = 0.6
	clouds.softness = 0.3
	clouds.drift = 1.5
	clouds.pattern = 4.0
	clouds.cover_variation = 0.2
	var deck := clouds._sky_deck()
	check(deck.size() == 2, "two vectors")
	check(
		deck[0].is_equal_approx(Vector4(2000.0, 900.0, -1.6, 0.3)),
		"height, size, cover (the weather moves it: -1 - it), softness: %s" % deck[0]
	)
	check(deck[1].is_equal_approx(Vector4(1.5, 4.0, 1.0, 0.2)), "drift, pattern, stretch, variation: %s" % deck[1])
	clouds.casts_shadows = false
	check(clouds._sky_deck().is_empty(), "casts nothing when it does not cast shadows")


func test_reflections() -> void:
	var clouds := SkyClouds.new()
	check(clouds._sky_in_radiance(), "in the reflections by default (an overcast sky lights the world grey)")
	clouds.in_reflections = false
	check(not clouds._sky_in_radiance(), "out of them when asked")
	var recipe := recipe_of([SkyGradient.new(), clouds])
	var code := recipe.shader_code("forward_plus")
	var guard := code.find("if (!sk.cubemap) {")
	check(
		guard >= 0 and guard < code.find("skykit_clouds_realistic("),
		"out of the reflections: only drawn outside the cubemap pass"
	)
	clouds.in_reflections = true
	code = recipe.shader_code("forward_plus")
	check(
		not code.contains("if (!sk.cubemap) {"), "in them: drawn in both passes (the include draws a cheap one there)"
	)


func test_two_decks_stack() -> void:
	var cirrus := SkyClouds.new()
	cirrus.height = 8000.0
	cirrus.casts_shadows = false
	var cumulus := SkyClouds.new()
	var recipe := recipe_of([SkyGradient.new(), cirrus, cumulus])
	check(
		recipe.prefixes("gl_compatibility") == PackedStringArray(["gradient_", "clouds_", "clouds_2_"]),
		"clouds_ and clouds_2_: %s" % recipe.prefixes("gl_compatibility")
	)
	var code := recipe.shader_code("gl_compatibility")
	check(code.count('#include "%s"' % CLOUDS_INCLUDE) == 1, "one include for both")
	check(
		code.contains("uniform float clouds_height") and code.contains("uniform float clouds_2_height"),
		"each its own uniforms"
	)
	check(
		code.contains("SkyCloudShape(clouds_height") and code.contains("SkyCloudShape(clouds_2_height"),
		"each its own call"
	)
	check(
		code.find("SkyCloudShape(clouds_height") < code.find("SkyCloudShape(clouds_2_height"),
		"drawn in the recipe's order (the first is behind)"
	)


func test_composer_takes_the_first_deck_that_casts() -> void:
	var cirrus := SkyClouds.new()
	cirrus.height = 8000.0
	cirrus.casts_shadows = false
	var cumulus := SkyClouds.new()
	cumulus.height = 1700.0
	cumulus.size = 1100.0
	cumulus.cover = 0.55
	cumulus.softness = 0.4
	cumulus.drift = 2.0
	var composer := composer_in_tree(recipe_of([SkyGradient.new(), cirrus, cumulus]))
	await frames(2)
	var deck: Vector4 = SkyGlobals.value(&"skykit_deck")
	check(deck.is_equal_approx(Vector4(1700.0, 1100.0, -1.55, 0.4)), "the cumulus casts: %s" % deck)
	check(is_equal_approx((SkyGlobals.value(&"skykit_deck_shape") as Vector4).x, 2.0), "with its drift")
	cumulus.casts_shadows = false
	await frames(2)
	check((SkyGlobals.value(&"skykit_deck") as Vector4).x == 0.0, "no deck once none casts")
	drop(composer)


func test_rays_code() -> void:
	var rays := SkyRays.new()
	check(rays._sky_kind() == SkyLayer.Kind.EFFECT, "an effect")
	check(rays._sky_include() == RAYS_INCLUDE, "its include")
	check(not rays._sky_in_radiance(), "not in the reflections (shafts belong to the view)")
	var code := rays._sky_code("rays_")
	check(
		code.contains(
			(
				"skykit_rays_draw(sk, skykit_camera.xyz, sk.sun_color, rays_intensity, rays_reach, rays_low_sun, "
				+ "rays_contrast, rays_steps);"
			)
		),
		"the sun light's colour: %s" % code
	)
	rays.colors_from = SkyRays.Colors.OWN
	check("color" in rays._sky_uniforms(), "its own colour is a uniform")
	check(rays._sky_code("rays_").contains("skykit_rgb(rays_color.rgb)"), "made linear: %s" % rays._sky_code("rays_"))
	rays.colors_from = SkyRays.Colors.LIGHT
	check(not "color" in rays._sky_uniforms(), "no colour uniform with the light's")
	var recipe := recipe_of([SkyGradient.new(), SkyClouds.new(), rays])
	var whole := recipe.shader_code("gl_compatibility")
	check(
		whole.find("skykit_clouds_realistic(") < whole.find("skykit_rays_draw("),
		"over the clouds: the shafts are in the air in front of them"
	)


func test_includes_compile_as_text() -> void:
	for path: String in [CLOUDS_INCLUDE, RAYS_INCLUDE]:
		var text := FileAccess.get_file_as_string(path)
		check(not text.is_empty(), "%s reads" % path)
		check(
			text.contains("sky_deck.gdshaderinc") and not text.contains("global uniform"),
			"%s reads the camera from the shared globals and declares none of its own" % path
		)
		var code := PackedStringArray()
		for line in text.split("\n"):
			code.append(line.get_slice("//", 0))
		var bare := "\n".join(code)
		check(not bare.contains("POSITION"), "%s does not use POSITION" % path)
		check(
			not bare.contains("TIME"),
			"%s moves with skykit_wind, not TIME (no re-render of the reflections each frame)" % path
		)
