extends "res://addons/mist_kit/tests/mist_test.gd"

## The window as data: where things are in it, how it moves in whole cells keeping the ground where
## it is in the world, the effects waiting and played.


func _walk() -> MistPush:
	return MistField3D.WALK


func test_window_space() -> void:
	var patch := MistPatch.new()
	patch.size = Vector2(20.0, 10.0)
	patch.center = Vector2(4.0, -2.0)
	check(patch.uv_of(Vector3(4.0, 7.0, -2.0)).is_equal_approx(Vector2(0.5, 0.5)), "the middle is uv 0.5")
	check(patch.uv_of(Vector3(-6.0, 0.0, -7.0)).is_equal_approx(Vector2.ZERO), "the corner is uv 0")
	check(patch.local_of(Vector2(1.0, 1.0)).is_equal_approx(Vector3(14.0, 0.0, 3.0)), "and back")
	check(patch.covers(Vector3(13.9, 0.0, 2.9)), "covers inside")
	check(not patch.covers(Vector3(14.1, 0.0, 0.0)), "not past its edge")
	patch.size = Vector2(0.1, -3.0)
	check(patch.size == Vector2(0.5, 0.5), "a size at least half a metre: %s" % patch.size)


func test_cells() -> void:
	var patch := MistPatch.new()
	patch.size = Vector2(24.0, 12.0)
	patch.ground_cells = Vector2i(48, 24)
	check(patch.cell_size().is_equal_approx(Vector2(0.5, 0.5)), "cells of half a metre: %s" % patch.cell_size())
	check(patch.heights().size() == 48 * 24, "one height a cell")
	patch.ground_cells = Vector2i(1, 5000)
	check(patch.ground_cells == Vector2i(2, 1024), "cells clamped: %s" % patch.ground_cells)
	check(
		patch.ground_point(0, 0).is_equal_approx(patch.local_of(Vector2(0.25, 0.5 / 1024.0))), "a cell's point is its middle"
	)


func test_ground_between_cells() -> void:
	var patch := MistPatch.new()
	patch.size = Vector2(4.0, 4.0)
	patch.ground_cells = Vector2i(2, 2)
	patch.set_ground(PackedFloat32Array([0.0, 2.0, 0.0, 2.0]))
	check(
		is_equal_approx(patch.ground_at(Vector3(0.0, 0.0, 0.0)), 1.0),
		"halfway between two cells: %f" % patch.ground_at(Vector3.ZERO),
	)
	check(is_equal_approx(patch.ground_at(Vector3(-1.0, 0.0, 0.0)), 0.0), "at a cell's middle, its height")
	check(is_equal_approx(patch.ground_at(Vector3(-5.0, 0.0, 0.0)), 0.0), "off the window, the edge's height")
	check(patch.ground_range() == Vector2(0.0, 2.0), "the range: %s" % patch.ground_range())
	var image := patch.ground_image()
	check(
		image.get_format() == Image.FORMAT_RH and image.get_size() == Vector2i(2, 2), "a half-float image a texel a cell"
	)
	check(is_equal_approx(image.get_pixel(1, 0).r, 2.0), "holding the heights: %f" % image.get_pixel(1, 0).r)


func test_move_keeps_the_ground_in_the_world() -> void:
	var patch := MistPatch.new()
	patch.size = Vector2(8.0, 8.0)
	patch.ground_cells = Vector2i(8, 8)
	var heights := PackedFloat32Array()
	for z in 8:
		for x in 8:
			heights.append(x + z * 10.0)
	patch.set_ground(heights)
	var before := patch.ground_at(Vector3(1.5, 0.0, 0.5))
	check(patch.move_to(Vector2(0.4, 0.3)) == Vector2i.ZERO, "less than half a cell: it stays")
	var moved := patch.move_to(Vector2(2.2, -1.1))
	check(moved == Vector2i(2, -1), "moves in whole cells: %s" % moved)
	check(patch.center.is_equal_approx(Vector2(2.0, -1.0)), "its middle on a cell: %s" % patch.center)
	check(is_equal_approx(patch.ground_at(Vector3(1.5, 0.0, 0.5)), before), "a height stays where it is in the world")
	check(patch.unread_count() == 8 + 2 * 7, "the cells that came in wait to be read: %d" % patch.unread_count())
	var unread := patch.unread()
	check(
		unread.has(0) and unread.has(7) and unread.has(1 * 8 + 6) and not unread.has(1 * 8 + 5),
		"the new row and the new columns",
	)
	check(patch.unread(5).size() == 5, "a few at a time")
	for index in unread:
		patch.set_height(index, -1.0)
	check(patch.unread_count() == 0, "read")
	check(is_equal_approx(patch.heights()[0], -1.0), "with what was read")
	patch.move_to(Vector2(100.0, 0.0))
	check(patch.unread_count() == 64, "a jump past the window: every cell is new")


