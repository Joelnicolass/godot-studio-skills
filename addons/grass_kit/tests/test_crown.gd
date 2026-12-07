extends "res://addons/grass_kit/tests/grass_test.gd"

## A tree's crown of cards lit as one volume: GrassCrown knows which materials draw a crown, measures
## the leaves they draw (by surface, through every way a node picks its materials, on a node and below
## it) and writes the box to the material; an empty box takes the crown away. The leaf shader reads
## the crown from where a leaf rests, before the wind moves it. How it looks in each renderer:
## grasskit_lab/checks/crown_check.gd.

const LEAVES := "res://addons/grass_kit/wind/sway_leaves.gdshader"
const SOLID := "res://addons/grass_kit/wind/sway_solid.gdshader"


func _material(path := LEAVES) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load(path) as Shader
	return material


## A mesh of two surfaces: a box for the trunk (surface 0) and a box up high for the leaves (1).
func _tree() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for part: Array in [
		[Vector3(0.4, 2.0, 0.4), Vector3(0.0, 1.0, 0.0)], [Vector3(3.0, 2.0, 2.0), Vector3(0.5, 3.0, 0.0)]
	]:
		var box := BoxMesh.new()
		box.size = part[0]
		var arrays := box.get_mesh_arrays()
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i in vertices.size():
			vertices[i] += part[1]
		arrays[Mesh.ARRAY_VERTEX] = vertices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func test_which_materials_draw_a_crown() -> void:
	check(GrassCrown.is_crown(_material()), "sway_leaves draws a crown")
	check(not GrassCrown.is_crown(_material(SOLID)), "sway_solid does not")
	check(
		not GrassCrown.is_crown(StandardMaterial3D.new()) and not GrassCrown.is_crown(null),
		"nor a standard material, nor none"
	)
	var own := Shader.new()
	own.code = """shader_type spatial;
#include "res://addons/grass_kit/wind/grass_crown.gdshaderinc"
varying vec3 ball;
varying vec3 spot;
void vertex() { ball = grasskit_crown_ball(VERTEX, MODEL_MATRIX); spot = grasskit_crown_spot(VERTEX); }
void fragment() { NORMAL = grasskit_crown_normal(NORMAL, ball, VIEW_MATRIX); ALBEDO = grasskit_crown_tint(spot); }
"""
	var game := ShaderMaterial.new()
	game.shader = own
	check(GrassCrown.is_crown(game), "a game's own shader that includes grass_crown.gdshaderinc does too")


func test_a_crown_is_measured_and_written() -> void:
	var tree := _tree()
	var leaves := GrassCrown.measure(tree, 1)
	check(
		(
			leaves.position.is_equal_approx(Vector3(-1.0, 2.0, -1.0))
			and leaves.size.is_equal_approx(Vector3(3.0, 2.0, 2.0))
		),
		"the leaves' surface alone (%s)" % leaves
	)
	var whole := GrassCrown.measure(tree)
	check(
		whole.position.is_equal_approx(Vector3(-1.0, 0.0, -1.0)) and near(whole.end.y, 4.0),
		"the whole mesh (%s)" % whole
	)
	check(whole.is_equal_approx(GrassCrown.measure(tree, 0).merge(leaves)), "the same as its surfaces together")
	check(GrassCrown.measure(null).size == Vector3.ZERO, "no mesh: nothing")
	var material := _material()
	check(GrassCrown.box_of(material).size == Vector3.ZERO, "a new leaf material has no crown")
	var fitted := GrassCrown.fit(material, tree, 1)
	check(fitted == leaves, "fit returns the box it wrote")
	check(near(material.get_shader_parameter(&"crown_center"), Vector3(0.5, 3.0, 0.0)), "its centre")
	check(near(material.get_shader_parameter(&"crown_size"), Vector3(3.0, 2.0, 2.0)), "its size")
	check(GrassCrown.box_of(material).is_equal_approx(leaves), "and box_of reads it back")
	GrassCrown.write(material, AABB(Vector3(-1.0, 0.0, 2.0), Vector3(2.0, 3.0, 0.0)))
	check(
		GrassCrown.box_of(material).is_equal_approx(AABB(Vector3(-1.0, 0.0, 1.0), Vector3(2.0, 3.0, 2.0))),
		(
			"leaves all in one plane: the crown gets the depth of its thinnest side, around the same centre (%s)"
			% GrassCrown.box_of(material)
		)
	)
	material.set_shader_parameter(&"crown_size", Vector3(2.0, 0.0, 2.0))
	check(
		GrassCrown.box_of(material).size == Vector3.ZERO,
		"a size with a zero axis typed in: no crown, as the shader sees it"
	)
	GrassCrown.write(material, AABB())
	check(GrassCrown.box_of(material).size == Vector3.ZERO, "an empty box takes the crown away")
	GrassCrown.write(null, leaves)
	check(GrassCrown.box_of(_material(SOLID)).size == Vector3.ZERO, "no material, or one with no crown: nothing breaks")


