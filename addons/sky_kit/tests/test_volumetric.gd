extends "res://addons/sky_kit/tests/sky_test.gd"

## SkyVolumetric and SkyCloudPass: the sky's code in each renderer (the lower-resolution pass, the
## fallback), the deck, the noise, the costs, and the pass's shader and how it finds its clouds. (The
## clouds themselves are drawn by the window check: skykit_lab/probe/volumetric_shot.gd.)


func test_half_res_pass_in_forward_plus() -> void:
	var clouds := SkyVolumetric.new()
	var recipe := recipe_of([SkyAtmosphere.new(), SkySun.new(), clouds])
	var code := recipe.shader_code("forward_plus")
	check(code.contains("render_mode use_half_res_pass;"), "half resolution asks for the sky's half-res pass")
	check(not code.contains("use_quarter_res_pass"), "and only that one")
	check(code.contains("if (AT_HALF_RES_PASS) {"), "the pass has its own branch")
	check(code.contains("skykit_volumetric_over(sub, sk, "), "the clouds draw in the pass")
	check(code.contains("HALF_RES_COLOR.a"), "the main pass lays the pass over the sky")
	check(not code.contains("skykit_volumetric_draw("), "and does not march them again")
	check(
		code.contains("render_mode") and code.find("render_mode") > code.find("shader_type sky;"),
		"render_mode after shader_type"
	)
	code = recipe.shader_code("mobile")
	check(
		not code.contains("render_mode") and code.contains("skykit_volumetric_draw(sk, "),
		"Mobile: every pixel (its pass has a 2-bit alpha)"
	)
	clouds.resolution = SkyVolumetric.Resolution.QUARTER
	code = recipe.shader_code("forward_plus")
	check(
		code.contains("render_mode use_quarter_res_pass;") and code.contains("QUARTER_RES_COLOR.a"),
		"quarter resolution"
	)
	clouds.resolution = SkyVolumetric.Resolution.FULL
	code = recipe.shader_code("forward_plus")
	check(not code.contains("render_mode") and not code.contains("AT_HALF_RES_PASS"), "full resolution has no pass")
	check(code.contains("skykit_volumetric_draw(sk, "), "it draws with the rest of the sky")


func test_in_the_reflections() -> void:
	var recipe := recipe_of([SkyAtmosphere.new(), SkySun.new(), SkyVolumetric.new(), SkyRays.new()])
	for renderer in ["forward_plus", "mobile"]:
		var code := recipe.shader_code(renderer)
		var radiance := code.find("skykit_volumetric_radiance(sk, ")
		check(radiance > 0, "%s: the reflections march the clouds too" % renderer)
		check(
			code.rfind("if (sk.cubemap) {", radiance) > code.find("skykit_sun_draw("),
			"%s: over the sun, in its own cubemap branch" % renderer
		)
		check(
			code.find("} else {", radiance) < code.find("skykit_rays_draw("),
			"%s: the rest of the sky goes on after it" % renderer
		)


func test_without_a_pass_the_code_is_as_before() -> void:
	var code := recipe_of([SkyAtmosphere.new(), SkySun.new()]).shader_code("forward_plus")
	check(not code.contains("render_mode") and not code.contains("RES_PASS"), "a sky with no pass has no pass branches")


