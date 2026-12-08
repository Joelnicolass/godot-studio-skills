extends "res://addons/roto_kit/tests/roto_test.gd"

## Rotoscope in 2D: an AnimationPlayer that moves a Node2D steps the same way, a held Node2D keeps its place between
## steps, and a Control it cannot hold is named in a warning.


func test_2d_animation_and_held() -> void:
	var holder := Node2D.new()
	holder.name = "Holder"
	var figure := Node2D.new()
	figure.name = "Figure"
	holder.add_child(figure)
	var player := player_with(slide_animation("Figure:position2d"))
	# A Node2D's position is a Vector2: the track goes to it.
	player.get_animation(&"slide").track_set_path(0, NodePath("Figure:position"))
	holder.add_child(player)
	var mover := Node2D.new()
	var sprite := Node2D.new()
	sprite.position = Vector2(50.0, 0.0)
	mover.add_child(sprite)
	holder.add_child(mover)
	var rotoscope := Rotoscope.new()
	rotoscope.held = [sprite]
	holder.add_child(rotoscope)
	tree.root.add_child(holder)
	player.play(&"slide")
	check(player.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL, "Manual in 2D too")
	check(sprite.top_level, "the held Node2D leaves its parent's motion")
	var still := [true]
	var caught := [true]
	var last := [sprite.global_position.x]
	var xs: Array[float] = []
	var steps := await drive(
		rotoscope,
		30,
		func(_frame: int) -> void: mover.position.x += 10.0,
		func(_frame: int, stepped: bool) -> void:
			xs.append(figure.position.x)
			if stepped:
				caught[0] = caught[0] and near(sprite.global_position.x, mover.position.x + 50.0)
			else:
				still[0] = still[0] and near(sprite.global_position.x, last[0])
			last[0] = sprite.global_position.x
	)
	check(steps.size() == 6, "on twos: 6 steps in 30 frames")
	check(still[0] and caught[0], "the sprite waits for the steps and then catches up")
	check(near(figure.position.x, (30 * DT - rotoscope.clock.since_step_s) * 100.0, 0.01), "100 px a second, in steps")
	rotoscope.enabled = false
	check(not sprite.top_level and sprite.position == Vector2(50.0, 0.0), "off: back under its parent")
	holder.free()


func test_control_is_not_held() -> void:
	var holder := Node2D.new()
	var label := Label.new()
	holder.add_child(label)
	var rotoscope := Rotoscope.new()
	rotoscope.held = [label]
	holder.add_child(rotoscope)
	tree.root.add_child(holder)
	var warned := false
	for warning in rotoscope._get_configuration_warnings():
		warned = warned or warning.contains(label.name)
	check(warned, "a Control is named in a warning")
	check(not label.top_level, "and left as it is")
	holder.free()
