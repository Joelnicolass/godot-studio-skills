extends "res://addons/jiggle_kit/tests/jiggle_test.gd"

## Jiggle3D and JiggleSphere3D in a scene: each node bends its own copy of each material, the held side, the box over
## the meshes, the spheres in the shader's space, push/reset/rebuild, hidden, the warnings, and the shader's uniforms.
## Its life in a game (let go, back in a tree, duplicated, scaled to nothing, still) is in test_node_life.gd.

const INCLUDE := "res://addons/jiggle_kit/shaders/jiggle.gdshaderinc"


func test_ready_bends_its_own_copy() -> void:
	var original := jiggle_material()
	var jiggle := jiggle_in_tree(original)
	await frames(2)
	var mesh := mesh_of(jiggle)
	var copy := mesh.get_surface_override_material(0) as ShaderMaterial
	check(copy != null and copy != original, "the mesh draws with a copy of its material")
	check(copy != null and copy.get_meta(Jiggle3D.OWN_META, 0) == mesh.get_instance_id(), "marked as this mesh's")
	check(original.get_shader_parameter(&"jiggle_dims") == null, "the original is untouched")
	if copy != null:
		check(copy.get_shader_parameter(&"jiggle_dims") == Vector3i(3, 3, 3), "the copy knows the lattice's dims")
		var size: Vector3 = copy.get_shader_parameter(&"jiggle_size")
		check(size.is_equal_approx(Vector3(0.48, 0.3, 0.48)), "and its box (the margin on the sides only): %s" % size)
		check(Jiggle3D.own_material(mesh) == copy, "own_material() gives the game that same copy")
	check(
		is_equal_approx(mesh.extra_cull_margin, jiggle.profile.max_offset_m),
		"its box grows by the cap, so it is not culled bent: %f" % mesh.extra_cull_margin
	)
	drop(jiggle)


func test_two_jiggles_share_nothing() -> void:
	var shared := jiggle_material()
	var a := jiggle_in_tree(shared)
	var b := jiggle_in_tree(shared)
	await frames(2)
	var copy_a := mesh_of(a).get_surface_override_material(0)
	var copy_b := mesh_of(b).get_surface_override_material(0)
	check(copy_a != null and copy_b != null and copy_a != copy_b, "two jiggles with one material bend two copies")
	drop(a)
	drop(b)


func test_the_game_paints_the_same_copy() -> void:
	var made: Array[ShaderMaterial] = []
	var setup := func(jiggle: Jiggle3D) -> void:
		made.append(Jiggle3D.own_material(jiggle.get_child(0) as MeshInstance3D))
	var jiggle := jiggle_in_tree(null, setup)
	await frames(2)
	check(
		made[0] != null and mesh_of(jiggle).get_surface_override_material(0) == made[0],
		"a copy taken before _ready is the one it bends"
	)
	check(made[0].get_shader_parameter(&"jiggle_dims") == Vector3i(3, 3, 3), "and it got the lattice")
	drop(jiggle)


func test_material_override() -> void:
	var original := jiggle_material()
	var setup := func(jiggle: Jiggle3D) -> void:
		var mesh := jiggle.get_child(0) as MeshInstance3D
		mesh.material_override = original
	var jiggle := jiggle_in_tree(StandardMaterial3D.new(), setup)
	await frames(2)
	var mesh := mesh_of(jiggle)
	check(
		mesh.material_override != original and mesh.material_override is ShaderMaterial, "a material_override is copied"
	)
	check(mesh.get_surface_override_material(0) == null, "and no surface gets one of its own")
	check(original.get_shader_parameter(&"jiggle_dims") == null, "the original override is untouched")
	drop(jiggle)


func test_a_mesh_without_the_shader() -> void:
	var plain := StandardMaterial3D.new()
	var jiggle := jiggle_in_tree(plain)
	await frames(3)
	var mesh := mesh_of(jiggle)
	check(mesh.get_surface_override_material(0) == null, "a StandardMaterial3D is left alone")
	var warned := false
	for warning in jiggle._get_configuration_warnings():
		warned = warned or warning.contains("no jiggle shader")
	check(warned, "and the node warns it won't bend")
	check(not Jiggle3D.uses_jiggle(plain), "uses_jiggle: a StandardMaterial3D, no")
	check(Jiggle3D.uses_jiggle(jiggle_material()), "the ready shader, yes")
	var own := ShaderMaterial.new()
	own.shader = Shader.new()
	own.shader.code = (
		'shader_type spatial;\n#include "%s"\nvoid vertex() { jiggle_bend(VERTEX, NORMAL, TANGENT, BINORMAL); }\n'
		% INCLUDE
	)
	check(Jiggle3D.uses_jiggle(own), "a shader of the game's with the include, yes")
	drop(jiggle)


