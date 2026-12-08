extends "res://addons/roto_kit/tests/roto_test.gd"

## Root motion under a Rotoscope: on its steps the body turns as the clip's root turned and moves as it moved, so it
## walks the clip's own path, whatever the root's rest rotation and its parent's turn and scale; as Godot's docs with
## no rest and the body's axes; or the game's own way through `root_motion_mover`.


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


func test_root_motion_turns_then_moves() -> void:
	var body := Node3D.new()
	body.rotation.y = PI / 2.0
	var figure := Node3D.new()
	figure.name = "Figure"
	body.add_child(figure)
	# The root walks 1 m a second along x and turns 45° a second, for 2 s.
	var animation := Animation.new()
	animation.length = 2.0
	var moves := animation.add_track(Animation.TYPE_POSITION_3D)
	animation.track_set_path(moves, NodePath("Figure"))
	animation.position_track_insert_key(moves, 0.0, Vector3.ZERO)
	animation.position_track_insert_key(moves, 2.0, Vector3(2.0, 0.0, 0.0))
	var turns := animation.add_track(Animation.TYPE_ROTATION_3D)
	animation.track_set_path(turns, NodePath("Figure"))
	animation.rotation_track_insert_key(turns, 0.0, Quaternion.IDENTITY)
	animation.rotation_track_insert_key(turns, 2.0, Quaternion(Vector3.UP, PI / 2.0))
	var player := player_with(animation)
	player.root_motion_track = NodePath("Figure")
	body.add_child(player)
	var rotoscope := Rotoscope.new()
	rotoscope.root_motion_body = body
	body.add_child(rotoscope)
	tree.root.add_child(body)
	player.play(&"slide")
	await drive(rotoscope, 60)
	var played := 60 * DT - rotoscope.clock.since_step_s
	# The body walks the root's path turned as the body was: along x turned a quarter round y is along -z.
	check(
		body.position.distance_to(Vector3(0.0, 0.0, -played)) < 1e-3,
		"it walks the root's path in its own axes: %s after %f s" % [body.position, played]
	)
	check(near(body.rotation.y, PI / 2.0 + PI / 4.0 * played, 1e-3), "and turns with it: %f" % body.rotation.y)
	body.free()


# A rig as most 3D apps export one: Body > Model (turned half round y, half size) > Skeleton3D, whose
# "Root" bone lies turned a quarter round x at rest. The clip keys the bone's rest rotation and moves
# it along +z in the skeleton at 1 m a second (a crawl), or along +x while it turns it 45° a second
# round the skeleton's y. Returns the body, in the tree, the clip playing.
func _rig_with_root_motion(turning: bool, setup: Callable) -> Node3D:
	var body := Node3D.new()
	body.rotation.y = PI / 2.0
	var model := Node3D.new()
	model.name = "Model"
	model.rotation.y = PI
	model.scale = Vector3.ONE * 0.5
	body.add_child(model)
	var skeleton := Skeleton3D.new()
	skeleton.name = "Skeleton3D"
	skeleton.add_bone("Root")
	var rest := Quaternion(Vector3.RIGHT, -PI / 2.0)
	skeleton.set_bone_rest(0, Transform3D(Basis(rest), Vector3.ZERO))
	skeleton.reset_bone_poses()
	model.add_child(skeleton)
	var animation := Animation.new()
	animation.length = 2.0
	var moves := animation.add_track(Animation.TYPE_POSITION_3D)
	animation.track_set_path(moves, NodePath("Model/Skeleton3D:Root"))
	animation.position_track_insert_key(moves, 0.0, Vector3.ZERO)
	animation.position_track_insert_key(moves, 2.0, Vector3(2.0, 0.0, 0.0) if turning else Vector3(0.0, 0.0, 2.0))
	var turns := animation.add_track(Animation.TYPE_ROTATION_3D)
	animation.track_set_path(turns, NodePath("Model/Skeleton3D:Root"))
	animation.rotation_track_insert_key(turns, 0.0, rest)
	animation.rotation_track_insert_key(
		turns, 2.0, (Quaternion(Vector3.UP, PI / 2.0) if turning else Quaternion()) * rest
	)
	var player := player_with(animation)
	player.root_motion_track = NodePath("Model/Skeleton3D:Root")
	body.add_child(player)
	var rotoscope := Rotoscope.new()
	rotoscope.name = "Rotoscope"
	rotoscope.root_motion_body = body
	setup.call(rotoscope)
	body.add_child(rotoscope)
	tree.root.add_child(body)
	player.play(&"slide")
	return body


