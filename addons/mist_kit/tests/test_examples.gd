extends "res://addons/mist_kit/tests/mist_test.gd"

## The minimal example runs as a person would see it: a field over the ground, a walker with a
## stirrer at its feet that stirs the mist as it goes, no warnings.

const EXAMPLE := "res://addons/mist_kit/examples/minimal/minimal.tscn"
const ROAMING := "res://addons/mist_kit/examples/roaming/roaming.tscn"
const BANKS := "res://addons/mist_kit/examples/banks/banks.tscn"


func test_minimal_runs() -> void:
	var scene := (load(EXAMPLE) as PackedScene).instantiate() as Node3D
	tree.root.add_child(scene)
	await physics_frames(3)
	var fields := scene.find_children("*", "MistField3D", true, false)
	var stirrers := scene.find_children("*", "MistStirrer3D", true, false)
	check(fields.size() == 1 and stirrers.size() >= 1, "a field and a stirrer: %d, %d" % [fields.size(), stirrers.size()])
	var field := fields[0] as MistField3D
	check(
		field._get_configuration_warnings().is_empty(), "the field has no warning: %s" % [field._get_configuration_warnings()]
	)
	var cells := field.patch.ground_cells
	check(
		field._ground_found == cells.x * cells.y and field.patch.ground_range().y < 0.05,
		"it lies on the ground it read: %d cells" % field._ground_found,
	)
	var stirred := 0
	for i in 60:
		await physics_frames(1)
		field._gather_stirrers()
		stirred += field.patch.waiting()
		field.patch.clear_pushes()
	check(stirred > 30, "the walker stirs the mist as it goes: %d" % stirred)
	scene.queue_free()
	await frames(1)



func test_roaming_runs() -> void:
	var scene := (load(ROAMING) as PackedScene).instantiate() as Node3D
	tree.root.add_child(scene)
	await physics_frames(3)
	var field := scene.find_child("MistField3D", true, false) as MistField3D
	var walker := scene.find_child("Walker", true, false) as CharacterBody3D
	check(field != null and walker != null, "a field and a walker")
	check(
		field._get_configuration_warnings().is_empty(), "the field has no warning: %s" % [field._get_configuration_warnings()]
	)
	check(field.follow == walker, "the window follows the walker")
	check(field.coverage < 1.0 and field.evolve > 0.0, "in banks that change shape")
	check(field.mask != null and field.mask.image != null, "with its mask")
	check(
		field.mask.value_at(Vector2(4.0, 15.0)) < 0.05, "the road is clear: %f" % field.mask.value_at(Vector2(4.0, 15.0))
	)
	check(field.mask.value_at(Vector2(25.0, 15.0)) > 0.99, "the field around it is not")
	var start := field.patch.center
	check(start.distance_to(Vector2(14.0, 30.0)) < 1.0, "the window starts around the walker: %s" % start)
	walker.global_position += Vector3(-20.0, 0.0, 0.0)
	await frames(3)
	check(field.patch.center.distance_to(Vector2(-6.0, 30.0)) < 1.0, "and moves with it: %s" % field.patch.center)
	scene.queue_free()
	await frames(1)


func test_banks_runs() -> void:
	var scene := (load(BANKS) as PackedScene).instantiate() as Node3D
	tree.root.add_child(scene)
	await physics_frames(3)
	var banks := scene.get_node("%MistBanks3D") as MistBanks3D
	check(banks != null and banks.get_parent() is MistField3D, "tall banks under a field")
	check(not banks._is_fog_off(), "its volumetric fog is on")
	var walker := scene.get_node("%Walker") as CharacterBody3D
	var from := walker.position.x
	await physics_frames(20)
	check(walker.position.x > from + 0.2, "the walker crosses it: %.2f to %.2f" % [from, walker.position.x])
	scene.queue_free()
	await frames(1)
