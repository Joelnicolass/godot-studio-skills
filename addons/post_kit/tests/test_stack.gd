extends "res://addons/post_kit/tests/post_test.gd"

## PostStack as a game uses it: the preset turns effects on in the pass (also a switch changed in the preset),
## set_effect() changes this stack and not the preset's file, the look's file is never written, the pass hides when
## nothing would draw, the sun and the heading land where the camera sees them, fire() takes a world point, a freed
## sun or camera stops nothing, the passes go to the camera's world, the shade pass (ambient occlusion, contact
## shadows) draws a copy of its own, lit with a sun where the renderer can (keeping every value), with a stencil test
## built once a value, and Compatibility gets the Environment's tonemapper and every renderer the light its screen
## keeps, as Godot sets them up. The sun's way and light: test_sun.gd. Headless: no pass is drawn and _process is
## called by hand.


func test_the_preset_turns_effects_on() -> void:
	var stack := stack_in_tree(func(s: PostStack) -> void: s.preset = LOW)
	var low := LOW.switches()
	for effect: int in PostStack.Effect.values():
		check(stack.is_on(effect) == low[effect], "%s follows the preset" % PostStack.SWITCHES[effect])
		check(switch_of(stack, effect) == low[effect], "and so does the pass's %s" % PostStack.SWITCHES[effect])
	stack.preset = null
	for effect: int in PostStack.Effect.values():
		check(stack.is_on(effect) and switch_of(stack, effect), "no preset: %s is on" % PostStack.SWITCHES[effect])
	drop(stack)


func test_set_effect_leaves_the_preset_alone() -> void:
	var stack := stack_in_tree(func(s: PostStack) -> void: s.preset = HIGH)
	stack.set_effect(PostStack.Effect.GOD_RAYS, false)
	check(not stack.is_on(PostStack.Effect.GOD_RAYS), "god rays are off on this stack")
	check(not switch_of(stack, PostStack.Effect.GOD_RAYS), "and in its pass")
	check(HIGH.god_rays, "the preset's file still has them on")
	stack.preset = MEDIUM
	check(stack.is_on(PostStack.Effect.DOF) == MEDIUM.dof, "a new preset sets every switch again")
	stack.preset = HIGH
	check(stack.is_on(PostStack.Effect.GOD_RAYS), "back to high, god rays are on again")
	drop(stack)


func test_the_look_file_is_never_written() -> void:
	var before := {}
	for info in LOOK.shader.get_shader_uniform_list():
		before[info["name"]] = LOOK.get_shader_parameter(info["name"])
	var stack := stack_in_tree()
	stack.set_effect(PostStack.Effect.DOF, false)
	stack.speed_amount = 0.7
	stack.fire_on_screen(Vector2(10.0, 10.0))
	stack._process(0.016)
	stack.set_look_value(&"glare_strength", 1.7)
	stack.set_look_value(&"contact_length_m", 0.9)
	check(is_equal_approx(stack.material().get_shader_parameter(&"glare_strength"), 1.7), "a value in the main pass")
	check(
		is_equal_approx(stack.shade_material().get_shader_parameter(&"contact_length_m"), 0.9), "and in the shade pass"
	)
	check(is_equal_approx(stack.blur_material().get_shader_parameter(&"glare_strength"), 1.7), "and in the blur pass")
	stack.set_look_value(&"dof_on", true)
	check(stack.material().get_shader_parameter(&"dof_on") == false, "the stack's own values are not a look's")
	var changed: Array[String] = []
	for name: StringName in before:
		if LOOK.get_shader_parameter(name) != before[name]:
			changed.append(name)
	check(changed.is_empty(), "the look's file has the same values: %s" % [changed])
	check(stack.material() != LOOK, "the stack draws a copy")
	check(stack.material().shader == LOOK.shader, "of the same shader")
	var own := LOOK.duplicate() as ShaderMaterial
	own.set_shader_parameter(&"glare_strength", 0.2)
	stack.look = own
	check(stack.material() != own, "a look of the game's is copied too")
	check(is_equal_approx(stack.material().get_shader_parameter(&"glare_strength"), 0.2), "with its values")
	check(stack.material().get_shader_parameter(&"dof_on") == false, "and the stack's switches written into the copy")
	drop(stack)


