extends "res://addons/prop_kit/tests/prop_test.gd"

## PropBatch3D: batches by kind of part and square, hides the parts, follows props that go.

var trunk_mesh := CylinderMesh.new()
var crown_mesh := SphereMesh.new()


func _props(count: int, step: float) -> Node3D:
	var parent := Node3D.new()
	parent.name = "Forest"
	root.add_child(parent)
	for i in count:
		var prop := Node3D.new()
		prop.name = "Tree%d" % i
		prop.position = Vector3(i * step, 0.0, 0.0)
		var trunk := MeshInstance3D.new()
		trunk.mesh = trunk_mesh
		prop.add_child(trunk)
		var crown := MeshInstance3D.new()
		crown.mesh = crown_mesh
		crown.position.y = 2.0
		prop.add_child(crown)
		parent.add_child(prop)
	return parent


func _batch(parent: Node3D, build := true) -> PropBatch3D:
	var batch := PropBatch3D.new()
	batch.props = [parent]
	batch.chunk_size = 50.0
	batch.build_on_ready = build
	root.add_child(batch)
	return batch


func test_parts_are_batched_by_kind_and_square() -> void:
	PropBatch3D.draw_anywhere = true
	var parent := _props(10, 10.0)
	var batch := _batch(parent)
	check(batch.batch_count() == 4, "two kinds of part in two squares (%d)" % batch.batch_count())
	check(batch.instance_count() == 20, "every part drawn once (%d)" % batch.instance_count())
	var trunk := parent.get_child(3).get_child(0) as MeshInstance3D
	check(not trunk.visible, "the part itself is hidden")
	batch.clear()
	check(trunk.visible and batch.batch_count() == 0, "clear shows it again")
	PropBatch3D.draw_anywhere = false


func test_a_prop_that_goes_is_drawn_out() -> void:
	PropBatch3D.draw_anywhere = true
	var parent := _props(10, 10.0)
	var batch := _batch(parent)
	parent.get_child(0).queue_free()
	await tree.process_frame
	await tree.process_frame
	check(batch.instance_count() == 18, "two parts fewer (%d)" % batch.instance_count())
	var hidden := parent.get_child(1) as Node3D
	hidden.visible = false
	batch.refresh(hidden)
	await tree.process_frame
	check(batch.instance_count() == 16, "a hidden prop is drawn out after refresh")
	PropBatch3D.draw_anywhere = false


func test_mesh_of_picks_another_look() -> void:
	PropBatch3D.draw_anywhere = true
	var parent := _props(4, 1.0)
	var batch := _batch(parent, false)
	var other := BoxMesh.new()
	batch.mesh_of = func(_prop: Node3D, part: MeshInstance3D) -> Mesh: return other if part.mesh == crown_mesh else null
	batch.rebuild_all()
	var meshes := []
	for child in batch.get_children(true):
		if child is MultiMeshInstance3D:
			meshes.append((child as MultiMeshInstance3D).multimesh.mesh)
	check(meshes.has(other) and meshes.has(trunk_mesh), "the crown drawn as the other mesh")
	check(not meshes.has(crown_mesh), "the own crown mesh is not drawn")
	PropBatch3D.draw_anywhere = false


func test_custom_data_of_fills_each_instance() -> void:
	PropBatch3D.draw_anywhere = true
	var parent := _props(3, 1.0)
	var batch := _batch(parent, false)
	batch.rebuild_all()
	var plain := _multimeshes(batch)
	check(not plain.is_empty() and not plain[0].use_custom_data, "no hook: no custom data")
	# How each prop sways, by its place in the forest (a game reads it from the prop's type).
	var asked: Array[String] = []
	batch.custom_data_of = func(prop: Node3D, part: MeshInstance3D) -> Color:
		asked.append("%s/%s" % [prop.name, "crown" if part.mesh == crown_mesh else "trunk"])
		return Color(prop.get_index(), 0.5, 2.0 if part.mesh == crown_mesh else 1.0, 4.0)
	batch.rebuild_all()
	asked.sort()
	var expected: Array[String] = []
	for i in 3:
		expected.append_array(["Tree%d/crown" % i, "Tree%d/trunk" % i])
	expected.sort()
	check(asked == expected, "the hook is asked once per part, with its prop (%s)" % [asked])
	var flags := true
	for multimesh in _multimeshes(batch):
		flags = flags and multimesh.use_custom_data and multimesh.use_colors
	check(flags, "with the hook, every batch carries custom data and instance colours")
	# The values themselves live in the RenderingServer: a headless run keeps none to read back.
	if DisplayServer.get_name() != "headless":
		var crowns: Array[float] = []
		for multimesh in _multimeshes(batch):
			for i in multimesh.instance_count:
				if multimesh.mesh == crown_mesh:
					crowns.append(multimesh.get_instance_custom_data(i).r)
		crowns.sort()
		check(crowns == [0.0, 1.0, 2.0], "each crown its own (%s)" % [crowns])
	PropBatch3D.draw_anywhere = false


func test_custom_data_of_holds_when_a_square_is_drawn_again() -> void:
	PropBatch3D.draw_anywhere = true
	var parent := _props(3, 1.0)
	var batch := _batch(parent, false)
	var asked := [0]
	batch.custom_data_of = func(_prop: Node3D, _part: MeshInstance3D) -> Color:
		asked[0] += 1
		return Color(0.1, 0.5, 1.0, 4.0)
	batch.rebuild_all()
	asked[0] = 0
	parent.get_child(0).queue_free()
	await tree.process_frame
	await tree.process_frame
	check(asked[0] == 4, "the square drawn again asks for the parts still there (%d)" % asked[0])
	var flags := true
	for multimesh in _multimeshes(batch):
		flags = flags and multimesh.use_custom_data and multimesh.use_colors
	check(flags and batch.instance_count() == 4, "and its batches still carry custom data")
	PropBatch3D.draw_anywhere = false


func _multimeshes(batch: PropBatch3D) -> Array[MultiMesh]:
	var out: Array[MultiMesh] = []
	for child in batch.get_children(true):
		if child is MultiMeshInstance3D and not child.is_queued_for_deletion():
			out.append((child as MultiMeshInstance3D).multimesh)
	return out


func test_surface_overrides_are_left_alone() -> void:
	PropBatch3D.draw_anywhere = true
	var parent := _props(2, 1.0)
	var trunk := parent.get_child(0).get_child(0) as MeshInstance3D
	trunk.set_surface_override_material(0, StandardMaterial3D.new())
	var batch := _batch(parent)
	check(batch.instance_count() == 3, "three parts batched, the overridden one not")
	check(trunk.visible, "and it still shows itself")
	PropBatch3D.draw_anywhere = false


func test_nothing_without_a_display() -> void:
	PropBatch3D.draw_anywhere = false
	var batch := _batch(_props(4, 1.0))
	check(not PropBatch3D.can_draw(), "headless: no drawing")
	check(batch.batch_count() == 0, "so no batch is made")
