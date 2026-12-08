extends "res://addons/roto_kit/tests/roto_test.gd"

## Rotoscope in 3D: it takes the mixers and skeletons under its parent, moves them on only on its steps by all the time
## gone, keeps held nodes in place between steps, moves a body by root motion, and gives everything back as it was.

const MANUAL := AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
const PHYSICS := AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
const IDLE := AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
const MODIFIER := preload("res://addons/roto_kit/tests/fixture_modifier.gd")


func test_animation_moves_only_on_steps() -> void:
	var rotoscope := puppet_in_tree()
	var figure := figure_of(rotoscope)
	check(player_of(rotoscope).callback_mode_process == MANUAL, "its AnimationPlayer is Manual while it runs")
	check(rotoscope.is_stepping() and rotoscope.found_mixers() == [player_of(rotoscope)], "it found the player")
	var xs: Array[float] = []
	var steps := await drive(rotoscope, 60, Callable(), func(_f: int, _s: bool) -> void: xs.append(figure.position.x))
	var moved: Array[int] = []
	for frame in range(1, xs.size()):
		if not near(xs[frame], xs[frame - 1], 1e-6):
			moved.append(frame)
	check(moved == steps.slice(1), "the figure moves on the steps only: %s / %s" % [moved, steps])
	check(gaps(steps).all(func(gap: int) -> bool: return gap == 5), "on twos at 60 Hz: every 5 frames")
	check(
		near(figure.position.x, 60 * DT - rotoscope.clock.since_step_s, 1e-4),
		"and keeps its speed: %f m after %f s" % [figure.position.x, 60 * DT - rotoscope.clock.since_step_s]
	)
	drop(rotoscope)


func test_own_modes_come_back() -> void:
	var rotoscope := puppet_in_tree(func(r: Rotoscope) -> void: player_of(r).callback_mode_process = PHYSICS)
	var player := player_of(rotoscope)
	check(player.callback_mode_process == MANUAL, "Manual while it runs")
	check(Rotoscope.stepper_of(player) == rotoscope, "noted as its own")
	check(player.get_meta_list().is_empty(), "with no meta on it (nothing to save by mistake)")
	rotoscope.enabled = false
	check(player.callback_mode_process == PHYSICS, "off: its own Physics back")
	check(Rotoscope.stepper_of(player) == null and not rotoscope.is_stepping(), "nobody steps it")
	check(not rotoscope.is_processing(), "and it does not process")
	rotoscope.enabled = true
	check(player.callback_mode_process == MANUAL, "on again: Manual")
	var holder := rotoscope.get_parent()
	holder.remove_child(rotoscope)
	check(player.callback_mode_process == PHYSICS, "out of the tree: Physics back")
	holder.add_child(rotoscope)
	await frames(1)
	check(player.callback_mode_process == MANUAL, "back in: Manual again")
	rotoscope.queue_free()
	await frames(1)
	check(player.callback_mode_process == PHYSICS, "freed: Physics back")
	holder.queue_free()
	await frames(1)


func test_nearest_rotoscope_takes_it() -> void:
	var holder := Node3D.new()
	var outer_player := player_with(slide_animation("Figure:position"), "Outer")
	holder.add_child(outer_player)
	var outer := Rotoscope.new()
	holder.add_child(outer)
	var sub := Node3D.new()
	sub.name = "Sub"
	holder.add_child(sub)
	var inner := Rotoscope.new()
	sub.add_child(inner)
	var inner_player := player_with(slide_animation("Figure:position"), "Inner")
	sub.add_child(inner_player)
	tree.root.add_child(holder)
	check(
		outer.found_mixers() == [outer_player],
		"the outer one leaves the inner one's player: %s" % [outer.found_mixers()]
	)
	check(inner.found_mixers() == [inner_player], "the inner one takes its own")
	check(outer_player.callback_mode_process == MANUAL and inner_player.callback_mode_process == MANUAL, "both Manual")
	holder.free()


