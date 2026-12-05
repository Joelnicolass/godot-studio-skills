extends "res://addons/jiggle_kit/tests/jiggle_test.gd"

## A Jiggle3D's life in a game: a push right after reset, back in a tree, a runtime duplicate, a mesh let go, only
## jiggle materials copied (and their next_pass), what is drawn when scaled, scaled to nothing, still and asleep, hidden
## meshes, a nested Jiggle3D, freed colliders and meshes, the editor preview's way back, and the warnings for a skinned
## mesh, an uneven scale, a flat mesh, a shape too stiff to keep up and two Jiggle3D on one mesh.


func test_push_right_after_reset() -> void:
	var setup := func(jiggle: Jiggle3D) -> void: jiggle.profile = calm_profile()
	var jiggle := jiggle_in_tree(null, setup)
	await frames(3)
	jiggle.reset()
	jiggle.push(Vector3(0.0, 2.0, 0.0))
	await frames(3)
	check(written_offset(copy_of(mesh_of(jiggle))) > 0.001, "a push right after reset() bounces on the next frames")
	drop(jiggle)


func test_back_in_a_tree_starts_from_rest() -> void:
	var setup := func(jiggle: Jiggle3D) -> void: jiggle.profile = calm_profile()
	var jiggle := jiggle_in_tree(null, setup)
	await frames(3)
	var holder := jiggle.get_parent() as Node3D
	holder.remove_child(jiggle)
	holder.position = Vector3(40.0, 0.0, 0.0)
	holder.add_child(jiggle)
	await tree.process_frame
	check(written_offset(copy_of(mesh_of(jiggle))) < 0.000001, "moved 40 m while out of the tree: no whip, at rest")
	drop(jiggle)


func test_a_runtime_duplicate_bends_its_own() -> void:
	var jiggle := jiggle_in_tree()
	await frames(2)
	var original := copy_of(mesh_of(jiggle))
	var holder := jiggle.get_parent()
	var twin := jiggle.duplicate() as Jiggle3D
	holder.add_child(twin)
	await frames(2)
	var twin_copy := copy_of(mesh_of(twin))
	check(mesh_of(twin) != mesh_of(jiggle), "the duplicate has its own mesh")
	check(twin_copy != null and twin_copy != original, "and bends its own copy, not the original's")
	check(twin_copy.get_meta(Jiggle3D.OWN_META, 0) == mesh_of(twin).get_instance_id(), "marked as the twin's mesh's")
	drop(jiggle)


func test_a_mesh_let_go_draws_as_modeled() -> void:
	var b := box_mesh(Vector3(0.4, 0.3, 0.4), jiggle_material(), "B")
	b.position = Vector3(0.6, 0.15, 0.0)
	var setup := func(jiggle: Jiggle3D) -> void:
		jiggle.profile = calm_profile()
		jiggle.get_parent().add_child(b)
		jiggle.meshes = [mesh_of(jiggle), b] as Array[MeshInstance3D]
	var jiggle := jiggle_in_tree(null, setup)
	await frames(2)
	var margin_before := 0.0
	await moving(jiggle, 0.05, 6)
	var b_copy := copy_of(b)
	check(written_offset(b_copy) > 0.001, "the sibling mesh bends too")
	check(b.extra_cull_margin > 0.0, "with its cull margin grown")
	jiggle.meshes = [mesh_of(jiggle)] as Array[MeshInstance3D]
	jiggle.rebuild()
	check(written_offset(b_copy) == 0.0, "rebuilt without it: it draws as modeled")
	check(b.extra_cull_margin == margin_before, "and its cull margin is back")
	jiggle.meshes = [mesh_of(jiggle), b] as Array[MeshInstance3D]
	jiggle.rebuild()
	await moving(jiggle, 0.05, 6)
	var holder := jiggle.get_parent()
	holder.remove_child(jiggle)
	jiggle.free()
	check(written_offset(b_copy) == 0.0 and b.extra_cull_margin == margin_before, "the Jiggle3D freed: the same")
	holder.get_parent().remove_child(holder)
	holder.free()