func test_headless_draws_nothing() -> void:
	var stack := stack_in_tree()
	check(not stack._instance.is_valid(), "with no display there is no pass to draw")
	check(not stack.is_processing(), "and the stack does not process")
	stack._process(0.016)
	check(not stack._instance.is_valid(), "still none after a frame")
	drop(stack)


func test_the_pass_hides_when_nothing_draws() -> void:
	var stack := stack_in_tree()
	for effect: int in PostStack.Effect.values():
		stack.set_effect(effect, false)
	var warm := stack._draws(true) and stack._shade_draws(true) and stack._blur_draws(true)
	check(warm, "the first frame all three draw (their shaders compile early)")
	var none := not stack._draws() and not stack._shade_draws() and not stack._blur_draws()
	check(none, "every effect off: nothing to draw")
	stack.set_effect(PostStack.Effect.SPEED_BLUR, true)
	check(not stack._blur_draws(), "the speed blur with no speed draws nothing")
	stack.speed_amount = 0.5
	check(stack._blur_draws() and not stack._draws(), "with speed it draws the blur pass alone")
	stack.speed_amount = 0.0
	stack.set_effect(PostStack.Effect.SPEED_BLUR, false)
	stack.set_effect(PostStack.Effect.DOF, true)
	check(stack._blur_draws() and not stack._draws(), "the depth of field draws the blur pass alone")
	stack.set_effect(PostStack.Effect.DOF, false)
	stack.set_effect(PostStack.Effect.SHOCKWAVES, true)
	check(not stack._draws() and not stack._blur_draws(), "shockwaves with no kick draw nothing")
	stack.fire_on_screen(Vector2(4.0, 4.0))
	check(stack._draws() and stack._blur_draws(), "a kick draws both (the bend, the fringes)")
	stack.set_effect(PostStack.Effect.SHOCKWAVES, false)
	check(not stack.waves.is_active(), "shockwaves off end the kicks on the screen")
	stack.set_effect(PostStack.Effect.GOD_RAYS, true)
	stack.sun = null
	check(not stack._draws(), "god rays with no sun draw nothing")
	stack.set_effect(PostStack.Effect.CONTACT_SHADOWS, true)
	check(not stack._shade_draws(), "nor contact shadows")
	stack.set_effect(PostStack.Effect.AO, true)
	check(stack._shade_draws() and not stack._draws(), "ambient occlusion draws the shade pass alone, with no sun")
	stack.set_effect(PostStack.Effect.LENS, true)
	check(stack._draws(), "the lens always draws")
	stack.preview_in_editor = false
	stack.set_effect(PostStack.Effect.DOF, true)
	var all := stack._draws() and stack._shade_draws() and stack._blur_draws()
	check(all, "preview_in_editor only matters in the editor")
	drop(stack)


func test_the_sun_on_the_screen() -> void:
	var stack := stack_in_tree()
	var camera := camera_of(stack)
	var ahead := PostStack._sun_on_screen(camera, stack.sun.global_basis.z, 0.35)
	var expected := camera.unproject_position(camera.global_position + stack.sun.global_basis.z * 100.0)
	expected /= PostStack._size_of(camera)
	check(Vector2(ahead.x, ahead.y).distance_to(expected) < 0.001, "the sun lands where the camera sees it: %s" % ahead)
	check(ahead.y < 0.5, "above the middle (it is up): %f" % ahead.y)
	check(is_equal_approx(ahead.z, 1.0), "fully visible: %f" % ahead.z)
	var behind := PostStack._sun_on_screen(camera, Vector3(0.0, 0.3, 1.0), 0.35)
	check(behind == PostStack.NO_SUN, "behind the camera: no sun (%s)" % behind)
	var side := PostStack._sun_on_screen(camera, Vector3(1.0, 0.0, -0.6), 0.35)
	check(side.x > 1.0 and side.z < 1.0, "off the right edge it fades: %s" % side)
	var far_side := PostStack._sun_on_screen(camera, Vector3(1.0, 0.0, -0.1), 0.35)
	check(is_zero_approx(far_side.z), "far off the screen it is gone: %s" % far_side)
	stack._write_sun(camera)
	var color: Vector3 = stack.material().get_shader_parameter(&"rays_color")
	var linear := stack.sun.light_color.srgb_to_linear()
	check(color.is_equal_approx(Vector3(linear.r, linear.g, linear.b)), "the shafts take the sun's colour, linear")
	stack.rays_scale = 0.5
	stack.rays_tint = Color(1.0, 0.0, 0.0)
	stack._write_sun(camera)
	color = stack.material().get_shader_parameter(&"rays_color")
	check(color.is_equal_approx(Vector3(linear.r * 0.5, 0.0, 0.0)), "times the tint and the scale: %s" % color)
	stack.sun.visible = false
	stack._write_sun(camera)
	var hidden: Vector3 = stack.material().get_shader_parameter(&"sun_screen")
	check(is_zero_approx(hidden.z), "a hidden sun casts nothing")
	drop(stack)


