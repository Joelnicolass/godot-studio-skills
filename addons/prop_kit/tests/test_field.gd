extends "res://addons/prop_kit/tests/prop_test.gd"

## PropField3D: draws what the game sets by code, each prop by itself or by squares, and no level that nobody can see.

const PropPart := preload("res://addons/prop_kit/draw/prop_part.gd")
const TREE := "res://addons/prop_kit/trees/straight_a.tscn"


# A scene with a box for each name, each one a meter higher than the one before.
func _model(names: Array[String]) -> PackedScene:
	var top := Node3D.new()
	for i in names.size():
		var part := MeshInstance3D.new()
		part.name = names[i]
		part.mesh = BoxMesh.new()
		part.position.y = i
		top.add_child(part)
		part.owner = top
	var scene := PackedScene.new()
	scene.pack(top)
	top.free()
	return scene


func _levels(near_m: float, far_m: float, melt_m: float, shadow_m: float) -> PropTreeLevels:
	var levels := PropTreeLevels.new()
	levels.near_m = near_m
	levels.far_m = far_m
	levels.melt_m = melt_m
	levels.shadow_m = shadow_m
	return levels


func _field(square_m: float, levels: PropTreeLevels = null) -> PropField3D:
	PropBatch3D.draw_anywhere = true
	var field := PropField3D.new()
	field.square_m = square_m
	field.levels = levels
	root.add_child(field)
	return field


func test_each_by_itself_or_by_squares() -> void:
	var model := _model(["Trunk", "Leaves"])
	for square_m: float in [0.0, 10.0]:
		var field := _field(square_m)
		for i in 30:
			field.add(model, Transform3D(Basis.IDENTITY, Vector3(i + 0.5, 0.0, 0.5)))
		check(field.draw_count() == 0, "nothing until build")
		field.build()
		var hoped := 60 if square_m == 0.0 else 6
		check(field.draw_count() == hoped, "square %d: %d draws (%d)" % [square_m, hoped, field.draw_count()])
		field.build()
		check(field.draw_count() == hoped and field.prop_count() == 30, "building again draws the same")
		field.clear()
		check(field.draw_count() == 0 and field.prop_count() == 0, "and clear leaves nothing")
	PropBatch3D.draw_anywhere = false


func test_fewer_props() -> void:
	var model := _model(["Trunk", "Leaves"])
	var lots := _field(10.0)
	var alone := _field(0.0)
	for i in 40:
		lots.add(model, Transform3D(Basis.IDENTITY, Vector3(i + 0.5, 0.0, 0.5)))
		alone.add(model, Transform3D(Basis.IDENTITY, Vector3(i + 0.5, 0.0, 0.5)))
	lots.build()
	alone.build()
	for ratio: float in [1.0, 0.5, 0.0, 0.5]:
		lots.amount_ratio = ratio
		alone.amount_ratio = ratio
		var drawn := 0
		var least := 10
		for lot in lots._lots:
			drawn += lot.visible_instance_count
			least = mini(least, lot.visible_instance_count)
		check(absi(drawn - roundi(80 * ratio)) <= 8, "%.1f of 80 parts: %d" % [ratio, drawn])
		check(least >= floori(10 * ratio) - 2, "from every square: %d at least" % least)
		var out := alone._lucks.filter(func(luck: PackedFloat32Array) -> bool: return luck[0] >= ratio)
		check(80 - out.size() == drawn, "one by one, the same ones")
	lots.build()
	var again := 0
	for lot in lots._lots:
		again += lot.visible_instance_count
	check(absi(again - 40) <= 8, "building again keeps the amount: %d" % again)
	PropBatch3D.draw_anywhere = false


func test_fewer_props_leave_no_stripes() -> void:
	# In rows of 34 the plain golden ratio comes back almost to where it was: whole columns went together.
	for width: int in [34, 42, 50, 55, 64]:
		var kept := 0
		var longest := 0
		for x in width:
			var run := 0
			for y in width:
				var is_drawn := PropField3D._luck_of(y * width + x) < 0.5
				kept += int(is_drawn)
				run = run + 1 if is_drawn else 0
				longest = maxi(longest, run)
		check(absf(float(kept) / (width * width) - 0.5) < 0.03, "half of rows of %d: %d" % [width, kept])
		check(longest <= 16, "no column of %d in a row: %d" % [width, longest])
	# 500000 times the ratio is a whole number.
	for order in range(499990, 500010):
		check(PropField3D._luck_of(order) < 1.0, "with a ratio of 1 all are drawn")


func test_levels_by_name() -> void:
	var levels := _levels(10.0, 50.0, 4.0, 20.0)
	var parts := PropPart.of(_model(["Near", "Middle", "Crown", "Far", "Shadow"]))
	var hoped: Array[Vector2] = [
		Vector2(0.0, 12.0), Vector2(8.0, 52.0), Vector2(0.0, 52.0), Vector2(48.0, 0.0), Vector2(0.0, 20.0)
	]
	for i in parts.size():
		var reach: Vector2 = parts[i].reach(levels)
		check(near(reach, hoped[i]), "part %d goes from %s (hoped %s)" % [i, reach, hoped[i]])
		var is_shadow: bool = parts[i].casts_with(levels) == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		check(is_shadow == (i == 4), "only `Shadow` casts one (%d)" % i)
	levels.far_m = 0.0
	check(parts[1].reach(levels).y == 0.0, "with no far limit the last level never ends")
	var alone: Array = PropPart.of(_model(["Near"]))
	check(
		alone[0].casts_with(levels) == GeometryInstance3D.SHADOW_CASTING_SETTING_ON,
		"and without `Shadow` the mesh casts its own"
	)


