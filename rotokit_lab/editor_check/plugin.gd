@tool
extends EditorPlugin

## Checks RotoKit in the real editor: the classes and their icons, the example opened as a person would (no warnings,
## nothing taken or held in the editor), the inspector (its fields, the strip of poses, what it steps, a beat picked
## and undone with the shortcut, another take of a random beat), «Preview in steps» (the animation the editor plays
## moves in steps, a copy saved meanwhile keeps the player's own process callback, off gives it back) and a preset's
## own strip. It does nothing at all unless the editor was started with `--rotokit-editor-check`:
##   godot --headless --editor --path rotokit_lab -- --rotokit-editor-check
## It prints one PASS or FAIL line per check, then ROTOKIT EDITOR CHECK PASS (n) or FAIL: k of n, and exits with 0 or
## 1. It never saves the example: the one save is a copy in res://editor_check/tmp, which it deletes at the end.

const ARG := "--rotokit-editor-check"
const TMP := "res://editor_check/tmp"
const EXAMPLE := "res://addons/roto_kit/examples/minimal/minimal.tscn"
const PRESETS := "res://addons/roto_kit/presets"
const ICONS := {
	&"Rotoscope": ["Node", "res://addons/roto_kit/icons/rotoscope.svg"],
	&"RotoBeat": ["Resource", "res://addons/roto_kit/icons/roto_beat.svg"],
}
const IDLE := AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
const MANUAL := AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
const TIMEOUT_SECONDS := 120.0

var _passes := 0
var _fails := 0
var _done := false
var _on_disk := ""


func _enter_tree() -> void:
	if not OS.get_cmdline_user_args().has(ARG):
		return
	_run.call_deferred()


func _run() -> void:
	get_tree().create_timer(TIMEOUT_SECONDS).timeout.connect(_on_timeout)
	await _frames(30)
	_on_disk = FileAccess.get_file_as_string(EXAMPLE)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TMP))
	_check_the_classes()
	await _check_example()
	await _check_a_preset()
	_check("g: %s on disk is untouched" % EXAMPLE.get_file(), FileAccess.get_file_as_string(EXAMPLE) == _on_disk)
	_finish()


func _on_timeout() -> void:
	if not _done:
		_check("finishes in time", false)
		_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	_remove_dir(TMP)
	var total := _passes + _fails
	if _fails == 0:
		print("ROTOKIT EDITOR CHECK PASS (%d)" % total)
	else:
		print("ROTOKIT EDITOR CHECK FAIL: %d of %d" % [_fails, total])
	get_tree().quit(0 if _fails == 0 else 1)


# --- the checks -------------------------------------------------------------------------------


func _check_the_classes() -> void:
	for kit_class: StringName in ICONS:
		var found := {}
		for entry in ProjectSettings.get_global_class_list():
			if entry["class"] == kit_class:
				found = entry
		var base: String = ICONS[kit_class][0]
		var icon: String = ICONS[kit_class][1]
		_check(
			"a: %s is a class of the project, a %s" % [kit_class, base],
			not found.is_empty() and found["base"] == StringName(base)
		)
		_check("a: %s has its icon" % kit_class, not found.is_empty() and found["icon"] == icon)