func test_the_heading_on_the_screen() -> void:
	var stack := stack_in_tree()
	var camera := camera_of(stack)
	var middle := PostStack._heading_on_screen(camera, Vector3.ZERO)
	check(middle.distance_to(Vector2(0.5, 0.5)) < 0.001, "no heading: where the camera looks (%s)" % middle)
	var right := PostStack._heading_on_screen(camera, Vector3(0.3, 0.0, -1.0))
	check(
		right.x > 0.5 and is_equal_approx(right.y, 0.5), "heading right of the view: right of the middle (%s)" % right
	)
	var back := PostStack._heading_on_screen(camera, Vector3(-0.3, 0.0, 1.0))
	check(right.distance_to(back) < 0.001, "backing away, the point it moves away from (%s)" % back)
	stack.speed_amount = 3.0
	check(stack.speed_amount == 1.0, "speed_amount stays within 0..1")
	stack.speed_heading = Vector3(0.3, 0.0, -1.0)
	stack._write_speed(camera)
	var vp: Vector2 = stack.material().get_shader_parameter(&"vanishing_point")
	check(vp.distance_to(right) < 0.001, "the pass gets the vanishing point: %s" % vp)
	drop(stack)


func test_fire_takes_a_world_point() -> void:
	var stack := stack_in_tree()
	var camera := camera_of(stack)
	var at := Vector3(1.0, -0.5, -6.0)
	stack.fire(at, 1.0, HIT)
	var ring := stack.waves.rings()[0]
	var expected := camera.unproject_position(at) / PostStack._size_of(camera)
	check(Vector2(ring.x, ring.y).distance_to(expected) < 0.001, "the ring starts where the point is seen: %s" % ring)
	check(is_equal_approx(ring.w, HIT.ring_bend), "with the kind given: %f" % ring.w)
	stack.clear()
	stack.fire(Vector3(0.0, 0.0, 5.0), 1.0, BOOM)
	check(stack.waves.rings()[0] == Vector4.ZERO, "behind the camera: no ring")
	check(stack.waves.lens() > 0.0, "but the boom still pulses the lens")
	stack.clear()
	stack.fire(at)
	check(is_equal_approx(stack.waves.rings()[0].w, PostStack.DEFAULT_KICK.ring_bend), "no kind, no kick: blast")
	stack.clear()
	stack.kick = HIT
	stack.fire(at, 0.5)
	check(is_equal_approx(stack.waves.rings()[0].w, HIT.ring_bend * 0.5), "no kind: the stack's kick, with strength")
	stack.clear()
	stack.fire_on_screen(PostStack._size_of(camera) * Vector2(0.25, 0.75))
	var on_screen := stack.waves.rings()[0]
	check(Vector2(on_screen.x, on_screen.y).is_equal_approx(Vector2(0.25, 0.75)), "fire_on_screen takes pixels")
	stack.set_effect(PostStack.Effect.SHOCKWAVES, false)
	stack.fire(at)
	check(not stack.waves.is_active(), "with shockwaves off, fire() does nothing")
	drop(stack)


