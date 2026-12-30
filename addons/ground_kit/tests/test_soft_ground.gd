extends "res://addons/ground_kit/tests/ground_test.gd"


func test_without_a_shape_it_is_flat() -> void:
	var ground := SoftGround3D.new()
	tree.root.add_child(ground)
	ground.global_position = Vector3(5.0, 2.0, 0.0)
	check(is_equal_approx(ground.height_at(Vector3(300.0, 9.0, -40.0)), 2.0), "flat, at the height of the node")
	check(SoftGround3D.of(ground) == ground, "anyone finds it")
	ground.free()


func test_heights_are_meters() -> void:
	var ground := slope_ground(layer(1.0))
	check(absf(ground.height_at(Vector3(-4.0, 0.0, 1.0)) - 2.0) < 0.001, "a quarter of the way up")
	check(absf(ground.height_at(Vector3(4.1, 0.0, 1.0)) - 6.05) < 0.001, "between two points")
	check(absf(ground.height_at(Vector3(90.0, 0.0, 0.0)) - 7.875) < 0.001, "past the edge it goes on as it is there")
	ground.free()


func test_bodies_stand_where_height_at_says() -> void:
	var ground := slope_ground(layer(1.0))
	ground.global_position = Vector3(20.0, 3.0, -7.0)
	await tree.physics_frame
	await tree.physics_frame
	for x: float in [-5.0, -0.3, 2.2, 6.0]:
		var at := ground.global_position + Vector3(x, 30.0, 1.7)
		var ray := PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 60.0)
		var hit := ground.get_world_3d().direct_space_state.intersect_ray(ray)
		check(not hit.is_empty() and absf(hit["position"].y - ground.height_at(at)) < 0.01, "at %.1f m" % x)
	ground.free()


func test_each_layer_gives_way_in_its_own_way() -> void:
	var ground := slope_ground(layer(2.0, 0.5, 0.25))
	ground.press(BOOT, Vector3(-4.0, 0.0, 0.0))
	check(ground.marks.count() == 0, "rock keeps no mark")
	ground.press(BOOT, Vector3(4.0, 0.0, 0.0), 0.0, 1.5)
	check(ground.marks.count() == 1, "the soft half does")
	var left: GroundMarks.Print = ground.marks.near(Vector2(4.0, 0.0))[0]
	check(is_equal_approx(left.depth, BOOT.depth_m * 3.0), "depth: twice as soft, pressed one and a half times")
	check(is_equal_approx(left.rim, BOOT.rim_m * 1.5), "rim: half of that")
	check(is_equal_approx(left.crumbled, 0.75), "and it crumbled in")
	ground.marks.clear()
	check(ground.marks.count() == 0, "clean again")
	ground.free()


func test_the_shade_comes_and_goes() -> void:
	var ground := slope_ground(layer(1.0))
	var shade := Image.create_empty(4, 4, false, Image.FORMAT_R8)
	ground.set_shade(shade)
	var shown: Texture2D = ground._material.get_shader_parameter(&"shade")
	check(shown != null and shown.get_width() == 4, "the shader has it")
	ground.set_shade(null)
	check(ground._material.get_shader_parameter(&"shade") == null, "and null takes it away")
	ground.free()


func test_the_foot_of_things_is_in_shade() -> void:
	var ground := slope_ground(layer(1.0))
	ground.global_position = Vector3(100.0, 0.0, 0.0)
	ground.shade_feet(PackedVector3Array([Vector3(103.0, 5.0, 1.0)]), PackedFloat32Array([1.0]))
	var side := ground._shade.get_size()
	var foot := Vector2i((ground._to_area(Vector3(103.0, 0.0, 1.0)) * Vector2(side)).floor())
	var away := Vector2i((ground._to_area(Vector3(105.5, 0.0, 1.0)) * Vector2(side)).floor())
	check(ground._shade.get_pixelv(foot).r > 0.8, "dark against it (%.2f)" % ground._shade.get_pixelv(foot).r)
	check(ground._shade.get_pixelv(away).r == 0.0, "and nothing past twice its radius")
	ground.free()


