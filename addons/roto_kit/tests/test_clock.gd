extends "res://addons/roto_kit/tests/roto_test.gd"

## RotoClock: the steps fall on the frames the beat says, at any frame rate, keep the time, and the same seed gives the
## same random holds.


func beat_of(fps: float, pattern: Array[int]) -> RotoBeat:
	var beat := RotoBeat.new()
	beat.fps = fps
	beat.pattern = PackedInt32Array(pattern)
	return beat


func random_beat(chance: float, most: int, jitter := 0.0) -> RotoBeat:
	var beat := RotoBeat.new()
	beat.fps = 10.0
	beat.holds = RotoBeat.Holds.RANDOM
	beat.hold_chance = chance
	beat.max_hold = most
	beat.jitter = jitter
	return beat


## The frames (0-based) on which `clock` steps over `count` ticks of `dt`.
func steps_of(clock: RotoClock, count: int, dt: float) -> Array[int]:
	var steps: Array[int] = []
	for frame in count:
		if clock.tick(dt):
			steps.append(frame)
	return steps


func test_on_twos_holds_whole_frames() -> void:
	for rate: Array in [[60.0, 5], [144.0, 12], [120.0, 10], [240.0, 20]]:
		var clock := RotoClock.new(beat_of(24.0, [2]))
		var steps := steps_of(clock, int(rate[0]) * 10, 1.0 / (rate[0] as float))
		check(steps[0] == 0, "%s Hz: the first tick steps" % rate[0])
		var even := true
		for gap in gaps(steps):
			even = even and gap == rate[1]
		check(even, "%s Hz: every pose %d frames, none off by one: %s" % [rate[0], rate[1], gaps(steps).slice(0, 12)])


func test_uneven_rates_average_out() -> void:
	var clock := RotoClock.new(beat_of(24.0, [2]))
	var steps := steps_of(clock, 300, 1.0 / 30.0)
	var seen := {}
	for gap in gaps(steps):
		seen[gap] = true
	check(seen.keys().all(func(gap: int) -> bool: return gap == 2 or gap == 3), "30 Hz: poses of 2 and 3 frames")
	check(steps.size() == 120, "12 poses a second over 10 s: %d" % steps.size())


func test_time_is_kept() -> void:
	var clock := RotoClock.new(beat_of(24.0, [2, 2, 1, 3]))
	var moved := 0.0
	var dt := 1.0 / 75.0
	for frame in 500:
		if clock.tick(dt):
			moved += clock.moved_s
	check(near(moved + clock.since_step_s, 500 * dt, 1e-9), "the steps and what is pending add up to the time gone")
	check(clock.steps_taken > 0, "it stepped")


func test_pattern_in_turn() -> void:
	var clock := RotoClock.new(beat_of(24.0, [2, 2, 1, 3]))
	var steps := steps_of(clock, 48 * 4, 1.0 / 48.0)
	check(
		gaps(steps).slice(0, 8) == [4, 4, 2, 6, 4, 4, 2, 6],
		"2, 2, 1, 3 steps at 24 fps are 4, 4, 2, 6 frames at 48 Hz: %s" % [gaps(steps).slice(0, 8)]
	)
	var zero := RotoClock.new(beat_of(24.0, [0]))
	check(gaps(steps_of(zero, 48, 1.0 / 48.0)).all(func(gap: int) -> bool: return gap == 2), "a 0 holds 1 step")


func test_same_seed_same_holds() -> void:
	var a := RotoClock.new(random_beat(0.5, 3), _rng(7))
	var b := RotoClock.new(random_beat(0.5, 3), _rng(7))
	var holds_a: Array[int] = []
	var holds_b: Array[int] = []
	var in_range := true
	for i in 200:
		var hold := a.next_hold()
		holds_a.append(hold)
		holds_b.append(b.next_hold())
		in_range = in_range and hold >= 1 and hold <= 3
	check(holds_a == holds_b, "the same seed, the same holds")
	check(in_range, "every hold from 1 to max_hold")
	check(
		holds_a.has(1) and holds_a.has(2) and holds_a.has(3),
		"with 50 %% each length shows: %s" % [holds_a.slice(0, 20)]
	)


func test_sure_and_never() -> void:
	var always := RotoClock.new(random_beat(1.0, 4), _rng(1))
	check(range(20).all(func(_i: int) -> bool: return always.next_hold() == 4), "chance 1: always max_hold")
	var rng := _rng(3)
	var state := rng.state
	var never := RotoClock.new(random_beat(0.0, 4), rng)
	check(range(20).all(func(_i: int) -> bool: return never.next_hold() == 1), "chance 0: always 1 step")
	check(rng.state == state, "and it draws nothing")


func test_jitter_stays_in_its_share() -> void:
	var clock := RotoClock.new(random_beat(0.0, 1, 0.3), _rng(11))
	var steps: Array[float] = []
	var at := 0.0
	var dt := 1.0 / 1000.0
	for frame in 5000:
		at += dt
		if clock.tick(dt):
			steps.append(at)
	var shortest := INF
	var longest := 0.0
	for i in range(1, steps.size()):
		shortest = minf(shortest, steps[i] - steps[i - 1])
		longest = maxf(longest, steps[i] - steps[i - 1])
	check(shortest >= 0.07 - 0.0011 and longest <= 0.13 + 0.0011, "0.1 s ± 30 %%: %f to %f" % [shortest, longest])
	check(longest - shortest > 0.03, "and they do vary")