func test_only_jiggle_materials_are_copied() -> void:
	var plain := ShaderMaterial.new()
	plain.shader = Shader.new()
	plain.shader.code = "shader_type spatial;\nvoid fragment() { ALBEDO = vec3(1.0); }\n"
	var eyes := box_mesh(Vector3(0.1, 0.1, 0.1), plain, "Eyes")
	var setup := func(jiggle: Jiggle3D) -> void: jiggle.add_child(eyes)
	var jiggle := jiggle_in_tree(null, setup)
	await frames(2)
	check(eyes.get_surface_override_material(0) == null, "a ShaderMaterial with no jiggle shader is left shared")
	check(copy_of(mesh_of(jiggle)) != null, "the jiggle one is copied")
	drop(jiggle)


func test_next_pass_bends_too() -> void:
	var outline := jiggle_material()
	var body := jiggle_material()
	body.next_pass = outline
	var jiggle := jiggle_in_tree(body)
	await frames(2)
	var copy := copy_of(mesh_of(jiggle))
	var outline_copy := copy.next_pass as ShaderMaterial
	check(outline_copy != null and outline_copy != outline, "a next_pass with the jiggle shader is copied too")
	check(body.next_pass == outline, "the original keeps its own")
	await moving(jiggle, 0.05, 6)
	check(written_offset(outline_copy) > 0.001, "and it bends with the body: %f" % written_offset(outline_copy))
	drop(jiggle)


func test_written_offsets_follow_closely_when_scaled() -> void:
	var setup := func(jiggle: Jiggle3D) -> void:
		jiggle.profile = calm_profile()
		(jiggle.get_parent() as Node3D).scale = Vector3.ONE * 10.0
	var jiggle := jiggle_in_tree(null, setup)
	await frames(2)
	jiggle.push(Vector3(0.05, 0.0, 0.0))
	var worst := 0.0
	for i in 20:
		await tree.process_frame
		var written: Variant = copy_of(mesh_of(jiggle)).get_shader_parameter(&"jiggle_offsets")
		var now := jiggle.lattice.offsets()
		if written is PackedVector3Array and (written as PackedVector3Array).size() == now.size():
			for p in now.size():
				worst = maxf(worst, ((written as PackedVector3Array)[p] - now[p]).length())
	var allowed := Jiggle3D.WRITE_EPSILON_M / 10.0 * sqrt(3.0) + 0.000001
	check(worst <= allowed, "scaled x10, what is drawn is within half a millimetre in the world: %f" % worst)
	drop(jiggle)


func test_scaled_to_nothing_it_waits() -> void:
	var setup := func(jiggle: Jiggle3D) -> void: (jiggle.get_parent() as Node3D).scale = Vector3.ZERO
	var jiggle := jiggle_in_tree(null, setup)
	await frames(3)
	check(jiggle.lattice.count() == 0 and jiggle.is_processing(), "a pop-in from scale 0: it waits, no lattice yet")
	(jiggle.get_parent() as Node3D).scale = Vector3.ONE
	await frames(2)
	check(jiggle.lattice.count() == 27, "grown: it lays its lattice")
	check(copy_of(mesh_of(jiggle)).get_shader_parameter(&"jiggle_dims") == Vector3i(3, 3, 3), "and bends")
	drop(jiggle)


func test_still_it_rests_and_costs_little() -> void:
	var jiggle := jiggle_in_tree()
	var waited := 0
	while not jiggle.lattice.is_sleeping() and waited < 2000:
		await tree.process_frame
		waited += 1
	check(jiggle.lattice.is_sleeping(), "still and settled, its lattice sleeps (%d frames)" % waited)
	var copy := copy_of(mesh_of(jiggle))
	copy.set_shader_parameter(&"jiggle_offsets", null)
	await frames(3)
	check(copy.get_shader_parameter(&"jiggle_offsets") == null, "asleep, it writes nothing")
	await moving(jiggle, 0.05, 3)
	check(written_offset(copy) > 0.001, "moved, it wakes and writes again")
	drop(jiggle)


func test_hidden_meshes_rest() -> void:
	var jiggle := jiggle_in_tree()
	await frames(3)
	mesh_of(jiggle).visible = false
	await frames(2)
	check(not jiggle.lattice.is_started(), "every mesh hidden: it rests, as if hidden itself")
	drop(jiggle)


func test_a_nested_jiggle_keeps_its_meshes() -> void:
	var outer := Jiggle3D.new()
	var body := box_mesh(Vector3.ONE, jiggle_material(), "Body")
	var inner := Jiggle3D.new()
	var hat := box_mesh(Vector3.ONE, jiggle_material(), "Hat")
	inner.add_child(hat)
	outer.add_child(body)
	outer.add_child(inner)
	var only_body: Array[MeshInstance3D] = [body]
	check(outer.mesh_list() == only_body, "an outer Jiggle3D leaves an inner one's meshes alone")
	outer.free()


