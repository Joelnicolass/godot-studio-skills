extends "res://addons/roto_kit/tests/roto_test.gd"

## The minimal example runs as a person would see it: the puppet dances in steps, the ball circles it in steps, Space
## turns the Rotoscope off and on and 1 to 5 pick its beat.

const EXAMPLE := "res://addons/roto_kit/examples/minimal/minimal.tscn"


func test_minimal_runs() -> void:
	var scene := (load(EXAMPLE) as PackedScene).instantiate() as Node3D
	tree.root.add_child(scene)
	var rotoscope := scene.find_child("Rotoscope", true, false) as Rotoscope
	var player := scene.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var figure := scene.find_child("Figure", true, false) as Node3D
	var ball := scene.find_child("Ball", true, false) as Node3D
	var help := scene.find_child("Help", true, false) as Label
	check(
		rotoscope._get_configuration_warnings().is_empty(), "no warning: %s" % [rotoscope._get_configuration_warnings()]
	)
	check(
		(
			rotoscope.is_stepping()
			and player.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		),
		"it steps the puppet's player"
	)
	check(player.is_playing() and player.current_animation == "dance", "the puppet dances")
	check(ball.top_level, "the ball is held")
	check(help.text.contains("on twos"), "on twos to start: %s" % help.text)
	var poses: Array[Transform3D] = []
	var steps := await drive(rotoscope, 40, Callable(), func(_f: int, _s: bool) -> void: poses.append(figure.transform))
	var moved: Array[int] = []
	for frame in range(1, poses.size()):
		if not poses[frame].is_equal_approx(poses[frame - 1]):
			moved.append(frame)
	check(moved == steps.slice(1), "the puppet moves on the steps only: %s / %s" % [moved, steps])
	check(moved.size() >= 6, "and it does move: %d" % moved.size())
	scene._unhandled_input(_key(KEY_SPACE))
	check(
		not rotoscope.enabled and player.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE,
		"Space: off, the player its own again"
	)
	check(help.text.contains("off") and not ball.top_level, "it says so, and the ball follows its orbit")
	scene._unhandled_input(_key(KEY_SPACE))
	scene._unhandled_input(_key(KEY_3))
	check(rotoscope.enabled and rotoscope.beat == load("res://addons/roto_kit/presets/on_threes.tres"), "3: on threes")
	check(help.text.contains("on threes"), "it says so: %s" % help.text)
	scene.queue_free()
	await tree.process_frame


func _key(code: Key) -> InputEventKey:
	var key := InputEventKey.new()
	key.keycode = code
	key.pressed = true
	return key