func test_compatibility_falls_back_or_draws() -> void:
	var clouds := SkyVolumetric.new()
	var recipe := recipe_of([SkyAtmosphere.new(), clouds])
	var code := recipe.shader_code("gl_compatibility")
	check(clouds._sky_fallback() == null, "Compatibility: marched by default, no fallback")
	check(
		code.contains("skykit_volumetric_draw(sk, ") and not code.contains("render_mode"),
		"marched at full resolution (Compatibility has no pass)"
	)
	check(code.contains("compatibility_steps"), "with their own steps there")
	clouds.on_compatibility = SkyVolumetric.OnCompatibility.FALLBACK
	code = recipe.shader_code("gl_compatibility")
	check(not code.contains("skykit_volume"), "FALLBACK: no volumetric code")
	check(code.contains("skykit_clouds_realistic("), "2D clouds instead")
	var flat := clouds._sky_fallback() as SkyClouds
	check(flat != null and flat.style == SkyClouds.Style.REALISTIC, "the fallback is a realistic SkyClouds")
	check(
		is_equal_approx(flat.height, clouds.bottom) and is_equal_approx(flat.size, clouds.size),
		"at their height and size"
	)
	check(
		is_equal_approx(flat.cover, clouds.cover) and flat.casts_shadows == clouds.casts_shadows,
		"with their cover and shadows"
	)
	clouds.bottom = 2400.0
	check(is_equal_approx((clouds._sky_fallback() as SkyClouds).height, 2400.0), "and it follows them")


func test_the_deck_it_casts() -> void:
	var clouds := SkyVolumetric.new()
	clouds.bottom = 1000.0
	clouds.thickness = 3000.0
	clouds.size = 2500.0
	clouds.cover = 0.35
	clouds.softness = 0.5
	clouds.drift = 0.8
	clouds.pattern = 2.0
	clouds.cover_variation = 0.25
	var deck := clouds._sky_deck()
	check(
		deck.size() == 2 and deck[0] == Vector4(1900.0, 2500.0, -1.35, 0.5),
		"the deck a third of the way up: %s" % [deck]
	)
	check(deck[1] == Vector4(0.8, 2.0, 1.0, 0.25), "its drift, pattern and variation, round (no stretch)")
	check(is_equal_approx(clouds._sky_deck()[0].z, -1.35), "the weather moves its cover: -1 - the cover")
	check(clouds.volume_code("p_").contains("p_size, (-1.0 - p_cover), p_softness"), "in the shader too")
	clouds.cover_from = SkyVolumetric.Cover.OWN
	check(is_equal_approx(clouds._sky_deck()[0].z, 0.35), "its own cover, whatever the weather")
	check(clouds.volume_code("p_").contains("p_size, p_cover, p_softness"), "in the shader too")
	check(clouds._sky_uniforms().has("cover"), "a uniform either way")
	clouds.casts_shadows = false
	check(clouds._sky_deck().is_empty(), "no shadows: no deck")


func test_noise_is_a_3d_texture() -> void:
	var clouds := SkyVolumetric.new()
	check(clouds.uniform_line("noise", "p_").begins_with("uniform sampler3D p_noise"), "a sampler3D")
	var texture := clouds.uniform_value("noise") as Texture3D
	check(texture != null, "the kit's noise when none is set")
	check(SkyVolumetric.new().uniform_value("noise") == texture, "made once for every layer")
	check(
		texture.resource_path == SkyVolumetric.NOISE and texture.has_mipmaps() and texture.get_depth() == 64,
		"the shipped one, 64 deep, with mipmaps"
	)
	var own := NoiseTexture3D.new()
	clouds.noise = own
	check(clouds.uniform_value("noise") == own, "a noise of its own wins")


func test_every_uniform_in_the_code_is_declared() -> void:
	var clouds := SkyVolumetric.new()
	var declared := clouds._sky_uniforms()
	var used := RegEx.create_from_string("p_(\\w+)")
	for found in used.search_all(clouds.volume_code("p_")):
		check(declared.has(found.get_string(1)), "%s is a uniform" % found.get_string(1))
	for property in declared:
		check(not clouds.uniform_line(property, "p_").is_empty(), "%s has a declaration" % property)


