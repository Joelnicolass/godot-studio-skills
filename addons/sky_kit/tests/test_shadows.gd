extends "res://addons/sky_kit/tests/sky_test.gd"

## SkyCloudShadows: what it writes, when its pass would draw, its warnings. (The pass itself is drawn
## by the window check: skykit_lab/probe/weather_shadows.gd.)


func test_writes_the_shadows_global() -> void:
	var shadows := SkyCloudShadows.new()
	shadows.darkness = 0.7
	shadows.reach = 2500.0
	tree.root.add_child(shadows)
	await frames(2)
	var written: Vector4 = SkyGlobals.value(&"skykit_shadows")
	check(is_equal_approx(written.x, 0.7) and is_equal_approx(written.y, 2500.0), "darkness and reach: %s" % written)
	# Headless: no pass, so the shaders that include sky_shadows.gdshaderinc draw them.
	check(written.z == 0.0, "no pass headless: the include draws them")
	check(not shadows.is_drawing(), "and nothing is drawn")
	shadows.darkness = 0.2
	await frames(1)
	check(is_equal_approx((SkyGlobals.value(&"skykit_shadows") as Vector4).x, 0.2), "a change reaches the global")
	# As if its pass drew (with a display), then it leaves.
	SkyGlobals.write(&"skykit_shadows", Vector4(0.2, 2500.0, 1.0, 0.0), {})
	tree.root.remove_child(shadows)
	check((SkyGlobals.value(&"skykit_shadows") as Vector4).z == 0.0, "out of the tree: no pass, the include draws them")
	shadows.free()


func test_warns_without_a_deck() -> void:
	var shadows := SkyCloudShadows.new()
	SkyGlobals.write(&"skykit_deck", Vector4.ZERO, {})
	tree.root.add_child(shadows)
	var warnings := shadows._get_configuration_warnings()
	check(warnings.size() == 1 and warnings[0].contains("No cloud deck"), "no deck is warned of: %s" % warnings)
	SkyGlobals.write(&"skykit_deck", Vector4(1500.0, 800.0, 0.5, 0.3), {})
	check(shadows._get_configuration_warnings().is_empty(), "a deck is enough")
	SkyGlobals.write(&"skykit_deck", Vector4.ZERO, {})
	tree.root.remove_child(shadows)
	shadows.free()


func test_shader_files_compile_as_text() -> void:
	var pass_shader := load("res://addons/sky_kit/shaders/sky_cloud_shadows.gdshader") as Shader
	check(
		pass_shader != null and pass_shader.code.contains("blend_premul_alpha"), "the pass only darkens (premultiplied)"
	)
	check(pass_shader.code.contains("hint_depth_texture"), "it reads the depth")
	var include := FileAccess.get_file_as_string("res://addons/sky_kit/shaders/sky_shadows.gdshaderinc")
	for name in ["skykit_cloud_light(", "skykit_cloud_light_at(", "skykit_cloud_shade(", "skykit_cloud_shade_view("]:
		check(include.contains("float " + name), "the include has %s" % name)