func test_a_node_fits_the_leaves_each_material_draws() -> void:
	var tree := _tree()
	var bark := _material(SOLID)
	var leaves := _material()
	tree.surface_set_material(0, bark)
	tree.surface_set_material(1, leaves)
	var model := MeshInstance3D.new()
	model.mesh = tree
	root.add_child(model)
	check(GrassCrown.materials_of(model).keys() == [leaves], "the mesh's own leaf material, not its bark")
	check(GrassCrown.fit_node(model) == 1, "one crown fitted")
	check(GrassCrown.box_of(leaves).is_equal_approx(GrassCrown.measure(tree, 1)), "to the leaves' surface only")
	var other := _material()
	model.set_surface_override_material(1, other)
	check(GrassCrown.materials_of(model).keys() == [other], "a surface's override wins over the mesh's")
	var whole := _material()
	model.material_override = whole
	check(
		GrassCrown.materials_of(model).get(whole) == PackedInt32Array([0, 1]), "material_override draws every surface"
	)
	GrassCrown.fit_node(model)
	check(GrassCrown.box_of(whole).is_equal_approx(GrassCrown.measure(tree)), "so its crown is the whole mesh")
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = MultiMesh.new()
	batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	batch.multimesh.mesh = tree
	root.add_child(batch)
	var shared := _material()
	tree.surface_set_material(0, shared)
	tree.surface_set_material(1, shared)
	check(GrassCrown.fit_node(batch) == 1, "a MultiMesh: one material drawn by both surfaces")
	check(GrassCrown.box_of(shared).is_equal_approx(GrassCrown.measure(tree)), "measured over both together")
	var bare := MeshInstance3D.new()
	check(GrassCrown.fit_node(bare) == 0, "a node with no mesh: none")
	bare.free()


## A tree as it comes from a model: a root, its bark, and its leaves in one or more nodes (the
## tree's instance, or a node of trees). The selection and everything below it is measured; leaves of
## one material standing in one place are one crown; two models sharing one material are left alone.
func test_a_tree_of_nodes_fits_from_its_root() -> void:
	var tree := _tree()
	var bark := _material(SOLID)
	tree.surface_set_material(0, bark)
	var leaves := _material()
	tree.surface_set_material(1, leaves)
	var oak := Node3D.new()
	oak.position = Vector3(10.0, 0.0, 0.0)
	var model := MeshInstance3D.new()
	model.mesh = tree
	model.position = Vector3(0.0, 0.5, 0.0)
	oak.add_child(model)
	root.add_child(oak)
	var found := GrassCrown.crown_nodes(oak)
	check(found.size() == 1 and found[0] == model, "the leaves under the tree's root, not its bark")
	check(GrassCrown.fit_node(oak) == 1, "fitted from the root")
	check(GrassCrown.box_of(leaves).is_equal_approx(GrassCrown.measure(tree, 1)), "in the leaves' own space")
	# The same tree split in two objects at one place: one crown over both.
	var top := MeshInstance3D.new()
	top.mesh = _box_at(Vector3(1.0, 1.0, 1.0), Vector3(0.0, 5.0, 0.0))
	top.material_override = leaves
	top.position = model.position
	oak.add_child(top)
	var both := GrassCrown.measure(tree, 1).merge(GrassCrown.measure(top.mesh))
	GrassCrown.fit_node(oak)
	check(
		GrassCrown.box_of(leaves).is_equal_approx(both),
		"a tree split in two objects at one place: one crown (%s)" % GrassCrown.box_of(leaves)
	)
	# A second tree of the same model, somewhere else and bigger: the same crown.
	var twin := oak.duplicate() as Node3D
	twin.position = Vector3(-30.0, 2.0, 5.0)
	twin.scale = Vector3.ONE * 2.0
	twin.rotation.y = 1.0
	var forest := Node3D.new()
	root.add_child(forest)
	oak.reparent(forest, false)
	forest.add_child(twin)
	check(GrassCrown.shared_materials(forest).is_empty(), "two trees of one model share their material well")
	check(
		GrassCrown.fit_node(forest) == 1 and GrassCrown.box_of(leaves).is_equal_approx(both),
		"so a node of trees fits it"
	)
	# Another model drawn with the same leaf material: it needs another crown.
	var birch := MeshInstance3D.new()
	birch.mesh = _box_at(Vector3(1.0, 6.0, 1.0), Vector3(0.0, 8.0, 0.0))
	birch.material_override = leaves
	birch.position = Vector3(40.0, 0.0, 0.0)
	forest.add_child(birch)
	var shared := GrassCrown.shared_materials(forest)
	check(shared.size() == 1 and shared[0] == leaves, "two models, one leaf material: shared")
	check(not GrassCrown.measure_node(forest).has(leaves), "measure_node leaves it out")
	GrassCrown.fit_node(forest)
	check(GrassCrown.box_of(leaves).is_equal_approx(both), "and fit_node does not touch it")
	birch.material_override = _material()
	check(
		GrassCrown.shared_materials(forest).is_empty() and GrassCrown.fit_node(forest) == 2,
		"each model its own material: both fit"
	)
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = MultiMesh.new()
	batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	batch.multimesh.mesh = tree
	batch.material_override = _material()
	forest.add_child(batch)
	check(GrassCrown.crown_nodes(forest).has(batch) and GrassCrown.fit_node(forest) == 3, "a MultiMesh under it too")
	check(GrassCrown.crown_nodes(forest, 1).size() == 1, "crown_nodes stops at the first ones asked for")
	var empty := Node3D.new()
	check(GrassCrown.crown_nodes(empty).is_empty() and GrassCrown.fit_node(empty) == 0, "nothing under a node: nothing")
	empty.free()
	forest.free()