func test_quality_presets() -> void:
	var clouds := SkyVolumetric.new()
	clouds.quality = SkyVolumetric.Quality.LOW
	check(clouds.steps == 24 and clouds.light_steps == 3, "LOW: 24 and 3")
	check(clouds.resolution == SkyVolumetric.Resolution.QUARTER, "LOW: a quarter of the pixels")
	clouds.quality = SkyVolumetric.Quality.ULTRA
	check(clouds.steps == 96 and clouds.resolution == SkyVolumetric.Resolution.FULL, "ULTRA: 96, every pixel")
	clouds.quality = SkyVolumetric.Quality.HIGH
	check(
		clouds.steps == 64 and clouds.quality == SkyVolumetric.Quality.HIGH, "HIGH stays HIGH while it sets its numbers"
	)
	clouds.steps = 80
	check(clouds.quality == SkyVolumetric.Quality.CUSTOM, "a cost changed by hand is CUSTOM")
	check(clouds.steps == 80, "and keeps it")
	clouds.quality = SkyVolumetric.Quality.CUSTOM
	check(clouds.steps == 80, "CUSTOM changes nothing")


func test_pass_shader_code() -> void:
	var clouds := SkyVolumetric.new()
	var code := SkyCloudPass.shader_code([clouds])
	check(code.contains("shader_type spatial;"), "a spatial shader")
	check(code.contains("depth_test_disabled") and code.contains("blend_mix"), "over everything, unpremultiplied")
	check(code.contains('#include "res://addons/sky_kit/shaders/sky_cloud_pass.gdshaderinc"'), "it includes the pass")
	check(
		code.contains("uniform sampler3D cloud_noise") and code.contains("uniform float cloud_bottom"),
		"the clouds' uniforms"
	)
	check(
		(
			code.contains("skykit_cloud_pass(camera, dir, reach, ")
			and code.contains("SkyVolume deck_1 = " + clouds.volume_code("cloud_", false))
		),
		"the same clouds"
	)
	check(not code.contains("if (dir.y >= 0.0)"), "one deck: no order to choose")
	check(
		code.contains("int where = skykit_cloud_pass_where(camera, dir, reach, deck_1);"),
		"it finds where the ray meets the deck"
	)
	check(
		code.contains("where == 2 || !skykit_cloud_pass_buffer || !skykit_cloud_buffer_read(dir, camera, clouds)"),
		"past every deck it reads a SkyCloudBuffer, if there is one"
	)
	check(SkyCloudPass.shader_code([]).contains("discard;"), "no clouds: it draws nothing")
	var high := SkyVolumetric.new()
	high.bottom = 6000.0
	high.thickness = 800.0
	code = SkyCloudPass.shader_code([high, clouds])
	check(
		code.contains("uniform float cloud_bottom") and code.contains("uniform float cloud_2_bottom"),
		"two decks: two sets of uniforms"
	)
	check(code.contains("int where = max(skykit_cloud_pass_where("), "and looks where each deck is")
	var up := code.find("if (dir.y >= 0.0) {")
	var down := code.find("} else {", up)
	check(up > 0 and down > up, "and an order for each way the ray goes")
	# Front to back: looking up the low deck (cloud_2_) first, looking down the high one.
	check(
		code.find("cloud_2_noise", up) < code.find("cloud_noise", up) and code.find("cloud_noise", up) < down,
		"looking up, the low deck first"
	)
	check(code.find("cloud_noise", down) < code.find("cloud_2_noise", down), "looking down, the high one")
	check(code.contains("if (clouds.a < 0.995) {"), "and the one behind only where the pixel is not covered yet")
	var include := FileAccess.get_file_as_string(SkyCloudPass.INCLUDE)
	check(
		(
			include.contains("hint_depth_texture")
			and include.contains("vec4 skykit_cloud_pass(")
			and include.contains("int skykit_cloud_pass_where(")
		),
		"the include reads the depth"
	)


