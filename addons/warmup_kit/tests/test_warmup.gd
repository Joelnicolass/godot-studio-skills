extends "res://addons/warmup_kit/tests/warmup_test.gd"

## Warmup: it covers the level, draws its list batch by batch in front of the camera and under the screen, says how
## far it got, and finishes once. Without a display it finishes at once. It never runs the game's code, it keeps
## going while the game is paused, and a level freed halfway leaves nothing behind.

const SCREEN := "res://addons/warmup_kit/screen/warmup_screen.tscn"


func test_without_a_display_it_finishes_at_once() -> void:
	var level := _level()
	var warmup := _warmup(level, 3)
	var heard := _listen(warmup)
	tree.root.add_child(level)
	await frames(3)
	check(heard["ratios"] == [0.0, 1.0], "it says 0 and 1 (%s)" % [heard["ratios"]])
	check(heard["finished"] == 1 and warmup.is_done() and not warmup.is_running(), "and finishes once")
	check(warmup.get_child_count() == 0, "with no stage and no screen")
	level.free()


func test_it_draws_every_batch_under_the_screen_and_finishes_once() -> void:
	var level := _level()
	var warmup := _warmup(level, 5)
	warmup._draws = true
	warmup.per_batch = 2
	warmup.frames_per_batch = 2
	warmup.screen = load(SCREEN) as PackedScene
	warmup.materials = [CanvasItemMaterial.new()]
	var heard := _listen(warmup)
	Engine.remove_meta(RAN)
	tree.root.add_child(level)
	var camera := level.get_node("Camera") as Camera3D
	var most_ghosts := 0
	var in_front := true
	var under_screen := true
	var covered := true
	var saw_2d := {"layer": false, "world": false}
	for i in 40:
		await tree.process_frame
		if warmup.is_done():
			break
		var stage_3d := warmup.get_node_or_null("WarmupStage3D") as Node3D
		var stage_2d := warmup.get_node_or_null("WarmupStageLayer2D") as CanvasLayer
		var stage_world := warmup.get_node_or_null("WarmupStageWorld2D") as Node2D
		var count := 0
		if stage_3d != null:
			count += stage_3d.get_child_count()
			for ghost in stage_3d.get_children():
				var ahead := (ghost as Node3D).global_position - camera.global_position
				in_front = in_front and ahead.dot(-camera.global_basis.z) > camera.near
		var screen := WarmupScreen.current(tree)
		covered = covered and screen != null
		if stage_2d != null and stage_2d.get_child_count() > 0:
			count += stage_2d.get_child_count()
			saw_2d["layer"] = true
			under_screen = under_screen and screen != null and stage_2d.layer < screen.layer
		if stage_world != null and stage_world.get_child_count() > 0:
			saw_2d["world"] = true
		most_ghosts = maxi(most_ghosts, count)
	check(warmup.is_done() and heard["finished"] == 1, "it finishes, once")
	check(most_ghosts <= 3, "two at a time, a 2D one drawn twice (%d)" % most_ghosts)
	check(saw_2d["world"] and saw_2d["layer"], "a 2D copy on the level's canvas and on the layer under the screen")
	check(in_front, "the 3D copies are in front of the camera")
	check(under_screen, "the 2D copies are under the screen")
	check(covered, "the screen covers the level all along")
	var ratios: Array = heard["ratios"]
	check(ratios.front() == 0.0 and ratios.back() == 1.0, "progress goes from 0 to 1 (%s)" % [ratios])
	var rising := true
	for i in range(1, ratios.size()):
		rising = rising and ratios[i] >= ratios[i - 1]
	check(rising and ratios.size() >= 4, "and only goes up, batch by batch (%s)" % [ratios])
	check(ratios.count(1.0) == 1, "1 is said once (%s)" % [ratios])
	check(not Engine.has_meta(RAN), "no script of the game ran")
	await frames(2)
	check(warmup.get_node_or_null("WarmupStage3D") == null, "the stage goes away at the end")
	for i in 60:
		if WarmupScreen.current(tree) == null and warmup.get_child_count() == 0:
			break
		await tree.process_frame
	check(warmup.get_child_count() == 0, "and the screen fades out and goes")
	level.free()