func test_a_mixer_is_stepped_once() -> void:
	var holder := Node3D.new()
	var player := player_with(slide_animation("Figure:position"))
	holder.add_child(player)
	var first := Rotoscope.new()
	first.mixers = [player]
	holder.add_child(first)
	var second := Rotoscope.new()
	second.mixers = [player]
	holder.add_child(second)
	tree.root.add_child(holder)
	check(Rotoscope.stepper_of(player) == first, "the first one steps it")
	check(not second._mixer_modes.has(player), "the second leaves it (and warns)")
	first.enabled = false
	check(player.callback_mode_process == IDLE, "off, the first gives its own Idle back")
	holder.free()


func test_held_keep_their_place() -> void:
	var mover := Node3D.new()
	mover.name = "Mover"
	var ball := Node3D.new()
	ball.name = "Ball"
	ball.position = Vector3(1.0, 0.0, 0.0)
	mover.add_child(ball)
	var rotoscope := puppet_in_tree(
		func(r: Rotoscope) -> void:
			r.get_parent().add_child(mover)
			r.held = [ball]
	)
	check(ball.top_level, "held: out of its parent's motion")
	check(ball.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF, "drawn where it is put")
	check(near(ball.global_position.x, 1.0), "where it sat")
	var steady := [true]
	var caught := [true]
	var last := [ball.global_position.x]
	var steps := await drive(
		rotoscope,
		30,
		func(_frame: int) -> void: mover.position.x += 0.1,
		func(_frame: int, stepped: bool) -> void:
			if stepped:
				caught[0] = caught[0] and near(ball.global_position.x, mover.global_position.x + 1.0)
			else:
				steady[0] = steady[0] and near(ball.global_position.x, last[0])
			last[0] = ball.global_position.x
	)
	check(steps.size() == 6, "6 steps in 30 frames: %d" % steps.size())
	check(steady[0], "between steps it stays")
	check(caught[0], "on a step it is where its parent says")
	rotoscope.enabled = false
	check(not ball.top_level and ball.position == Vector3(1.0, 0.0, 0.0), "off: back under its parent, as it sat")
	check(ball.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_INHERIT, "its interpolation back")
	check(near(ball.global_position.x, mover.global_position.x + 1.0), "and it follows it")
	drop(rotoscope)


func test_root_motion_moves_the_body() -> void:
	var holder := Node3D.new()
	holder.name = "Body"
	var figure := Node3D.new()
	figure.name = "Figure"
	holder.add_child(figure)
	var player := player_with(slide_animation("Figure", 10.0, Animation.TYPE_POSITION_3D))
	player.root_motion_track = NodePath("Figure")
	holder.add_child(player)
	var rotoscope := Rotoscope.new()
	rotoscope.root_motion_body = holder
	holder.add_child(rotoscope)
	tree.root.add_child(holder)
	player.play(&"slide")
	check(rotoscope._get_configuration_warnings().is_empty(), "a track: no warning")
	var xs: Array[float] = []
	var steps := await drive(rotoscope, 60, Callable(), func(_f: int, _s: bool) -> void: xs.append(holder.position.x))
	var moved: Array[int] = []
	for frame in range(1, xs.size()):
		if not near(xs[frame], xs[frame - 1], 1e-6):
			moved.append(frame)
	check(moved == steps.slice(1), "the body moves on the steps only: %s" % [moved])
	check(near(holder.position.x, 1.0 - rotoscope.clock.since_step_s, 0.02), "1 m a second: %f" % holder.position.x)
	check(near(figure.position.x, 0.0), "the figure itself stays where it is")
	holder.free()


func test_skeleton_modifiers_move_in_steps() -> void:
	var holder := Node3D.new()
	var skeleton := Skeleton3D.new()
	skeleton.add_bone("Root")
	holder.add_child(skeleton)
	var modifier: SkeletonModifier3D = MODIFIER.new()
	skeleton.add_child(modifier)
	var rotoscope := Rotoscope.new()
	holder.add_child(rotoscope)
	tree.root.add_child(holder)
	await frames(1)
	check(rotoscope.found_skeletons() == [skeleton], "a skeleton with a modifier is found")
	check(skeleton.modifier_callback_mode_process == Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL, "Manual")
	var runs_before: int = modifier.get(&"runs")
	var given_before: float = modifier.get(&"given_s")
	var runs: Array[int] = []
	var steps := await drive(rotoscope, 30)
	runs.append(modifier.get(&"runs") as int)
	check(
		runs[0] - runs_before == steps.size(),
		"it runs once a step: %d runs, %d steps" % [runs[0] - runs_before, steps.size()]
	)
	var given: float = (modifier.get(&"given_s") as float) - given_before
	check(near(given, 30 * DT - rotoscope.clock.since_step_s, 1e-4), "by all the time gone: %f" % given)
	await frames(3)
	check(modifier.get(&"runs") as int == runs[0], "and not between steps")
	rotoscope.enabled = false
	check(skeleton.modifier_callback_mode_process == Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_IDLE, "off: Idle back")
	holder.free()


