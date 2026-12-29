@tool
extends EditorPlugin

## Checks MistKit in the real editor, with a window (the mist in the 3D view needs a display): the
## classes and their icons, the example opened as a person would (no warnings, the mist drawn and
## moving, the scene file untouched), the inspector (the fields and the Read ground and Try buttons),
## the MistKit bar shown with a field selected, the mask brush (a new mask next to the scene, a stroke
## that erases, undo and redo with the shortcut, fill and clear, the mask written when the scene is
## saved), and a new field and stirrer added by hand. It does nothing at all unless the editor was
## started with `--mistkit-editor-check`:
##   godot --editor --path mistkit_lab -- --mistkit-editor-check
## It prints one PASS or FAIL line per check, then MISTKIT EDITOR CHECK PASS (n) or FAIL: k of n, and
## exits with 0 or 1. It never saves the example: the saves go to res://editor_check/tmp, deleted at
## the end.

const ARG := "--mistkit-editor-check"
const TMP := "res://editor_check/tmp"
const EXAMPLE := "res://addons/mist_kit/examples/minimal/minimal.tscn"
const ICONS := "res://addons/mist_kit/icons/"
const TOOL_SCRIPT := "res://addons/mist_kit/editor/mist_paint_tool.gd"
const CLASSES := {
	&"MistField3D": ["Node3D", "mist_field_3d.svg"],
	&"MistBanks3D": ["Node3D", "mist_banks_3d.svg"],
	&"MistStirrer3D": ["Node3D", "mist_stirrer_3d.svg"],
	&"MistPush": ["Resource", "mist_push.svg"],
	&"MistMap": ["Resource", "mist_map.svg"],
	&"MistPatch": ["RefCounted", ""],
}
const TIMEOUT_SECONDS := 150.0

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
	_check("h: the example on disk is untouched", FileAccess.get_file_as_string(EXAMPLE) == _on_disk)
	_finish()


func _on_timeout() -> void:
	if not _done:
		_check("the check finished in %d s" % TIMEOUT_SECONDS, false)
		_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	_remove_dir(TMP)
	var total := _passes + _fails
	if _fails == 0:
		print("MISTKIT EDITOR CHECK PASS (%d)" % total)
	else:
		print("MISTKIT EDITOR CHECK FAIL: %d of %d" % [_fails, total])
	get_tree().quit(0 if _fails == 0 else 1)


# --- the checks ----------------------------------------------------------------------------------


func _check_the_classes() -> void:
	for kit_class: StringName in CLASSES:
		var found := {}
		for entry in ProjectSettings.get_global_class_list():
			if entry["class"] == kit_class:
				found = entry
		var base: String = CLASSES[kit_class][0]
		var icon: String = CLASSES[kit_class][1]
		_check("a: %s is a class of the project, a %s" % [kit_class, base], not found.is_empty() and found["base"] == StringName(base))
		if not icon.is_empty():
			_check("a: %s has its icon" % kit_class, not found.is_empty() and found["icon"] == ICONS + icon)


