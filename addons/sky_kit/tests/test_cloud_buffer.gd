extends "res://addons/sky_kit/tests/sky_test.gd"

## SkyCloudBuffer: its march's shader, the clouds it follows, its viewports and what it writes each
## frame, its warnings, and how the sky and a SkyCloudPass read it. (The buffer itself is drawn by
## the window check: skykit_lab/probe/volumetric_shot.gd --buffer.)


func test_march_shader_code() -> void:
	var clouds := SkyVolumetric.new()
	var code := SkyCloudBuffer.shader_code([clouds])
	check(code.contains("shader_type canvas_item;") and code.contains("blend_disabled"), "a 2D shader that writes")
	check(code.contains('#include "%s"' % SkyCloudBuffer.MARCH_INCLUDE), "it includes the march")
	check(
		code.contains("uniform sampler3D cloud_noise") and code.contains("uniform float cloud_bottom"),
		"the clouds' uniforms, with the pass's prefixes"
	)
	check(not code.contains("source_color"), "colours set in linear light by the buffer")
	check(code.contains("skykit_cloud_buffer_ray(UV, dir, jitter, pixel_angle);"), "each pixel finds its ray")
	check(
		code.contains(
			(
				"skykit_volume_clouds(skykit_buffer_camera, dir, 1e9, jitter, pixel_angle, cloud_noise, "
				+ clouds.volume_code("cloud_", false)
			)
		),
		"the same clouds as the sky, to the end of the ray"
	)
	check(code.contains("COLOR = skykit_cloud_buffer_encode(clouds);"), "kept as the buffer keeps them")
	check(not code.contains("if (dir.y >= 0.0)"), "one deck: no order to choose")
	var high := SkyVolumetric.new()
	high.bottom = 6000.0
	code = SkyCloudBuffer.shader_code([high, clouds])
	var up := code.find("if (dir.y >= 0.0) {")
	var down := code.find("} else {", up)
	check(up > 0 and down > up, "two decks: an order for each way the ray goes")
	check(
		code.find("cloud_2_noise", up) < code.find("cloud_noise", up) and code.find("cloud_noise", up) < down,
		"looking up, the low deck first"
	)
	check(code.find("cloud_noise", down) < code.find("cloud_2_noise", down), "looking down, the high one")
	check(code.contains("if (clouds.a < 0.995) {"), "and the one behind only where the pixel is not covered yet")
	code = SkyCloudBuffer.shader_code([])
	check(
		not code.contains("skykit_volume_clouds(") and code.contains("COLOR = skykit_cloud_buffer_encode(clouds);"),
		"no clouds: an empty buffer"
	)


func test_follows_the_composers_clouds_headless() -> void:
	var clouds := SkyVolumetric.new()
	clouds.base_color = Color(0.5, 0.5, 0.5)
	var composer := composer_in_tree(recipe_of([SkyAtmosphere.new(), SkySun.new(), clouds]))
	var buffer := SkyCloudBuffer.new()
	composer.get_parent().add_child(buffer)
	await frames(2)
	check(buffer.drawn_clouds() == [clouds], "it holds the composer's clouds")
	check(buffer.get_child_count(true) == 0 and buffer.texture() == null, "headless: no viewports")
	check(not buffer.is_drawing(), "and nothing drawn")
	check((SkyGlobals.value(&"skykit_cloud_buffer_at") as Vector4).w == 0.0, "so the sky marches its clouds")
	var march := buffer._march_material
	check(march.shader.code == SkyCloudBuffer.shader_code([clouds]), "its march's shader is theirs")
	check(is_equal_approx(march.get_shader_parameter(&"cloud_bottom"), clouds.bottom), "with their numbers")
	var base: Vector4 = march.get_shader_parameter(&"cloud_base_color")
	var linear := Color(0.5, 0.5, 0.5).srgb_to_linear()
	check(
		base.is_equal_approx(Vector4(linear.r, linear.g, linear.b, 1.0)),
		"colours in linear light, as numbers (no renderer decodes them again): %s" % base
	)
	check(march.get_shader_parameter(&"cloud_noise") is Texture3D, "and the noise")
	clouds.bottom = 2222.0
	check(is_equal_approx(march.get_shader_parameter(&"cloud_bottom"), 2222.0), "a change reaches it")
	var slab: Vector2 = buffer._resolve_material.get_shader_parameter(&"slab")
	check(
		slab.is_equal_approx(Vector2(2222.0, 2222.0 + clouds.thickness)), "the buffer knows where they are: %s" % slab
	)
	clouds.cover_from = SkyVolumetric.Cover.OWN
	check(
		march.shader.code == SkyCloudBuffer.shader_code([clouds]) and not march.shader.code.contains("(-1.0 - "),
		"a change of the cover's source rewrites the shader"
	)
	clouds.enabled = false
	check(not march.shader.code.contains("skykit_volume_clouds("), "turned off: it marches nothing")
	var own := SkyVolumetric.new()
	buffer.clouds = own
	check(buffer.drawn_clouds() == [own], "clouds of its own win")
	drop(composer)


func test_two_decks() -> void:
	var low := SkyVolumetric.new()
	var high := SkyVolumetric.new()
	high.bottom = 6000.0
	high.thickness = 500.0
	var composer := composer_in_tree(recipe_of([SkyAtmosphere.new(), high, low]))
	var buffer := SkyCloudBuffer.new()
	composer.get_parent().add_child(buffer)
	await frames(2)
	check(buffer.drawn_clouds() == [high, low], "every deck of the composer's recipe")
	var march := buffer._march_material
	check(is_equal_approx(march.get_shader_parameter(&"cloud_2_bottom"), low.bottom), "each with its numbers")
	var slab: Vector2 = buffer._resolve_material.get_shader_parameter(&"slab")
	check(slab.is_equal_approx(Vector2(low.bottom, 6500.0)), "from the lowest bottom to the highest top: %s" % slab)
	drop(composer)


func test_viewports_and_what_it_writes() -> void:
	var clouds := SkyVolumetric.new()
	var holder := Node3D.new()
	var view := Camera3D.new()
	view.position = Vector3(10.0, 2.0, -5.0)
	view.rotation_degrees = Vector3(20.0, 30.0, 0.0)
	holder.add_child(view)
	var buffer := SkyCloudBuffer.new()
	buffer.clouds = clouds
	buffer.camera = view
	holder.add_child(buffer)
	tree.root.add_child(holder)
	# Headless it makes none: made here to check how they are wired.
	buffer._make_viewports()
	check(buffer._march.get_parent() == buffer._resolve, "the march inside the buffer: drawn before it")
	check(buffer._history.get_parent() == buffer, "the history apart: drawn after it")
	check(
		(
			buffer._resolve_material.get_shader_parameter(&"march") == buffer._march.get_texture()
			and buffer._resolve_material.get_shader_parameter(&"history") == buffer._history.get_texture()
		),
		"the buffer reads the march and its history"
	)
	check(buffer.texture() == buffer._resolve.get_texture(), "and is what the sky reads")
	check(buffer._resolve.use_hdr_2d and buffer._march.use_hdr_2d, "light over 1 survives")
	check(buffer._resolve.render_target_update_mode == SubViewport.UPDATE_DISABLED, "off until it has clouds")
	buffer._before_draw()
	var screen := Vector2i(view.get_viewport().get_visible_rect().size)
	check(buffer.is_drawing(), "a perspective camera and clouds: it draws")
	check(buffer._resolve.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "its viewports draw")
	check(buffer._resolve.size == screen / 2, "half the screen: %s of %s" % [buffer._resolve.size, screen])
	check(buffer._march.size == (screen / 2 + Vector2i.ONE) / 2, "the march half of that: %s" % buffer._march.size)
	var at: Vector4 = SkyGlobals.value(&"skykit_cloud_buffer_at")
	check(at.is_equal_approx(Vector4(10.0, 2.0, -5.0, 1.0)), "where its camera is: %s" % at)
	var held: Projection = SkyGlobals.value(&"skykit_cloud_buffer_view")
	var ahead := -view.global_basis.z
	var clip := held * Vector4(ahead.x, ahead.y, ahead.z, 0.0)
	check(
		absf(clip.x / clip.w) < 1e-4 and absf(clip.y / clip.w) < 1e-4,
		"the view it holds: straight ahead is its middle (%s)" % clip
	)
	check(SkyGlobals.value(&"skykit_cloud_buffer") == buffer.texture(), "the sky reads its buffer")
	check(buffer._resolve_material.get_shader_parameter(&"history_on") == false, "nothing to keep yet")
	for i in SkyCloudBuffer.WARM_UP:
		buffer._before_draw()
	check(buffer._resolve_material.get_shader_parameter(&"history_on") == true, "after a few frames it keeps them")
	view.position.x += SkyCloudBuffer.JUMP_M + 1.0
	buffer._before_draw()
	check(buffer._resolve_material.get_shader_parameter(&"history_on") == false, "a cut starts it again")
	SkyGlobals.write(&"skykit_flash", Vector4(1.0, 1.0, 1.0, 1.0), {})
	buffer._before_draw()
	check(buffer._resolve_material.get_shader_parameter(&"blend") == 1.0, "a flash is not averaged in")
	SkyGlobals.write(&"skykit_flash", Vector4.ZERO, {})
	buffer._before_draw()
	check(buffer._resolve_material.get_shader_parameter(&"blend") == SkyCloudBuffer.BLEND, "the usual blend after it")
	view.projection = Camera3D.PROJECTION_ORTHOGONAL
	buffer._before_draw()
	check(not buffer.is_drawing(), "an orthogonal camera: it stops")
	check((SkyGlobals.value(&"skykit_cloud_buffer_at") as Vector4).w == 0.0, "and tells the sky")
	check(buffer._resolve.render_target_update_mode == SubViewport.UPDATE_DISABLED, "its viewports stop")
	view.projection = Camera3D.PROJECTION_PERSPECTIVE
	buffer._before_draw()
	tree.root.remove_child(holder)
	check((SkyGlobals.value(&"skykit_cloud_buffer_at") as Vector4).w == 0.0, "out of the tree: the sky marches again")
	check(
		(SkyGlobals.value(&"skykit_cloud_buffer") as Texture2D).resource_path == SkyCloudBuffer.NO_CLOUDS,
		"and the buffer global holds nothing"
	)
	holder.free()


func test_warnings() -> void:
	var buffer := SkyCloudBuffer.new()
	tree.root.add_child(buffer)
	await frames(1)
	var warnings := buffer._get_configuration_warnings()
	check(
		buffer.drawn_clouds().is_empty() and warnings.size() == 1 and warnings[0].contains("No volumetric clouds"),
		"no clouds is warned of: %s" % [warnings]
	)
	tree.root.remove_child(buffer)
	buffer.free()
	var clouds := SkyVolumetric.new()
	var composer := composer_in_tree(recipe_of([SkyAtmosphere.new(), clouds]))
	buffer = SkyCloudBuffer.new()
	buffer._renderer = "forward_plus"
	composer.get_parent().add_child(buffer)
	await frames(1)
	check(buffer._get_configuration_warnings().is_empty(), "no warnings: %s" % [buffer._get_configuration_warnings()])
	clouds.enabled = false
	warnings = buffer._get_configuration_warnings()
	check(warnings.size() == 1 and warnings[0].contains("turned off"), "clouds turned off: %s" % [warnings])
	clouds.enabled = true
	buffer._renderer = "gl_compatibility"
	buffer._on_clouds_changed()
	check(buffer._get_configuration_warnings().is_empty(), "Compatibility marches them too")
	clouds.on_compatibility = SkyVolumetric.OnCompatibility.FALLBACK
	warnings = buffer._get_configuration_warnings()
	check(warnings.size() == 1 and warnings[0].contains("FALLBACK"), "a Compatibility fallback: %s" % [warnings])
	clouds.on_compatibility = SkyVolumetric.OnCompatibility.DRAW
	var twin := SkyCloudBuffer.new()
	twin.name = "Twin"
	composer.get_parent().add_child(twin)
	await frames(1)
	warnings = buffer._get_configuration_warnings()
	check(warnings.size() == 1 and warnings[0].contains("Twin"), "two buffers: %s" % [warnings])
	twin.get_parent().remove_child(twin)
	twin.free()
	var pass_node := SkyCloudPass.new()
	pass_node.name = "Pass"
	pass_node._renderer = "forward_plus"
	pass_node.clouds = SkyVolumetric.new()
	composer.get_parent().add_child(pass_node)
	await frames(1)
	warnings = buffer._get_configuration_warnings()
	check(warnings.size() == 1 and warnings[0].contains("Pass"), "a pass with other clouds: %s" % [warnings])
	pass_node.clouds = null
	await frames(1)
	check(buffer._get_configuration_warnings().is_empty(), "a pass with the same clouds is fine")
	var view := Camera3D.new()
	view.projection = Camera3D.PROJECTION_ORTHOGONAL
	composer.get_parent().add_child(view)
	buffer.camera = view
	warnings = buffer._get_configuration_warnings()
	check(warnings.size() == 1 and warnings[0].contains("perspective"), "an orthogonal camera: %s" % [warnings])
	drop(composer)


