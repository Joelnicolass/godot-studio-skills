extends "res://addons/stroke_kit/tests/stroke_test.gd"

## The beat of a stroke, with no node: it arrives, hits, sticks, goes on and closes; by itself or by hand.

var _said: Array[String] = []


func _run(values := {}) -> StrokeRun:
	_said.clear()
	var run := StrokeRun.new()
	run.style = style_with(values)
	run.started.connect(func() -> void: _said.append("started"))
	run.struck.connect(func() -> void: _said.append("struck"))
	run.finished.connect(func() -> void: _said.append("finished"))
	return run


func test_the_beat() -> void:
	var run := _run()
	check(not run.is_on(), "at rest there is nothing to draw")
	run.play()
	check(run.is_on() and run.head == 0.0, "it starts with nothing drawn")
	run.step(0.05)
	check(near(run.head, 0.25), "half of its arrival: half of the way to where it hits (%s)" % run.head)
	check(near(run.air, StrokeRun.AIR_BEFORE), "the air holds until it hits")
	run.step(0.06)
	check(_said == ["started", "struck"], "it hits: %s" % [_said])
	check(near(run.head, 0.5) and run.air == 1.0, "and sticks there, pulling")
	run.step(0.08)
	check(near(run.head, 0.5), "still stuck")
	run.step(0.06)
	check(run.head > 0.5 and run.head < 1.0, "then it goes on")
	run.step(0.1)
	check(near(run.head, 1.0) and run.closed == 0.0, "to its end, and stays")
	run.step(0.15)
	check(near(run.closed, 0.5, 0.001), "half closed (%s)" % run.closed)
	check(run.air < 0.5, "and the air calms down")
	run.step(0.11)
	check(not run.is_on() and _said == ["started", "struck", "finished"], "it is over: %s" % [_said])
	run.step(1.0)
	check(_said.size() == 3, "and says so once")


func test_long_frames_lose_nothing() -> void:
	var run := _run()
	run.play()
	run.step(5.0)
	check(_said == ["started", "struck", "finished"], "one long frame: %s" % [_said])


func test_the_wave_waits_for_the_stick() -> void:
	var run := _run({"wave_push": 0.4, "wave_reach": 6.0, "wave_time": 1.0})
	run.play()
	run.step(0.15)
	check(run.wave_now() == 0.0, "stuck: no wave yet")
	run.step(0.1)
	check(run.wave_now() > 0.3 and run.wave_radius() > 0.0, "it leaves when it lets go")
	run.step(0.5)
	check(run.closed >= 1.0 and run.is_on(), "the stroke closed, the wave goes on")
	check(run.wave_radius() < 6.0 and run.wave_radius() > 4.0, "it slows down as it gets to its reach")
	run.step(0.6)
	check(_said.back() == "finished", "it is over with its wave")
	check(near(run.style.beat_time(), 1.2), "the beat counts the wave (%s)" % run.style.beat_time())


func test_it_stays_open() -> void:
	var run := _run({"stays_open": true})
	run.play()
	run_for(run, 5.0)
	check(run.closed == 0.0 and run.head == 1.0, "open until close()")
	run.close()
	run.step(0.1)
	check(run.is_closing() and near(run.closed, 0.5, 0.001), "closing")
	run.close()
	run.step(0.11)
	check(_said.count("finished") == 1, "closed once")


func test_by_hand() -> void:
	var run := _run({"wave_push": 0.2})
	run.open()
	run_for(run, 1.0)
	check(run.head == 0.0 and run.closed == 0.0, "nothing moves on its own")
	run.head = 0.7
	run.strike()
	check(_said == ["started", "struck"] and run.air == 1.0, "strike() hits")
	run.step(STEP)
	check(run.wave_now() > 0.0, "and the wave leaves at once")
	run.close()
	run_for(run, 0.5)
	check(run.head == 0.7 and not run.is_on(), "close() ends it where the head was")


func test_stop_says_nothing() -> void:
	var run := _run()
	run.play()
	run.step(0.15)
	run.stop()
	check(not run.is_on() and not _said.has("finished"), "gone, with no signal")
	run.play()
	check(run.closed == 0.0 and run.head == 0.0, "and it can start again")


func test_no_times() -> void:
	var nothing := {"arrive_time": 0.0, "stick_time": 0.0, "follow_time": 0.0, "stay_time": 0.0, "close_time": 0.0}
	var run := _run(nothing)
	run.play()
	run.step(STEP)
	check(_said == ["started", "struck", "finished"], "a beat of no time at all: %s" % [_said])


func test_seek_shows_a_moment() -> void:
	var run := _run({"wave_push": 0.4, "wave_time": 0.3})
	run.seek(0.05)
	check(near(run.head, 0.25) and near(run.air, StrokeRun.AIR_BEFORE), "arriving")
	run.seek(0.4)
	check(near(run.head, 1.0) and run.closed == 0.0, "open")
	run.seek(0.5)
	check(near(run.closed, 0.5), "closing")
	run.seek(0.05)
	check(run.closed == 0.0 and near(run.head, 0.25), "and back")
	check(_said.is_empty(), "with no signal")


func test_a_trace_has_its_head_at_its_end() -> void:
	var run := _run()
	run.is_trace = true
	run.play()
	run.step(0.01)
	check(run.head == 1.0, "from the start")


func test_real_seconds() -> void:
	var style := style_with()
	var before := Engine.time_scale
	Engine.time_scale = 0.1
	check(near(StrokeRun.seconds(0.001, style), 0.01), "a slowed game does not slow it")
	style.real_time = false
	check(near(StrokeRun.seconds(0.001, style), 0.001), "unless the style says so")
	style.real_time = true
	Engine.time_scale = 0.0
	check(StrokeRun.seconds(0.0, style) > 0.0, "frozen, it goes on")
	Engine.time_scale = before


func test_the_clock_flows_as_the_style_says() -> void:
	var run := _run({"flow": 2.0, "stays_open": true})
	run.play()
	run.step(0.5)
	check(near(run.clock, 1.0), "twice as fast")
	run.play()
	check(near(run.clock, 1.0), "a new beat does not take it back: the noise would jump")
