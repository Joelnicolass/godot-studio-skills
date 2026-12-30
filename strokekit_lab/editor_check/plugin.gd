@tool
extends EditorPlugin

## Checks StrokeKit in the real editor, with a window (the preview reads the screen): the classes and their icons; a
## stroke of the example shown over the 3D view as the moment `preview_at` says, with nothing added to the scene; its
## line moved by a handle's undoable step; the Line buttons of the inspector and their undo; the Play button and back to
## the still one; a style tuned in the inspector; the stroke in the world; a new node with a line of its own; the 2D
## node in the 2D view; a saved copy with none of the preview. It does nothing at all unless the editor was started with
## `--strokekit-editor-check`:
##   godot --editor --path strokekit_lab -- --strokekit-editor-check
## It prints one PASS or FAIL line per check, then STROKEKIT EDITOR CHECK PASS (n) or FAIL: k of n, and exits with 0 or
## 1. It never saves an example or a style: what it saves goes to res://editor_check/tmp, deleted at the end.

const ARG := "--strokekit-editor-check"
const TMP := "res://editor_check/tmp"
const EXAMPLE := "res://addons/stroke_kit/examples/minimal/minimal.tscn"
const FLAT := "res://addons/stroke_kit/examples/minimal_2d/minimal_2d.tscn"
const CLASSES := {
	&"Stroke3D": ["Path3D", "res://addons/stroke_kit/icons/stroke_3d.svg"],
	&"Stroke2D": ["Path2D", "res://addons/stroke_kit/icons/stroke_2d.svg"],
	&"StrokeStyle": ["Resource", "res://addons/stroke_kit/icons/stroke_style.svg"],
}
const TIMEOUT_SECONDS := 60.0

var _passes := 0
var _fails := 0
var _done := false


func _enter_tree() -> void:
	if not OS.get_cmdline_user_args().has(ARG):
		return
	_run.call_deferred()


func _run() -> void:
	get_tree().create_timer(TIMEOUT_SECONDS).timeout.connect(_on_timeout)
	await _frames(30)
	var on_disk := FileAccess.get_file_as_string(EXAMPLE)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TMP))
	_check_the_classes()
	await _check_3d()
	await _check_2d()
	_check("the example on disk is untouched", FileAccess.get_file_as_string(EXAMPLE) == on_disk)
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
		print("STROKEKIT EDITOR CHECK PASS (%d)" % total)
	else:
		print("STROKEKIT EDITOR CHECK FAIL: %d of %d" % [_fails, total])
	get_tree().quit(0 if _fails == 0 else 1)


func _check_the_classes() -> void:
	for kit_class: StringName in CLASSES:
		var found := {}
		for entry in ProjectSettings.get_global_class_list():
			if entry["class"] == kit_class:
				found = entry
		var wanted: Array = CLASSES[kit_class]
		_check("%s is a %s" % [kit_class, wanted[0]], not found.is_empty() and found["base"] == StringName(wanted[0]))
		_check("%s has its icon" % kit_class, not found.is_empty() and found["icon"] == wanted[1])


