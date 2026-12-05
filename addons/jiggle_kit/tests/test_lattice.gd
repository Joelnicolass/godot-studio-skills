extends "res://addons/jiggle_kit/tests/jiggle_test.gd"

## JiggleLattice, the math with no node: where the particles rest, how the held layer and the soft part follow a
## move, the cap, the spheres, push and reset, the same result at any frame rate, a turn, sleeping, and offsets in the
## lattice's own space.

const BOX := AABB(Vector3(-0.2, 0.0, -0.2), Vector3(0.4, 0.3, 0.4))


func _lattice(gravity := 0.0) -> JiggleLattice:
	var lattice := JiggleLattice.new()
	lattice.profile = JiggleProfile.new()
	lattice.profile.gravity_m_s2 = gravity
	lattice.build(BOX, Vector3i(3, 3, 3))
	return lattice


## From the origin, moves the lattice at `speed` (m/s, world) for `move_s`, then holds it still for `hold_s`, at `fps`
## (whole frames). Calls `each(lattice, t)` after every frame.
func _run(lattice: JiggleLattice, speed: Vector3, move_s: float, hold_s: float, fps: float, each := Callable()) -> void:
	var at := Vector3.ZERO
	var dt := 1.0 / fps
	var moving := roundi(move_s * fps)
	var total := moving + roundi(hold_s * fps)
	lattice.step(dt, Transform3D(Basis.IDENTITY, at))
	for frame in total:
		if frame < moving:
			at += speed * dt
		lattice.step(dt, Transform3D(Basis.IDENTITY, at))
		if each.is_valid():
			each.call(lattice, (frame + 1) * dt)


func _top_middle(lattice: JiggleLattice) -> int:
	return lattice.index(1, 2, 1)


func _largest(offsets: PackedVector3Array) -> float:
	var out := 0.0
	for offset in offsets:
		out = maxf(out, offset.length())
	return out


func test_build_lays_the_lattice() -> void:
	var lattice := JiggleLattice.new()
	check(lattice.build(BOX, Vector3i(3, 3, 3)), "3 x 3 x 3 builds")
	check(lattice.count() == 27, "27 particles: %d" % lattice.count())
	check(lattice.rest_of(lattice.index(0, 0, 0)).is_equal_approx(BOX.position), "the first rests at the box's corner")
	check(lattice.rest_of(lattice.index(2, 2, 2)).is_equal_approx(BOX.end), "the last at the opposite corner")
	check(lattice.height_of(lattice.index(1, 0, 1)) == 0.0, "the bottom layer is the held one (height 0)")
	check(lattice.height_of(lattice.index(1, 2, 1)) == 1.0, "the top layer has height 1")
	check(_largest(lattice.offsets()) == 0.0, "zero offsets before a step")
	check(not lattice.build(BOX, Vector3i(1, 3, 3)), "1 per axis does not build")
	check(not lattice.build(BOX, Vector3i(9, 2, 2)), "9 per axis does not build")
	check(not lattice.build(BOX, Vector3i(5, 5, 3)), "75 in all does not build (64 at most)")
	check(lattice.build(BOX, Vector3i(2, 8, 2)), "a tail: 2 x 8 x 2 builds")
	check(not lattice.build(AABB(Vector3.ZERO, Vector3(1.0, 0.0, 1.0)), Vector3i(3, 3, 3)), "a flat box does not build")


func test_still_stays_at_rest() -> void:
	var lattice := _lattice()
	_run(lattice, Vector3.ZERO, 0.0, 2.0, 60.0)
	check(_largest(lattice.offsets()) < 0.000001, "no gravity, standing still: every offset is zero")
	var sagging := _lattice(2.0)
	_run(sagging, Vector3.ZERO, 0.0, 6.0, 60.0)
	var top := sagging.offsets()[_top_middle(sagging)]
	var bottom := sagging.offsets()[sagging.index(1, 0, 1)]
	check(top.y < -0.001, "with gravity the top droops: %s" % top)
	check(absf(bottom.y) < absf(top.y) * 0.2, "the held layer droops far less: %s vs %s" % [bottom, top])
	check(sagging.max_speed() < 0.001, "and it settles: %f m/s" % sagging.max_speed())


