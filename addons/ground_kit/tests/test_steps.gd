extends "res://addons/ground_kit/tests/ground_test.gd"


func _walker(ground: SoftGround3D) -> GroundSteps3D:
	var steps := GroundSteps3D.new()
	steps.mark = BOOT
	steps.stride_m = 0.5
	steps.width_m = 0.2
	ground.add_child(steps)
	return steps


func test_it_leaves_one_mark_per_stride() -> void:
	var ground := SoftGround3D.new()
	tree.root.add_child(ground)
	var steps := _walker(ground)
	var feet: Array[bool] = []
	var places: Array[Vector3] = []
	steps.stepped.connect(
		func(where: Vector3, is_left: bool) -> void:
			feet.append(is_left)
			places.append(where)
	)
	for i in 41:
		steps.position = Vector3(0.0, 0.0, -0.1 * i)
		await tree.physics_frame
	await tree.physics_frame
	check(absi(feet.size() - 8) <= 1, "4 m are 8 steps of half a meter, not %d" % feet.size())
	check(ground.marks.count() == feet.size(), "and as many marks")
	check(feet[0] != feet[1] and feet[0] == feet[2], "one foot and then the other")
	var left := places[feet.find(true)]
	check(is_equal_approx(left.x, -0.1), "going to -Z the left foot is at -X, not %.2f" % left.x)
	ground.free()


func test_there_are_no_steps_in_the_air() -> void:
	var ground := SoftGround3D.new()
	tree.root.add_child(ground)
	var steps := _walker(ground)
	for i in 30:
		steps.position = Vector3(0.1 * i, 1.0, 0.0)
		await tree.physics_frame
	check(ground.marks.count() == 0, "a jump leaves nothing")
	steps.position = Vector3(50.0, 0.0, 0.0)
	await tree.physics_frame
	await tree.physics_frame
	check(ground.marks.count() == 0, "and neither does appearing in another place")
	ground.free()


func test_it_can_walk_on_the_second_ground() -> void:
	var first := SoftGround3D.new()
	var second := SoftGround3D.new()
	tree.root.add_child(first)
	tree.root.add_child(second)
	var steps := _walker(second)
	steps.ground = second
	for i in 12:
		steps.position = Vector3(0.1 * i, 0.0, 0.0)
		await tree.physics_frame
	await tree.physics_frame
	check(first.marks.count() == 0 and second.marks.count() == 2, "only the one it was given has its steps")
	first.free()
	second.free()