func test_root_motion_of_a_root_turned_at_rest() -> void:
	var body := _rig_with_root_motion(false, func(_r: Rotoscope) -> void: pass)
	var skeleton_axes := (body.get_node(^"Model/Skeleton3D") as Node3D).global_basis
	var rotoscope := body.get_node(^"Rotoscope") as Rotoscope
	await drive(rotoscope, 60)
	var played := 60 * DT - rotoscope.clock.since_step_s
	var expected := skeleton_axes * Vector3(0.0, 0.0, played)
	check(
		body.position.distance_to(expected) < 1e-3,
		"it crawls along the skeleton's +z, half size: %s, not %s" % [body.position, expected]
	)
	check(near(body.position.y, 0.0, 1e-4), "and never rises")
	check(body.quaternion.is_equal_approx(Quaternion(Vector3.UP, PI / 2.0)), "nor turns: %s" % body.rotation)
	body.free()


func test_root_motion_of_a_root_turned_at_rest_that_turns() -> void:
	var body := _rig_with_root_motion(true, func(_r: Rotoscope) -> void: pass)
	var skeleton_axes := (body.get_node(^"Model/Skeleton3D") as Node3D).global_basis
	var rotoscope := body.get_node(^"Rotoscope") as Rotoscope
	await drive(rotoscope, 60)
	var played := 60 * DT - rotoscope.clock.since_step_s
	var expected := skeleton_axes * Vector3(played, 0.0, 0.0)
	check(
		body.position.distance_to(expected) < 1e-3,
		"it walks the clip's path, as the skeleton lay: %s, not %s" % [body.position, expected]
	)
	check(near(body.rotation.y, PI / 2.0 + PI / 4.0 * played, 1e-3), "it turns round y: %s" % body.rotation)
	check(near(body.rotation.x, 0.0, 1e-4) and near(body.rotation.z, 0.0, 1e-4), "and only round y")
	body.free()


func test_root_motion_local_of_a_root_turned_at_rest() -> void:
	# root_motion_local: Godot gives the motion in the root's own axes; it comes out the same.
	var body := _rig_with_root_motion(false, func(_r: Rotoscope) -> void: pass)
	(body.get_node(^"AnimationPlayer") as AnimationPlayer).root_motion_local = true
	var skeleton_axes := (body.get_node(^"Model/Skeleton3D") as Node3D).global_basis
	var rotoscope := body.get_node(^"Rotoscope") as Rotoscope
	await drive(rotoscope, 60)
	var played := 60 * DT - rotoscope.clock.since_step_s
	var expected := skeleton_axes * Vector3(0.0, 0.0, played)
	check(body.position.distance_to(expected) < 1e-3, "local: the same crawl, %s, %s" % [body.position, expected])
	body.free()


func test_root_motion_as_godot_docs() -> void:
	# No rest and the body's axes: the docs' formula. Here it takes the bone's rest turn for a turn of
	# the motion: the crawl along +z comes out along the body's -y.
	var docs := func(rotoscope: Rotoscope) -> void:
		rotoscope.root_motion_rest = Rotoscope.RootRest.NONE
		rotoscope.root_motion_axes = Rotoscope.RootAxes.BODY
	var body := _rig_with_root_motion(false, docs)
	var rotoscope := body.get_node(^"Rotoscope") as Rotoscope
	await drive(rotoscope, 60)
	var played := 60 * DT - rotoscope.clock.since_step_s
	check(near(body.position.y, -played, 1e-3), "as the docs: %s" % body.position)
	body.free()