func test_process_feeds_the_pass() -> void:
	var stack := stack_in_tree()
	stack.fire_on_screen(Vector2(8.0, 8.0), 1.0, BOOM)
	stack._process(0.05)
	var rings: PackedVector4Array = stack.material().get_shader_parameter(&"rings")
	check(rings.size() == PostWaves.RING_COUNT and rings[0].w > 0.0, "the live rings reach the pass")
	check(is_equal_approx(rings[0].w, BOOM.ring_bend), "a kick is drawn from its start, not a frame in: %s" % rings[0])
	check(stack.material().get_shader_parameter(&"lens_pulse") > 0.0, "and the lens pulse")
	check(stack.material().get_shader_parameter(&"kick_fringe_px") > 0.0, "and the fringes")
	var sun: Vector3 = stack.material().get_shader_parameter(&"sun_screen")
	check(sun.z > 0.0, "and the sun: %s" % sun)
	stack._process(5.0)
	check(not stack.waves.is_active(), "after its time the kick ends")
	stack._process(0.016)
	rings = stack.material().get_shader_parameter(&"rings")
	check(rings[0] == Vector4.ZERO, "and the next frame it is gone from the pass")
	check(is_zero_approx(stack.material().get_shader_parameter(&"lens_pulse")), "its pulse too")
	drop(stack)


func test_a_freed_sun_or_camera() -> void:
	var stack := stack_in_tree(func(s: PostStack) -> void: s.preset = HIGH)
	var sun := stack.sun
	sun.get_parent().remove_child(sun)
	sun.free()
	stack._process(0.016)
	var hidden: Vector3 = stack.material().get_shader_parameter(&"sun_screen")
	check(is_zero_approx(hidden.z), "and casts nothing")
	check(stack._get_configuration_warnings().size() == 1, "the warning asks for a sun")
	for effect: int in PostStack.Effect.values():
		stack.set_effect(effect, effect == PostStack.Effect.GOD_RAYS)
	check(not stack._draws(), "god rays alone with a freed sun draw nothing")
	var camera := stack.camera
	var other := Camera3D.new()
	stack.get_parent().add_child(other)
	other.make_current()
	camera.get_parent().remove_child(camera)
	camera.free()
	check(stack._view_camera() == other, "a freed camera: the viewport's camera")
	stack.fire(Vector3(0.0, 0.0, -5.0))
	stack._process(0.016)
	drop(stack)


func test_the_pass_goes_where_the_camera_is() -> void:
	var stack := stack_in_tree()
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	var far_camera := Camera3D.new()
	viewport.add_child(far_camera)
	stack.get_parent().add_child(viewport)
	check(stack._world_of(stack.camera) == stack.get_viewport().find_world_3d(), "the camera's own world")
	stack.camera = far_camera
	var world := stack._world_of(stack._view_camera())
	var own_world := viewport.find_world_3d()
	check(world == own_world and world != stack.get_viewport().find_world_3d(), "a camera in another world")
	check(stack._world_of(null) == stack.get_viewport().find_world_3d(), "no camera: the stack's viewport's world")
	drop(stack)


func test_a_preset_changed_in_place() -> void:
	var own := HIGH.duplicate() as PostPreset
	var stack := stack_in_tree(func(s: PostStack) -> void: s.preset = own)
	own.ao = false
	check(not stack.is_on(PostStack.Effect.AO), "a switch turned off in the preset reaches the stack")
	check(not switch_of(stack, PostStack.Effect.AO), "and its pass")
	own.ao = true
	check(stack.is_on(PostStack.Effect.AO), "and back on")
	stack.preset = LOW
	own.ao = false
	check(stack.is_on(PostStack.Effect.AO) == LOW.ao, "a preset it no longer uses does not move it")
	drop(stack)


func test_a_new_stack_has_its_material() -> void:
	var stack := PostStack.new()
	check(stack.material() != null, "material() before the stack is in a tree")
	check(stack.material().render_priority == Material.RENDER_PRIORITY_MAX, "drawn last among the transparent")
	var own := LOOK.duplicate() as ShaderMaterial
	own.render_priority = 0
	stack.look = own
	check(stack.material().render_priority == Material.RENDER_PRIORITY_MAX, "whatever the look's file says")
	stack.free()


func test_fire_far_off_the_screen() -> void:
	var stack := stack_in_tree()
	var camera := camera_of(stack)
	stack.fire(Vector3(400.0, 0.0, -10.0), 1.0, HIT)
	check(stack.waves.rings()[0] == Vector4.ZERO, "a ring that could never reach the screen takes no slot")
	check(stack.waves.fringe_px() > 0.0, "the fringes still play")
	var size := PostStack._size_of(camera)
	var just_off := camera.project_position(size * Vector2(1.1, 0.5), 10.0)
	stack.fire(just_off, 1.0, BLAST)
	check(stack.waves.rings()[0].w > 0.0, "a ring that reaches in from just off the edge plays")
	drop(stack)