func test_a_move_lags_overshoots_and_settles() -> void:
	var lattice := _lattice()
	var lag := [0.0, 0.0, 0.0]
	var track := func(l: JiggleLattice, t: float) -> void:
		var top: Vector3 = l.offsets()[_top_middle(l)]
		var bottom: Vector3 = l.offsets()[l.index(1, 0, 1)]
		if t <= 0.5:
			lag[0] = minf(lag[0], top.x)
			lag[2] = maxf(lag[2], absf(bottom.x))
		else:
			lag[1] = maxf(lag[1], top.x)
	_run(lattice, Vector3(2.0, 0.0, 0.0), 0.5, 5.0, 60.0, track)
	check(lag[0] < -0.02, "moving +x at 2 m/s, the top lags behind (-x): %f" % lag[0])
	check(lag[1] > 0.01, "after stopping it swings past (+x): %f" % lag[1])
	check(lag[2] < absf(lag[0]) * 0.25, "the held layer barely lags: %f vs %f" % [lag[2], lag[0]])
	check(_largest(lattice.offsets()) < 0.001, "5 s later it settled: %f" % _largest(lattice.offsets()))


func test_same_at_any_frame_rate() -> void:
	# The jelly (soft, little damping) moves at 2 m/s for half a second, then rings on its own. Sampled at 0.5, 1 and
	# 1.5 s (whole frames at every rate), its top is where it is at 60 fps: both the lag and how fast it settles.
	var jelly := load("res://addons/jiggle_kit/presets/jelly.tres") as JiggleProfile
	var samples := {}
	for fps: float in [30.0, 60.0, 144.0, 240.0]:
		var lattice := JiggleLattice.new()
		lattice.profile = jelly
		lattice.build(BOX, Vector3i(3, 3, 3))
		var at_times: Array[Vector3] = []
		var frame := [0]
		var track := func(l: JiggleLattice, _t: float) -> void:
			frame[0] += 1
			if frame[0] % int(fps / 2.0) == 0:
				at_times.append(l.offsets()[_top_middle(l)])
		_run(lattice, Vector3(2.0, 0.0, 0.0), 0.5, 1.0, fps, track)
		samples[fps] = at_times
	var reference: Array[Vector3] = samples[60.0]
	check(reference.size() == 3 and reference[0].length() > 0.01, "at 60 fps it lags and rings: %s" % [reference])
	for fps: float in [30.0, 144.0, 240.0]:
		var other: Array[Vector3] = samples[fps]
		var worst := 0.0
		for k in mini(other.size(), reference.size()):
			worst = maxf(worst, other[k].distance_to(reference[k]))
		check(
			other.size() == reference.size() and worst < 0.0005,
			"%d fps: the same offsets as 60 fps at 0.5, 1 and 1.5 s (%f m apart)" % [fps, worst]
		)
	var long_frame := _lattice()
	long_frame.step(1.0 / 60.0, Transform3D.IDENTITY)
	long_frame.step(0.5, Transform3D(Basis.IDENTITY, Vector3(1.0, 0.0, 0.0)))
	check(_largest(long_frame.offsets()) <= long_frame.profile.max_offset_m + 0.00001, "a half-second frame: capped")
	check(long_frame.max_speed() < 1000.0, "and slow motion, not a blow-up: %f m/s" % long_frame.max_speed())