func _check_example() -> void:
	EditorInterface.open_scene_from_path(EXAMPLE)
	await _frames(20)
	EditorInterface.set_main_screen_editor("3D")
	await _frames(10)
	var root := EditorInterface.get_edited_scene_root()
	var rotoscope := root.get_node_or_null(^"Puppet/Rotoscope") as Rotoscope
	var player := root.get_node_or_null(^"Puppet/AnimationPlayer") as AnimationPlayer
	var figure := root.get_node_or_null(^"Puppet/Figure") as Node3D
	var ball := root.get_node_or_null(^"Orbit/Ball") as Node3D
	_check("b: the example has its Rotoscope, player, figure and ball", rotoscope and player and figure and ball)
	if rotoscope == null or player == null or figure == null or ball == null:
		return
	_check("b: no warnings", rotoscope._get_configuration_warnings().is_empty())
	_check("b: in the editor it takes nothing", not rotoscope.is_stepping() and not rotoscope.is_processing())
	_check("b: the player keeps its own process callback", player.callback_mode_process == IDLE)
	_check("b: the ball stays under its orbit", not ball.top_level)
	await _select(rotoscope)
	for property_name: StringName in [
		&"enabled",
		&"beat",
		&"mixers",
		&"skeletons",
		&"held",
		&"root_motion_body",
		&"root_motion_rest",
		&"root_motion_axes",
		&"rng_seed"
	]:
		_check("c: the inspector shows %s" % property_name, _property(property_name) != null)
	var strip := _strip()
	_check("c: the inspector draws the strip of poses", strip != null)
	if strip == null:
		return
	_check("c: on twos: 24 poses in 2 s (%d)" % _poses(strip), _poses(strip) == 24)
	var about := _about()
	_check(
		"c: it says 12 poses a second and what it steps: %s" % about,
		about.contains("12 poses a second") and about.contains("Steps: AnimationPlayer, 1 held")
	)
	_check("c: no Another take for a steady beat", not _named_button("AnotherTake").is_visible_in_tree())
	await _set_in_inspector(rotoscope, &"beat", load(PRESETS.path_join("on_threes.tres")))
	_check("d: on threes from the inspector: 16 poses (%d)" % _poses(_strip()), _poses(_strip()) == 16)
	await _editor_undo()
	_check("d: undo with the shortcut: on twos again", _poses(_strip()) == 24 and rotoscope.beat.fps == 24.0)
	await _set_in_inspector(rotoscope, &"beat", load(PRESETS.path_join("hand_drawn.tres")))
	var another := _named_button("AnotherTake")
	_check("d: a random beat shows Another take", another != null and another.is_visible_in_tree())
	if another != null:
		var before := (_strip().call(&"holds_s") as PackedFloat32Array).duplicate()
		another.pressed.emit()
		await _frames(3)
		var after := _strip().call(&"holds_s") as PackedFloat32Array
		_check("d: Another take draws other holds", before != after)
	await _editor_undo()
	_check("d: undo: on twos again", rotoscope.beat.fps == 24.0 and not rotoscope.beat.is_random())
	await _check_preview(rotoscope, player, figure, ball)


func _check_preview(rotoscope: Rotoscope, player: AnimationPlayer, figure: Node3D, ball: Node3D) -> void:
	var toggle := _named_button("Preview") as CheckButton
	_check("e: the inspector shows Preview in steps", toggle != null)
	if toggle == null:
		return
	toggle.button_pressed = true
	await _frames(2)
	_check("e: on: it steps the player", rotoscope.is_stepping() and player.callback_mode_process == MANUAL)
	_check("e: but holds nothing in the editor", not ball.top_level)
	# What the animation panel's play button does.
	player.play(&"dance")
	var steps_before := rotoscope.clock.steps_taken
	var changes := 0
	var frames := 0
	var last := figure.transform
	var start := Time.get_ticks_usec()
	while Time.get_ticks_usec() - start < 1500000:
		await get_tree().process_frame
		frames += 1
		if not figure.transform.is_equal_approx(last):
			changes += 1
			last = figure.transform
	var seconds := (Time.get_ticks_usec() - start) / 1000000.0
	var steps := rotoscope.clock.steps_taken - steps_before
	_check(
		(
			"e: the dance moves in steps: %d changes in %d steps and %d frames over %.2f s"
			% [changes, steps, frames, seconds]
		),
		changes >= 6 and changes <= steps and steps <= ceili(seconds * 12.0) + 2 and (frames < 30 or changes < frames)
	)
	var copy := TMP + "/minimal_copy.tscn"
	EditorInterface.save_scene_as(copy, false)
	await _frames(5)
	var saved := FileAccess.get_file_as_string(copy)
	_check("e: a copy saved meanwhile has the Rotoscope", saved.contains("rotoscope.gd"))
	_check(
		"e: and the player's own process callback, nothing of the preview",
		not saved.contains("callback_mode_process") and not saved.contains("preview_in_editor")
	)
	_check("e: after the save it previews again", rotoscope.is_stepping() and player.callback_mode_process == MANUAL)
	await _check_a_tree_added(rotoscope, player)
	player.stop()
	toggle.button_pressed = false
	await _frames(2)
	_check("e: off: the player its own again", not rotoscope.is_stepping() and player.callback_mode_process == IDLE)
	_check("e: and nothing runs", not rotoscope.is_processing())