func _check_example() -> void:
	EditorInterface.open_scene_from_path(EXAMPLE)
	await _frames(20)
	EditorInterface.set_main_screen_editor("3D")
	await _frames(20)
	var root := EditorInterface.get_edited_scene_root()
	var field := root.get_node_or_null(^"MistField3D") as MistField3D
	var stirrer := root.get_node_or_null(^"Walker/MistStirrer3D") as MistStirrer3D
	_check("b: the example has its field and the walker's stirrer", field != null and stirrer != null)
	if field == null or stirrer == null:
		return
	_check("b: the field has no warnings: %s" % [field._get_configuration_warnings()], field._get_configuration_warnings().is_empty())
	_check("b: it draws its mist in the 3D view", field.is_drawing() and field.sim_texture() != null)
	_check("b: it lies on the ground it read", field.patch.ground_range().y < 0.05 and field._ground_found > 0)
	var internal := field.get_child_count(true) - field.get_child_count()
	_check("b: its viewports and its mesh are internal children, never saved (%d)" % internal, internal >= 4 and field.get_child_count() == 0)

	await _select(field)
	for property_name: StringName in [
		&"size", &"height", &"density", &"color", &"wind", &"follow", &"coverage", &"shape_texture",
		&"bank_size", &"evolve", &"breakup", &"mask", &"mask_outside", &"refill_seconds", &"calm_seconds",
		&"lift_height", &"settle_seconds", &"edge_fade", &"glow", &"direct_light", &"receive_shadows", &"ground_from", &"ground_mask",
		&"resolution", &"sim_hz", &"steps", &"preview_in_editor", &"try_push", &"try_velocity",
	]:
		_check("c: the field's inspector shows %s" % property_name, _property(property_name) != null)
	for text: String in ["Read ground", "Try"]:
		_check("c: the field's inspector shows the %s button" % text, _button(text) != null)
	var try_button := _button("Try")
	if try_button != null:
		try_button.pressed.emit()
		_check("c: Try plays its effect in the editor", field.patch.playing() > 0)
	await _set_in_inspector(field, &"density", 3.0)
	_check("c: a value set in the inspector reaches the mist", is_equal_approx(field._draw.get_shader_parameter(&"density"), 3.0))
	await _editor_undo()
	_check("c: and undo with the shortcut puts it back", is_equal_approx(field.density, 1.8))
	await _set_in_inspector(field, &"receive_shadows", false)
	_check("c: receive_shadows off: the mist's shader looks up no shadow", field._draw.shader == MistField3D.DRAW_UNSHADOWED_SHADER)
	await _editor_undo()
	_check("c: and back on", field._draw.shader == MistField3D.DRAW_SHADER)

	var tool := _paint_tool()
	_check("d: the plugin has its mask brush", tool != null)
	if tool == null:
		return
	var bar := tool.call(&"bars")[0] as Control
	_check("d: with the field selected, the MistKit bar shows over the 3D view", bar.is_visible_in_tree())
	await _check_mask(field, tool)

	await _select(stirrer)
	_check("d: a stirrer selected: the bar hides", not bar.is_visible_in_tree())
	_check("e: the stirrer's inspector shows its effect and the Play button", _property(&"effect") != null and _property(&"stir_in_wind") != null and _button("Play") != null)
	await _check_new_nodes(root)