func test_a_move_reaches_the_material() -> void:
	var setup := func(jiggle: Jiggle3D) -> void: jiggle.profile = calm_profile()
	var jiggle := jiggle_in_tree(null, setup)
	await frames(10)
	var copy := mesh_of(jiggle).get_surface_override_material(0) as ShaderMaterial
	check(written_offset(copy) < 0.000001, "standing still with no gravity: zero offsets")
	var holder := jiggle.get_parent() as Node3D
	for i in 6:
		holder.position.x += 0.05
		await tree.process_frame
	check(written_offset(copy) > 0.005, "moving: the offsets reach the material: %f" % written_offset(copy))
	jiggle.reset()
	await tree.process_frame
	check(written_offset(copy) < 0.000001, "reset: back at rest at once")
	jiggle.push(Vector3(1.0, 0.0, 0.0))
	await frames(2)
	check(written_offset(copy) > 0.001, "push: it wobbles: %f" % written_offset(copy))
	holder.visible = false
	await frames(2)
	check(not jiggle.lattice.is_started(), "hidden: it rests (and costs nothing)")
	holder.visible = true
	await frames(2)
	check(jiggle.lattice.is_started() and written_offset(copy) < 0.000001, "shown again: it starts from rest")
	drop(jiggle)


func test_held_sides() -> void:
	var expected := {
		Jiggle3D.HeldSide.BOTTOM: Vector3.DOWN,
		Jiggle3D.HeldSide.TOP: Vector3.UP,
		Jiggle3D.HeldSide.BACK: Vector3.BACK,
		Jiggle3D.HeldSide.FRONT: Vector3.FORWARD,
		Jiggle3D.HeldSide.LEFT: Vector3.LEFT,
		Jiggle3D.HeldSide.RIGHT: Vector3.RIGHT,
	}
	for side: Jiggle3D.HeldSide in expected:
		var down := Jiggle3D.held_basis(side) * Vector3.DOWN
		check(
			down.is_equal_approx(expected[side]),
			"%s: the lattice's held side points %s: %s" % [Jiggle3D.HeldSide.keys()[side], expected[side], down]
		)
	var setup := func(jiggle: Jiggle3D) -> void: jiggle.held_side = Jiggle3D.HeldSide.TOP
	var jiggle := jiggle_in_tree(null, setup)
	await frames(2)
	var box := jiggle.lattice.box()
	check(
		is_equal_approx(box.position.y, -0.3) and is_equal_approx(box.size.y, 0.3),
		"held at the top, the box's bottom is the mesh's top: %s" % box
	)
	var held := jiggle.lattice_to_world() * jiggle.lattice.rest_of(0)
	check(is_equal_approx(held.y, 0.3), "and its held layer sits at the mesh's top: %s" % held)
	drop(jiggle)


func test_which_meshes() -> void:
	var jiggle := Jiggle3D.new()
	var a := box_mesh(Vector3.ONE, jiggle_material(), "A")
	var group := Node3D.new()
	var b := box_mesh(Vector3.ONE, jiggle_material(), "B")
	group.add_child(b)
	jiggle.add_child(a)
	jiggle.add_child(group)
	var all: Array[MeshInstance3D] = [a, b]
	check(jiggle.mesh_list() == all, "empty 'meshes': every MeshInstance3D under it")
	var listed: Array[MeshInstance3D] = [b]
	jiggle.meshes = listed
	check(jiggle.mesh_list() == listed, "else the listed ones")
	jiggle.free()