func test_stepped_tells_each_step() -> void:
	var rotoscope := puppet_in_tree()
	var told: Array[float] = []
	rotoscope.stepped.connect(func(moved_s: float) -> void: told.append(moved_s))
	var steps := await drive(rotoscope, 20)
	check(told.size() == steps.size(), "one signal a step")
	check(near(told[1], 5 * DT), "with the time it moved on: %f" % told[1])
	drop(rotoscope)


func test_step_now() -> void:
	var rotoscope := puppet_in_tree()
	await drive(rotoscope, 3)
	var figure := figure_of(rotoscope)
	rotoscope.step()
	check(near(figure.position.x, 3 * DT), "step(): moves on at once by the time pending: %f" % figure.position.x)
	rotoscope.enabled = false
	var steps := rotoscope.clock.steps_taken
	rotoscope.step()
	check(rotoscope.clock.steps_taken == steps, "off: step() does nothing")
	drop(rotoscope)


func test_moved_to_another_parent() -> void:
	var rotoscope := puppet_in_tree()
	var first := player_of(rotoscope)
	var other := Node3D.new()
	var other_figure := Node3D.new()
	other_figure.name = "Figure"
	other.add_child(other_figure)
	var second := player_with(slide_animation("Figure:position"))
	other.add_child(second)
	tree.root.add_child(other)
	rotoscope.reparent(other)
	await frames(1)
	check(first.callback_mode_process == IDLE, "the first player gets its own back")
	check(second.callback_mode_process == MANUAL, "it takes the new parent's")
	other.free()
	first.get_parent().free()


func test_randomness() -> void:
	var beat := load("res://addons/roto_kit/presets/hand_drawn.tres") as RotoBeat
	var a := Rotoscope.new()
	var b := Rotoscope.new()
	for node: Rotoscope in [a, b]:
		node.beat = beat
		node.rng_seed = 5
	check(a.clock.upcoming_holds_s(30) == b.clock.upcoming_holds_s(30), "the same seed, the same beat")
	var c := Rotoscope.new()
	var d := Rotoscope.new()
	check(c.rng.seed != d.rng.seed, "seed 0: each its own")
	var game := RandomNumberGenerator.new()
	game.seed = 123
	c.rng = game
	c.rng_seed = 9
	check(c.rng == game and game.seed == 123 and c.clock.rng == game, "rng_seed leaves the game's rng alone")
	c.rng = null
	check(c.rng != game and c.rng.seed == 9 and c.clock.rng == c.rng, "null: its own again, from rng_seed")
	c.preview_in_editor = true
	check(not c.preview_in_editor, "no preview outside the editor")
	for node: Rotoscope in [a, b, c, d]:
		node.free()


func test_warnings() -> void:
	var holder := Node3D.new()
	var lonely := Rotoscope.new()
	holder.add_child(lonely)
	tree.root.add_child(holder)
	check(_has(lonely, "Nothing moves in steps"), "nothing to step: it says so")
	lonely.beat = null
	check(_has(lonely, "No beat"), "no beat: it says so")
	var plain := Node.new()
	holder.add_child(plain)
	lonely.held = [plain, null]
	check(_has(lonely, "is not a Node3D") and _has(lonely, "empty slot"), "a held node it cannot hold")
	check(not _has(lonely, "Nothing moves"), "held counts as something")
	lonely.root_motion_body = holder
	check(_has(lonely, "root_motion_track"), "a body with no root motion track")
	holder.free()
	var rotoscope := puppet_in_tree()
	check(rotoscope._get_configuration_warnings().is_empty(), "a puppet: no warning")
	drop(rotoscope)


func _has(rotoscope: Rotoscope, text: String) -> bool:
	for warning in rotoscope._get_configuration_warnings():
		if warning.contains(text):
			return true
	return false