func test_waiting_pushes_follow_a_move() -> void:
	var patch := MistPatch.new()
	patch.size = Vector2(8.0, 8.0)
	patch.ground_cells = Vector2i(8, 8)
	patch.stir(_walk(), Vector3(1.0, 0.0, 1.0))
	patch.move_to(Vector2(2.0, 0.0))
	var at: Vector4 = patch.take_pushes()[0][0]
	check(
		Vector2(at.x, at.y).is_equal_approx(patch.uv_of(Vector3(1.0, 0.0, 1.0))),
		"a push queued before the move stays where it was: %s" % at,
	)


func test_stir_packs_an_effect() -> void:
	var patch := MistPatch.new()
	var push := MistPush.new()
	push.radius = 1.5
	push.clear = 3.0
	push.heap = 0.5
	patch.stir(push, Vector3(0.0, 0.0, 0.0), Vector3(20.0, 5.0, 0.0), 0.5)
	check(patch.waiting() == 1, "one waits")
	var packed := patch.take_pushes()
	check(packed.size() == 4 and packed[0].size() == 1, "four arrays of one")
	check(packed[0][0].is_equal_approx(Vector4(0.5, 0.5, 1.5, 0.5)), "where, radius, strength: %s" % packed[0][0])
	check(
		is_equal_approx(Vector2(packed[1][0].x, packed[1][0].y).length(), MistPatch.MAX_SPEED),
		"its velocity held to the most the mist moves",
	)
	check(is_equal_approx(packed[1][0].y, 0.0), "on x and z: %s" % packed[1][0])
	check(packed[2][0].x == 3.0 and packed[3][0].x == 0.5, "its rates")
	patch.stir(push, Vector3(50.0, 0.0, 0.0))
	patch.stir(null, Vector3.ZERO)
	patch.stir(push, Vector3.ZERO, Vector3.ZERO, 0.0)
	check(patch.waiting() == 0, "off the window, no effect or no strength: nothing")


func test_a_step_takes_the_newest() -> void:
	var patch := MistPatch.new()
	for i in MistPatch.MAX_WAITING + 10:
		patch.stir(_walk(), Vector3(float(i % 10), 0.0, 0.0))
	check(patch.waiting() == MistPatch.MAX_WAITING, "at most MAX_WAITING wait: %d" % patch.waiting())
	var first := patch.take_pushes()
	check(first[0].size() == MistPatch.MAX_PUSHES, "a step takes MAX_PUSHES")
	var newest := patch.uv_of(Vector3(float((MistPatch.MAX_WAITING + 9) % 10), 0.0, 0.0))
	check(is_equal_approx(first[0][MistPatch.MAX_PUSHES - 1].x, newest.x), "the newest")
	check(patch.waiting() == 0, "the older ones are dropped: a push stands for one step")


func test_steps_come_due() -> void:
	var patch := MistPatch.new()
	var stepped := 0
	var deltas: Array[float] = [0.0166, 0.0168, 0.0165, 0.0167, 0.0166, 0.0164]
	for delta in deltas:
		if patch.due(delta, 60.0) > 0.0:
			stepped += 1
	check(stepped == deltas.size(), "a 60 Hz screen steps a 60 Hz simulation every frame, early ones too: %d" % stepped)
	stepped = 0
	var total := 0.0
	for i in 12:
		var seconds := patch.due(1.0 / 120.0, 60.0)
		if seconds > 0.0:
			stepped += 1
			total += seconds
	check(stepped == 6, "a 120 Hz screen: every other frame: %d" % stepped)
	check(absf(total - 0.1) < 0.001, "each step all the time since the last: %f" % total)
	check(is_equal_approx(patch.due(5.0, 60.0), 0.1), "at most 0.1 s")


func test_a_frame_weighs_its_share_of_a_step() -> void:
	var patch := MistPatch.new()
	patch.stir(_walk(), Vector3.ZERO, Vector3.ZERO, 1.0, 1.0 / 120.0)
	patch.stir(_walk(), Vector3(0.5, 0.0, 0.0), Vector3.ZERO, 1.0, 1.0 / 120.0)
	var both := patch.take_pushes(1.0 / 60.0)
	check(
		is_equal_approx(both[0][0].w, 0.5) and is_equal_approx(both[0][1].w, 0.5),
		"two frames in a step: half each: %s" % [both[0]],
	)
	patch.stir(_walk(), Vector3.ZERO, Vector3.ZERO, 0.8)
	check(is_equal_approx(patch.take_pushes(1.0 / 60.0)[0][0].w, 0.8), "a whole step's push (no seconds): all of it")
	patch.stir(_walk(), Vector3.ZERO, Vector3.ZERO, 1.0, 1.0 / 30.0)
	check(is_equal_approx(patch.take_pushes(1.0 / 60.0)[0][0].w, 1.0), "never more than all of it")


func test_pushes_go_plays_stay() -> void:
	var patch := MistPatch.new()
	patch.play(_walk(), Vector3.ZERO, Vector3.ZERO, 1.0, 2.0)
	patch.stir(_walk(), Vector3.ZERO)
	patch.advance(0.1)
	patch.clear_pushes()
	check(patch.waiting() == 0 and patch.playing() == 1, "dropping the pushes (off screen) keeps the plays going")
	patch.clear()
	check(patch.playing() == 0, "clear() drops them too")
	for i in MistPatch.MAX_WAITING + 5:
		patch.play(_walk(), Vector3.ZERO)
	check(patch.playing() == MistPatch.MAX_WAITING, "at most MAX_WAITING play at once: %d" % patch.playing())


func test_move_the_other_way() -> void:
	var patch := MistPatch.new()
	patch.size = Vector2(8.0, 8.0)
	patch.ground_cells = Vector2i(8, 8)
	var values := PackedFloat32Array()
	for z in 8:
		for x in 8:
			values.append(x + z * 10.0)
	patch.set_ground(values)
	var before := patch.ground_at(Vector3(-1.5, 0.0, -0.5))
	check(patch.move_to(Vector2(-2.0, -1.0)) == Vector2i(-2, -1), "back on x and z")
	check(
		is_equal_approx(patch.ground_at(Vector3(-1.5, 0.0, -0.5)), before),
		"a height stays where it is in the world: %f" % patch.ground_at(Vector3(-1.5, 0.0, -0.5)),
	)
	var unread := patch.unread()
	check(
		unread.size() == 8 + 2 * 7 and unread.has(0) and unread.has(8 + 1) and not unread.has(8 + 2),
		"the new row and columns, on the other side",
	)
	check(
		is_equal_approx(patch.heights()[8], patch.heights()[8 + 2]), "the cells that came in take their neighbour's height"
	)


func test_heights_one_by_one() -> void:
	var patch := MistPatch.new()
	patch.size = Vector2(4.0, 4.0)
	patch.ground_cells = Vector2i(2, 2)
	patch.set_ground(PackedFloat32Array([1.0, 1.0, 1.0, 1.0]))
	patch.move_to(Vector2(2.0, 0.0))
	var unread := patch.unread()
	check(unread.size() == 2, "a column came in: %s" % unread)
	patch.set_height(unread[0], NAN)
	check(patch.unread_count() == 1, "a cell with no ground counts as read")
	check(is_equal_approx(patch.heights()[unread[0]], 1.0), "and keeps the height it took from its neighbour")
	patch.set_height(unread[1], 3.0)
	check(patch.ground_range() == Vector2(1.0, 3.0), "the range takes it: %s" % patch.ground_range())
	var copy := patch.heights()
	copy[0] = 99.0
	check(patch.heights()[0] != 99.0, "heights() is a copy")


func test_play_fades_and_travels() -> void:
	var patch := MistPatch.new()
	var push := MistPush.new()
	push.seconds = 1.0
	patch.play(push, Vector3(-2.0, 0.0, 0.0), Vector3(2.0, 0.0, 0.0), 0.8)
	check(patch.playing() == 1, "it plays")
	patch.advance(0.25)
	var first: Vector4 = patch.take_pushes()[0][0]
	check(is_equal_approx(first.w, 0.8), "full strength at first: %f" % first.w)
	patch.advance(0.25)
	var second: Vector4 = patch.take_pushes()[0][0]
	check(is_equal_approx(second.w, 0.6), "fading: %f" % second.w)
	check(second.x > first.x, "travelling along its velocity")
	patch.advance(0.25)
	patch.advance(0.25)
	check(patch.playing() == 0, "over after its seconds")
	patch.play(push, Vector3.ZERO, Vector3.ZERO, 1.0, 0.1)
	patch.advance(0.2)
	check(patch.playing() == 0, "seconds given: its own length")
