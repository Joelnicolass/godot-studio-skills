@tool
extends EditorPlugin

## Checks WarmupKit in the real editor: the classes and their icons, the example level opened as a person would (its
## Warmup has no warnings and runs nothing in the editor), the inspector (its fields, a screen taken away and put
## back with the shortcut, scan turned off), what scan finds in the scene as the editor holds it, and the screen
## scene. It does nothing at all unless the editor was started with `--warmupkit-editor-check`:
##   godot --headless --editor --path warmupkit_lab -- --warmupkit-editor-check
## It prints one PASS or FAIL line per check, then WARMUPKIT EDITOR CHECK PASS (n) or FAIL: k of n, and exits with 0
## or 1. It never saves the example: the one save is a copy in res://editor_check/tmp, which it deletes at the end.

const ARG := "--warmupkit-editor-check"
const TMP := "res://editor_check/tmp"
const EXAMPLE := "res://addons/warmup_kit/examples/minimal/minimal.tscn"
const BURST := "res://addons/warmup_kit/examples/minimal/burst.tscn"
const SCREEN := "res://addons/warmup_kit/screen/warmup_screen.tscn"
const ICONS := {
	&"Warmup": ["Node", "res://addons/warmup_kit/icons/warmup.svg"],
	&"WarmupScreen": ["CanvasLayer", "res://addons/warmup_kit/icons/warmup_screen.svg"],
}
const TIMEOUT_SECONDS := 120.0

var _passes := 0
var _fails := 0
var _done := false
var _on_disk: Dictionary[String, String] = {}


func _enter_tree() -> void:
	if not OS.get_cmdline_user_args().has(ARG):
		return
	_run.call_deferred()


func _run() -> void:
	get_tree().create_timer(TIMEOUT_SECONDS).timeout.connect(_on_timeout)
	await _frames(30)
	for path: String in [EXAMPLE, SCREEN]:
		_on_disk[path] = FileAccess.get_file_as_string(path)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TMP))
	_check_the_classes()
	await _check_example()
	await _check_screen()
	for path: String in [EXAMPLE, SCREEN]:
		_check("%s on disk is untouched" % path.get_file(), FileAccess.get_file_as_string(path) == _on_disk[path])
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
		print("WARMUPKIT EDITOR CHECK PASS (%d)" % total)
	else:
		print("WARMUPKIT EDITOR CHECK FAIL: %d of %d" % [_fails, total])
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
	var warmup := root.get_node_or_null(^"%Warmup") as Warmup
	_check("b: the example has its Warmup", warmup != null)
	if warmup == null:
		return
	_check("b: it has no warnings", warmup._get_configuration_warnings().is_empty())
	_check("b: it runs nothing in the editor", not warmup.is_running() and warmup.get_child_count() == 0)
	var preview := WarmupPlan.new()
	warmup._build_plan(preview)
	_check(
		"b: in the editor, scan finds the burst in the level's export (List what it warms)",
		preview.items().has(load(BURST))
	)
	await _select(warmup)
	for property_name: StringName in [
		&"scenes", &"materials", &"auto_start", &"scan", &"screen", &"per_batch", &"distance_m"
	]:
		_check("c: the inspector shows %s" % property_name, _property(property_name) != null)
	var buttons := EditorInterface.get_inspector().find_children("*", "Button", true, false)
	var list_button := buttons.filter(
		func(button: Node) -> bool: return (button as Button).text == "List what it warms"
	)
	_check("c: the inspector shows the List what it warms button", list_button.size() == 1)
	await _set_in_inspector(warmup, &"screen", null)
	var warnings := warmup._get_configuration_warnings()
	_check("d: no screen is a warning", warnings.size() == 1 and warnings[0].begins_with("No screen"))
	await _editor_undo()
	_check(
		"d: undo with the shortcut: the screen is back, no warning",
		warmup.screen != null and warmup._get_configuration_warnings().is_empty()
	)
	await _set_in_inspector(warmup, &"scan", false)
	warnings = warmup._get_configuration_warnings()
	_check(
		"d: scan off with nothing listed is a warning",
		warnings.size() == 1 and warnings[0].begins_with("Nothing to warm")
	)
	await _editor_undo()
	_check("d: undo: scan on again", warmup.scan and warmup._get_configuration_warnings().is_empty())
	var copy := TMP + "/minimal_copy.tscn"
	EditorInterface.save_scene_as(copy, false)
	await _frames(10)
	var saved := FileAccess.get_file_as_string(copy)
	_check(
		"e: a copy of the level was saved, with its Warmup",
		saved.contains("warmup.gd") and saved.contains("warmup_screen.tscn")
	)
	_check(
		"e: without what it builds at run time",
		not saved.contains("WarmupStage") and not saved.contains("list_what_it_warms")
	)


func _check_screen() -> void:
	EditorInterface.open_scene_from_path(SCREEN)
	await _frames(20)
	EditorInterface.set_main_screen_editor("2D")
	await _frames(5)
	var screen := EditorInterface.get_edited_scene_root() as WarmupScreen
	_check("f: the screen scene opens as a WarmupScreen", screen != null)
	if screen == null:
		return
	_check("f: its bar, text and cover are set", screen.bar != null and screen.status != null and screen.cover != null)
	_check(
		"f: it covers the viewport",
		(
			(
				(screen.cover as Control).size
				== EditorInterface.get_edited_scene_root().get_viewport().get_visible_rect().size
			)
			or (screen.cover as Control).anchor_right == 1.0
		)
	)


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
	await _press_z(false)
	await _frames(3)


func _press_z(shift: bool) -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_Z
	key.command_or_control_autoremap = true
	key.shift_pressed = shift
	key.pressed = true
	await _send(key)
	var up := key.duplicate() as InputEventKey
	up.pressed = false
	await _send(up)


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
