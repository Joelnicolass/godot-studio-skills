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
