extends "res://addons/grass_kit/tests/grass_test.gd"

## A tree's crown of cards lit as one volume: GrassCrown knows which materials draw a crown, measures
## the leaves they draw (by surface, through every way a node picks its materials, on a node and below
## it) and writes the box to the material; an empty box takes the crown away. The leaf shader reads
## the crown from where a leaf rests, before the wind moves it. And a crown baked clump by clump:
## GrassCrown.bake finds the clumps, turns each leaf's normal out of its own, darkens the inside, and
## leaves the first mesh and everything else in it as they were; bake_node does it to the leaves under
## a node. How it looks in each renderer: grasskit_lab/checks/crown_check.gd.

const LEAVES := "res://addons/grass_kit/wind/sway_leaves.gdshader"
const BACKLIT := "res://addons/grass_kit/wind/sway_leaves_backlit.gdshader"
const LEAVES_BODY := "res://addons/grass_kit/wind/sway_leaves_body.gdshaderinc"
const GROVE := "res://addons/grass_kit/examples/wind_3d/grove.gd"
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
	check((load(LEAVES) as Shader).code.contains(LEAVES_BODY), "the leaf shader is its body")
	var code := FileAccess.get_file_as_string(LEAVES_BODY)
	var vertex := code.substr(code.find("void vertex()"), code.find("void fragment()") - code.find("void vertex()"))
	var sway := vertex.find("grasskit_sway(")
	for call in ["grasskit_crown_ball(VERTEX", "grasskit_crown_spot(VERTEX"]:
		check(vertex.find(call) >= 0 and vertex.find(call) < sway, "%s is called before the sway" % call)
	var fragment := code.substr(code.find("void fragment()"))
	check(
		fragment.contains("grasskit_crown_normal(NORMAL") and fragment.contains("grasskit_crown_tint("),
		"and lit in fragment()"
	)


## Cards of leaves around each of `middles`, in a ball `wide_m` wide, in one surface.
func _clumps(middles: PackedVector3Array, wide_m: float, cards := 60) -> ArrayMesh:
	var grove := load(GROVE) as GDScript
	var all := SurfaceTool.new()
	for i in middles.size():
		var ball: ArrayMesh = grove.call(&"card_crown", cards, middles[i], Vector3.ONE * wide_m * 0.8, 0.3, i + 1)
		all.append_from(ball, 0, Transform3D.IDENTITY)
	return all.commit()


func _same_surface(a: Array, b: Array) -> bool:
	for part in Mesh.ARRAY_MAX:
		if a[part] != b[part]:
			return false
	return true