func test_stiff_numbers_stay_stable() -> void:
	# The cap hides a lattice that blew up (its parts sit on it), so each case must settle well inside it.
	var cases := {
		"stiff, 8 fps": [30.0, 2.0, 15.0, 15.0, 1.0, 8.0],
		"stiff, 60 fps": [30.0, 2.0, 15.0, 15.0, 1.0, 60.0],
		"a stiff held side, 60 fps": [30.0, 2.0, 1.0, 2.0, 0.1, 60.0],
		"no damping at all, 60 fps": [12.0, 0.0, 2.0, 3.0, 0.0, 60.0],
	}
	for name: String in cases:
		var numbers: Array = cases[name]
		var held_damping: float = numbers[1]
		var calm := held_damping > 0.0
		var lattice := _lattice(9.8)
		lattice.profile.held_hz = numbers[0]
		lattice.profile.held_damping = numbers[1]
		lattice.profile.soft_hz = numbers[2]
		lattice.profile.tip_hz = numbers[2]
		lattice.profile.shape_hz = numbers[3]
		lattice.profile.shape_damping = numbers[4]
		lattice.profile.soft_damping = 0.3 if calm else 0.0
		lattice.profile.max_offset_m = 1.0
		if numbers[3] > 10.0:
			check(lattice.needed_step_hz() > lattice.step_hz, "%s: a stiff shape takes more steps" % name)
		_run(lattice, Vector3(6.0, 3.0, 0.0), 0.5, 0.0, numbers[5])
		var moving := _largest(lattice.offsets())
		_run(lattice, Vector3.ZERO, 0.0, 6.0 if calm else 1.0, numbers[5])
		var after := _largest(lattice.offsets())
		check(after < 0.5, "%s: within reach of its place, never on the cap: %f" % [name, after])
		if calm:
			check(lattice.max_speed() < 0.01, "%s: it settles: %f m/s (moved %f)" % [name, lattice.max_speed(), moving])


func test_every_preset_settles() -> void:
	for file in DirAccess.get_files_at("res://addons/jiggle_kit/presets"):
		if not file.ends_with(".tres"):
			continue
		var profile := load("res://addons/jiggle_kit/presets".path_join(file)) as JiggleProfile
		check(profile != null, "%s is a JiggleProfile" % file)
		if profile == null:
			continue
		for dims: Vector3i in [Vector3i(3, 3, 3), Vector3i(2, 4, 2), Vector3i(4, 4, 4)]:
			var lattice := JiggleLattice.new()
			lattice.profile = profile
			lattice.build(BOX, dims)
			_run(lattice, Vector3(3.0, 0.0, 0.0), 0.4, 4.0, 60.0)
			var largest := _largest(lattice.offsets())
			check(
				largest < profile.max_offset_m * 0.5, "%s %s: settled well inside the cap: %f" % [file, dims, largest]
			)
			check(lattice.max_speed() < 0.01, "%s %s: still: %f m/s" % [file, dims, lattice.max_speed()])


func test_offsets_are_capped() -> void:
	var lattice := _lattice()
	lattice.profile.max_offset_m = 0.05
	lattice.step(1.0 / 60.0, Transform3D.IDENTITY)
	lattice.step(1.0 / 60.0, Transform3D(Basis.IDENTITY, Vector3(3.0, 0.0, 0.0)))
	var largest := _largest(lattice.offsets())
	check(largest <= 0.05 + 0.00001, "a 3 m jump in one frame: no part strays past 5 cm: %f" % largest)
	check(largest > 0.04, "and the soft part does reach the cap: %f" % largest)
	# Off the cap, it lost the speed that took it there: it comes back instead of sitting on the cap.
	var on_cap := 0
	for i in 30:
		lattice.step(1.0 / 60.0, Transform3D(Basis.IDENTITY, Vector3(3.0, 0.0, 0.0)))
		if _largest(lattice.offsets()) > 0.05 * 0.95:
			on_cap += 1
	check(on_cap <= 6, "after the jump it leaves the cap within 0.1 s (%d frames on it)" % on_cap)


func test_offsets_in_lattice_space() -> void:
	var lattice := _lattice(4.0)
	var turned := Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3.ZERO)
	lattice.step(1.0 / 60.0, turned)
	for i in 600:
		lattice.step(1.0 / 60.0, turned)
	var top := lattice.offsets()[_top_middle(lattice)]
	# Turned 90 degrees around z, the lattice's +x points up: the world's down is its -x.
	check(top.x < -0.001 and absf(top.y) < absf(top.x) * 0.5, "the sag comes back in the lattice's axes: %s" % top)
	var scaled := _lattice(4.0)
	var big := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 2.0), Vector3.ZERO)
	for i in 600:
		scaled.step(1.0 / 60.0, big)
	var plain := _lattice(4.0)
	for i in 600:
		plain.step(1.0 / 60.0, Transform3D.IDENTITY)
	var ratio := scaled.offsets()[_top_middle(scaled)].y / plain.offsets()[_top_middle(plain)].y
	check(ratio > 0.0 and ratio < 1.0, "scaled x2, the same metres of sag are fewer lattice units: %f" % ratio)


