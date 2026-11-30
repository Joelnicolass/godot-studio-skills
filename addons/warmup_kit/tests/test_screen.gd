extends "res://addons/warmup_kit/tests/warmup_test.gd"

## WarmupScreen: it covers a scene change, loads the scene on a thread, swaps it and hands itself to that scene's
## Warmup (or closes when it has none). The bar goes to half with the files and the rest with the warmup.

const PLAIN := "user://warmup_test_plain.tscn"
const WARMED := "user://warmup_test_warmed.tscn"
const SCREEN := "res://addons/warmup_kit/screen/warmup_screen.tscn"


func test_it_covers_a_scene_change_and_closes_when_no_warmup_takes_it() -> void:
	var level := Node3D.new()
	level.name = "PlainLevel"
	ResourceSaver.save(pack(level), PLAIN)
	var screen := WarmupScreen.change_scene(tree, PLAIN)
	check(screen != null, "it gives the screen")
	# The lambdas hold the screen by id: it goes away while they still run.
	var screen_id := screen.get_instance_id()
	var values: Array[float] = []
	var seen := {"cover": false}
	await _until(
		func() -> bool:
			var open := instance_from_id(screen_id) as WarmupScreen
			if open != null and open.is_inside_tree():
				values.append(open.bar.value)
				seen["cover"] = true
			return tree.current_scene != null and tree.current_scene.name == &"PlainLevel"
	)
	check(tree.current_scene != null and tree.current_scene.name == &"PlainLevel", "the scene changed")
	check(seen["cover"], "the screen covered the change")
	check(not values.is_empty() and values.max() <= 0.5, "the files fill half the bar (%s)" % [values])
	await _until(func() -> bool: return not is_instance_id_valid(screen_id))
	check(not is_instance_id_valid(screen_id), "with no Warmup in the scene, it closes and goes")
	tree.unload_current_scene()
	await frames(1)


func test_it_hands_itself_to_the_warmup_of_the_new_scene() -> void:
	var level := Node3D.new()
	level.name = "WarmedLevel"
	var camera := Camera3D.new()
	camera.name = "Camera"
	level.add_child(camera)
	var warmup := Warmup.new()
	warmup.name = "Warmup"
	warmup.scan = false
	var materials: Array[Material] = []
	for i in 6:
		materials.append(StandardMaterial3D.new())
	warmup.materials = materials
	warmup.per_batch = 1
	level.add_child(warmup)
	ResourceSaver.save(pack(level), WARMED)
	var draw_it := func(node: Node) -> void:
		if node is Warmup:
			(node as Warmup)._draws = true
	tree.node_added.connect(draw_it)
	var screen_id := WarmupScreen.change_scene(tree, WARMED).get_instance_id()
	var warming: Array[float] = []
	await _until(
		func() -> bool:
			var open := instance_from_id(screen_id) as WarmupScreen
			if open == null:
				return true
			if open.phase in [WarmupScreen.Phase.WARMING, WarmupScreen.Phase.CLOSING]:
				warming.append(open.bar.value)
			return false
	)
	tree.node_added.disconnect(draw_it)
	check(tree.current_scene != null and tree.current_scene.name == &"WarmedLevel", "the scene changed")
	check(warming.size() >= 3, "the screen followed the Warmup (%d frames)" % warming.size())
	check(not warming.is_empty() and warming.min() >= 0.5, "from the middle of the bar (%s)" % [warming])
	check(not warming.is_empty() and is_equal_approx(warming.max(), 1.0), "to the end")
	var level_warmup := tree.current_scene.get_node_or_null("Warmup") as Warmup
	check(level_warmup != null and level_warmup.is_done(), "the Warmup finished, and then the screen went")
	tree.unload_current_scene()
	await frames(1)


func test_a_scene_that_does_not_load_leaves_the_game_where_it_was() -> void:
	var screen_id := WarmupScreen.change_scene(tree, "res://no/such/level.tscn").get_instance_id()
	await _until(func() -> bool: return not is_instance_id_valid(screen_id))
	check(not is_instance_id_valid(screen_id), "the screen closes")
	check(tree.current_scene == null, "and the scene did not change")


func test_a_screen_that_is_not_a_warmup_screen_still_changes_the_scene() -> void:
	var level := Node3D.new()
	level.name = "PlainLevel"
	ResourceSaver.save(pack(level), PLAIN)
	var other := Node.new()
	other.name = "NotAScreen"
	check(WarmupScreen.change_scene(tree, PLAIN, pack(other)) == null, "no screen comes back")
	await frames(2)
	check(tree.current_scene != null and tree.current_scene.name == &"PlainLevel", "the scene changes all the same")
	tree.unload_current_scene()
	await frames(1)


func test_your_own_load_can_drive_it() -> void:
	var screen := (load(SCREEN) as PackedScene).instantiate() as WarmupScreen
	screen.fade_s = 0.0
	tree.root.add_child(screen)
	check(WarmupScreen.current(tree) == screen, "an open screen is the current one")
	screen.show_progress(0.3, "Joining")
	check(is_equal_approx(screen.bar.value, 0.3) and screen.status.text == "Joining", "the bar and the text")
	screen.show_progress(2.0, "")
	check(is_equal_approx(screen.bar.value, 1.0) and screen.status.text == "Joining", "kept in range, text kept")
	screen.close()
	check(WarmupScreen.current(tree) == null, "a closing screen is not the current one")
	await frames(1)
	check(not is_instance_valid(screen), "with no fade it goes at once")


## Waits until `done` is true, at most `seconds` (headless frames are short, so it counts time, not frames).
func _until(done: Callable, seconds: float = 5.0) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not bool(done.call()) and Time.get_ticks_msec() < end:
		await tree.process_frame


func test_two_changes_at_once_make_one_screen() -> void:
	var level := Node3D.new()
	level.name = "PlainLevel"
	ResourceSaver.save(pack(level), PLAIN)
	var first := WarmupScreen.change_scene(tree, PLAIN)
	var second := WarmupScreen.change_scene(tree, PLAIN)
	check(first != null and second == first, "the second call gives the screen already on its way")
	await frames(1)
	check(tree.get_nodes_in_group(WarmupScreen.GROUP).size() == 1, "one screen")
	var first_id := first.get_instance_id()
	await _until(func() -> bool: return not is_instance_id_valid(first_id))
	tree.unload_current_scene()
	await frames(1)


func test_the_load_starts_after_the_screen_is_drawn_and_a_failure_says_so() -> void:
	var level := Node3D.new()
	level.name = "PlainLevel"
	ResourceSaver.save(pack(level), PLAIN)
	var screen := WarmupScreen.change_scene(tree, PLAIN)
	await frames(1)
	check(screen.is_inside_tree() and screen.phase == WarmupScreen.Phase.LOADING, "on screen, loading")
	check(
		ResourceLoader.load_threaded_get_status(PLAIN) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE,
		"the load waits until the screen has been drawn"
	)
	var screen_id := screen.get_instance_id()
	await _until(func() -> bool: return not is_instance_id_valid(screen_id))
	tree.unload_current_scene()
	await frames(1)
	var failures: Array[String] = []
	var failing := WarmupScreen.change_scene(tree, "res://no/such/level.tscn")
	failing.failed.connect(func(path: String) -> void: failures.append(path))
	var failing_id := failing.get_instance_id()
	await _until(func() -> bool: return not is_instance_id_valid(failing_id))
	check(failures == ["res://no/such/level.tscn"], "failed says which scene did not load (%s)" % [failures])