# An AnimationTree added while the preview is on is found but left alone: the editor previews a tree through a
# player of its own, and a tree whose callback changes starts over.
func _check_a_tree_added(rotoscope: Rotoscope, player: AnimationPlayer) -> void:
	var tree := AnimationTree.new()
	tree.name = "AddedTree"
	tree.callback_mode_process = IDLE
	player.get_parent().add_child(tree)
	tree.owner = EditorInterface.get_edited_scene_root()
	await _frames(3)
	_check(
		"e: an AnimationTree added meanwhile keeps its own process callback",
		tree.callback_mode_process == IDLE and Rotoscope.stepper_of(tree) == null
	)
	_check("e: and the player is still stepped", Rotoscope.stepper_of(player) == rotoscope)
	tree.get_parent().remove_child(tree)
	tree.free()
	await _frames(3)


func _check_a_preset() -> void:
	var beat := load(PRESETS.path_join("stop_motion.tres")) as RotoBeat
	EditorInterface.edit_resource(beat)
	await _frames(10)
	var strip := _strip()
	_check("f: a preset in the inspector draws its strip", strip != null and _poses(strip) > 10)
	var another := _named_button("AnotherTake")
	_check("f: a random preset shows Another take", another != null and another.is_visible_in_tree())
	_check("f: and no preview (a beat plays nothing)", _named_button("Preview") == null)
	var shown := true
	for property_name: StringName in [&"fps", &"holds", &"hold_chance", &"max_hold", &"jitter"]:
		shown = shown and _property(property_name) != null
	_check("f: its fields: fps, holds, hold_chance, max_hold, jitter", shown)
	_check("f: and no pattern for a random beat", _property(&"pattern") == null)


# --- reading the inspector --------------------------------------------------------------------


func _strip() -> Control:
	var box := EditorInterface.get_inspector().find_child("RotoKitBeat", true, false)
	return box.get_node_or_null(^"Strip") as Control if box != null else null


func _poses(strip: Control) -> int:
	return strip.call(&"poses_shown") if strip != null else -1


func _about() -> String:
	var box := EditorInterface.get_inspector().find_child("RotoKitBeat", true, false)
	var label := box.get_node_or_null(^"About") as Label if box != null else null
	return label.text if label != null else ""


func _named_button(button_name: String) -> Button:
	var box := EditorInterface.get_inspector().find_child("RotoKitBeat", true, false)
	return box.find_child(button_name, true, false) as Button if box != null else null


# --- driving the editor -----------------------------------------------------------------------


func _select(node: Node) -> void:
	EditorInterface.get_selection().clear()
	EditorInterface.edit_node(node)
	EditorInterface.get_selection().add_node(node)
	await _frames(10)


func _property(name: StringName) -> EditorProperty:
	for node in EditorInterface.get_inspector().find_children("*", "EditorProperty", true, false):
		if (node as EditorProperty).get_edited_property() == name:
			return node as EditorProperty
	return null


# Sets a value the way the inspector's own field does: the inspector makes the undoable step.
func _set_in_inspector(node: Node, name: StringName, value: Variant) -> void:
	var property := _property(name)
	if property == null:
		_check("the inspector shows %s" % name, false)
		return
	property.emit_changed(name, value)
	await _frames(5)
	if EditorInterface.get_inspector().get_edited_object() != node:
		await _select(node)


# Undo as a person does, with the editor's shortcut: the editor keeps its own list of every history's steps, and
# calling `UndoRedo.undo()` on a history directly leaves that list behind ("Inconsistent redo history").
func _editor_undo() -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_Z
	key.command_or_control_autoremap = true
	key.pressed = true
	await _send(key)
	var up := key.duplicate() as InputEventKey
	up.pressed = false
	await _send(up)
	await _frames(3)


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await _frames(2)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _check(what: String, ok: bool) -> void:
	if ok:
		_passes += 1
	else:
		_fails += 1
	print("%s %s" % ["PASS" if ok else "FAIL", what])


func _remove_dir(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for sub in dir.get_directories():
		_remove_dir(path.path_join(sub))
	for file in dir.get_files():
		dir.remove(file)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