func test_root_motion_mover() -> void:
	var calls: Array[Array] = []
	# The game's own way: here it turns and moves the body as the kit would, so the path comes out the same, and once.
	var mover := func(moved_body: Node3D, turn: Quaternion, motion: Vector3) -> void:
		calls.append([moved_body, turn, motion])
		moved_body.quaternion = moved_body.quaternion * turn
		moved_body.global_position += motion
	var body := _rig_with_root_motion(true, func(r: Rotoscope) -> void: r.root_motion_mover = mover)
	var skeleton_axes := (body.get_node(^"Model/Skeleton3D") as Node3D).global_basis
	var rotoscope := body.get_node(^"Rotoscope") as Rotoscope
	var steps := await drive(rotoscope, 60)
	check(calls.size() == steps.size(), "called once a step: %d, %d" % [calls.size(), steps.size()])
	var with_the_body := true
	for call: Array in calls:
		with_the_body = with_the_body and call[0] == body
	check(with_the_body, "with the body")
	var played := 60 * DT - rotoscope.clock.since_step_s
	var expected := skeleton_axes * Vector3(played, 0.0, 0.0)
	check(body.position.distance_to(expected) < 1e-3, "moved by the mover alone: %s, %s" % [body.position, expected])
	check(near(body.rotation.y, PI / 2.0 + PI / 4.0 * played, 1e-3), "turned by it alone: %s" % body.rotation)
	body.free()