func test_spheres_reach_the_shader() -> void:
	var ball := JiggleSphere3D.new()
	ball.radius_m = 0.2
	ball.position = Vector3(0.0, 0.5, 0.0)
	var setup := func(jiggle: Jiggle3D) -> void:
		jiggle.get_parent().add_child(ball)
		jiggle.colliders = [ball] as Array[JiggleSphere3D]
		(jiggle.get_parent() as Node3D).scale = Vector3.ONE * 2.0
	var jiggle := jiggle_in_tree(null, setup)
	await frames(2)
	var copy := mesh_of(jiggle).get_surface_override_material(0) as ShaderMaterial
	check(copy.get_shader_parameter(&"jiggle_sphere_count") == 1, "one sphere in the shader")
	var spheres: Variant = copy.get_shader_parameter(&"jiggle_spheres")
	var first := (spheres as PackedVector4Array)[0] if spheres is PackedVector4Array else Vector4.ZERO
	check(first.is_equal_approx(Vector4(0.0, 0.5, 0.0, 0.2)), "in lattice space (scaled x2 with it): %s" % first)
	check(is_equal_approx(ball.world_radius(), 0.4), "its world radius has the scale: %f" % ball.world_radius())
	drop(jiggle)


func test_sphere_fits_its_mesh() -> void:
	var head := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.3
	sphere.height = 0.6
	head.mesh = sphere
	head.position = Vector3(1.0, 2.0, 3.0)
	var ball := JiggleSphere3D.new()
	head.add_child(ball)
	tree.root.add_child(head)
	check(ball.fit_to(head), "fit_to a sphere mesh")
	check(ball.global_position.is_equal_approx(Vector3(1.0, 2.0, 3.0)), "at its center: %s" % ball.global_position)
	check(absf(ball.radius_m - 0.3) < 0.001, "with its radius: %f" % ball.radius_m)
	var nothing := MeshInstance3D.new()
	check(not ball.fit_to(nothing), "a mesh with nothing: false")
	nothing.free()
	head.free()


func test_warnings() -> void:
	var empty := Jiggle3D.new()
	var warnings := " ".join(empty._get_configuration_warnings())
	check(warnings.contains("No mesh"), "no mesh: a warning")
	empty.free()
	var setup := func(jiggle: Jiggle3D) -> void:
		jiggle.particles_per_axis = Vector3i(5, 5, 5)
		jiggle.colliders = [null] as Array[JiggleSphere3D]
	var bad := jiggle_in_tree(null, setup)
	warnings = " ".join(bad._get_configuration_warnings())
	check(warnings.contains("particles_per_axis"), "125 particles: a warning")
	check(warnings.contains("empty slot"), "an empty collider slot: a warning")
	check(not bad.is_processing(), "and it does not run")
	drop(bad)
	var good := jiggle_in_tree()
	check(good._get_configuration_warnings().is_empty(), "a box with the ready shader: no warning")
	drop(good)


func test_rebuild_and_profile() -> void:
	var jiggle := jiggle_in_tree()
	await frames(2)
	jiggle.particles_per_axis = Vector3i(2, 5, 2)
	jiggle.rebuild()
	check(jiggle.lattice.count() == 20, "rebuild: the new lattice (20 particles)")
	var copy := mesh_of(jiggle).get_surface_override_material(0) as ShaderMaterial
	check(copy.get_shader_parameter(&"jiggle_dims") == Vector3i(2, 5, 2), "and the material knows it")
	jiggle.profile = null
	await frames(2)
	check(jiggle.lattice.profile != null, "no profile: the defaults")
	var stiff := JiggleProfile.new()
	jiggle.profile = stiff
	check(jiggle.lattice.profile == stiff, "a new profile reaches the lattice at once")
	drop(jiggle)


func test_the_include_has_every_uniform() -> void:
	var text := FileAccess.get_file_as_string(INCLUDE)
	for param: StringName in [
		Jiggle3D.PARAM_MESH_TO_LATTICE,
		Jiggle3D.PARAM_LATTICE_TO_MESH,
		Jiggle3D.PARAM_MIN,
		Jiggle3D.PARAM_SIZE,
		Jiggle3D.PARAM_DIMS,
		Jiggle3D.PARAM_OFFSETS,
		Jiggle3D.PARAM_SPHERES,
		Jiggle3D.PARAM_SPHERE_COUNT
	]:
		check(
			RegEx.create_from_string("uniform\\s+\\w+\\s+%s\\b" % param).search(text) != null,
			"the include has uniform %s" % param
		)
	check(text.contains("jiggle_offsets[%d]" % JiggleLattice.MAX_PARTICLES), "the offsets array holds MAX_PARTICLES")
	check(text.contains("jiggle_spheres[%d]" % JiggleLattice.MAX_SPHERES), "the spheres array holds MAX_SPHERES")