func test_a_crown_is_baked_clump_by_clump() -> void:
	var middles := PackedVector3Array([Vector3(-1.5, 4, 0), Vector3(1.5, 4, 0), Vector3(0, 5.5, 0)])
	var mesh := _clumps(middles, 1.5)
	var before := mesh.surface_get_arrays(0)
	var baked := GrassCrown.bake(mesh, 1.5)
	check(_same_surface(before, mesh.surface_get_arrays(0)), "the mesh it was made from is as it was")
	var after := baked.surface_get_arrays(0)
	var vertices: PackedVector3Array = after[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = after[Mesh.ARRAY_NORMAL]
	check(
		vertices == before[Mesh.ARRAY_VERTEX] and after[Mesh.ARRAY_TEX_UV] == before[Mesh.ARRAY_TEX_UV],
		"the same leaves in the same places"
	)
	var out_of_own := 0.0
	var toward_light := [0, 0, 0]
	for i in vertices.size():
		var own := 0
		for clump in 3:
			if vertices[i].distance_to(middles[clump]) < vertices[i].distance_to(middles[own]):
				own = clump
		out_of_own += normals[i].dot((vertices[i] - middles[own]).normalized()) / vertices.size()
		toward_light[own] += signi(int(signf(normals[i].x)))
	check(out_of_own > 0.6, "each leaf looks out of its own clump (%.2f, 1 is straight out)" % out_of_own)
	var each := vertices.size() / 3.0
	check(
		absf(toward_light[0]) < each * 0.8 and absf(toward_light[1]) < each * 0.8,
		"so each clump has a side to the left and one to the right (%s of %d)" % [toward_light, each]
	)
	var again := GrassCrown.bake(mesh, 1.5).surface_get_arrays(0)
	check(_same_surface(after, again), "baked twice: the same crown")
	var rebaked := GrassCrown.bake(baked, 1.5)
	var after_again := rebaked.surface_get_arrays(0)
	var moved := 0.0
	for i in vertices.size() * 4:
		moved = maxf(moved, absf(after[Mesh.ARRAY_TANGENT][i] - after_again[Mesh.ARRAY_TANGENT][i]))
	check(moved < 0.001, "a baked mesh baked again: the tangents, a rounding apart (%.5f)" % moved)
	after_again[Mesh.ARRAY_TANGENT] = after[Mesh.ARRAY_TANGENT]
	check(_same_surface(after, after_again), "and the rest, the same")
	check(is_equal_approx(GrassCrown.clump_of(baked), 1.5), "it remembers how wide its clumps are")
	check(GrassCrown.clump_of(mesh) == 0.0 and GrassCrown.clump_of(null) == 0.0, "a mesh not baked has none")
	check(GrassCrown.clump_of(GrassCrown.bake(mesh)) > 0.5, "with no size, one that suits the crown")
	check(GrassCrown.bake(null) == null and GrassCrown.bake(ArrayMesh.new()) == null, "no mesh, or no leaves: nothing")


## Godot turns the normal on the back of a card, so the baked cards show their front out of the clump:
## a StandardMaterial3D is lit right on the side that is seen.
func test_baked_cards_show_their_front_outward() -> void:
	var middle := Vector3(0, 3, 0)
	var arrays := GrassCrown.bake(_clumps(PackedVector3Array([middle]), 1.5), 1.5).surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var outward := 0
	for i in range(0, corners.size(), 6):
		var a := vertices[corners[i]]
		var front := (vertices[corners[i + 2]] - a).cross(vertices[corners[i + 1]] - a)
		var normal := Vector3.ZERO
		for corner in 6:
			normal += normals[corners[i + corner]]
		outward += 1 if front.dot(normal) > 0.0 else 0
	check(outward >= corners.size() / 6 - 2, "%d of %d cards" % [outward, corners.size() / 6])


func test_the_light_gets_darker_inside() -> void:
	var middles := PackedVector3Array()
	for x in range(-1, 2):
		for y in range(-1, 2):
			for z in range(-1, 2):
				middles.append(Vector3(x, y, z) * 1.2 + Vector3(0, 5, 0))
	var arrays := GrassCrown.bake(_clumps(middles, 1.4, 25), 1.4).surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var sums := {"top": Vector2.ZERO, "middle": Vector2.ZERO, "under": Vector2.ZERO}
	for i in vertices.size():
		var at := vertices[i] - Vector3(0, 5, 0)
		var place := "top" if at.y > 1.5 else ("middle" if at.length() < 0.7 else ("under" if at.y < -1.5 else ""))
		if not place.is_empty():
			sums[place] += Vector2(colors[i].r, 1.0)
	var top: float = sums["top"].x / sums["top"].y
	var middle: float = sums["middle"].x / sums["middle"].y
	var under: float = sums["under"].x / sums["under"].y
	check(top > 0.8, "the leaves on top get the light (%.2f)" % top)
	check(middle < top * 0.5 and middle < under, "the ones inside, the least, under half of that (%.2f)" % middle)
	check(under < top - 0.2, "the ones under the crown, less than the ones on top (%.2f)" % under)


## The light goes to the red of the vertex colour; what a mesh keeps in the other channels stays.
func test_what_a_baked_mesh_keeps() -> void:
	var leaves := _clumps(PackedVector3Array([Vector3(0, 3, 0), Vector3(1.4, 3.4, 0)]), 1.4)
	var arrays := leaves.surface_get_arrays(0)
	var count := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	check(arrays[Mesh.ARRAY_COLOR] == null, "leaves with no colours")
	var grey: Color = (GrassCrown.bake(leaves, 1.4).surface_get_arrays(0)[Mesh.ARRAY_COLOR] as PackedColorArray)[7]
	check(grey.r == grey.g and grey.g == grey.b and grey.a == 1.0, "get a grey one (%s)" % grey)
	var own := PackedColorArray()
	own.resize(count)
	own.fill(Color(1.0, 0.2, 0.6, 0.4))
	arrays[Mesh.ARRAY_COLOR] = own
	var tangents := PackedFloat32Array()
	for i in count:
		tangents.append_array([1.0, 0.0, 0.0, -1.0])
	arrays[Mesh.ARRAY_TANGENT] = tangents
	var wind := PackedByteArray()
	wind.resize(count * 4)
	wind.fill(77)
	arrays[Mesh.ARRAY_CUSTOM0] = wind
	var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var tree := ArrayMesh.new()
	tree.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _tree().surface_get_arrays(0))
	tree.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {0.5: corners.slice(0, 60)})
	var bark := StandardMaterial3D.new()
	var green := _material()
	tree.surface_set_material(0, bark)
	tree.surface_set_material(1, green)
	tree.surface_set_name(1, "leaves")
	var baked := GrassCrown.bake(tree, 1.4, PackedInt32Array([1]))
	check(
		_same_surface(baked.surface_get_arrays(0), tree.surface_get_arrays(0)),
		"the trunk, a surface not asked for, is as it was"
	)
	check(
		(
			baked.surface_get_material(0) == bark
			and baked.surface_get_material(1) == green
			and baked.surface_get_name(1) == "leaves"
		),
		"the materials and the names stay"
	)
	var now := baked.surface_get_arrays(1)
	var color := (now[Mesh.ARRAY_COLOR] as PackedColorArray)[7]
	check(
		(
			near(color.g, 0.2, 0.01)
			and near(color.b, 0.6, 0.01)
			and near(color.a, 0.4, 0.01)
			and near(color.r, grey.r, 0.01)
		),
		"a colour of its own keeps green, blue and alpha (%s)" % color
	)
	check(now[Mesh.ARRAY_CUSTOM0] == wind, "and the custom channels")
	var normals: PackedVector3Array = now[Mesh.ARRAY_NORMAL]
	var leaned: PackedFloat32Array = now[Mesh.ARRAY_TANGENT]
	var worst := 0.0
	for i in count:
		worst = maxf(worst, absf(normals[i].dot(Vector3(leaned[i * 4], leaned[i * 4 + 1], leaned[i * 4 + 2]))))
	check(worst < 0.01 and leaned[3] == -1.0, "the tangents are square to the new normals (%.4f)" % worst)
	var lods: Dictionary = GrassCrown._lods_of(baked, 1)
	check(lods.size() == 1 and (lods.values()[0] as PackedInt32Array).size() == 60, "the levels of detail stay")
	var first := (now[Mesh.ARRAY_INDEX] as PackedInt32Array).slice(0, 60)
	check(lods.values()[0] == first, "turned with their cards")


