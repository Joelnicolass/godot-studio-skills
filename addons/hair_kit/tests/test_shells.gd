extends "res://addons/hair_kit/tests/hair_test.gd"

## HairShells3D: shell_mesh() draws a mesh n times, each copy told how far out it is (UV2.x), its triangles, UVs,
## colours and bones kept; under a MeshInstance3D the node makes its copies from the parent's mesh, skinned as it is,
## with a copy of the kit's fur until another is picked, makes them again when the mesh (also edited in place), its
## skin or skeleton or `shells` change or it moves under another body, keeps the tips in its bounds as the fur changes,
## casts no shadow and warns when it cannot work. The copies are never saved.


## A small sphere as an ArrayMesh, with colours and each vertex weighted to two bones (`per_vertex` 4 or 8 slots).
func source_mesh(per_vertex := 4) -> ArrayMesh:
	var sphere := SphereMesh.new()
	sphere.radial_segments = 8
	sphere.rings = 4
	var arrays := sphere.get_mesh_arrays()
	var size := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var colours := PackedColorArray()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for i in size:
		colours.append(Color(float(i % 5) / 4.0, 0.5, 1.0, 1.0))
		var slots_bones: Array[int] = [i % 3, 3 + i % 2]
		var slots_weights: Array[float] = [0.75, 0.25]
		for slot in per_vertex - 2:
			slots_bones.append(0)
			slots_weights.append(0.0)
		bones.append_array(PackedInt32Array(slots_bones))
		weights.append_array(PackedFloat32Array(slots_weights))
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	var mesh := ArrayMesh.new()
	var flags := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per_vertex == 8 else 0
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	return mesh