func _check_3d() -> void:
	EditorInterface.open_scene_from_path(EXAMPLE)
	await _frames(20)
	EditorInterface.set_main_screen_editor("3D")
	await _frames(10)
	var root := EditorInterface.get_edited_scene_root()
	var stroke := root.get_node(^"Stroke3D") as Stroke3D
	var sheet := _sheet_of(stroke)
	_check("the stroke shows over the 3D view", sheet != null and sheet.visible)
	_check("nothing is added to the scene", stroke.get_child_count() == 0)
	_check("no warnings", stroke._get_configuration_warnings().is_empty())
	var circle := root.get_node(^"MagicCircle") as Stroke3D
	_check("the one in the world shows too", (circle.get_child(0, true) as MeshInstance3D).visible)

	await _select(stroke)
	await _set_in_inspector(stroke, &"preview_at", 0.05)
	var early: float = _param(stroke, &"head")
	await _set_in_inspector(stroke, &"preview_at", 0.5)
	_check("preview_at moves it along its beat", early < 0.5 and _param(stroke, &"head") > 0.9)
	await _set_in_inspector(stroke, &"width", 0.8)
	var wide: PackedVector4Array = _param(stroke, &"line")
	await _editor_undo()
	var thin: PackedVector4Array = _param(stroke, &"line")
	_check("the width in the inspector reaches the view, and its undo", wide[0].z > thin[0].z * 1.5)

	var before := stroke.curve
	var length: float = (stroke.get(&"_line") as StrokeLine).length()
	var moved := before.get_point_position(1)
	var history := get_undo_redo()
	history.create_action("Set Curve Point Position", UndoRedo.MERGE_DISABLE, stroke)
	history.add_do_method(before, &"set_point_position", 1, moved * 2.0)
	history.add_undo_method(before, &"set_point_position", 1, moved)
	history.commit_action()
	await _frames(3)
	_check(
		"a point of the line moved: the stroke follows", (stroke.get(&"_line") as StrokeLine).length() > length * 1.2
	)
	await _editor_undo()
	_check("and its undo", is_equal_approx((stroke.get(&"_line") as StrokeLine).length(), length))

	var button := _button("Zigzag")
	_check("the inspector has the Line buttons", button != null)
	if button != null:
		button.pressed.emit()
		await _frames(5)
		_check("Zigzag: a line of five points", stroke.curve != before and stroke.curve.point_count == 5)
		await _editor_undo()
		_check("undo: the line it had", stroke.curve == before)

	stroke._try()
	await _frames(2)
	_check("Play plays it in the editor", stroke.run.is_on() and _param(stroke, &"head") < 1.0)
	await get_tree().create_timer(1.2).timeout
	_check("then the still one is back", not stroke.run.is_on() and sheet.visible and _param(stroke, &"head") > 0.9)

	await _set_in_inspector(stroke, &"preview_in_editor", false)
	_check("preview_in_editor off hides it", not sheet.visible)
	await _editor_undo()
	_check("undo: it shows", sheet.visible)
	await _set_in_inspector(stroke, &"draws_on", Stroke3D.DrawsOn.WORLD)
	_check("in the world: a mesh, and no sheet", _sheet_of(stroke) == null and stroke.get_child_count(true) == 1)
	await _editor_undo()
	_check("undo: over the picture", _sheet_of(stroke) != null and _sheet_of(stroke).visible)

	var fresh := Stroke3D.new()
	root.add_child(fresh)
	fresh.owner = root
	await _frames(3)
	_check("a new one has an arc to start from", fresh.curve != null and fresh.curve.point_count == 2)
	fresh.free()

	var packed := PackedScene.new()
	packed.pack(root)
	ResourceSaver.save(packed, TMP.path_join("copy.tscn"))
	var saved := FileAccess.get_file_as_string(TMP.path_join("copy.tscn"))
	_check(
		"a saved scene carries none of the preview",
		not saved.contains("ShaderMaterial") and not saved.contains("StrokePreview")
	)


func _check_2d() -> void:
	EditorInterface.open_scene_from_path(FLAT)
	await _frames(20)
	EditorInterface.set_main_screen_editor("2D")
	await _frames(10)
	_check("another scene: nothing is left over the 3D view", _sheets_left() == 0)
	var stroke := EditorInterface.get_edited_scene_root().get_node(^"Slash") as Stroke2D
	var item := stroke.get_child(0, true) as MeshInstance2D
	_check("the 2D stroke shows in the 2D view", item != null and item.visible)
	_check("nothing is added to its scene", stroke.get_child_count() == 0)
	await _select(stroke)
	var before := stroke.curve
	var button := _button("Circle")
	if button != null:
		button.pressed.emit()
		await _frames(5)
	_check("Circle: a line with no ends", (stroke.get(&"_line") as StrokeLine).loops)
	await _editor_undo()
	_check("undo: the line it had", stroke.curve == before)


# --- helpers ----------------------------------------------------------------------------------


func _sheet_of(stroke: Stroke3D) -> MeshInstance2D:
	var sheets: Array = stroke.get(&"_sheets")
	return sheets[0] if not sheets.is_empty() else null


func _sheets_left() -> int:
	var count := 0
	for child in EditorInterface.get_editor_viewport_3d(0).get_children(true):
		count += int(child.name.begins_with("StrokePreview") and not child.is_queued_for_deletion())
	return count


func _param(stroke: Stroke3D, name: StringName) -> Variant:
	return (_sheet_of(stroke).material as ShaderMaterial).get_shader_parameter(name)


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


func _button(text: String) -> Button:
	for node in EditorInterface.get_inspector().find_children("*", "Button", true, false):
		if (node as Button).text == text:
			return node as Button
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