func test_warnings() -> void:
	var stack := stack_in_tree(func(s: PostStack) -> void: s.preset = HIGH)
	check(stack._get_configuration_warnings().is_empty(), "a stack with a sun has no warning")
	stack.sun = null
	check(stack._get_configuration_warnings().size() == 1, "god rays on and no sun: one warning")
	stack.preset = LOW
	check(stack._get_configuration_warnings().is_empty(), "a preset without god rays needs no sun")
	var main_only := Shader.new()
	var code := "shader_type spatial;\n"
	for name in PostStack.FED:
		if not PostStack.SHADE_FED.has(name):
			code += "uniform float %s;\n" % name
	main_only.code = code
	check(PostStack._has_feed(main_only), "a look made from 0.1.0's shader (no shade uniforms) is the kit's")
	var short := Shader.new()
	short.code = code.replace("uniform float rings;\n", "")
	check(not PostStack._has_feed(short), "one without a main pass uniform is not")
	var wrong := ShaderMaterial.new()
	wrong.shader = Shader.new()
	wrong.shader.code = "shader_type spatial;\nvoid fragment() { ALBEDO = vec3(1.0); }\n"
	stack.look = wrong
	check(stack._get_configuration_warnings().size() == 1, "a look without the pass's uniforms: a warning")
	stack.look = null
	var sun := DirectionalLight3D.new()
	stack.get_parent().add_child(sun)
	stack.sun = sun
	stack.preset = MEDIUM
	stack._compatibility = false
	check(stack._get_configuration_warnings().is_empty(), "contact shadows with a sun: no warning")
	sun.light_cull_mask = 2
	var warnings := stack._get_configuration_warnings()
	check(
		warnings.size() == 1 and warnings[0].contains("light_cull_mask"), "a sun that skips the pass: %s" % [warnings]
	)
	stack.layers = 3
	check(stack._get_configuration_warnings().is_empty(), "the pass on a layer it lights: none")
	stack.layers = 1
	stack._compatibility = true
	check(stack._get_configuration_warnings().is_empty(), "Compatibility does not need the sun to light it")
	stack._compatibility = false
	stack._vertex_lit = true
	check(stack._get_configuration_warnings().is_empty(), "nor forced vertex shading")
	stack._vertex_lit = false
	stack.preset = LOW
	check(stack._get_configuration_warnings().is_empty(), "nor a preset with no shade")
	stack.sun = null
	stack.set_effect(PostStack.Effect.AO, true)
	check(stack._get_configuration_warnings().is_empty(), "ambient occlusion needs no sun")
	drop(stack)


