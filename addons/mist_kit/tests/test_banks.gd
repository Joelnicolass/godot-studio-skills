extends "res://addons/mist_kit/tests/mist_test.gd"

## The tall banks with no display: they draw nothing, warn when they are out of place, and take the ground and the wind
## from their field.


func test_under_a_field() -> void:
	var holder := world()
	var field: MistField3D = await field_in(holder)
	var banks := MistBanks3D.new()
	field.add_child(banks)
	await frames(2)
	check(banks.get_child_count(true) == 0, "headless: no fog volume")
	check(field.ground_texture() == null, "headless: no ground texture either")
	var out_of_place := func(line: String) -> bool: return line.contains("where its field is")
	check(Array(banks._get_configuration_warnings()).filter(out_of_place).is_empty(), "in its place: no warning")
	banks.position.x = 2.0
	check(
		not Array(banks._get_configuration_warnings()).filter(out_of_place).is_empty(), "moved off its field: it warns"
	)
	drop(holder)


func test_alone() -> void:
	var holder := world()
	var banks := MistBanks3D.new()
	holder.add_child(banks)
	await frames(2)
	check(banks.get_child_count(true) == 0, "with no field: nothing")
	check(not banks._get_configuration_warnings().is_empty(), "and it warns")
	drop(holder)


func test_the_wind_carries_them() -> void:
	var holder := world()
	var field: MistField3D = await field_in(holder, func(f: MistField3D) -> void: f.rotation.y = PI / 2.0)
	var before := field.drift()
	field.wind = Vector2(3.0, 0.0)
	await frames(5)
	var carried := field.drift() - before
	check(carried.length() > 0.0, "the wind carries the banks: %s" % carried)
	check(absf(carried.x) < 0.001 and carried.y > 0.0, "in the field's space, turned with it: %s" % carried)
	drop(holder)


func test_the_shader_has_what_the_node_sets() -> void:
	var names: Array = MistBanks3D.SHADER.get_shader_uniform_list().map(
		func(one: Dictionary) -> String: return one["name"]
	)
	for key: String in [
		"mist_sim",
		"mist_ground",
		"mist_mask",
		"mask_area",
		"mask_outside",
		"shape_texture",
		"eye",
		"clear_near",
		"density",
		"height",
		"coverage",
		"torn",
	]:
		check(key in names, "%s is in the shader (%s)" % [key, names])


func test_it_says_when_the_fog_is_off() -> void:
	var holder := world()
	var field: MistField3D = await field_in(holder)
	var banks := MistBanks3D.new()
	field.add_child(banks)
	check(not banks._is_fog_off(), "with no Environment (a piece of a level): nothing to say")
	var scene := WorldEnvironment.new()
	scene.environment = Environment.new()
	holder.add_child(scene)
	check(banks._is_fog_off(), "volumetric fog off")
	scene.environment.volumetric_fog_enabled = true
	check(not banks._is_fog_off(), "and on")
	drop(holder)