func test_no_rng_no_randomness() -> void:
	var clock := RotoClock.new(random_beat(1.0, 3, 0.2))
	check(clock.next_hold() == 1, "a random beat with no rng holds 1 step (and says so once)")
	var steps := steps_of(clock, 60, 1.0 / 60.0)
	check(gaps(steps).all(func(gap: int) -> bool: return gap == 6), "and no jitter: %s" % [gaps(steps)])


func test_no_beat_every_tick() -> void:
	var clock := RotoClock.new()
	check(steps_of(clock, 10, 0.02).size() == 10, "no beat: every tick steps")
	check(near(clock.moved_s, 0.02), "by that tick's time")


func test_long_frame_one_step() -> void:
	var clock := RotoClock.new(beat_of(24.0, [2]))
	clock.tick(DT)
	check(clock.tick(0.5), "a long frame steps")
	check(near(clock.moved_s, 0.5), "by all of it")
	var steps := steps_of(clock, 30, DT)
	check(steps.size() > 0 and steps[0] == 4, "then the beat goes on from there, no burst: %s" % [steps])


func test_step_now_and_restart() -> void:
	var clock := RotoClock.new(beat_of(24.0, [2, 1]))
	steps_of(clock, 3, DT)
	check(near(clock.step(), 2.0 * DT), "step() moves on by the time since the last step")
	check(near(clock.since_step_s, 0.0), "and nothing is pending")
	var steps := steps_of(clock, 20, DT)
	check(steps[0] == 2, "the next step a whole hold later (1 step of 24 fps: 2.5 frames): %s" % [steps])
	clock.restart()
	check(clock.steps_taken == 0 and clock.tick(DT), "restart(): the next tick steps")
	var after := steps_of(clock, 20, DT)
	check(after.slice(0, 3) == [4, 7, 12], "the pattern from its first hold (2, 1, 2): %s" % [after])


func test_upcoming_holds_without_moving_on() -> void:
	var rng := _rng(21)
	var clock := RotoClock.new(random_beat(0.4, 3, 0.1), rng)
	clock.tick(DT)
	var state := rng.state
	var copy := RandomNumberGenerator.new()
	copy.seed = rng.seed
	copy.state = rng.state
	var upcoming := clock.upcoming_holds_s(5)
	check(rng.state == state, "the preview leaves the rng where it was")
	var with_copy := clock.upcoming_holds_s(5, copy)
	check(upcoming == with_copy, "the same as with a copy passed in")
	var actual := PackedFloat32Array()
	for i in 5:
		actual.append(clock._next_hold_s())
	check(actual == upcoming, "the holds that come are the ones it showed")
	var pattern := RotoClock.new(beat_of(24.0, [2, 1]))
	pattern.tick(DT)
	var shown := pattern.upcoming_holds_s(3)
	check(near(shown[0], 1.0 / 24.0) and near(shown[1], 2.0 / 24.0), "a pattern goes on from its turn: %s" % shown)


func test_beat_changes_on_the_next_hold() -> void:
	var beat := beat_of(24.0, [2])
	var clock := RotoClock.new(beat)
	var steps := steps_of(clock, 10, DT)
	beat.pattern = PackedInt32Array([4])
	steps.append_array(steps_of(clock, 40, DT).map(func(frame: int) -> int: return frame + 10))
	check(gaps(steps).has(10), "on fours: 10 frames a pose: %s" % [gaps(steps)])


func test_restart_keeps_the_time() -> void:
	var clock := RotoClock.new(beat_of(24.0, [2]))
	steps_of(clock, 3, DT)
	var pending := clock.since_step_s
	clock.restart()
	check(clock.tick(DT), "restart(): the next tick steps")
	check(near(clock.moved_s, pending + DT), "by all the time since the last step, none lost: %f" % clock.moved_s)


func test_odd_ticks() -> void:
	var clock := RotoClock.new(beat_of(24.0, [2]))
	check(clock.tick(0.0) and near(clock.moved_s, 0.0), "the first tick steps, a zero one too")
	check(not clock.tick(0.0), "a zero tick after it: no step")
	clock.tick(-1.0)
	check(near(clock.since_step_s, 0.0), "a negative tick counts as none: %f" % clock.since_step_s)
	var empty := RotoClock.new(beat_of(24.0, []))
	var steps := steps_of(empty, 12, DT)
	check(
		gaps(steps).all(func(gap: int) -> bool: return gap == 2 or gap == 3),
		"an empty pattern holds 1 step (2.5 frames): %s" % [gaps(steps)]
	)


func test_a_random_beat_that_draws_nothing_needs_no_rng() -> void:
	var clock := RotoClock.new(random_beat(0.0, 3))
	check(clock.next_hold() == 1 and not clock._warned_rng, "chance 0: one step, and no rng asked for")
	clock.beat = random_beat(0.5, 1)
	check(clock.next_hold() == 1 and not clock._warned_rng, "at most 1 step: the same")


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng
