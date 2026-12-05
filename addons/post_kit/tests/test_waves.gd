extends "res://addons/post_kit/tests/post_test.gd"

## PostWaves, the kicks as plain data: rings grow and fade over their kick's time, a fifth kick takes the oldest
## ring, a kick off the screen still pulses the lens, a kick that has no pulse leaves the last one alone, and a
## kick given no time from code ends on its first step.


func test_a_ring_grows_and_fades() -> void:
	var waves := PostWaves.new()
	check(not waves.is_active(), "nothing on the screen at first")
	waves.fire(Vector2(0.3, 0.6), 2.0, BLAST)
	check(waves.is_active(), "a kick is on the screen")
	var ring := waves.rings()[0]
	check(Vector2(ring.x, ring.y).is_equal_approx(Vector2(0.3, 0.6)), "the ring is where it was fired: %s" % ring)
	check(is_zero_approx(ring.z), "it starts with no radius: %f" % ring.z)
	check(
		is_equal_approx(ring.w, BLAST.ring_bend * 2.0), "it starts with the kick's bend times the strength: %f" % ring.w
	)
	waves.step(BLAST.ring_s * 0.5)
	ring = waves.rings()[0]
	var grow: float = Tween.interpolate_value(0.0, 1.0, 0.5, 1.0, BLAST.ring_transition, BLAST.ring_ease)
	check(is_equal_approx(ring.z, BLAST.ring_radius * grow), "halfway it has grown as its curve says: %f" % ring.z)
	check(is_equal_approx(ring.w, BLAST.ring_bend), "halfway its bend is half: %f" % ring.w)
	waves.step(BLAST.ring_s * 0.5 + 0.001)
	check(waves.rings()[0] == Vector4.ZERO, "past its time the ring is gone")
	check(not waves.is_active(), "and nothing is left on the screen")


func test_a_fifth_kick_takes_the_oldest_ring() -> void:
	var waves := PostWaves.new()
	for i in PostWaves.RING_COUNT:
		waves.fire(Vector2(0.1 * (i + 1), 0.5), 1.0, BOOM)
		waves.step(0.01)
	waves.fire(Vector2(0.9, 0.9), 1.0, BOOM)
	var rings := waves.rings()
	check(rings.size() == PostWaves.RING_COUNT, "always RING_COUNT rings: %d" % rings.size())
	check(Vector2(rings[0].x, rings[0].y) == Vector2(0.9, 0.9), "the oldest (the first) was taken: %s" % rings[0])
	check(is_equal_approx(rings[1].x, 0.2), "the others stay: %s" % rings[1])


func test_a_free_ring_is_taken_first() -> void:
	var waves := PostWaves.new()
	waves.fire(Vector2(0.1, 0.5), 1.0, HIT)
	waves.fire(Vector2(0.2, 0.5), 1.0, BOOM)
	waves.step(HIT.ring_s + 0.01)
	check(waves.rings()[0] == Vector4.ZERO, "the hit's ring ended first")
	waves.fire(Vector2(0.7, 0.5), 1.0, HIT)
	check(is_equal_approx(waves.rings()[0].x, 0.7), "a new kick takes the free ring, not the boom's")
	check(is_equal_approx(waves.rings()[1].x, 0.2), "the boom's ring plays on")


func test_lens_and_fringes_fade() -> void:
	var waves := PostWaves.new()
	waves.fire(Vector2(0.5, 0.5), 1.0, BOOM)
	check(is_equal_approx(waves.lens(), BOOM.lens_pulse), "the boom pulses the lens: %f" % waves.lens())
	check(is_equal_approx(waves.fringe_px(), BOOM.fringe_px), "and splits the colours: %f" % waves.fringe_px())
	waves.step(BOOM.lens_s * 0.5)
	check(is_equal_approx(waves.lens(), BOOM.lens_pulse * 0.5), "the pulse fades linearly: %f" % waves.lens())
	waves.fire(Vector2(0.5, 0.5), 1.0, BLAST)
	check(waves.lens() > 0.0, "a kick with no pulse leaves the boom's pulse alone: %f" % waves.lens())
	check(
		is_equal_approx(waves.fringe_px(), BLAST.fringe_px), "a kick with fringes replaces them: %f" % waves.fringe_px()
	)
	waves.step(maxf(BOOM.ring_s, maxf(BOOM.lens_s, BLAST.ring_s)) + 0.01)
	check(waves.lens() == 0.0 and waves.fringe_px() == 0.0, "both end with their time")
	check(not waves.is_active(), "and nothing is left")


func test_off_the_screen_only_the_lens() -> void:
	var waves := PostWaves.new()
	waves.fire(Vector2.INF, 1.0, BOOM)
	check(waves.rings()[0] == Vector4.ZERO, "no ring from a point that is not on the screen")
	check(waves.lens() > 0.0 and waves.fringe_px() > 0.0, "the pulse and the fringes still play")
	check(waves.is_active(), "so a kick is on the screen")


func test_nothing_fires() -> void:
	var waves := PostWaves.new()
	waves.fire(Vector2(0.5, 0.5), 1.0, null)
	waves.fire(Vector2(0.5, 0.5), 0.0, BOOM)
	waves.fire(Vector2(0.5, 0.5), -1.0, BOOM)
	waves.fire(Vector2(0.5, 0.5), NAN, BOOM)
	check(not waves.is_active(), "no kick, no strength or a negative one fire nothing")
	var flat := PostKick.new()
	flat.ring_bend = 0.0
	flat.fringe_px = 0.0
	waves.fire(Vector2(0.5, 0.5), 1.0, flat)
	check(not waves.is_active(), "a kick with no ring, pulse or fringes leaves nothing")


func test_clear_ends_everything() -> void:
	var waves := PostWaves.new()
	waves.fire(Vector2(0.5, 0.5), 1.0, BOOM)
	waves.fire(Vector2(0.2, 0.5), 1.0, BLAST)
	waves.clear()
	check(not waves.is_active(), "nothing on the screen")
	check(waves.lens() == 0.0 and waves.fringe_px() == 0.0, "no pulse, no fringes")
	for ring in waves.rings():
		check(ring == Vector4.ZERO, "no ring: %s" % ring)


func test_a_kick_with_no_time() -> void:
	var waves := PostWaves.new()
	var instant := PostKick.new()
	instant.ring_s = 0.0
	instant.lens_pulse = 0.5
	instant.lens_s = 0.0
	instant.fringe_s = 0.0
	waves.fire(Vector2(0.5, 0.5), 1.0, instant)
	var ring := waves.rings()[0]
	check(ring.is_finite() and is_finite(waves.lens()) and is_finite(waves.fringe_px()), "no NaN before a step")
	waves.step(0.016)
	check(not waves.is_active(), "it ends on its first step")
