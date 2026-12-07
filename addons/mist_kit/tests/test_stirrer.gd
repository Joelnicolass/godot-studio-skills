extends "res://addons/mist_kit/tests/mist_test.gd"

## A stirrer measures its own velocity, stirs the field while it moves through the mist faster than
## its min_speed (the wind blowing past it counts), and plays its effect once.


func test_moving_stirs() -> void:
	var holder := world()
	var field: MistField3D = await field_in(holder)
	var stirrer := MistStirrer3D.new()
	stirrer.position = Vector3(0.0, 0.2, 0.0)
	holder.add_child(stirrer)
	await physics_frames(2)
	check(stirrer.velocity.length() < 0.001, "standing still: no velocity")
	field._gather_stirrers()
	check(field.patch.waiting() == 0, "standing still: it leaves the mist alone")
	var step := 3.0 / Engine.physics_ticks_per_second
	for i in 3:
		stirrer.position.x += step
		await physics_frames(1)
	check(absf(stirrer.velocity.x - 3.0) < 0.01, "its velocity from its moves: %s" % stirrer.velocity)
	field._gather_stirrers()
	check(field.patch.waiting() == 1, "moving: it stirs")
	field.patch.clear_pushes()
	stirrer.stir_while_moving = false
	field._gather_stirrers()
	check(field.patch.waiting() == 0, "stir_while_moving off: only when it plays")
	stirrer.play()
	check(field.patch.playing() == 1, "it plays its effect")
	stirrer.visible = false
	stirrer.stir_while_moving = true
	field._gather_stirrers()
	check(field.patch.waiting() == 0, "hidden: nothing")
	drop(holder)


func test_standing_in_the_wind() -> void:
	var holder := world()
	var field: MistField3D = await field_in(holder)
	field.wind = Vector2(2.0, 0.0)
	var stirrer := MistStirrer3D.new()
	stirrer.position = Vector3(0.0, 0.2, 0.0)
	holder.add_child(stirrer)
	await physics_frames(2)
	field._gather_stirrers()
	check(field.patch.waiting() == 1, "standing still in the wind: it stirs, the mist flows around it")
	field.patch.clear_pushes()
	stirrer.stir_in_wind = false
	field._gather_stirrers()
	check(field.patch.waiting() == 0, "stir_in_wind off: only its own motion counts")
	stirrer.stir_in_wind = true
	field.wind = Vector2(0.1, 0.0)
	field._gather_stirrers()
	check(field.patch.waiting() == 0, "a breeze under min_speed: nothing")
	drop(holder)
