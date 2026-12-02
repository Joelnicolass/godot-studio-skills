extends "res://addons/warmup_kit/tests/warmup_test.gd"

## The example, played as a person would: the menu's Play covers the change to the level, the level's Warmup finds
## the burst through its export and draws it, the screen goes, and Space fires a burst that goes away on its own.

const MENU := "res://addons/warmup_kit/examples/minimal/menu.tscn"
const BURST := "res://addons/warmup_kit/examples/minimal/burst.tscn"


func test_play_from_the_menu_warm_the_burst_and_fire_it() -> void:
	var draw_it := func(node: Node) -> void:
		if node is Warmup:
			(node as Warmup)._draws = true
	tree.node_added.connect(draw_it)
	tree.change_scene_to_file(MENU)
	await _until(func() -> bool: return tree.current_scene != null and tree.current_scene.name == &"Menu")
	var play := tree.current_scene.get_node_or_null("%Play") as Button
	check(play != null, "the menu has its Play button")
	if play == null:
		tree.node_added.disconnect(draw_it)
		return
	play.pressed.emit()
	await _until(func() -> bool: return tree.current_scene != null and tree.current_scene.name == &"Minimal")
	var level := tree.current_scene
	check(level != null and level.name == &"Minimal", "Play loads the level")
	var warmup := level.get_node_or_null("%Warmup") as Warmup if level != null else null
	await _until(func() -> bool: return warmup != null and warmup.is_done() and WarmupScreen.current(tree) == null)
	tree.node_added.disconnect(draw_it)
	check(warmup != null and warmup.is_done(), "the level warmed")
	var burst := load(BURST) as PackedScene
	check(warmup != null and warmup.plan.items().has(burst), "the burst came from the level's export (scan)")
	check(
		warmup != null and warmup.plan.size() == 1, "and only the burst: not its own screen (%d)" % warmup.plan.size()
	)
	check(WarmupScreen.current(tree) == null, "and the screen went")
	var hint := level.get_node_or_null("%Hint") as Label
	check(hint != null and hint.text == "Space: burst", "the level says it can fire")
	var press := InputEventAction.new()
	press.action = &"ui_accept"
	press.pressed = true
	Input.parse_input_event(press)
	await frames(2)
	var fired := level.get_children().filter(func(child: Node) -> bool: return child.name.begins_with("Burst"))
	check(fired.size() == 1, "Space fires one burst (%d)" % fired.size())
	await _until(func() -> bool: return fired.all(func(child: Variant) -> bool: return not is_instance_valid(child)))
	check(fired.all(func(child: Variant) -> bool: return not is_instance_valid(child)), "and it goes away on its own")
	var release := InputEventAction.new()
	release.action = &"ui_accept"
	release.pressed = false
	Input.parse_input_event(release)
	tree.unload_current_scene()
	await frames(1)


func _until(done: Callable, seconds: float = 5.0) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not bool(done.call()) and Time.get_ticks_msec() < end:
		await tree.process_frame