func test_the_shade_pass() -> void:
	var tuned := LOOK.duplicate() as ShaderMaterial
	tuned.set_shader_parameter(&"contact_strength", 0.33)
	var stack := stack_in_tree(
		func(s: PostStack) -> void:
			s._compatibility = false
			s._vertex_lit = false
			s.look = tuned
			s.preset = HIGH
	)
	var shade := stack.shade_material()
	check(shade != stack.material() and shade != LOOK, "the shade pass draws a copy of its own")
	check(shade.shader == PostStack.SHADE_LIT_SHADER, "lit by the sun, with a sun")
	check(stack.material().shader == PostStack.PASS_SHADER, "the main pass keeps the look's shader")
	check(LOOK.shader == PostStack.PASS_SHADER, "and so does the look's file")
	var main_shade := switch_of(stack, PostStack.Effect.AO) and switch_of(stack, PostStack.Effect.CONTACT_SHADOWS)
	check(main_shade, "the shade's switches are on in the shade pass")
	check(stack.material().get_shader_parameter(&"ao_on") == false, "and off in the main pass")
	check(stack.material().get_shader_parameter(&"contact_on") == false, "both of them")
	check(shade.get_shader_parameter(&"dof_on") == false, "the main pass's switches are off in the shade pass")
	check(shade.render_priority == Material.RENDER_PRIORITY_MIN, "drawn among the first transparent things")
	check(is_equal_approx(shade.get_shader_parameter(&"contact_strength"), 0.33), "with the look's values")
	stack.set_effect(PostStack.Effect.CONTACT_SHADOWS, false)
	check(shade.shader == PostStack.SHADE_LIT_SHADER, "ambient occlusion alone keeps it lit")
	stack.set_effect(PostStack.Effect.AO, false)
	check(shade.shader == PostStack.SHADE_LIT_SHADER, "no shade keeps it lit (the first frame warmed it)")
	check(is_equal_approx(shade.get_shader_parameter(&"contact_strength"), 0.33), "with the values it had")
	stack.set_effect(PostStack.Effect.CONTACT_SHADOWS, true)
	check(shade.shader == PostStack.SHADE_LIT_SHADER, "on again: lit")
	check(is_equal_approx(shade.get_shader_parameter(&"contact_strength"), 0.33), "still the same values")
	stack._sync_look()
	check(stack.shade_material() == shade, "the editor's sync does not take the shade pass for a new look")
	check(stack.blur_material().shader == PostStack.BLUR_SHADER, "nor the blur pass")
	var sun := stack.sun
	stack.sun = null
	check(shade.shader == PostStack.SHADE_SHADER, "no sun: unlit")
	stack.sun = sun
	sun.visible = false
	stack._process(0.016)
	check(shade.shader == PostStack.SHADE_LIT_SHADER, "a hidden sun keeps it (a sunset swaps no shader)")
	stack.preset = LOW
	check(shade.shader == PostStack.SHADE_LIT_SHADER, "a preset without the shade keeps it too")
	stack.preset = MEDIUM
	check(shade.shader == PostStack.SHADE_LIT_SHADER, "medium's contact shadows: lit")
	stack._compatibility = true
	stack._pick_shade_shader()
	check(shade.shader == PostStack.SHADE_SHADER, "Compatibility keeps it unlit")
	stack._compatibility = false
	stack._vertex_lit = true
	stack._pick_shade_shader()
	check(shade.shader == PostStack.SHADE_SHADER, "and so does forced vertex shading (no light() runs)")
	stack._vertex_lit = false
	stack._pick_shade_shader()

	stack.shade_skip_stencil = 7
	var stenciled := shade.shader
	check(stenciled != PostStack.SHADE_LIT_SHADER, "a stencil value: a shader of its own")
	check(stenciled.code.contains("\nstencil_mode read, compare_not_equal, 7;\n"), "that skips that value")
	check(not stenciled.code.contains(PostStack.STENCIL_MARK), "in place of the mark")
	check(is_equal_approx(shade.get_shader_parameter(&"contact_strength"), 0.33), "the values stay")
	stack.shade_skip_stencil = 300
	check(stack.shade_skip_stencil == 255, "255 at most")
	stack.shade_skip_stencil = 7
	check(shade.shader == stenciled, "built once a value")
	var other := stack_in_tree(
		func(s: PostStack) -> void:
			s._compatibility = false
			s._vertex_lit = false
			s.shade_skip_stencil = 7
	)
	check(other.shade_material().shader == stenciled, "and shared by every stack")
	drop(other)
	var low := stack_in_tree(
		func(s: PostStack) -> void:
			s._compatibility = false
			s._vertex_lit = false
			s.preset = LOW
	)
	check(
		low.shade_material().shader == PostStack.SHADE_LIT_SHADER, "a stack that starts with no shade warms the lit one"
	)
	drop(low)
	stack.sun = null
	check(shade.shader.code.contains("compare_not_equal, 7;") and shade.shader != stenciled, "unlit too")
	stack.sun = sun
	stack.shade_skip_stencil = 0
	check(shade.shader == PostStack.SHADE_LIT_SHADER, "0: no stencil test")

	var copy := Shader.new()
	copy.code = PostStack.PASS_SHADER.code
	var own := LOOK.duplicate() as ShaderMaterial
	own.shader = copy
	own.set_shader_parameter(&"contact_strength", 0.21)
	stack.look = own
	check(stack.material().shader == copy, "a copy of the main pass keeps its own shader")
	check(stack.shade_material().shader == PostStack.SHADE_LIT_SHADER, "the shade pass is still the kit's")
	check(stack.blur_material().shader == PostStack.BLUR_SHADER, "and so is the blur pass")
	var blur_strength: float = stack.blur_material().get_shader_parameter(&"contact_strength")
	check(is_equal_approx(blur_strength, 0.21), "with the look's values too")
	check(is_equal_approx(stack.shade_material().get_shader_parameter(&"contact_strength"), 0.21), "with its values")
	drop(stack)