func test_shell_mesh_copies() -> void:
	var source := source_mesh()
	var shelled := HairShells3D.shell_mesh(source, 5)
	var before := arrays_of(source)
	var after := arrays_of(shelled)
	var vertices: PackedVector3Array = before[Mesh.ARRAY_VERTEX]
	var size := vertices.size()
	var indices: PackedInt32Array = before[Mesh.ARRAY_INDEX]
	var out_vertices: PackedVector3Array = after[Mesh.ARRAY_VERTEX]
	var out_indices: PackedInt32Array = after[Mesh.ARRAY_INDEX]
	check(shelled.get_surface_count() == 1, "one surface for one")
	check(out_vertices.size() == size * 5, "5 copies of each vertex: %d of %d" % [out_vertices.size(), size])
	check(out_indices.size() == indices.size() * 5, "and of each triangle: %d" % out_indices.size())
	var away: PackedVector2Array = (
		after[Mesh.ARRAY_TEX_UV2] if after[Mesh.ARRAY_TEX_UV2] != null else PackedVector2Array()
	)
	var uvs: PackedVector2Array = before[Mesh.ARRAY_TEX_UV]
	var out_uvs: PackedVector2Array = after[Mesh.ARRAY_TEX_UV]
	var normals: PackedVector3Array = before[Mesh.ARRAY_NORMAL]
	var out_normals: PackedVector3Array = after[Mesh.ARRAY_NORMAL]
	var colours: PackedColorArray = before[Mesh.ARRAY_COLOR]
	var out_colours: PackedColorArray = after[Mesh.ARRAY_COLOR]
	var copied := 0
	var how_far := 0
	for shell in 5:
		for i in size:
			var at := shell * size + i
			if (
				out_vertices[at] != vertices[i]
				or out_uvs[at] != uvs[i]
				or not near_v(out_normals[at], normals[i], 1e-3)
				or out_colours[at] != colours[i]
			):
				copied += 1
			if away.size() != size * 5 or not away[at].is_equal_approx(Vector2((shell + 1) / 5.0, 0.0)):
				how_far += 1
	check(copied == 0, "each copy where the mesh is, its normals, UVs and colours kept: %d off" % copied)
	check(how_far == 0, "each copy's UV2.x how far out it is, 1/n to 1: %d off" % how_far)
	var offsets := 0
	for shell in 5:
		for i in indices.size():
			if out_indices[shell * indices.size() + i] != indices[i] + shell * size:
				offsets += 1
	check(offsets == 0, "each copy's triangles on its own vertices: %d off" % offsets)
	var bones: PackedInt32Array = before[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = before[Mesh.ARRAY_WEIGHTS]
	var out_bones: Variant = after[Mesh.ARRAY_BONES]
	var out_weights: Variant = after[Mesh.ARRAY_WEIGHTS]
	var skinned := out_bones is PackedInt32Array and out_weights is PackedFloat32Array
	check(skinned, "its bones and weights")
	if skinned:
		var all_bones := out_bones as PackedInt32Array
		var all_weights := out_weights as PackedFloat32Array
		check(all_bones.size() == bones.size() * 5 and all_weights.size() == weights.size() * 5, "for every copy")
		var off := 0
		for shell in 5:
			for i in bones.size():
				var at := shell * bones.size() + i
				if all_bones[at] != bones[i] or not near(all_weights[at], weights[i], 1e-4):
					off += 1
		check(off == 0, "the same bones and weights: %d off" % off)
	check(shelled.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS == 0, "4 weights a vertex: 4")


func test_eight_weights_kept() -> void:
	var source := source_mesh(8)
	var size := (arrays_of(source)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var shelled := HairShells3D.shell_mesh(source, 3)
	check(shelled.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS != 0, "8 weights a vertex: still 8")
	var bones: Variant = arrays_of(shelled)[Mesh.ARRAY_BONES]
	check(
		bones is PackedInt32Array and (bones as PackedInt32Array).size() == size * 8 * 3, "8 bones a vertex, 3 copies"
	)


func test_surfaces() -> void:
	var mesh := source_mesh()
	var box := BoxMesh.new().get_mesh_arrays()
	box[Mesh.ARRAY_INDEX] = null
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, box)
	var lines := []
	lines.resize(Mesh.ARRAY_MAX)
	lines[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.UP])
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, lines)
	var shelled := HairShells3D.shell_mesh(mesh, 4)
	check(shelled.get_surface_count() == 2, "triangles only: the lines are left out: %d" % shelled.get_surface_count())
	var box_size := (box[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var second := arrays_of(shelled, 1)
	check((second[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() == box_size * 4, "each surface copied")
	check(second[Mesh.ARRAY_INDEX] == null, "no indices: none")
	var primitive := HairShells3D.shell_mesh(SphereMesh.new(), 2)
	var sphere_size := (SphereMesh.new().get_mesh_arrays()[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	check(vertex_count(primitive) == sphere_size * 2, "a primitive mesh as well")


func test_under_a_mesh() -> void:
	var skin := Skin.new()
	var shells := shells_in_tree(
		SphereMesh.new(),
		func(node: HairShells3D) -> void:
			node.shells = 4
			node.position = Vector3(1.0, 2.0, 3.0)
			var parent_body := node.get_parent() as MeshInstance3D
			parent_body.skin = skin
			var bones := Skeleton3D.new()
			bones.name = "Bones"
			parent_body.get_parent().add_child(bones)
			parent_body.skeleton = NodePath("../Bones")
	)
	var body := shells.get_parent() as MeshInstance3D
	check(shells.mesh != null and vertex_count(shells.mesh) == vertex_count(body.mesh) * 4, "4 copies of its parent")
	var kit_fur := load(HairShells3D.DEFAULT_FUR) as ShaderMaterial
	var shown := shells.material_override as ShaderMaterial
	check(
		shown != null and shown != kit_fur and shown.shader == kit_fur.shader,
		"none picked: a copy of the kit's fur, its own to tune"
	)
	check(shells.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "the copies cast no shadow")
	check(shells.transform == Transform3D.IDENTITY, "right on its parent")
	check(shells.skin == skin, "skinned as its parent")
	check(
		shells.get_node_or_null(shells.skeleton) == body.get_node(body.skeleton),
		"by its skeleton: %s" % shells.skeleton
	)
	check(shells._get_configuration_warnings().is_empty(), "no warning: %s" % shells._get_configuration_warnings())
	drop(shells)
	var picked := StandardMaterial3D.new()
	var own := shells_in_tree(BoxMesh.new(), func(node: HairShells3D) -> void: node.material_override = picked)
	check(own.material_override == picked, "a material it was given stays")
	var own_body := own.get_parent() as MeshInstance3D
	check(
		own.get_node_or_null(own.skeleton) == own_body.get_node_or_null(own_body.skeleton), "its parent's skeleton path"
	)
	drop(own)


func test_rebuilds() -> void:
	var shells := shells_in_tree(SphereMesh.new(), func(node: HairShells3D) -> void: node.shells = 4)
	var body := shells.get_parent() as MeshInstance3D
	body.mesh = BoxMesh.new()
	await frames(2)
	check(vertex_count(shells.mesh) == vertex_count(body.mesh) * 4, "a new mesh on its parent: copies of it")
	shells.shells = 6
	check(vertex_count(shells.mesh) == vertex_count(body.mesh) * 6, "6 shells: 6 copies at once")
	shells.shells = 1
	check(shells.shells == 2, "at least 2")
	shells.shells = 100
	check(shells.shells == 64, "at most 64")
	body.mesh = null
	await frames(2)
	check(shells.mesh == null, "no mesh on its parent: none")
	var warnings := shells._get_configuration_warnings()
	check(warnings.size() == 1 and warnings[0].contains("no mesh"), "and it says so: %s" % warnings)
	drop(shells)


func test_moves_to_another_mesh() -> void:
	# Moved under another body, it grows on that one: skinned as that body when the mesh is the same, and from its
	# mesh when it has another.
	var shared := SphereMesh.new()
	var shells := shells_in_tree(shared, func(node: HairShells3D) -> void: node.shells = 3)
	var first_holder := shells.get_parent().get_parent()
	var twin := shells_in_tree(shared)
	var twin_body := twin.get_parent() as MeshInstance3D
	twin_body.skin = Skin.new()
	shells.reparent(twin_body)
	await frames(2)
	check(shells.skin == twin_body.skin, "the same mesh on another body: skinned as that body")
	var boxed := shells_in_tree(BoxMesh.new())
	var box_body := boxed.get_parent() as MeshInstance3D
	shells.reparent(box_body)
	await frames(2)
	check(vertex_count(shells.mesh) == vertex_count(box_body.mesh) * 3, "another body's mesh: copies of it")
	drop(boxed)
	drop(twin)
	first_holder.free()


func test_warnings() -> void:
	var holder := Node3D.new()
	var shells := HairShells3D.new()
	holder.add_child(shells)
	tree.root.add_child(holder)
	var warnings := shells._get_configuration_warnings()
	check(warnings.size() == 1 and warnings[0].contains("MeshInstance3D"), "not under a mesh: %s" % warnings)
	check(shells.mesh == null and not shells.is_processing(), "nothing to draw, nothing to watch")
	holder.free()
	var plain := shells_in_tree(
		BoxMesh.new(), func(node: HairShells3D) -> void: node.material_override = StandardMaterial3D.new()
	)
	warnings = plain._get_configuration_warnings()
	check(warnings.size() == 1 and warnings[0].contains("fur"), "not a fur material: %s" % warnings)
	drop(plain)
	var arrays := SphereMesh.new().get_mesh_arrays()
	arrays[Mesh.ARRAY_TEX_UV] = null
	arrays[Mesh.ARRAY_TANGENT] = null
	var bare := ArrayMesh.new()
	bare.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var unwrapped := shells_in_tree(bare)
	warnings = unwrapped._get_configuration_warnings()
	check(warnings.size() == 1 and warnings[0].contains("UVs"), "a parent mesh with no UVs: %s" % warnings)
	drop(unwrapped)
	var wrapped := shells_in_tree(source_mesh())
	warnings = wrapped._get_configuration_warnings()
	check(warnings.is_empty(), "one with them, no warning: %s" % warnings)
	drop(wrapped)


func test_cull_margin_holds_the_tips() -> void:
	var fur := (load(HairShells3D.DEFAULT_FUR) as ShaderMaterial).duplicate() as ShaderMaterial
	fur.set_shader_parameter(&"length_m", 0.05)
	fur.set_shader_parameter(&"comb", Vector3(0.0, -0.03, 0.04))
	var shells := shells_in_tree(SphereMesh.new(), func(node: HairShells3D) -> void: node.material_override = fur)
	check(shells.extra_cull_margin >= 0.1 - 1e-6, "length_m and the comb's reach: %f" % shells.extra_cull_margin)
	fur.set_shader_parameter(&"length_m", 0.2)
	fur.set_shader_parameter(&"sway_m", 0.01)
	shells._process(DT)
	check(
		near(shells.extra_cull_margin, 0.26, 1e-5),
		"longer fur and its sway, a larger margin as it runs: %f" % shells.extra_cull_margin
	)
	fur.set_shader_parameter(&"length_m", 0.02)
	shells._process(DT)
	check(near(shells.extra_cull_margin, 0.08, 1e-5), "shorter, a smaller one: %f" % shells.extra_cull_margin)
	drop(shells)


func test_follows_its_parent() -> void:
	# The parent's mesh edited in place (a primitive's size, a reimport), its skin or its skeleton changed.
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	var shells := shells_in_tree(sphere, func(node: HairShells3D) -> void: node.shells = 2)
	var before := shells.mesh.get_aabb().size
	sphere.radius = 2.0
	sphere.height = 4.0
	await frames(2)
	var after := shells.mesh.get_aabb().size
	check(after.x > before.x * 3.5, "its parent's mesh grew in place, so did the copies: %s to %s" % [before, after])
	var body := shells.get_parent() as MeshInstance3D
	var skin := Skin.new()
	body.skin = skin
	shells._process(DT)
	check(shells.skin == skin, "its parent's new skin")
	var bones := Skeleton3D.new()
	bones.name = "Bones"
	body.get_parent().add_child(bones)
	body.skeleton = NodePath("../Bones")
	shells._process(DT)
	check(shells.get_node_or_null(shells.skeleton) == bones, "its parent's new skeleton: %s" % shells.skeleton)
	drop(shells)


func test_copies_are_not_saved() -> void:
	var shells := shells_in_tree(SphereMesh.new())
	var body := shells.get_parent()
	var holder := body.get_parent()
	body.owner = holder
	shells.owner = holder
	var shown: Array[String] = []
	for property in shells.get_property_list():
		var name: String = property["name"]
		var usage: int = property["usage"]
		var made := ["mesh", "skin", "skeleton", "extra_cull_margin", "cast_shadow"]
		if name in made and usage & (PROPERTY_USAGE_STORAGE | PROPERTY_USAGE_EDITOR):
			shown.append(name)
	check(shown.is_empty(), "the copies, skin, skeleton, margin and shadow are neither saved nor shown: %s" % [shown])
	var packed := PackedScene.new()
	packed.pack(holder)
	var state := packed.get_state()
	var saved: Array[String] = []
	for i in state.get_node_property_count(2):
		saved.append(String(state.get_node_property_name(2, i)))
	check(String(state.get_node_name(2)) == "HairShells3D" and not saved.has("mesh"), "the saved scene: %s" % [saved])
	var loaded := packed.instantiate()
	tree.root.add_child(loaded)
	var again := loaded.get_node("Body/HairShells3D") as HairShells3D
	check(again.mesh != null and vertex_count(again.mesh) == vertex_count(shells.mesh), "loaded, it makes them again")
	loaded.free()
	drop(shells)