func test_spheres_keep_it_out() -> void:
	var lattice := _lattice()
	# A ball just above the top's middle; a push up must not take the top into it.
	var center := Vector3(0.0, 0.45, 0.0)
	lattice.set_spheres(PackedVector3Array([center]), PackedFloat32Array([0.14]))
	lattice.step(1.0 / 60.0, Transform3D.IDENTITY)
	lattice.push(Vector3(0.0, 3.0, 0.0))
	var deepest := [INF]
	var track := func(l: JiggleLattice, _t: float) -> void:
		deepest[0] = minf(deepest[0], l.position_of(_top_middle(l)).distance_to(center))
	_run(lattice, Vector3.ZERO, 0.0, 1.0, 60.0, track)
	check(deepest[0] >= 0.14 - 0.0001, "pushed up, the top stays on the ball: %f" % deepest[0])
	# A ball around everything: each particle rests inside and may stay there.
	var inside := _lattice()
	inside.set_spheres(PackedVector3Array([Vector3(0.0, 0.15, 0.0)]), PackedFloat32Array([1.0]))
	_run(inside, Vector3.ZERO, 0.0, 1.0, 60.0)
	check(_largest(inside.offsets()) < 0.000001, "resting inside a ball, nothing is pushed out")
	# Five spheres: four far away, the fifth just above the top's middle. Only four count, so a push up takes the top
	# closer to the fifth's center than it rests.
	var five := _lattice()
	var top_rest := five.rest_of(_top_middle(five))
	var fifth := top_rest + Vector3(0.0, 0.1, 0.0)
	var far := Vector3(0.0, 50.0, 0.0)
	five.set_spheres(PackedVector3Array([far, far, far, far, fifth]), PackedFloat32Array([0.1, 0.1, 0.1, 0.1, 0.2]))
	five.step(1.0 / 60.0, Transform3D.IDENTITY)
	five.push(Vector3(0.0, 2.0, 0.0))
	var closest := [INF]
	var near_fifth := func(l: JiggleLattice, _t: float) -> void:
		closest[0] = minf(closest[0], l.position_of(_top_middle(l)).distance_to(fifth))
	_run(five, Vector3.ZERO, 0.0, 0.5, 60.0, near_fifth)
	check(closest[0] < 0.09, "the fifth sphere is ignored: the top goes into it (%f from its center)" % closest[0])


func test_push_and_reset() -> void:
	var waiting := _lattice()
	waiting.push(Vector3(2.0, 0.0, 0.0))
	check(_largest(waiting.offsets()) == 0.0, "a push before the first step: nothing yet")
	waiting.step(1.0 / 60.0, Transform3D.IDENTITY)
	waiting.step(1.0 / 60.0, Transform3D.IDENTITY)
	check(waiting.offsets()[_top_middle(waiting)].x > 0.001, "it waits for that step (a bounce right after reset)")
	var dropped := _lattice()
	dropped.push(Vector3(2.0, 0.0, 0.0))
	dropped.reset()
	dropped.step(1.0 / 60.0, Transform3D.IDENTITY)
	dropped.step(1.0 / 60.0, Transform3D.IDENTITY)
	check(_largest(dropped.offsets()) == 0.0, "reset() drops a push still waiting")
	var lattice := _lattice()
	lattice.step(1.0 / 60.0, Transform3D.IDENTITY)
	lattice.push(Vector3(2.0, 0.0, 0.0))
	lattice.step(1.0 / 60.0, Transform3D.IDENTITY)
	var offsets := lattice.offsets()
	var top := offsets[_top_middle(lattice)]
	var held := offsets[lattice.index(1, 0, 1)]
	check(top.x > 0.001, "a push moves the top: %s" % top)
	check(held.length() < top.length() * 0.2, "the held layer far less (only its neighbours pull it): %s" % held)
	var local := _lattice()
	local.step(1.0 / 60.0, Transform3D.IDENTITY)
	var corner := local.rest_of(local.index(0, 2, 0))
	local.push(Vector3(0.0, 0.0, 2.0), corner, 0.1)
	local.step(1.0 / 60.0, Transform3D.IDENTITY)
	var near := local.offsets()[local.index(0, 2, 0)].length()
	var far := local.offsets()[local.index(2, 2, 2)].length()
	check(near > 0.001 and far < near * 0.1, "a push at a point moves what is near it: %f vs %f" % [near, far])
	lattice.reset()
	check(not lattice.is_started(), "reset: it waits for the next step")
	lattice.step(1.0 / 60.0, Transform3D(Basis.IDENTITY, Vector3(5.0, 0.0, 0.0)))
	check(_largest(lattice.offsets()) == 0.0, "and starts again at rest where it is (a teleport)")
	check(
		lattice.position_of(0).is_equal_approx(Vector3(5.0, 0.0, 0.0) + BOX.position), "its particles where it is now"
	)


