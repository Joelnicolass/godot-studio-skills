extends "res://addons/post_kit/tests/post_test.gd"

## The sun as PostStack feeds it to the passes: the way to it (none while it does not shine), the light
## it gives (its colour in linear, its energy, lux with physical light units, the camera's exposure),
## whether Compatibility gives it a pass of its own, and the emissive decals that would land on the lit
## shade pass. Headless: _process is called by hand.


func test_the_way_to_the_sun() -> void:
	var stack := stack_in_tree()
	stack._process(0.016)
	var toward: Vector3 = stack.material().get_shader_parameter(&"sun_direction")
	check(toward.is_equal_approx(stack.sun.global_basis.z.normalized()), "toward the sun, in the world: %s" % toward)
	stack.sun.light_energy = 0.0
	stack._process(0.016)
	check(stack.material().get_shader_parameter(&"sun_direction") == Vector3.ZERO, "a dark sun shines nowhere")
	stack.sun.light_energy = 1.0
	stack.sun.visible = false
	stack._process(0.016)
	check(stack.material().get_shader_parameter(&"sun_direction") == Vector3.ZERO, "nor a hidden one")
	stack.sun.visible = true
	stack.sun.rotate_y(0.5)
	stack._process(0.016)
	toward = stack.material().get_shader_parameter(&"sun_direction")
	check(toward.is_equal_approx(stack.sun.global_basis.z.normalized()), "it follows the sun: %s" % toward)
	stack.sun.sky_mode = DirectionalLight3D.SKY_MODE_SKY_ONLY
	stack._process(0.016)
	var sky_only: Vector3 = stack.shade_material().get_shader_parameter(&"sun_direction")
	check(sky_only == Vector3.ZERO, "nor one that lights the sky only")
	stack.sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY
	stack.sun.light_negative = true
	stack._process(0.016)
	check(stack.material().get_shader_parameter(&"sun_direction") == Vector3.ZERO, "nor a negative one")
	stack.sun.light_negative = false
	var sun := stack.sun
	sun.get_parent().remove_child(sun)
	sun.free()
	stack._process(0.016)
	check(stack.material().get_shader_parameter(&"sun_direction") == Vector3.ZERO, "a freed one neither")
	drop(stack)


func test_the_sun_light() -> void:
	var stack := stack_in_tree()
	stack._physical_light = false
	var sun := stack.sun
	sun.light_color = Color.WHITE
	sun.light_energy = 2.0
	stack._process(0.016)
	check(is_equal_approx(_light_of(stack), 2.0), "a white sun of energy 2: 2, as Godot lights a material")
	sun.light_color = Color(0.5, 0.5, 0.5)
	stack._process(0.016)
	check(is_equal_approx(_light_of(stack), 2.0 * Color(0.5, 0.5, 0.5).srgb_to_linear().r), "its colour, in linear")
	sun.light_color = Color.WHITE
	var camera := camera_of(stack)
	var practical := CameraAttributesPractical.new()
	practical.exposure_multiplier = 0.5
	camera.attributes = practical
	stack._process(0.016)
	check(is_equal_approx(_light_of(stack), 1.0), "the camera's exposure multiplier")
	stack._physical_light = true
	sun.light_intensity_lux = 100000.0
	stack._process(0.016)
	var lux := 2.0 * 100000.0 / PI * 0.5 * practical.exposure_sensitivity / 3072007.0
	check(is_equal_approx(_light_of(stack), lux), "physical light units: lux over pi, normalized: %s" % _light_of(stack))
	var physical := CameraAttributesPhysical.new()
	camera.attributes = physical
	var e := physical.exposure_aperture * physical.exposure_aperture * physical.exposure_shutter_speed
	e *= 100.0 / physical.exposure_sensitivity
	stack._process(0.016)
	check(is_equal_approx(_light_of(stack), 2.0 * 100000.0 / PI / (e * 1.2)), "and a physical camera's normalization")
	camera.attributes = null
	camera.get_world_3d().camera_attributes = practical
	stack._process(0.016)
	check(is_equal_approx(_light_of(stack), lux), "the world's attributes when the camera has none")
	camera.get_world_3d().camera_attributes = null
	sun.visible = false
	stack._process(0.016)
	check(_light_of(stack) == 0.0, "a hidden sun gives none")
	drop(stack)


# Compatibility adds a sun with shadows in a pass of its own, in sRGB: the shade pass judges its share
# on the screen's values there.
func test_the_sun_own_pass() -> void:
	var stack := stack_in_tree()
	stack.sun.shadow_enabled = true
	stack._compatibility = false
	stack._process(0.016)
	check(not _own_pass(stack), "Forward+ and Mobile light the sun with the rest")
	stack._compatibility = true
	stack._process(0.016)
	check(_own_pass(stack), "Compatibility: a sun with shadows has its own pass")
	stack.sun.shadow_enabled = false
	stack._process(0.016)
	check(not _own_pass(stack), "one without shadows does not")
	stack.sun.shadow_enabled = true
	stack.sun.visible = false
	stack._process(0.016)
	check(not _own_pass(stack), "nor a hidden one")
	drop(stack)


func _own_pass(stack: PostStack) -> bool:
	return stack.shade_material().get_shader_parameter(&"sun_own_pass")


func _light_of(stack: PostStack) -> float:
	return stack.shade_material().get_shader_parameter(&"sun_light")


func test_emissive_decals_warn() -> void:
	var root := Node3D.new()
	var glow := Decal.new()
	glow.name = &"Glow"
	glow.texture_emission = PlaceholderTexture2D.new()
	root.add_child(glow)
	var plain := Decal.new()
	plain.name = &"Plain"
	plain.texture_albedo = PlaceholderTexture2D.new()
	root.add_child(plain)
	check(PostStack._emissive_decals(root, 1) == PackedStringArray(["Glow"]), "an emissive decal on the layer")
	glow.cull_mask = 2
	check(PostStack._emissive_decals(root, 1).is_empty(), "none when its cull_mask leaves the layer out")
	check(PostStack._emissive_decals(root, 3).size() == 1, "one on another of the passes' layers")
	glow.emission_energy = 0.0
	check(PostStack._emissive_decals(root, 3).is_empty(), "none with no emission")
	check(PostStack._emissive_decals(null, 1).is_empty(), "nor with no scene")
	root.free()