func _check_mask(field: MistField3D, tool: Node) -> void:
	# The mask lives next to the scene: work on a copy of the example in TMP, never on the example.
	var scene_path := TMP.path_join("mask_scene.tscn")
	EditorInterface.save_scene_as(scene_path)
	await _frames(10)
	_check("f: the scene saved as a copy in TMP", EditorInterface.get_edited_scene_root().scene_file_path == scene_path)
	tool.call(&"_on_menu", 0)
	await _frames(5)
	var map := field.mask
	_check("f: New mask over the window gives the field a mask", map != null and map.image != null)
	if map == null:
		return
	_check("f: kept in its own file next to the scene: %s" % map.resource_path, map.resource_path.begins_with(TMP) and FileAccess.file_exists(map.resource_path))
	_check("f: over the window", map.area.is_equal_approx(Rect2(field.patch.center - field.size * 0.5, field.size)))
	_check("f: the sim reads it", field._sim[0].get_shader_parameter(&"use_mask") == 1.0)
	await _editor_undo()
	_check("f: undo: no mask", field.mask == null)
	await _press_z(true)
	await _frames(3)
	_check("f: redo: the mask again", field.mask == map)

	# A stroke that erases (Ctrl or Cmd held), through the 3D view's input as the plugin passes it.
	var brush := _button_in(tool.call(&"bars")[0] as Control, "Mask")
	_check("g: the bar has the Mask brush", brush != null)
	if brush == null:
		return
	brush.button_pressed = true
	await _frames(3)
	var camera := EditorInterface.get_editor_viewport_3d(0).get_camera_3d()
	var spot := field.global_position + Vector3(2.0, 0.0, 1.0)
	camera.global_position = spot + Vector3(0.0, 12.0, 6.0)
	camera.look_at(spot)
	var local_spot := Vector2(2.0, 1.0)
	var before := map.value_at(local_spot)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.ctrl_pressed = true
	press.meta_pressed = true
	press.position = camera.unproject_position(spot)
	var taken: int = tool.call(&"input", camera, press)
	var motion := InputEventMouseMotion.new()
	motion.ctrl_pressed = true
	motion.meta_pressed = true
	motion.position = camera.unproject_position(spot + Vector3(1.0, 0.0, 0.0))
	tool.call(&"input", camera, motion)
	var release := press.duplicate() as InputEventMouseButton
	release.pressed = false
	tool.call(&"input", camera, release)
	await _frames(3)
	var after := map.value_at(local_spot)
	_check("g: the brush takes the click", taken == EditorPlugin.AFTER_GUI_INPUT_STOP)
	_check("g: Ctrl + stroke erases the mask under it: %.2f -> %.2f" % [before, after], before > 0.99 and after < 0.6)
	_check("g: the overlay shows the mask over the ground", (tool.get(&"_overlay") as RID).is_valid())
	await _editor_undo()
	_check("g: undo: the stroke is gone: %.2f" % map.value_at(local_spot), map.value_at(local_spot) > 0.99)
	await _press_z(true)
	await _frames(3)
	_check("g: redo: erased again", map.value_at(local_spot) < 0.6)
	tool.call(&"_on_menu", 11)
	await _frames(2)
	_check("g: Clear the mask: no mist anywhere", map.value_at(Vector2(-5.0, 5.0)) < 0.01)
	await _editor_undo()
	_check("g: undo the clear", map.value_at(Vector2(-5.0, 5.0)) > 0.99 and map.value_at(local_spot) < 0.6)
	brush.button_pressed = false
	await _frames(2)

	EditorInterface.save_scene()
	await _frames(10)
	var saved := ResourceLoader.load(map.resource_path, "", ResourceLoader.CACHE_MODE_IGNORE) as MistMap
	_check("h: saving the scene writes the mask with the stroke", saved != null and saved.value_at(local_spot) < 0.6 and saved.value_at(Vector2(-5.0, 5.0)) > 0.99)
	var text := FileAccess.get_file_as_string(scene_path)
	_check("h: the scene refers to the mask's file and holds no image of its own", text.contains(map.resource_path.get_file()) and not text.contains("type=\"Image\""))
	# Undoing after a save changes the mask again: the next save writes it.
	await _editor_undo()
	EditorInterface.save_scene()
	await _frames(10)
	saved = ResourceLoader.load(map.resource_path, "", ResourceLoader.CACHE_MODE_IGNORE) as MistMap
	_check("h: a stroke undone after the save is saved too", saved != null and saved.value_at(local_spot) > 0.99)


func _check_new_nodes(root: Node) -> void:
	var field := MistField3D.new()
	root.add_child(field)
	field.owner = root
	field.position = Vector3(30.0, 0.0, 0.0)
	await _frames(10)
	_check("i: a new field draws in the editor", field.is_drawing())
	_check("i: with the walk effect to try", field.try_push == MistField3D.WALK)
	var stirrer := MistStirrer3D.new()
	root.add_child(stirrer)
	stirrer.owner = root
	await _frames(3)
	_check("i: a new stirrer walks", stirrer.effect == MistField3D.WALK)
	var banks := MistBanks3D.new()
	field.add_child(banks)
	banks.owner = root
	await _frames(5)
	var is_forward := RenderingServer.get_current_rendering_method() == "forward_plus"
	_check("i: new tall banks draw in Forward+, and only there", (banks.get_child_count(true) == 1) == is_forward)
	var said := banks._get_configuration_warnings().size()
	_check("i: and say what the scene lacks for them", said == 1)
	banks.position.x = 1.0
	_check("i: and that they are off their field", banks._get_configuration_warnings().size() == said + 1)
	await _select(banks)
	_check("i: their inspector shows height", _property(&"height") != null)
	field.queue_free()
	stirrer.queue_free()
	await _frames(3)


# --- helpers -------------------------------------------------------------------------------------


func _paint_tool() -> Node:
	for node in EditorInterface.get_base_control().get_tree().root.find_children("*", "Node", true, false):
		var script := node.get_script() as Script
		if script != null and script.resource_path == TOOL_SCRIPT:
			return node
	return null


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
	return _button_in(EditorInterface.get_inspector(), text)


func _button_in(parent: Node, text: String) -> Button:
	for node in parent.find_children("*", "Button", true, false):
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


# Undo as a person does, with the editor's shortcut.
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