func test_pass_finds_and_follows_the_composers_clouds() -> void:
	var clouds := SkyVolumetric.new()
	var composer := composer_in_tree(recipe_of([SkyAtmosphere.new(), SkySun.new(), clouds]))
	var pass_node := SkyCloudPass.new()
	composer.get_parent().add_child(pass_node)
	await frames(2)
	check(pass_node.drawn_clouds() == [clouds], "it draws the composer's clouds")
	var material := pass_node.material()
	check(material != null and material.shader.code == SkyCloudPass.shader_code([clouds]), "its shader is theirs")
	check(is_equal_approx(material.get_shader_parameter(&"cloud_bottom"), clouds.bottom), "with their numbers")
	clouds.bottom = 2222.0
	check(is_equal_approx(material.get_shader_parameter(&"cloud_bottom"), 2222.0), "a change reaches it")
	check(material.get_shader_parameter(&"cloud_noise") is Texture3D, "and the noise")
	pass_node.steps = 40
	check(material.get_shader_parameter(&"skykit_cloud_pass_steps") == 40, "its own steps")
	pass_node.vary_each_frame = true
	check(material.get_shader_parameter(&"skykit_cloud_pass_vary") == true, "a grain that changes each frame, for TAA")
	check(material.shader.code.contains("(-1.0 - cloud_cover)"), "the weather moves their cover")
	clouds.cover_from = SkyVolumetric.Cover.OWN
	check(
		not material.shader.code.contains("(-1.0 - cloud_cover)"), "a change of the cover's source rewrites the shader"
	)
	check(not pass_node.is_drawing(), "headless: nothing drawn")
	pass_node._renderer = "gl_compatibility"
	check(
		pass_node._get_configuration_warnings().is_empty(),
		"Compatibility marches them too: %s" % [pass_node._get_configuration_warnings()]
	)
	clouds.on_compatibility = SkyVolumetric.OnCompatibility.FALLBACK
	var warned := pass_node._get_configuration_warnings()
	check(
		warned.size() == 1 and warned[0].contains("FALLBACK"),
		"Compatibility with a fallback is warned of: %s" % [warned]
	)
	clouds.on_compatibility = SkyVolumetric.OnCompatibility.DRAW
	var twin := SkyCloudPass.new()
	composer.get_parent().add_child(twin)
	await frames(1)
	var warnings := twin._get_configuration_warnings()
	check(
		warnings.size() == 1 and warnings[0].contains("same clouds"), "two passes on the same clouds: %s" % [warnings]
	)
	var own := SkyVolumetric.new()
	twin.clouds = own
	check(twin.drawn_clouds() == [own] and twin._get_configuration_warnings().is_empty(), "clouds of its own win")
	drop(composer)


func test_pass_draws_every_deck() -> void:
	var low := SkyVolumetric.new()
	var high := SkyVolumetric.new()
	high.bottom = 6000.0
	var composer := composer_in_tree(recipe_of([SkyAtmosphere.new(), high, low]))
	var pass_node := SkyCloudPass.new()
	composer.get_parent().add_child(pass_node)
	await frames(2)
	check(pass_node.drawn_clouds() == [high, low], "every deck of the composer's recipe")
	var material := pass_node.material()
	check(is_equal_approx(material.get_shader_parameter(&"cloud_2_bottom"), low.bottom), "each with its numbers")
	high.enabled = false
	check(material.shader.code == SkyCloudPass.shader_code([low]), "a deck turned off leaves the shader")
	check(
		is_equal_approx(material.get_shader_parameter(&"cloud_bottom"), low.bottom),
		"and the one left takes the first uniforms"
	)
	drop(composer)


func test_pass_warns_without_clouds() -> void:
	var pass_node := SkyCloudPass.new()
	tree.root.add_child(pass_node)
	await frames(1)
	var warnings := pass_node._get_configuration_warnings()
	check(
		pass_node.drawn_clouds().is_empty() and warnings.size() == 1 and warnings[0].contains("No volumetric clouds"),
		"no clouds is warned of: %s" % [warnings]
	)
	check(pass_node.material().shader.code.contains("discard;"), "and it draws nothing")
	tree.root.remove_child(pass_node)
	pass_node.free()