func test_changing_the_detail_keeps_the_marks() -> void:
	var ground := slope_ground(layer(1.0))
	ground.press(BOOT, Vector3(4.0, 0.0, 0.0))
	ground.detail_reach_m = 20.0
	check(ground.marks.count() == 1, "still there")
	ground.free()


func test_the_mesh_has_no_gap_between_rings() -> void:
	var cells := 64
	var blocks := GroundBlocks.make(cells, 0.1, 2, -1.0, 1.0, true)
	check(blocks.size() == 16 + 12, "a square of 16 blocks and a ring of 12")
	var inside := 0.0
	var outside := INF
	for i in blocks.size():
		var box := blocks[i].transform * blocks[i].mesh.get_aabb()
		if i < 16:
			inside = maxf(inside, box.end.x)
		elif box.position.x > 0.0:
			outside = minf(outside, box.position.x)
		blocks[i].free()
	check(is_equal_approx(inside, cells * 0.1 * 0.5), "the square ends at half its side")
	check(is_equal_approx(outside, inside), "and the ring starts there")


func test_it_warns_where_it_cannot_be_drawn() -> void:
	var ground := SoftGround3D.new()
	ground.layers = [layer(1.0)]
	tree.root.add_child(ground)
	var said := "".join(ground._get_configuration_warnings())
	var is_compatibility := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	check(said.contains("Compatibility") == is_compatibility, "only in Compatibility: '%s'" % said)
	ground.free()


func test_a_wave_runs_over_it() -> void:
	var ground := slope_ground(layer(1.0))
	ground.global_position = Vector3(10.0, 2.0, -4.0)
	ground.rotation.y = PI / 2.0
	ground.show_wave(Vector3(13.0, 0.0, -9.0), 6.0, 1.2, 3.0)
	var wave: Vector4 = ground._material.get_shader_parameter(&"wave")
	check(wave.is_equal_approx(Vector4(3.0, -5.0, 6.0, 1.2)), "from a place of the world, turned or not: %s" % wave)
	check(ground._water.get_shader_parameter(&"wave") == wave, "the water goes with it")
	var block := ground._mesh.get_child(0) as MeshInstance3D
	check(block.extra_cull_margin == 2.0, "room for it over the blocks, in whole meters")
	ground.finest_cell_m = 0.1
	await tree.process_frame
	await tree.process_frame
	block = ground._mesh.get_child(0) as MeshInstance3D
	check(block.extra_cull_margin == 2.0, "the ones made while it runs have it too")
	check(absf(ground.height_at(Vector3(10.0, 0.0, -4.0)) - 6.0) < 0.2, "it is only to look at: the height is the same")
	ground.show_wave(Vector3.ZERO, 0.0, 0.0, 0.0)
	wave = ground._material.get_shader_parameter(&"wave")
	check(wave.w == 0.0 and block.extra_cull_margin == 0.0, "over: nothing left")
	check(ground._material.get_shader_parameter(&"wave_width") > 0.0, "and never as wide as nothing")
	ground.free()


func test_the_rain_reaches_the_ground_and_its_water() -> void:
	var ground := slope_ground(layer(1.0))
	ground.rain = 0.4
	check(ground._material.get_shader_parameter(&"rain") == 0.4, "on the ground")
	check(ground._water.get_shader_parameter(&"rain") == 0.4, "and on what its water reflects")
	ground.rain = 3.0
	check(ground.rain == 1.0, "never harder than 1")
	ground.free()