func test_the_blur_pass() -> void:
	var tuned := LOOK.duplicate() as ShaderMaterial
	tuned.set_shader_parameter(&"dof_max_radius_px", 5.5)
	var stack := stack_in_tree(
		func(s: PostStack) -> void:
			s.look = tuned
			s.preset = HIGH
	)
	var blur := stack.blur_material()
	check(blur != stack.material() and blur != stack.shade_material() and blur != tuned, "a copy of its own")
	check(blur.shader == PostStack.BLUR_SHADER, "with the kit's blur shader")
	check(blur.render_priority == Material.RENDER_PRIORITY_MIN, "drawn among the first transparent things")
	check(is_equal_approx(blur.get_shader_parameter(&"dof_max_radius_px"), 5.5), "with the look's values")
	for effect: int in PostStack.Effect.values():
		var name := PostStack.SWITCHES[effect]
		var blurs := PostStack.BLUR_EFFECTS.has(effect)
		check(blur.get_shader_parameter(name) == blurs, "the blur pass runs %s: %s" % [name, blurs])
		var shade := effect == PostStack.Effect.AO or effect == PostStack.Effect.CONTACT_SHADOWS
		check(stack.material().get_shader_parameter(name) == (not shade), "the main pass reads %s too" % name)
	stack.set_effect(PostStack.Effect.DOF, false)
	check(blur.get_shader_parameter(&"dof_on") == false, "set_effect reaches it")
	check(stack.material().get_shader_parameter(&"dof_on") == false, "and the main pass")
	stack.speed_amount = 0.6
	stack._process(0.016)
	check(is_equal_approx(blur.get_shader_parameter(&"speed_blur"), 0.6), "the stack feeds it")
	stack.speed_amount = PostStack.AMOUNT_EPSILON * 0.5
	stack._process(0.016)
	var fed: float = blur.get_shader_parameter(&"speed_blur") + stack.material().get_shader_parameter(&"speed_blur")
	check(fed == 0.0 and not stack._blur_draws(), "under AMOUNT_EPSILON: 0 in both passes, the blur pass hidden")
	drop(stack)


func test_compatibility_gets_the_tonemapper() -> void:
	var stack := stack_in_tree()
	var camera := camera_of(stack)
	var env := Environment.new()
	camera.environment = env
	check(PostStack._environment_of(camera) == env, "the camera's own Environment comes first")
	camera.environment = null
	var world_env := Environment.new()
	camera.get_world_3d().environment = world_env
	check(PostStack._environment_of(camera) == world_env, "then its world's")
	camera.get_world_3d().environment = null
	camera.environment = env
	# The project may draw its 3D at another scale.
	var scale := camera.get_viewport().scaling_3d_scale
	camera.get_viewport().scaling_3d_scale = 1.0
	var cases: Array[Array] = [
		[Environment.TONE_MAPPER_FILMIC, {}, Environment.TONE_MAPPER_FILMIC],
		[Environment.TONE_MAPPER_AGX, {"glow_enabled": true}, PostStack.TONEMAP_AFTER],
		[Environment.TONE_MAPPER_ACES, {"ssao_enabled": true}, PostStack.TONEMAP_AFTER],
		[Environment.TONE_MAPPER_REINHARDT, {"adjustment_enabled": true}, PostStack.TONEMAP_AFTER],
		[Environment.TONE_MAPPER_LINEAR, {}, Environment.TONE_MAPPER_LINEAR],
	]
	for setup in cases:
		env.tonemap_mode = setup[0]
		env.glow_enabled = setup[1].get("glow_enabled", false)
		env.ssao_enabled = setup[1].get("ssao_enabled", false)
		env.adjustment_enabled = setup[1].get("adjustment_enabled", false)
		stack._write_display(camera)
		var got: int = stack.material().get_shader_parameter(&"display_tonemapper")
		check(got == setup[2], "tonemapper %d with %s: %d" % [setup[0], setup[1], got])
	env.glow_enabled = false
	env.ssao_enabled = false
	env.adjustment_enabled = false
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	camera.get_viewport().scaling_3d_scale = 0.75
	stack._write_display(camera)
	check(stack.material().get_shader_parameter(&"display_tonemapper") == PostStack.TONEMAP_AFTER, "3D scaling: after")
	camera.get_viewport().scaling_3d_scale = 1.0
	env.tonemap_exposure = 1.6
	stack._write_display(camera)
	check(is_equal_approx(stack.material().get_shader_parameter(&"display_exposure"), 1.6), "the exposure reaches it")
	env.tonemap_exposure = 0.0
	stack._write_display(camera)
	check(stack.material().get_shader_parameter(&"display_exposure") > 0.0, "a fade to exposure 0 is never 0")
	env.tonemap_exposure = 1.6
	camera.environment = null
	stack._write_display(camera)
	check(stack.material().get_shader_parameter(&"display_tonemapper") == 0, "no Environment: nothing to undo")
	check(is_equal_approx(stack.material().get_shader_parameter(&"display_exposure"), 1.0), "exposure 1")
	camera.get_viewport().scaling_3d_scale = scale
	drop(stack)