func test_the_engine_measures_to_the_foot() -> void:
	var model: PackedScene = load("res://addons/prop_kit/trees/models/leaning_a.glb")
	var levels := _levels(10.0, 50.0, 4.0, 20.0)
	for part: PropPart in PropPart.of(model):
		var box := part.box(levels)
		if part.casts_with(levels) == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			check(not box.has_volume(), "the shadow keeps its own box")
			continue
		check((part.place * box.get_center()).length() < 0.01, "the foot is in the middle of the box")
		check(box.grow(0.001).encloses(part.mesh.get_aabb()), "and all of the mesh is in it")
		check(not part.box(null).has_volume(), "with no levels the box is the one of the mesh")


func test_what_nobody_sees_is_left_out() -> void:
	var model := _model(["Near", "Middle", "Shadow"])
	var field := _field(0.0, _levels(10.0, 50.0, 4.0, 20.0))
	for closest_m: float in [0.0, 11.0, 13.0, 30.0, 60.0]:
		field.add(model, Transform3D.IDENTITY, closest_m)
	field.build()
	check(field.draw_count() == 3 + 3 + 2 + 1 + 0, "each one only the levels in reach (%d)" % field.draw_count())
	field.levels.near_m = 20.0
	await tree.process_frame
	await tree.process_frame
	check(field.draw_count() == 3 + 3 + 3 + 1 + 0, "and it follows its levels (%d)" % field.draw_count())
	PropBatch3D.draw_anywhere = false


func test_the_trees_of_the_kit() -> void:
	var field := _field(0.0)
	var scene := load(TREE) as PackedScene
	field.add(scene, Transform3D.IDENTITY)
	field.add(scene, Transform3D.IDENTITY.scaled(Vector3.ONE * 1.2), 1000.0)
	field.build()
	var planted := scene.instantiate() as PropTree3D
	root.add_child(planted)
	var parts := planted.find_children("*", "MeshInstance3D", true, false).size()
	if parts == 0:
		for child in planted.get_children(true):
			parts += int(child is MeshInstance3D)
	check(parts == 6, "a tree has six meshes (%d)" % parts)
	# With no far limit, from far away it still has its crown, its light trunk and its light vines.
	check(field.draw_count() == 6 + 3, "the field draws the same ones (%d)" % field.draw_count())
	var names := field.materials().map(func(each: Material) -> String: return each.resource_path.get_file())
	check("crown_leaves.tres" in names and "shadow_wood.tres" in names, "and tells its materials (%s)" % [names])
	PropBatch3D.draw_anywhere = false


## A tree of the game's own may come with no levels: planted or in a field, only one of its meshes is seen at a time.
func test_a_tree_with_no_levels_uses_the_plain_ones() -> void:
	var tree_node := PropTree3D.new()
	tree_node.model = _model(["Near", "Middle"])
	var scene := PackedScene.new()
	scene.pack(tree_node)
	tree_node.free()
	var plain := PropTreeLevels.new()
	var parts := PropPart.of(scene)
	check(parts.size() == 2, "the tree has its two meshes (%d)" % parts.size())
	for part: PropPart in parts:
		check(
			near(part.reach(null), part.reach(plain)), "it goes as far as with the plain levels (%s)" % part.reach(null)
		)


## A shader that names TIME makes Forward+ work out its vertices twice, and these trees stand still.
func test_the_trees_do_not_ask_for_the_time() -> void:
	for path: String in [
		"tree_bark.gdshader", "tree_leaves.gdshader", "tree_shadow.gdshader", "light_gaps.gdshaderinc"
	]:
		var code := FileAccess.get_file_as_string("res://addons/prop_kit/trees/" + path)
		check(not code.is_empty() and not "TIME" in code, "%s does not name TIME" % path)


## In Compatibility a derivative next to a discarded pixel is not right: the leaves of a melting level went away.
func test_the_trees_discard_after_their_derivatives() -> void:
	for path: String in ["tree_bark.gdshader", "tree_leaves.gdshader"]:
		var code := FileAccess.get_file_as_string("res://addons/prop_kit/trees/" + path)
		var body := code.substr(code.find("void fragment() {"))
		var melts := body.find("is_other_level(")
		check(melts > 0 and melts > body.rfind("dFdx("), "%s melts after its last dFdx()" % path)


func test_out_of_the_world_it_draws_nothing() -> void:
	var field := _field(8.0)
	field.add(_model(["Rock"]), Transform3D.IDENTITY, 0.0, Color.RED)
	field.build()
	check(field.draw_count() == 1, "drawn")
	root.remove_child(field)
	check(field.draw_count() == 0, "out of the tree, nothing")
	root.add_child(field)
	check(field.draw_count() == 1, "and back in it, again")
	field.position.x = 3.0
	field.visible = false
	field.free()
	PropBatch3D.draw_anywhere = false


func test_the_vines_of_a_tree_cast_no_shadow_of_their_own() -> void:
	var casting := 0
	for part: PropPart in PropPart.of(load(TREE)):
		casting += int(part.casts_with(null) != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	check(casting == 1, "only the `Shadow` of the tree does (%d)" % casting)
	var planted := (load(TREE) as PackedScene).instantiate() as PropTree3D
	root.add_child(planted)
	casting = 0
	for child in planted.get_children(true):
		var shown := child as MeshInstance3D
		casting += int(shown != null and shown.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	check(casting == 1, "and the same when it is planted as a node (%d)" % casting)