# The clip played on a rig, its root moved by root motion, against the clip played as keyed (the root walking under a
# body that stays): how far off the root ends (m) and how far turned (degrees), the worst over uneven steps. `rig`
# changes the base one: Body (yaw 90°) > Model (yaw 180°, half size) > Skeleton3D whose "Root" bone lies turned as
# a Blender export, the clip walking it along its own heading while it turns 45° a second round the skeleton's y.
func _walk_off(rig: Dictionary, local: bool) -> Vector2:
	var q := func(axis: Vector3, deg: float) -> Quaternion: return Quaternion(axis.normalized(), deg_to_rad(deg))
	var cfg := {
		"world": Basis.IDENTITY,
		"body": q.call(Vector3.UP, 90.0),
		"body_scale": 1.0,
		"model": Basis(q.call(Vector3.UP, 180.0)) * 0.5,
		"kind": "bone",
		"rest": q.call(Vector3.UP, 180.0) * q.call(Vector3.RIGHT, -90.0),
		"turn_axis": Vector3.UP,
		"turn_deg_s": 45.0,
		"velocity": Vector3(0.3, 0.0, 1.0),
		"first_key": Quaternion.IDENTITY,
	}
	cfg.merge(rig, true)
	var world := Node3D.new()
	world.basis = cfg["world"]
	tree.root.add_child(world)
	var body := Node3D.new()
	body.name = "Body"
	body.quaternion = cfg["body"]
	body.scale = Vector3.ONE * float(cfg["body_scale"])
	world.add_child(body)
	var model := Node3D.new()
	model.name = "Model"
	model.basis = cfg["model"]
	body.add_child(model)
	var rest: Quaternion = cfg["rest"]
	var kind: String = cfg["kind"]
	var shown: Node3D
	var skeleton: Skeleton3D = null
	var bone := -1
	var path := "Model/Figure"
	if kind == "node":
		shown = Node3D.new()
		shown.name = "Figure"
		shown.quaternion = rest
		model.add_child(shown)
	else:
		skeleton = Skeleton3D.new()
		skeleton.name = "Skeleton3D"
		model.add_child(skeleton)
		if kind == "skeleton":
			# The track names the Skeleton3D node itself, turned and scaled as an FBX armature.
			skeleton.quaternion = rest
			skeleton.scale = Vector3.ONE * float(cfg.get("own_scale", 1.0))
			skeleton.add_bone("Hips")
			shown = skeleton
			path = "Model/Skeleton3D"
		else:
			if cfg.has("parent_bone"):
				skeleton.add_bone("Base")
				skeleton.set_bone_rest(0, Transform3D(cfg["parent_bone"] as Basis, Vector3.ZERO))
			bone = skeleton.add_bone("Root")
			if cfg.has("parent_bone"):
				skeleton.set_bone_parent(bone, 0)
			skeleton.set_bone_rest(bone, Transform3D(Basis(rest), Vector3.ZERO))
			skeleton.reset_bone_poses()
			if cfg.has("posed"):
				# Code posed the root off its rest: root motion leaves it there, and the clip walks from it.
				skeleton.set_bone_pose_rotation(bone, (cfg["posed"] as Quaternion) * rest)
			path = "Model/Skeleton3D:Root"
	var animation := Animation.new()
	animation.length = 2.0
	var moves := animation.add_track(Animation.TYPE_POSITION_3D)
	animation.track_set_path(moves, NodePath(path))
	var turns := animation.add_track(Animation.TYPE_ROTATION_3D)
	animation.track_set_path(turns, NodePath(path))
	var axis: Vector3 = (cfg["turn_axis"] as Vector3).normalized()
	var at := Vector3.ZERO
	var keys := 240
	for i in keys + 1:
		var t := 2.0 * i / keys
		var heading := Quaternion(axis, deg_to_rad(float(cfg["turn_deg_s"])) * t) * (cfg["first_key"] as Quaternion)
		if i > 0:
			at += (heading * (cfg["velocity"] as Vector3)) * (2.0 / keys)
		animation.position_track_insert_key(moves, t, at)
		animation.rotation_track_insert_key(turns, t, heading * rest)
	var player := player_with(animation)
	player.root_node = NodePath("..")
	player.root_motion_track = NodePath(path)
	player.root_motion_local = local
	body.add_child(player)
	var rotoscope := Rotoscope.new()
	rotoscope.root_motion_body = body
	# The keys set the root's rotation and position; a node keeps its own scale.
	var own_scale := float(cfg.get("own_scale", 1.0))
	var keyed := func(t: float) -> Transform3D:
		var turned := Basis(animation.rotation_track_interpolate(turns, t)) * own_scale
		return Transform3D(turned, animation.position_track_interpolate(moves, t))
	var shown_at := func() -> Transform3D:
		return skeleton.global_transform * skeleton.get_bone_global_pose(bone) if bone >= 0 else shown.global_transform
	# Where the clip, played as keyed, puts the root at t: its own path from where the root is shown at the start.
	var start: Transform3D = shown_at.call() * (keyed.call(0.0) as Transform3D).affine_inverse()
	player.play(&"slide")
	var t := 0.0
	var off := Vector2.ZERO
	for step: float in [1.0 / 12, 2.0 / 12, 1.0 / 12, 3.0 / 12, 1.0 / 60, 2.0 / 12, 4.0 / 12, 1.0 / 12, 2.0 / 12]:
		t += step
		player.advance(step)
		rotoscope._move_root([player] as Array[AnimationMixer])
		var want: Transform3D = start * (keyed.call(t) as Transform3D)
		var got: Transform3D = shown_at.call()
		off.x = maxf(off.x, want.origin.distance_to(got.origin))
		var turned_off := want.basis.get_rotation_quaternion().angle_to(got.basis.get_rotation_quaternion())
		off.y = maxf(off.y, rad_to_deg(turned_off))
	rotoscope.free()
	world.free()
	return off


# Each rig, with and without root_motion_local: the root walks the clip's own path, within 1 mm and 0.1°.
func _check_walks(rigs: Dictionary) -> void:
	for rig_name: String in rigs:
		for local: bool in [false, true]:
			var off := _walk_off(rigs[rig_name] as Dictionary, local)
			check(off.x < 1e-3 and off.y < 0.1, "%s (local %s): %.5f m, %.3f° off" % [rig_name, local, off.x, off.y])