func test_the_sky_and_the_pass_read_it() -> void:
	for name: StringName in [&"skykit_cloud_buffer", &"skykit_cloud_buffer_view", &"skykit_cloud_buffer_at"]:
		check(SkyGlobals.ALL.has(name), "%s is one of SkyKit's globals" % name)
	check(load(SkyCloudBuffer.NO_CLOUDS) is Texture2D, "the empty buffer is a texture")
	var recipe := recipe_of([SkyAtmosphere.new(), SkySun.new(), SkyVolumetric.new()])
	var code := recipe.shader_code("forward_plus")
	var laid := code.find("HALF_RES_COLOR.a")
	check(laid > 0 and code.find("skykit_volumetric_lay(sk);", laid) > laid, "the sky lays the buffer over its pass")
	var layer := FileAccess.get_file_as_string("res://addons/sky_kit/shaders/layers/sky_volumetric_layer.gdshaderinc")
	check(layer.contains("bool skykit_volumetric_lay(inout SkyKit sk)"), "the layer can lay it")
	check(
		layer.contains("if (sk.cubemap || skykit_volumetric_lay(sk)) {"),
		"at full resolution it lays the buffer instead of marching"
	)
	var include := FileAccess.get_file_as_string("res://addons/sky_kit/shaders/sky_cloud_buffer.gdshaderinc")
	check(
		include.contains("bool skykit_cloud_buffer_read(vec3 dir, vec3 camera, out vec4 clouds)"),
		"a reader finds the clouds by direction"
	)
	check(include.contains("distance(camera, skykit_cloud_buffer_at.xyz) < 50.0"), "only from the buffer's camera")
	var resolve := load("res://addons/sky_kit/shaders/sky_cloud_buffer_resolve.gdshader") as Shader
	check(resolve != null and resolve.code.contains("previous_view_projection"), "the buffer reprojects what it held")
	check(resolve.code.contains("clamp(") and resolve.code.contains("low, high"), "within what the march found")
	var copy := load("res://addons/sky_kit/shaders/sky_cloud_buffer_copy.gdshader") as Shader
	check(copy != null and copy.code.contains("blend_disabled"), "the history is a copy")