func test_a_profile_change_shows_at_once() -> void:
	var soft := _lattice()
	var stiff := _lattice()
	stiff.profile.soft_hz = 8.0
	stiff.profile.tip_hz = 8.0
	_run(soft, Vector3(2.0, 0.0, 0.0), 0.3, 0.0, 60.0)
	_run(stiff, Vector3(2.0, 0.0, 0.0), 0.3, 0.0, 60.0)
	var a := absf(soft.offsets()[_top_middle(soft)].x)
	var b := absf(stiff.offsets()[_top_middle(stiff)].x)
	check(b < a * 0.5, "a stiffer soft part lags less: %f vs %f" % [b, a])


func test_a_turn_is_not_damped_by_its_neighbours() -> void:
	# A steady turn with no gravity and no air: the pull between neighbours damps only how they move against their
	# places, so how much it damps changes nothing in a rigid turn.
	var twist := []
	for shape_damping: float in [0.0, 0.6]:
		var lattice := _lattice()
		lattice.profile.air_drag_per_s = 0.0
		lattice.profile.shape_damping = shape_damping
		var angle := 0.0
		lattice.step(1.0 / 60.0, Transform3D.IDENTITY)
		for i in 240:
			angle += 3.0 / 60.0
			lattice.step(1.0 / 60.0, Transform3D(Basis(Vector3.UP, angle), Vector3.ZERO))
		twist.append(lattice.offsets()[lattice.index(2, 2, 2)])
	var a: Vector3 = twist[0]
	var b: Vector3 = twist[1]
	check(a.length() > 0.001, "turning at 3 rad/s, the corner swings out: %s" % a)
	check(a.distance_to(b) < 0.002, "shape_damping 0 or 0.6: the same (%s vs %s)" % [a, b])


func test_still_it_sleeps() -> void:
	var lattice := _lattice(2.0)
	_run(lattice, Vector3.ZERO, 0.0, 3.0, 60.0)
	check(lattice.is_sleeping(), "settled and still: it sleeps")
	var before := lattice.offsets()
	lattice.step(1.0 / 60.0, Transform3D.IDENTITY)
	check(lattice.offsets() == before, "asleep, a step changes nothing")
	lattice.push(Vector3(1.0, 0.0, 0.0))
	check(not lattice.is_sleeping(), "a push wakes it")
	_run(lattice, Vector3.ZERO, 0.0, 3.0, 60.0)
	lattice.step(1.0 / 60.0, Transform3D(Basis.IDENTITY, Vector3(0.1, 0.0, 0.0)))
	check(not lattice.is_sleeping(), "a move wakes it")
	_run(lattice, Vector3.ZERO, 0.0, 3.0, 60.0)
	lattice.profile.gravity_m_s2 = 4.0
	check(not lattice.is_sleeping(), "a profile change wakes it")
	_run(lattice, Vector3.ZERO, 0.0, 3.0, 60.0)
	lattice.set_spheres(PackedVector3Array([Vector3(0.0, 0.4, 0.0)]), PackedFloat32Array([0.15]))
	check(not lattice.is_sleeping(), "a new sphere wakes it")


func test_no_size_no_offsets() -> void:
	var lattice := _lattice(2.0)
	var flat := Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3.ZERO)
	lattice.step(1.0 / 60.0, flat)
	lattice.step(1.0 / 60.0, flat)
	check(_largest(lattice.offsets()) == 0.0, "a lattice space scaled to nothing: zero offsets, no error")