## Leaves however a model brings them: triangles with no index, and a crown that is all one piece.
func test_any_cards_can_be_baked() -> void:
	var middles := PackedVector3Array([Vector3(-1.2, 3, 0), Vector3(1.2, 3, 0)])
	var mesh := _clumps(middles, 1.4)
	var loose := SurfaceTool.new()
	loose.create_from(mesh, 0)
	loose.deindex()
	var arrays := GrassCrown.bake(loose.commit(), 1.4).surface_get_arrays(0)
	var with_index := GrassCrown.bake(mesh, 1.4).surface_get_arrays(0)
	var corners: PackedInt32Array = with_index[Mesh.ARRAY_INDEX]
	var normals: PackedVector3Array = with_index[Mesh.ARRAY_NORMAL]
	var same := true
	var loose_corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in corners.size():
		same = (
			same
			and normals[corners[i]].is_equal_approx((arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array)[loose_corners[i]])
		)
	check(same, "with no index, the same crown")
	var ball := SphereMesh.new()
	ball.radius = 3.0
	ball.height = 6.0
	var piece := GrassCrown.bake(ball, 1.5)
	var out := 0.0
	var vertices: PackedVector3Array = piece.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var facing: PackedVector3Array = piece.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	for i in vertices.size():
		out += facing[i].dot(vertices[i].normalized()) / vertices.size()
	check(out > 0.3 and out < 0.95, "a crown all in one piece is parted in clumps too (%.2f)" % out)