## Where leaves stand decides which crown they need: one model's leaves in two objects with
## different origins need two crowns (left alone, like two models); a top_level object stands where
## its own transform says, not under its parent's.
func test_where_the_leaves_stand() -> void:
	var leaves := _material()
	var tree := Node3D.new()
	tree.position = Vector3(10.0, 0.0, 0.0)
	root.add_child(tree)
	var low := MeshInstance3D.new()
	low.mesh = _box_at(Vector3(2.0, 1.0, 2.0), Vector3(0.0, 2.0, 0.0))
	low.material_override = leaves
	low.position = Vector3(-10.0, 0.0, 0.0)
	tree.add_child(low)
	var high := MeshInstance3D.new()
	high.mesh = _box_at(Vector3(1.0, 1.0, 1.0), Vector3(0.0, 3.5, 0.0))
	high.material_override = leaves
	high.top_level = true
	tree.add_child(high)
	# low stands at 10 - 10 = 0; high, top_level at 0, stands there too: one place, one crown.
	check(GrassCrown.shared_materials(tree).is_empty(), "a top_level object stands where its own transform says")
	GrassCrown.fit_node(tree)
	var both := GrassCrown.measure(low.mesh).merge(GrassCrown.measure(high.mesh))
	check(
		GrassCrown.box_of(leaves).is_equal_approx(both),
		"so its leaves and its sibling's make one crown (%s)" % GrassCrown.box_of(leaves)
	)
	# Under its parent again (Godot keeps where it stands), then moved to the parent's origin, 10 m off.
	high.top_level = false
	high.position = Vector3.ZERO
	check(
		GrassCrown.shared_materials(tree).size() == 1,
		"one model's leaves in two objects with different origins: two crowns needed, left alone"
	)
	tree.free()


func _box_at(size: Vector3, center: Vector3) -> ArrayMesh:
	var box := BoxMesh.new()
	box.size = size
	var arrays := box.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in vertices.size():
		vertices[i] += center
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## The leaf shader reads the crown before the wind moves VERTEX (a ball that swayed would make the
## light flicker), and mixes the normal in fragment(), where a card's back has its normal turned
## already. A guard on the shader's source; crown_check.gd shows the light stays put on a moving card.
func test_the_leaf_shader_calls_the_crown_before_the_sway() -> void:
	var code := (load(LEAVES) as Shader).code
	var vertex := code.substr(code.find("void vertex()"), code.find("void fragment()") - code.find("void vertex()"))
	var sway := vertex.find("grasskit_sway(")
	for call in ["grasskit_crown_ball(VERTEX", "grasskit_crown_spot(VERTEX"]:
		check(vertex.find(call) >= 0 and vertex.find(call) < sway, "%s is called before the sway" % call)
	var fragment := code.substr(code.find("void fragment()"))
	check(
		fragment.contains("grasskit_crown_normal(NORMAL") and fragment.contains("grasskit_crown_tint("),
		"and lit in fragment()"
	)