func test_the_light_the_screen_keeps() -> void:
	var env := Environment.new()
	var viewport := SubViewport.new()
	var after := PostStack.TONEMAP_AFTER
	var filmic := Environment.TONE_MAPPER_FILMIC
	var linear := Environment.TONE_MAPPER_LINEAR
	check(PostStack._display_cap("forward_plus", filmic, env, viewport) == 0.0, "Forward+ keeps any light")
	check(PostStack._display_cap("mobile", filmic, env, viewport) == 2.0, "Mobile keeps up to 2")
	check(PostStack._display_cap("gl_compatibility", filmic, env, viewport) == 1.0, "tonemapped: display colour")
	check(PostStack._display_cap("gl_compatibility", after, env, viewport) == 1.0, "after, with no glow: capped at 1")
	env.glow_enabled = true
	check(PostStack._display_cap("gl_compatibility", after, env, viewport) == 0.0, "glow gives the 10-bit screen room")
	viewport.transparent_bg = true
	check(PostStack._display_cap("gl_compatibility", after, env, viewport) == 1.0, "not on an 8-bit transparent one")
	viewport.transparent_bg = false
	env.glow_enabled = false
	viewport.use_hdr_2d = true
	check(PostStack._display_cap("mobile", filmic, env, viewport) == 0.0, "HDR 2D: Mobile keeps any light")
	check(PostStack._display_cap("gl_compatibility", after, env, viewport) == 0.0, "and Compatibility after the scene")
	check(
		PostStack._display_cap("gl_compatibility", filmic, env, viewport) == 1.0, "tonemapped is still display colour"
	)
	check(PostStack._display_cap("gl_compatibility", linear, env, viewport) == 0.0, "but linear keeps light over 1")
	viewport.free()


func test_tonemap_parameters_are_godots() -> void:
	# Worked out from Godot 4.7.2's environment_storage.cpp, by hand.
	var env := Environment.new()
	env.tonemap_mode = Environment.TONE_MAPPER_REINHARDT
	env.tonemap_white = 6.0
	check(PostStack._tonemap_params(env).is_equal_approx(Vector4(36.0, 0.0, 0.0, 0.0)), "Reinhard: white squared")
	env.tonemap_white = 0.5
	check(is_equal_approx(PostStack._tonemap_params(env).x, 1.0), "Reinhard's white is at least 1")
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.0
	check(absf(PostStack._tonemap_params(env).x - 0.578355) < 0.00001, "Filmic: the curve at white")
	env.tonemap_white = 3.0
	check(absf(PostStack._tonemap_params(env).x - 0.795092) < 0.00001, "Filmic at white 3")
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 1.0
	check(absf(PostStack._tonemap_params(env).x - 0.781071) < 0.00001, "ACES: the curve at white times 1.8")
	env.tonemap_white = 4.0
	check(absf(PostStack._tonemap_params(env).x - 0.957040) < 0.00001, "ACES at white 4")
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_agx_white = 16.29
	env.tonemap_agx_contrast = 1.25
	var agx := PostStack._tonemap_params(env)
	check(agx.is_equal_approx(Vector4(1.25, 0.534112, 1.025, 324.415125)), "AgX by default: %s" % agx)
	env.tonemap_agx_white = 8.0
	env.tonemap_agx_contrast = 1.6
	agx = PostStack._tonemap_params(env)
	check(agx.is_equal_approx(Vector4(1.6, 0.293074, 1.312, 97.84384)), "AgX at white 8, contrast 1.6: %s" % agx)
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	check(PostStack._tonemap_params(env) == Vector4.ZERO, "Linear has none")