func test_a_node_bakes_its_leaves() -> void:
	var leaves := _material()
	var small := _clumps(PackedVector3Array([Vector3(0, 2, 0), Vector3(1, 2.4, 0)]), 1.0, 20)
	var big := _clumps(PackedVector3Array([Vector3(0, 5, 0), Vector3(2, 6, 0), Vector3(-2, 6, 0)]), 2.0, 30)
	var forest := Node3D.new()
	root.add_child(forest)
	var models: Array[MeshInstance3D] = []
	for mesh: Mesh in [small, big, small]:
		var model := MeshInstance3D.new()
		model.mesh = mesh
		model.material_override = leaves
		forest.add_child(model)
		models.append(model)
	models[2].position.x = 9.0
	var bark := MeshInstance3D.new()
	bark.mesh = BoxMesh.new()
	bark.material_override = _material(SOLID)
	forest.add_child(bark)
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = MultiMesh.new()
	batch.multimesh.mesh = small
	batch.material_override = leaves
	forest.add_child(batch)
	var pack := MeshInstance3D.new()
	pack.mesh = big
	var standard := StandardMaterial3D.new()
	pack.material_override = standard
	forest.add_child(pack)
	var tuft := MeshInstance3D.new()
	tuft.mesh = small
	var bends := _material()
	bends.set_shader_parameter(&"bend_from_color", true)
	tuft.material_override = bends
	forest.add_child(tuft)
	check(GrassCrown.leaf_nodes(forest).size() == 4, "three trees and a MultiMesh; not the bark nor a solid material")
	standard.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	standard.cull_mode = BaseMaterial3D.CULL_DISABLED
	check(GrassCrown.leaf_nodes(forest).has(pack), "a StandardMaterial3D cut out and seen from both sides is leaves")
	check(GrassCrown.bake_node(forest, 1.0) == 2, "two meshes baked")
	check(
		(
			models[0].mesh != small
			and models[0].mesh == models[2].mesh
			and batch.multimesh.mesh == models[0].mesh
			and pack.mesh == models[1].mesh
		),
		"shared by every node that drew them, MultiMesh too"
	)
	check(GrassCrown.reads_baked(leaves), "two models, one leaf material: it reads the crown of each mesh")
	check(tuft.mesh == small and not GrassCrown.reads_baked(bends), "one that bends by its vertex colour is left alone")
	check(GrassCrown.box_of(leaves).size == Vector3.ZERO, "and it has no ball")
	GrassCrown.fit(leaves, small)
	check(not GrassCrown.reads_baked(leaves), "fit goes back to one ball")
	forest.free()


## Both leaf shaders read a baked crown, and with nothing turned on sway_leaves is as it was.
func test_the_shaders_that_read_a_baked_crown() -> void:
	var backlit := _material(BACKLIT)
	check(GrassCrown.is_crown(backlit), "sway_leaves_backlit draws a crown too")
	var has := func(material: ShaderMaterial) -> Array:
		return material.shader.get_shader_uniform_list().map(
			func(uniform: Dictionary) -> String: return uniform["name"]
		)
	var plain: Array = has.call(_material())
	var more: Array = has.call(backlit)
	check(
		plain.has("crown_baked") and plain.all(func(uniform: String) -> bool: return more.has(uniform)),
		"it has every uniform of sway_leaves, so one takes the other's place in a material"
	)
	check(more.has("leaf_through") and not plain.has("leaf_through"), "and the light through the leaves")
	check(not (load(LEAVES) as Shader).code.contains("LEAF_LIGHT"), "which sway_leaves does not")
	check(not GrassCrown.reads_baked(_material()), "a new material reads no baked crown")


func test_a_big_crown_bakes_fast() -> void:
	var middles := PackedVector3Array()
	for i in 50:
		var height := 1.0 - 1.8 * (i + 0.5) / 50
		var turn := i * 2.4
		middles.append(
			Vector3(cos(turn) * sqrt(1.0 - height * height), height, sin(turn) * sqrt(1.0 - height * height)) * 4.0
		)
	var mesh := _clumps(middles, 2.0, 80)
	var triangles := (mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	var from := Time.get_ticks_usec()
	var baked := GrassCrown.bake(mesh, 2.0)
	var took_ms := (Time.get_ticks_usec() - from) / 1000.0
	check(baked != null and triangles == 8000 and took_ms < 2000.0, "%d triangles in %.0f ms" % [triangles, took_ms])
	print("  a crown of %d triangles baked in %.0f ms" % [triangles, took_ms])
