extends "res://addons/prop_kit/tests/prop_test.gd"

## The trees of `trees/`: every scene has its meshes, materials and collider; the levels limit what is drawn; the crowns
## carry the normals of their masses of leaves; and PropBatch3D leaves them alone.

const DIR := "res://addons/prop_kit/trees/"
const TREES: Array[String] = [
	"buttress_a", "buttress_b", "straight_a", "straight_b", "leaning_a", "leaning_b", "stems_a", "stems_b"
]


func _plant(tree_name: String, levels: PropTreeLevels = null) -> PropTree3D:
	var planted := (load(DIR + tree_name + ".tscn") as PackedScene).instantiate() as PropTree3D
	if levels:
		planted.levels = levels
	root.add_child(planted)
	return planted


func _parts(of: Node) -> Array[MeshInstance3D]:
	var parts: Array[MeshInstance3D] = []
	for child in of.get_children(true):
		if child is MeshInstance3D:
			parts.append(child)
	return parts


func test_every_tree_is_whole() -> void:
	for tree_name in TREES:
		var planted := _plant(tree_name)
		var parts := _parts(planted)
		check(parts.size() == 6, "%s: four meshes and two of its vines (%d)" % [tree_name, parts.size()])
		check(planted.is_in_group(&"prop_obstruction") and planted.collision_layer == 2, tree_name + " is a prop")
		var bare := 0
		for part in parts:
			for i in part.mesh.get_surface_count():
				var material := part.mesh.surface_get_material(i)
				if material == null or not material.resource_path.begins_with(DIR):
					bare += 1
		check(bare == 0, "%s uses the materials of the kit (%d do not)" % [tree_name, bare])
		planted.has_vines = false
		await tree.process_frame
		check(_parts(planted).size() == 4, tree_name + " without vines")
		planted.free()


func test_levels_limit_what_is_drawn() -> void:
	var levels := PropTreeLevels.new()
	var planted := _plant("straight_a", levels)
	var endless := 0
	for part in _parts(planted):
		if part.visibility_range_end == 0.0:
			endless += 1
	check(endless == 3, "with no far limit the crown, the light mesh and its vines go on forever (%d)" % endless)
	levels.far_m = 20.0
	await tree.process_frame
	endless = 0
	var longest := 0.0
	for part in _parts(planted):
		if part.visibility_range_end == 0.0:
			endless += 1
		longest = maxf(longest, part.visibility_range_end)
	check(endless == 0, "with one, all of it ends (%d go on)" % endless)
	check(longest >= 23.0 and longest <= levels.shadow_m, "not before the limit (%.1f m)" % longest)
	var reach: Vector2 = (load(DIR + "crown_leaves.tres") as ShaderMaterial).get_shader_parameter(&"levels_m")
	check(reach.is_equal_approx(Vector2(levels.near_m, 20.0)), "and the shader knows it (%s)" % reach)
	planted.free()
	_plant("straight_a").free()


func test_leaves_look_where_their_mass_does() -> void:
	var planted := _plant("straight_a")
	var crown: ArrayMesh
	for part in _parts(planted):
		if (
			part.mesh.get_surface_count() == 1
			and part.mesh.surface_get_material(0).resource_path.contains("crown_leaves")
		):
			crown = part.mesh
	check(crown != null, "it has a crown")
	var arrays := crown.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var middle := crown.get_aabb().get_center()
	var outwards := 0
	var flat := 0
	var count := 0
	for i in range(0, order.size() if order else points.size(), 30):
		var three := [i, i + 1, i + 2]
		if order:
			three = [order[i], order[i + 1], order[i + 2]]
		var a := points[three[0]]
		var card := (points[three[1]] - a).cross(points[three[2]] - a).normalized()
		count += 1
		outwards += int(normals[three[0]].dot(a - middle) > 0.0)
		flat += int(absf(normals[three[0]].dot(card)) > 0.95)
	check(outwards > count * 0.75, "most normals look out of the crown (%d of %d)" % [outwards, count])
	check(flat < count * 0.3, "and few are the ones of their card (%d of %d)" % [flat, count])
	planted.free()


## The shadow of the leaves can open, and comes closed.
func test_the_crowns_come_without_gaps() -> void:
	var leaves := load(DIR + "shadow_leaves.tres") as ShaderMaterial
	var names := leaves.shader.get_shader_uniform_list().map(func(one: Dictionary) -> String: return one.name)
	check("gaps" in names and "gap_size_m" in names, "its shader has them (%s)" % [names])
	check(leaves.get_shader_parameter(&"gaps") == null, "and the material leaves them as the shader says")
	var closed: Variant = RenderingServer.shader_get_parameter_default(leaves.shader.get_rid(), &"gaps")
	check(closed == null or is_zero_approx(closed), "which is closed (%s)" % closed)


func test_batches_leave_them_alone() -> void:
	PropBatch3D.draw_anywhere = true
	var props := Node3D.new()
	root.add_child(props)
	var planted := (load(DIR + "straight_b.tscn") as PackedScene).instantiate() as PropTree3D
	props.add_child(planted)
	var batch := PropBatch3D.new()
	batch.props = [props]
	root.add_child(batch)
	check(batch.instance_count() == 0, "nothing of it goes to a batch (%d)" % batch.instance_count())
	var hidden := _parts(planted).filter(func(part: MeshInstance3D) -> bool: return not part.visible).size()
	check(hidden == 0, "and nothing of it is hidden (%d)" % hidden)
	PropBatch3D.draw_anywhere = false


func test_trees_3d_runs() -> void:
	var scene := (load("res://addons/prop_kit/examples/trees_3d/trees_3d.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	var scatter := scene.get_node(^"Forest") as PropScatter3D
	var many := scatter.get_child_count()
	check(many > 150, "a forest is planted (%d)" % many)
	var kinds := {}
	for planted: PropTree3D in scatter.get_children():
		kinds[planted.model] = true
	check(kinds.size() == TREES.size(), "with every tree of the kit (%d)" % kinds.size())
	scene.free()
