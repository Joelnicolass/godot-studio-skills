extends "res://addons/grass_kit/tests/grass_test.gd"

## The examples run. The minimal one reads its floor and draws cells, and Space takes the next look.
## grass_3d reads its hills' height, draws cells, takes another quality and another look, turns the
## grass off and on, and a crater changes only the grass's ground there. stains_3d stains where the
## mouse clicks, with the substance of the last number pressed, and Space cleans. crown_3d lights the
## same tree four ways, and Space takes the sun behind it.


func _key(scene: Node, key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	scene.call(&"_unhandled_input", event)


func test_minimal_3d_runs() -> void:
	GrassField3D.draw_anywhere = true
	var scene := (load("res://addons/grass_kit/examples/minimal_3d/minimal_3d.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	var field := scene.get_node(^"GrassField3D") as GrassField3D
	for i in 6:
		await tree.process_frame
	check(
		field.ground.data != null and near(field.ground.height_at(Vector2(3, -4)), 0.0, 0.05),
		"it read the floor's height from its collider"
	)
	check(field.stats.cells > 0 and field.stats.blades > 0, "cells around the camera: %s" % field.stats)
	var first := field.look
	var event := InputEventAction.new()
	event.action = &"ui_accept"
	event.pressed = true
	scene.call(&"_unhandled_input", event)
	check(field.look != first and field.look.resource_path.ends_with("autumn.tres"), "Space: the next look")
	GrassField3D.draw_anywhere = false


func test_grass_3d_runs() -> void:
	GrassField3D.draw_anywhere = true
	var scene := (load("res://addons/grass_kit/examples/grass_3d/grass_3d.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	var field: GrassField3D = scene.get(&"field")
	var hills: Node3D = scene.get(&"hills")
	for i in 10:
		await tree.process_frame
	check(field.ground.data != null, "it baked its ground from the hills")
	check(near(field.ground.height_at(Vector2(4, 7)), hills.call(&"height_at", 4.0, 7.0), 0.1), "the hills' height")
	check(
		field.ground.slope_keep(Vector2(33.5, -25)) < 0.05,
		"no grass on the steep mound's side (%.0f°)" % field.ground.slope_at(Vector2(33.5, -25))
	)
	check(field.stats.cells > 0 and field.stats.blades > 0, "cells drawn: %s" % field.stats)
	var medium := field.stats.blades
	_key(scene, KEY_1)
	for i in 3:
		await tree.process_frame
	check(field.stats.blades < medium, "1: the low quality draws fewer (%d < %d)" % [field.stats.blades, medium])
	var summer := field.look
	_key(scene, KEY_L)
	check(field.look != summer and field.look == scene.get(&"autumn"), "L: the autumn look")
	_key(scene, KEY_G)
	await tree.process_frame
	check(not field.enabled and field.get_child_count(true) == 0, "G: off, no cells")
	_key(scene, KEY_G)
	for i in 3:
		await tree.process_frame
	check(field.stats.cells > 0, "G again: back")
	var before := field.ground.height_at(Vector2(10, 10))
	var other := field.ground.height_at(Vector2(-40, -40))
	await scene.call(&"dig_at", Vector3(10, before, 10))
	check(
		field.ground.height_at(Vector2(10, 10)) < before - 2.0,
		"the crater is lower (%.2f -> %.2f)" % [before, field.ground.height_at(Vector2(10, 10))]
	)
	check(near(field.ground.height_at(Vector2(-40, -40)), other), "the rest as it was")
	GrassField3D.draw_anywhere = false


func test_wind_3d_runs() -> void:
	GrassField3D.draw_anywhere = true
	var scene := (load("res://addons/grass_kit/examples/wind_3d/wind_3d.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for i in 4:
		await tree.process_frame
	var grove := scene.get_node(^"Grove")
	var batches: Array[MultiMeshInstance3D] = []
	for child in grove.get_children():
		if child is MultiMeshInstance3D:
			batches.append(child as MultiMeshInstance3D)
	check(batches.size() == 3, "trunks, crowns and bushes, each in a MultiMesh (%d)" % batches.size())
	var counts: Array[int] = []
	var carry := true
	for batch in batches:
		counts.append(batch.multimesh.instance_count)
		carry = carry and batch.multimesh.use_custom_data and batch.multimesh.use_colors
	check(counts == [24, 24, 60], "24 trees, two parts each, and 60 bushes (%s)" % [counts])
	check(carry, "each MultiMesh carries its sway (custom data and white colours)")
	var lone := grove.get_node_or_null(^"LoneTree")
	var crown := lone.get_child(1) as MeshInstance3D if lone != null else null
	var crown_material := crown.material_override as ShaderMaterial if crown != null else null
	var tree_sway := load("res://addons/grass_kit/examples/wind_3d/tree_sway.tres") as GrassSway
	check(
		crown_material != null and near(float(crown_material.get_shader_parameter(&"sway_bend_m")), tree_sway.bend_m),
		"the lone tree sways with the trees' GrassSway (written to its materials)"
	)
	var cards: Mesh = grove.get(&"_crown_mesh")
	var crown_box := GrassCrown.box_of(crown_material)
	check(
		crown_box.size != Vector3.ZERO and crown_box.is_equal_approx(GrassCrown.measure(cards)),
		"the crowns of cards are lit as one volume (fitted to the cards: %s)" % crown_box
	)
	_key(scene, KEY_C)
	check(GrassCrown.box_of(crown_material).size == Vector3.ZERO, "C: card by card")
	_key(scene, KEY_C)
	check(GrassCrown.box_of(crown_material).is_equal_approx(crown_box), "C again: one volume")
	grove.call(&"rebuild")
	grove.call(&"rebuild")
	await tree.process_frame
	var batches_after := 0
	var lone_trees := 0
	for child in grove.get_children():
		batches_after += 1 if child is MultiMeshInstance3D else 0
		lone_trees += 1 if String(child.name).begins_with("LoneTree") else 0
	check(batches_after == 3 and lone_trees == 1, "rebuilt twice: still 3 batches and one lone tree")
	check(
		scene.get_node_or_null(^"Camera/WindParticles/Leaves") is GPUParticles3D, "the wind particles ride the camera"
	)
	var field := scene.get_node(^"GrassField3D") as GrassField3D
	var event := InputEventAction.new()
	event.action = &"ui_accept"
	event.pressed = true
	scene.call(&"_unhandled_input", event)
	check(near(field.wind.strength, 1.2), "Space: a storm")
	scene.call(&"_unhandled_input", event)
	check(near(field.wind.strength, 0.45), "Space again: a breeze")
	GrassField3D.draw_anywhere = false


func test_crown_3d_runs() -> void:
	var scene := (load("res://addons/grass_kit/examples/crown_3d/crown_3d.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	var crowns := GrassCrown.leaf_nodes(scene)
	check(crowns.size() == 4, "four trees (%d)" % crowns.size())
	var first := GrassCrown.mesh_of(crowns[0])
	var materials: Array[ShaderMaterial] = []
	for crown in crowns:
		materials.append((crown as MeshInstance3D).material_override as ShaderMaterial)
	check(
		GrassCrown.box_of(materials[0]).size == Vector3.ZERO and not GrassCrown.reads_baked(materials[0]),
		"one lit card by card"
	)
	check(GrassCrown.box_of(materials[1]).is_equal_approx(GrassCrown.measure(first)), "one as a ball")
	check(
		(
			GrassCrown.clump_of(GrassCrown.mesh_of(crowns[2])) > 0.0
			and GrassCrown.clump_of(GrassCrown.mesh_of(crowns[3])) > 0.0
			and GrassCrown.reads_baked(materials[2])
			and GrassCrown.reads_baked(materials[3])
		),
		"two baked clump by clump"
	)
	var sun := scene.get_node(^"Sun") as DirectionalLight3D
	check(sun.basis.z.z > 0.0, "the sun in front")
	var event := InputEventAction.new()
	event.action = &"ui_accept"
	event.pressed = true
	scene.call(&"_unhandled_input", event)
	check(sun.basis.z.z < 0.0, "Space: behind the trees")


## The example's crown cards wind like Godot's own QuadMesh: the side the normal points to is the
## front, so a card's back gets its normal turned and the light lands on the side the camera sees.
func test_the_crown_cards_face_their_normal() -> void:
	var quad := QuadMesh.new().get_mesh_arrays()
	var godot_side := _winding(quad, 0)
	var grove := load("res://addons/grass_kit/examples/wind_3d/grove.gd") as GDScript
	var cards: ArrayMesh = grove.call(&"card_crown", 20, Vector3(0, 3, 0), Vector3(2, 2, 2), 0.8, 3)
	var arrays := cards.surface_get_arrays(0)
	var same := true
	for triangle in (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3:
		same = same and signf(_winding(arrays, triangle)) == signf(godot_side)
	check(same, "every card triangle turns the way a QuadMesh's does")
	check(
		cards.get_surface_count() == 1 and (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() == 80,
		"20 cards, 4 corners each"
	)


## Which way triangle `index` turns around its normal: (b - a) × (c - a) against the normal.
func _winding(arrays: Array, index: int) -> float:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var a := vertices[indices[index * 3]]
	var b := vertices[indices[index * 3 + 1]]
	var c := vertices[indices[index * 3 + 2]]
	return (b - a).cross(c - a).dot(normals[indices[index * 3]])


func _click(scene: Node, from: Vector2, to: Vector2, shift := false) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.shift_pressed = shift
		event.position = from if pressed else to
		scene.call(&"_unhandled_input", event)


func test_stains_3d_runs() -> void:
	GrassField3D.draw_anywhere = true
	var scene := (load("res://addons/grass_kit/examples/stains_3d/stains_3d.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	var stains := scene.get_node(^"Stains") as GrassStainMap3D
	for i in 4:
		await tree.process_frame
	var middle := root.get_viewport().get_visible_rect().size * 0.5
	_click(scene, middle, middle)
	_key(scene, KEY_3)
	_click(scene, middle, middle + Vector2(120, 0))
	_click(scene, middle, middle, true)
	var list := stains.marks.list
	check(list.size() == 3, "three clicks, three stains (%d)" % list.size())
	check(near(list[0].stretch, 0.0) and list[1].stretch > 0.1, "a drag stretches it (%.2f)" % list[1].stretch)
	check(list[0].kind.resource_name == "paint" and list[1].kind.resource_name == "snow", "3: snow")
	check(list[2].grow_s > 0.0 and stains.marks.growing(), "Shift: a pool")
	var event := InputEventAction.new()
	event.action = &"ui_accept"
	event.pressed = true
	scene.call(&"_unhandled_input", event)
	check(stains.marks.list.is_empty(), "Space: clean")
	GrassField3D.draw_anywhere = false