func test_it_uses_a_screen_that_is_already_open() -> void:
	var open := (load(SCREEN) as PackedScene).instantiate() as WarmupScreen
	tree.root.add_child(open)
	var level := _level()
	var warmup := _warmup(level, 2)
	warmup._draws = true
	warmup.screen = load(SCREEN) as PackedScene
	tree.root.add_child(level)
	await frames(2)
	check(tree.get_nodes_in_group(WarmupScreen.GROUP).size() == 1, "no second screen")
	check(open.phase == WarmupScreen.Phase.WARMING, "the open one follows it")
	for i in 40:
		if warmup.is_done():
			break
		await tree.process_frame
	check(open.phase == WarmupScreen.Phase.CLOSING or not is_instance_valid(open), "and closes when it ends")
	level.free()
	await frames(30)
	if is_instance_valid(open):
		open.free()


func test_a_level_freed_halfway_leaves_nothing_behind() -> void:
	var open := (load(SCREEN) as PackedScene).instantiate() as WarmupScreen
	open.fade_s = 0.0
	tree.root.add_child(open)
	var level := _level()
	var warmup := _warmup(level, 6)
	warmup._draws = true
	warmup.per_batch = 1
	tree.root.add_child(level)
	await frames(3)
	check(warmup.is_running(), "it is halfway")
	level.free()
	await frames(2)
	check(not is_instance_valid(open), "the open screen closes when its Warmup goes")


func test_it_keeps_warming_while_the_game_is_paused() -> void:
	var level := _level()
	var warmup := _warmup(level, 3)
	warmup._draws = true
	tree.root.add_child(level)
	tree.paused = true
	for i in 40:
		if warmup.is_done():
			break
		await tree.process_frame
	tree.paused = false
	check(warmup.is_done(), "it finishes with the tree paused")
	level.free()


func test_start_by_hand_and_a_second_start() -> void:
	var level := _level()
	var warmup := _warmup(level, 2)
	warmup.auto_start = false
	var heard := _listen(warmup)
	tree.root.add_child(level)
	await frames(2)
	check(not warmup.is_running() and heard["ratios"].is_empty(), "with auto_start off it waits")
	warmup._draws = true
	warmup.start()
	warmup.start()
	check(heard["ratios"] == [0.0], "a second start while it runs does nothing (%s)" % [heard["ratios"]])
	for i in 40:
		if warmup.is_done():
			break
		await tree.process_frame
	check(heard["finished"] == 1, "one end")
	level.free()


func test_it_feeds_a_callable_that_takes_the_ratio() -> void:
	var level := _level()
	var warmup := _warmup(level, 1)
	var reported: Array[float] = []
	var loaded: Array[bool] = []
	# How a game hands it to another loader: progressed(ratio) and finished() as Callables.
	warmup.progressed.connect(func(ratio: float) -> void: reported.append(ratio))
	warmup.finished.connect(func() -> void: loaded.append(true))
	tree.root.add_child(level)
	await frames(3)
	check(reported.back() == 1.0 and loaded == [true], "the ratio and the end reach the callables")
	level.free()


func test_the_editor_warns_about_what_is_missing() -> void:
	var warmup := Warmup.new()
	warmup.scan = false
	var warnings := warmup._get_configuration_warnings()
	check(warnings.size() == 2, "nothing to warm and no screen (%s)" % [warnings])
	warmup.scan = true
	warmup.screen = load(SCREEN) as PackedScene
	check(warmup._get_configuration_warnings().is_empty(), "none when it has both")
	var sky := ShaderMaterial.new()
	sky.shader = Shader.new()
	sky.shader.code = "shader_type sky;\n"
	warmup.materials = [sky]
	check(warmup._get_configuration_warnings().size() == 1, "a sky material is not drawn on its own")
	warmup.free()


## A level with a camera, and a Warmup (not yet in the tree) that lists `count` scenes and scans nothing.
func _level() -> Node3D:
	var level := Node3D.new()
	level.name = "WarmupTestLevel"
	var camera := Camera3D.new()
	camera.name = "Camera"
	camera.position = Vector3(0.0, 1.0, 4.0)
	level.add_child(camera)
	return level


func _warmup(level: Node, count: int) -> Warmup:
	var warmup := Warmup.new()
	warmup.name = "Warmup"
	warmup.scan = false
	for i in count:
		var root := Node3D.new()
		root.name = "Effect%d" % i
		root.set_script(make_script("Node3D"))
		var mesh := MeshInstance3D.new()
		mesh.name = "Mesh"
		mesh.mesh = BoxMesh.new()
		root.add_child(mesh)
		warmup.scenes.append(pack(root))
	level.add_child(warmup)
	return warmup