func test_only_near_blocks_draw_reflections() -> void:
	var ground := slope_ground(layer(1.0))
	check(_overlaid(ground) == 0, "none until they are asked for")
	ground.water_reflections = true
	var all := ground._mesh.get_child_count()
	check(_overlaid(ground) > 0 and _overlaid(ground) < all, "%d of %d blocks" % [_overlaid(ground), all])
	ground.reflection_steps = 0
	check(ground._water.get_shader_parameter(&"reflection_steps") == 4, "it looks in 4 steps at least")
	ground.wetness = 0.5
	var dry: Variant = ground._material.get_shader_parameter(&"shapes")
	check(ground._water.get_shader_parameter(&"shapes") == dry, "the water reads the same as the ground")
	check(ground._water.render_priority == Material.RENDER_PRIORITY_MIN, "mist and glass are drawn over it")
	ground.water_reflections = false
	check(_overlaid(ground) == 0, "and none again")
	ground.free()


# Needs a window: without one nothing is drawn.
func test_the_water_reflects_what_is_on_the_screen() -> void:
	if DisplayServer.get_name() == "headless":
		check(true, "nothing to see")
		return
	var view := SubViewport.new()
	view.size = Vector2i(320, 180)
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	tree.root.add_child(view)
	var ground := SoftGround3D.new()
	view.add_child(ground)
	var heights := Image.create_empty(2, 2, false, Image.FORMAT_RF)
	var water := Image.create_empty(1, 1, false, Image.FORMAT_RF)
	water.fill(Color(0.1, 0.0, 0.0))
	ground.set_shape(heights, null, Rect2(-20.0, -20.0, 40.0, 40.0), water)
	# A red wall on the left half of the picture, 4 m behind the water that is looked at.
	var wall := MeshInstance3D.new()
	wall.mesh = BoxMesh.new()
	wall.mesh.size = Vector3(6.0, 4.0, 0.2)
	var red := StandardMaterial3D.new()
	red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	red.albedo_color = Color(1.0, 0.0, 0.0)
	wall.material_override = red
	wall.position = Vector3(-3.0, 2.1, -8.0)
	view.add_child(wall)
	var camera := Camera3D.new()
	view.add_child(camera)
	camera.look_at_from_position(Vector3(0.0, 1.5, 0.0), Vector3(0.0, 0.8, -4.0))
	camera.make_current()
	var plain := await _red_in(view)
	ground.water_reflections = true
	var mirrored := await _red_in(view)
	check(mirrored.x > plain.x + 0.05, "red under the wall: %.2f, and %.2f without" % [mirrored.x, plain.x])
	check(absf(mirrored.y - plain.y) < 0.02, "and nothing where there is no wall")
	ground.reflection_steps = 8
	var quick := await _red_in(view)
	check(quick.x > plain.x + 0.05, "with fewer steps too: %.2f" % quick.x)
	ground.reflection_steps = 24
	var probe := ReflectionProbe.new()
	probe.size = Vector3(30.0, 10.0, 30.0)
	view.add_child(probe)
	var probed := await _red_in(view)
	check(absf(probed.x - mirrored.x) < 0.03, "a ReflectionProbe does not cover it: %.2f" % probed.x)
	view.free()


# How red the water is under the wall and beside it. All of a patch: the search has grain, so a single pixel is luck.
func _red_in(view: SubViewport) -> Vector2:
	await drawn(6)
	var image := view.get_texture().get_image()
	return Vector2(_redness(image, Rect2i(80, 100, 40, 30)), _redness(image, Rect2i(220, 100, 40, 30)))


func _redness(image: Image, patch: Rect2i) -> float:
	var sum := 0.0
	for y in range(patch.position.y, patch.end.y):
		for x in range(patch.position.x, patch.end.x):
			var color := image.get_pixel(x, y)
			sum += color.r - color.g
	return sum / patch.get_area()


func _overlaid(ground: SoftGround3D) -> int:
	return ground._mesh.get_children().filter(_has_overlay).size()


func _has_overlay(block: MeshInstance3D) -> bool:
	return block.material_overlay != null