func test_freed_collider_and_mesh() -> void:
	var ball := JiggleSphere3D.new()
	var b := box_mesh(Vector3(0.4, 0.3, 0.4), jiggle_material(), "B")
	var setup := func(jiggle: Jiggle3D) -> void:
		jiggle.get_parent().add_child(ball)
		jiggle.get_parent().add_child(b)
		jiggle.colliders = [ball] as Array[JiggleSphere3D]
		jiggle.meshes = [mesh_of(jiggle), b] as Array[MeshInstance3D]
	var jiggle := jiggle_in_tree(null, setup)
	await frames(2)
	ball.free()
	b.free()
	await moving(jiggle, 0.05, 4)
	check(written_offset(copy_of(mesh_of(jiggle))) > 0.001, "a freed collider and a freed mesh: it goes on")
	drop(jiggle)


func test_the_preview_puts_everything_back() -> void:
	# The editor's Wobble draws copies through the RenderingServer; its way back runs here without an editor.
	var original := jiggle_material()
	var setup := func(jiggle: Jiggle3D) -> void: (jiggle.get_child(0) as MeshInstance3D).material_override = original
	var jiggle := jiggle_in_tree(StandardMaterial3D.new(), setup)
	await frames(1)
	var mesh := mesh_of(jiggle)
	var ours := mesh.material_override
	var preview := jiggle.duplicate() as Jiggle3D
	jiggle.get_parent().add_child(preview)
	preview.meshes = [mesh] as Array[MeshInstance3D]
	check(preview._build(true), "a preview build over a material_override")
	var copy := weakref(preview._targets[0].material)
	check(copy.get_ref() != ours, "it bends a copy of its own")
	preview._previewing = true
	preview._stop_preview()
	check(preview._targets.is_empty(), "stopped: it lets go of its copies")
	check(copy.get_ref() == null, "which are gone")
	check(mesh.material_override == ours and mesh.get_surface_override_material(0) == null, "the mesh's own, as before")
	drop(jiggle)


func test_more_warnings() -> void:
	var skinned_setup := func(jiggle: Jiggle3D) -> void: (jiggle.get_child(0) as MeshInstance3D).skin = Skin.new()
	var skinned := jiggle_in_tree(null, skinned_setup)
	check(" ".join(skinned._get_configuration_warnings()).contains("skinned"), "a skinned mesh: a warning")
	drop(skinned)
	var stretched_setup := func(jiggle: Jiggle3D) -> void: jiggle.scale = Vector3(1.0, 2.0, 1.0)
	var stretched := jiggle_in_tree(null, stretched_setup)
	check(" ".join(stretched._get_configuration_warnings()).contains("Scaled differently"), "uneven scale: a warning")
	drop(stretched)
	var flat_setup := func(jiggle: Jiggle3D) -> void:
		var quad := jiggle.get_child(0) as MeshInstance3D
		var plane := PlaneMesh.new()
		plane.material = jiggle_material()
		quad.mesh = plane
	var flat := jiggle_in_tree(null, flat_setup)
	check(" ".join(flat._get_configuration_warnings()).contains("flat from the held side"), "a flat mesh: a warning")
	drop(flat)
	var fast_setup := func(jiggle: Jiggle3D) -> void:
		jiggle.profile = JiggleProfile.new()
		jiggle.profile.shape_hz = 15.0
		jiggle.profile.shape_damping = 1.0
	var fast := jiggle_in_tree(null, fast_setup)
	check(
		" ".join(fast._get_configuration_warnings()).contains("slow motion"), "a shape too stiff to keep up: a warning"
	)
	drop(fast)
	var shared := box_mesh(Vector3(0.4, 0.3, 0.4), jiggle_material(), "Shared")
	var holder := Node3D.new()
	var a := Jiggle3D.new()
	var b := Jiggle3D.new()
	holder.add_child(shared)
	holder.add_child(a)
	holder.add_child(b)
	a.meshes = [shared] as Array[MeshInstance3D]
	b.meshes = [shared] as Array[MeshInstance3D]
	tree.root.add_child(holder)
	var scene := tree.current_scene
	tree.current_scene = holder
	check(" ".join(a._get_configuration_warnings()).contains("bent by"), "two Jiggle3D on one mesh: a warning")
	tree.current_scene = scene
	tree.root.remove_child(holder)
	holder.free()
