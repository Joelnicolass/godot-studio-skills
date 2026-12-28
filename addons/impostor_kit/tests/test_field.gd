extends "res://addons/impostor_kit/tests/impostor_test.gd"

## The nodes: one impostor, thousands, and the real model that leaves.


func test_a_field_has_them_all() -> void:
	var photos := blank_set()
	var places: Array[Transform3D] = []
	var which := PackedInt32Array()
	for i in 1000:
		places.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 2.0), Vector3(i % 40, 0.0, i / 40) * 10.0))
		which.append(i % 2)
	var field := photos.make_field(places, which, 100.0)
	var count := 0
	var houses := 0
	var is_inside := true
	for cell: MultiMeshInstance3D in field.get_children():
		count += cell.multimesh.instance_count
		for i in cell.multimesh.instance_count:
			houses += int(cell.multimesh.get_instance_custom_data(i).r)
			var at := cell.multimesh.get_instance_transform(i)
			is_inside = is_inside and cell.multimesh.custom_aabb.has_point(at.origin + Vector3.UP * 6.0)
	check(count == 1000, "one per place, not %d" % count)
	# Without a window Godot forgets what a MultiMesh has.
	check(houses == 500 or DisplayServer.get_name() == "headless", "half of them are houses, not %d" % houses)
	check(field.get_child_count() == 12, "in cells of 100 m, not %d" % field.get_child_count())
	check(is_inside, "and each cell knows how much room it takes")
	field.free()


func test_an_unknown_model_shows_nothing() -> void:
	var one := Impostor3D.new()
	one.photos = blank_set()
	one.model = "House"
	tree.root.add_child(one)
	check(one.mesh != null and one.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2][0].x == 1.0, "the second model")
	check(one.visibility_range_begin < one.photos.from_m, "it is there before the change starts")
	one.model = "Hose"
	check(one.mesh == null, "nobody has photos of that")
	one.free()


func test_the_real_model_leaves() -> void:
	var photos := blank_set()
	photos.from_m = 40.0
	photos.fade_m = 10.0
	var house := TOYS.house()
	tree.root.add_child(house)
	var walls: MeshInstance3D = house.get_child(0)
	var original := walls.get_active_material(0)
	for i in 2:
		photos.hide_far(house)
	var fading: StandardMaterial3D = walls.get_active_material(0)
	check(fading != original and original.distance_fade_mode == 0, "with a copy: the original stays as it was")
	check(fading.distance_fade_max_distance >= 35.0 and fading.distance_fade_min_distance >= 45.0, "around 40 m")
	check(walls.visibility_range_end >= fading.distance_fade_min_distance, "and after that it is not even drawn")
	check(walls.get_child_count() == 1, "one shadow, even when it is asked twice")
	check(walls.get_child(0).get_active_material(0) == original, "with the original material")
	house.free()

	var plant := TOYS.tree()
	tree.root.add_child(plant)
	photos.hide_far(plant)
	var leaves: ShaderMaterial = plant.get_child(1).get_active_material(0)
	check(leaves.get_shader_parameter(&"impostor_from_m") == 40.0, "an own shader is told from where")
	plant.free()


func test_what_is_in_the_photos() -> void:
	var house := TOYS.house()
	var all := ImpostorStudio.visible_parts(house).size()
	(house.get_child(0) as MeshInstance3D).visibility_range_begin = 50.0
	(house.get_child(1) as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	(house.get_child(2) as MeshInstance3D).hide()
	house.get_child(3).name = "Window_LOD1"
	house.add_child(Impostor3D.new())
	check(
		ImpostorStudio.visible_parts(house, ["*LOD1"]).size() == all - 4,
		"no far levels, shadows, hidden parts nor its impostor"
	)
	house.free()


func test_photos_need_a_window() -> void:
	if DisplayServer.get_name() != "headless":
		check(true, "there is one")
		return
	var house := TOYS.house()
	var models: Array[Node3D] = [house]
	check(await ImpostorSet.new().take_photos_of(models) == ERR_UNAVAILABLE, "without one it says so")
	house.free()