func test_root_motion_walks_the_clip_on_any_rig() -> void:
	var q := func(axis: Vector3, deg: float) -> Quaternion: return Quaternion(axis.normalized(), deg_to_rad(deg))
	var tilt: Quaternion = q.call(Vector3(1.0, 0.3, 0.2), 50.0)
	_check_walks(
		{
			"a Blender rig, turned and half size": {},
			"a tilted body and model, any rest, any turn":
			{
				"body": tilt,
				"model": Basis(q.call(Vector3(0.2, 1.0, 0.5), 70.0)) * 0.5,
				"rest": q.call(Vector3(1.0, 1.0, 0.0), 110.0),
				"turn_axis": Vector3(0.3, 1.0, 0.1),
				"velocity": Vector3(0.3, 0.2, 1.0),
			},
			"a skeleton lying -90° round x (FBX)":
			{"model": Basis(q.call(Vector3.RIGHT, -90.0)), "rest": Quaternion.IDENTITY, "turn_axis": Vector3.BACK},
			"the first key turned 90° from the rest": {"first_key": q.call(Vector3.UP, 90.0)},
			"a body twice its size": {"body_scale": 2.0},
			"a body under a turned parent, three times its size": {"world": Basis(tilt) * 3.0},
		}
	)


func test_root_motion_of_any_root() -> void:
	var q := func(axis: Vector3, deg: float) -> Quaternion: return Quaternion(axis.normalized(), deg_to_rad(deg))
	var tilt: Quaternion = q.call(Vector3(1.0, 0.3, 0.2), 50.0)
	var leaning := Basis(q.call(Vector3(1.0, 0.5, 0.2), 52.0))
	_check_walks(
		{
			"a root bone under a posed bone": {"parent_bone": leaning, "turn_axis": Vector3(0.3, 1.0, 0.1)},
			"a root bone under a posed bone twice its size": {"parent_bone": leaning * 2.0},
			"a root bone posed 90° off its rest": {"posed": q.call(Vector3.UP, 90.0)},
			"a Node3D root turned half round": {"kind": "node", "rest": q.call(Vector3.UP, 180.0)},
			"a tilted Node3D root in a tilted model": {"kind": "node", "rest": tilt, "model": Basis(tilt) * 0.5},
			"the Skeleton3D node itself": {"kind": "skeleton", "rest": q.call(Vector3.RIGHT, -90.0)},
			"the Skeleton3D node at 1/100 scale":
			{"kind": "skeleton", "rest": q.call(Vector3.RIGHT, -90.0), "own_scale": 0.01},
		}
	)


func test_root_motion_of_a_mirrored_model() -> void:
	var flipped := Basis(Quaternion(Vector3.UP, PI)).scaled_local(Vector3(-1.0, 1.0, 1.0))
	_check_walks(
		{
			"a model mirrored on x, turning": {"model": flipped},
			"a model mirrored on x, straight": {"model": flipped, "turn_deg_s": 0.0},
		}
	)


func test_root_motion_warnings() -> void:
	var body := _rig_with_root_motion(false, func(_r: Rotoscope) -> void: pass)
	var rotoscope := body.get_node(^"Rotoscope") as Rotoscope
	var says := func(what: String) -> bool: return "\n".join(rotoscope._get_configuration_warnings()).contains(what)
	check(rotoscope._get_configuration_warnings().is_empty(), "the rig: no warning")
	# A body beside the model, not above it: its turn would not carry the root's axes.
	var beside := Node3D.new()
	body.add_child(beside)
	rotoscope.root_motion_body = beside
	check(says.call("not above the root"), "a body not above the root: it says so")
	rotoscope.root_motion_axes = Rotoscope.RootAxes.BODY
	check(not says.call("not above the root"), "unless the motion is read in the body's axes")
	rotoscope.root_motion_body = body
	var player := body.get_node(^"AnimationPlayer") as AnimationPlayer
	player.root_motion_track = NodePath("Model/Nobody:Root")
	check(says.call("is not found"), "a track whose node is not found: it says so")
	body.free()


func test_root_motion_mover_freed() -> void:
	var owner_of_mover := Node.new()
	var body := _rig_with_root_motion(true, func(r: Rotoscope) -> void: r.root_motion_mover = owner_of_mover.queue_free)
	var rotoscope := body.get_node(^"Rotoscope") as Rotoscope
	owner_of_mover.free()
	var before := body.transform
	await drive(rotoscope, 30)
	check(body.transform.is_equal_approx(before), "its object freed: the body is not moved, through walls or not")
	check(rotoscope._warned_mover, "and it warns")
	body.free()