func _listen(warmup: Warmup) -> Dictionary:
	var heard := {"ratios": [], "finished": 0}
	warmup.progressed.connect(func(ratio: float) -> void: (heard["ratios"] as Array).append(ratio))
	warmup.finished.connect(func() -> void: heard["finished"] = int(heard["finished"]) + 1)
	return heard


func test_with_no_camera_it_brings_its_own_while_it_warms() -> void:
	var level := Node3D.new()
	level.name = "NoCameraLevel"
	var warmup := _warmup(level, 3)
	warmup._draws = true
	tree.root.add_child(level)
	var saw_camera := false
	for i in 40:
		await tree.process_frame
		var own := warmup.get_node_or_null("WarmupCamera") as Camera3D
		saw_camera = saw_camera or (own != null and level.get_viewport().get_camera_3d() == own)
		if warmup.is_done():
			break
	check(saw_camera, "a camera of its own, current, while it warms")
	await frames(2)
	check(warmup.get_node_or_null("WarmupCamera") == null, "and gone at the end")
	level.free()


func test_a_narrow_or_orthogonal_camera_sees_every_copy() -> void:
	for orthogonal: bool in [false, true]:
		var level := _level()
		var camera := level.get_node("Camera") as Camera3D
		if orthogonal:
			camera.projection = Camera3D.PROJECTION_ORTHOGONAL
			camera.size = 2.0
		else:
			camera.fov = 20.0
		var warmup := _warmup(level, 16)
		warmup._draws = true
		warmup.per_batch = 16
		tree.root.add_child(level)
		var seen := 0
		var all_in := true
		for i in 40:
			await tree.process_frame
			var stage := warmup.get_node_or_null("WarmupStage3D")
			if stage != null:
				for ghost in stage.get_children():
					seen += 1
					all_in = all_in and camera.is_position_in_frustum((ghost as Node3D).global_position)
			if warmup.is_done():
				break
		var kind := "orthogonal" if orthogonal else "20° fov"
		check(seen >= 16 and all_in, "with a %s camera, all 16 copies are in view (%d seen)" % [kind, seen])
		level.free()


func test_environments_are_shown_and_the_camera_gets_its_own_back() -> void:
	var level := _level()
	var camera := level.get_node("Camera") as Camera3D
	var own := Environment.new()
	camera.environment = own
	var day := Environment.new()
	var night := Environment.new()
	var warmup := _warmup(level, 1)
	warmup._draws = true
	warmup.environments = [day, night]
	tree.root.add_child(level)
	var shown: Array[Environment] = []
	for i in 40:
		await tree.process_frame
		if not shown.has(camera.environment):
			shown.append(camera.environment)
		if warmup.is_done():
			break
	check(shown.has(day) and shown.has(night), "each environment was on the camera")
	check(camera.environment == own, "and the camera has its own back")
	level.free()


func test_start_again_warms_everything_again() -> void:
	var level := _level()
	var warmup := _warmup(level, 2)
	warmup._draws = true
	warmup.screen = load(SCREEN) as PackedScene
	var heard := _listen(warmup)
	tree.root.add_child(level)
	for i in 40:
		await tree.process_frame
		if warmup.is_done():
			break
	await frames(30)
	(heard["ratios"] as Array).clear()
	warmup.start()
	var covered_again := WarmupScreen.current(tree) != null
	for i in 40:
		await tree.process_frame
		if warmup.is_done():
			break
	check(covered_again, "the screen covers it again")
	check(
		heard["ratios"].front() == 0.0 and heard["ratios"].back() == 1.0, "from 0 to 1 again (%s)" % [heard["ratios"]]
	)
	check(heard["finished"] == 2, "and finishes again")
	level.free()


func test_it_goes_over_the_list_again_while_a_pass_was_slow() -> void:
	for passes: int in [3, 1]:
		var level := _level()
		var warmup := _warmup(level, 3)
		warmup._draws = true
		warmup._slow_frame_ms = -1.0  # every frame counts as slow: a shader compiled, or a frame was dropped
		warmup.max_passes = passes
		var heard := _listen(warmup)
		tree.root.add_child(level)
		for i in 80:
			await tree.process_frame
			if warmup.is_done():
				break
		check(warmup.is_done() and warmup._pass == passes, "slow every time: %d passes, then done" % passes)
		var ratios: Array = heard["ratios"]
		var rising := true
		for i in range(1, ratios.size()):
			rising = rising and ratios[i] >= ratios[i - 1]
		check(rising and ratios.back() == 1.0 and ratios.count(1.0) == 1, "progress still only goes up (%s)" % [ratios])
		level.free()
