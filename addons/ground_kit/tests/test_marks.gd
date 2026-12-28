extends "res://addons/ground_kit/tests/ground_test.gd"


func _print_at(at: Vector2) -> GroundMarks.Print:
	var made := GroundMarks.Print.new()
	made.mark = BOOT
	made.at = at
	made.depth = 0.05
	made.rim = 0.02
	return made


func test_the_oldest_marks_go() -> void:
	var marks := GroundMarks.new(64)
	marks.max_marks = 10
	for i in 25:
		marks.add(_print_at(Vector2(i, 0.0)))
	check(marks.count() == 10, "no more than ten")
	var found := marks.near(Vector2(12.0, 0.0))
	check(found.size() == 10 and found[0].at.x >= 15.0, "the last ten")
	marks.free()


func test_only_the_marks_around_are_drawn() -> void:
	var marks := GroundMarks.new(64)
	marks.add(_print_at(Vector2(3.0, -2.0)))
	marks.add(_print_at(Vector2(400.0, 0.0)))
	check(marks.near(Vector2.ZERO).size() == 1, "the far one is left out")
	marks.free()


# Needs a window: without one nothing is drawn.
func test_the_map_is_in_meters() -> void:
	if DisplayServer.get_name() == "headless":
		check(true, "nothing to see")
		return
	var marks := GroundMarks.new(512)
	marks.area_m = 4.0
	tree.root.add_child(marks)
	marks.add(_print_at(Vector2(0.0, 0.0)))
	marks.refresh(Vector2.ZERO)
	for i in 3:
		await tree.process_frame
	await RenderingServer.frame_post_draw
	var image := marks.get_texture().get_image()
	var deepest := 0.0
	var highest := 0.0
	for y in range(180, 332):
		for x in range(180, 332):
			deepest = maxf(deepest, image.get_pixel(x, y).r)
			highest = maxf(highest, image.get_pixel(x, y).g)
	check(absf(deepest - 0.05) < 0.006, "the deepest point is 5 cm down, not %.3f m" % deepest)
	check(highest > 0.008 and highest < 0.021, "the rim is up to 2 cm high, not %.3f m" % highest)
	check(image.get_pixel(20, 20).a < 0.01, "and the rest is level")
	marks.free()


# Needs a window: without one nothing is drawn.
func test_the_front_of_a_mark_goes_ahead() -> void:
	if DisplayServer.get_name() == "headless":
		check(true, "nothing to see")
		return
	# Deep only in its front left corner.
	var image := Image.create_empty(64, 64, false, Image.FORMAT_RGB8)
	image.fill(Color.from_rgba8(128, 128, 128))
	image.fill_rect(Rect2i(0, 0, 32, 32), Color.BLACK)
	var corner := GroundMark.new()
	corner.shape = ImageTexture.create_from_image(image)
	corner.size_m = Vector2(0.8, 0.8)
	corner.depth_m = 0.1
	var ground := SoftGround3D.new()
	ground.appear_s = 0.0
	tree.root.add_child(ground)
	for way: Vector3 in [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT, Vector3(1.0, 0.0, 1.0)]:
		for is_mirrored: bool in [false, true]:
			ground.marks.clear()
			var ahead := way.normalized()
			ground.press(corner, Vector3.ZERO, atan2(-ahead.x, -ahead.z), 1.0, is_mirrored)
			var side := ahead.cross(Vector3.UP) * (1.0 if is_mirrored else -1.0)
			var deepest := await _deepest_of(ground.marks)
			check(deepest.dot(Vector2(ahead.x, ahead.z)) > 0.1, "going to %s its front is ahead" % way)
			check(deepest.dot(Vector2(side.x, side.z)) > 0.1, "and its left side is at the %s" % side)
	ground.free()


# The middle of what is pressed down on the map, in meters from its center.
func _deepest_of(marks: GroundMarks) -> Vector2:
	marks.refresh(Vector2.ZERO)
	for i in 2:
		await tree.process_frame
	RenderingServer.force_draw(false, 0.02)
	var image := marks.get_texture().get_image()
	var per_m := image.get_width() / marks.area_m
	var reach := int(per_m)
	var half := image.get_width() / 2
	var sum := Vector2.ZERO
	var weight := 0.0
	for y in range(half - reach, half + reach, 2):
		for x in range(half - reach, half + reach, 2):
			var depth := image.get_pixel(x, y).r
			sum += (Vector2(x, y) - Vector2(half, half)) / per_m * depth
			weight += depth
	return sum / maxf(weight, 0.0001)


func test_a_mark_comes_up_and_then_the_map_rests() -> void:
	var marks := GroundMarks.new(64)
	marks.appear_s = 1.0
	marks.refresh(Vector2.ZERO)
	marks.add(_print_at(Vector2.ZERO))
	marks.refresh(Vector2.ZERO, 0.1)
	check(marks.is_appearing(), "coming up")
	marks.refresh(Vector2.ONE, 0.5)
	check(marks.is_appearing(), "still, with the map in another place")
	marks.refresh(Vector2.ONE, 0.6)
	check(not marks.is_appearing(), "whole")
	marks.free()


# Needs a window: without one nothing is drawn.
func test_a_mark_comes_up_in_patches_that_stay_put() -> void:
	if DisplayServer.get_name() == "headless":
		check(true, "nothing to see")
		return
	var marks := GroundMarks.new(512)
	marks.area_m = 4.0
	marks.appear_s = 1.0
	tree.root.add_child(marks)
	marks.refresh(Vector2.ZERO)
	marks.add(_print_at(Vector2.ZERO))
	var none := await _sum_of(marks, Vector2.ZERO, 0.0)
	var half := await _sum_of(marks, Vector2.ZERO, 0.5)
	var moved := await _sum_of(marks, Vector2(1.0, 0.5), 0.0)
	var whole := await _sum_of(marks, Vector2.ZERO, 0.6)
	check(none < whole * 0.01, "nothing at first")
	check(half > whole * 0.2 and half < whole * 0.8, "about half of it: %.2f" % (half / whole))
	check(absf(moved - half) < whole * 0.02, "the same patches when the map moves on")
	marks.free()


# All that the marks go down on the map, `delta` seconds later.
func _sum_of(marks: GroundMarks, center: Vector2, delta: float) -> float:
	marks.refresh(center, delta)
	for i in 3:
		await tree.process_frame
	await RenderingServer.frame_post_draw
	var image := marks.get_texture().get_image()
	var sum := 0.0
	for y in image.get_height():
		for x in image.get_width():
			sum += image.get_pixel(x, y).r
	return sum
