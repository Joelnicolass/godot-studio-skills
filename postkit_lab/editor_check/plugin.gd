@tool
extends EditorPlugin

## Checks PostKit in the real editor, with a window (the preview needs a display): the classes and their icons, the
## example opened as a person would (no warnings, the passes drawn in the 3D view through the RenderingServer, nothing
## added to the scene; the shade pass lit by the sun where the renderer can), the inspector (its fields and the Fire a
## kick button), the kick played in the editor (a copy saved meanwhile carries none of it), preview_in_editor and the
## preset changed and undone with the shortcut, a look value tuned in its file reaching every copy the stack draws,
## and switches changed in the preset itself reaching the passes. It does nothing at all unless the editor was
## started with `--postkit-editor-check` (add `--rendering-method forward_plus` for the lit shade pass):
##   godot --editor --path postkit_lab -- --postkit-editor-check
## It prints one PASS or FAIL line per check, then POSTKIT EDITOR CHECK PASS (n) or FAIL: k of n, and exits with 0 or
## 1. It never saves the example or the look: the one save is a copy in res://editor_check/tmp, deleted at the end.

const ARG := "--postkit-editor-check"
const TMP := "res://editor_check/tmp"
const EXAMPLE := "res://addons/post_kit/examples/minimal/minimal.tscn"
const LOOK := "res://addons/post_kit/looks/default.tres"
const LOW := "res://addons/post_kit/presets/low.tres"
const HIGH := "res://addons/post_kit/presets/high.tres"
const CLASSES := {
	&"PostStack": ["Node", "res://addons/post_kit/icons/post_stack.svg"],
	&"PostPreset": ["Resource", "res://addons/post_kit/icons/post_preset.svg"],
	&"PostKick": ["Resource", "res://addons/post_kit/icons/post_kick.svg"],
	&"PostWaves": ["RefCounted", ""],
}
const TIMEOUT_SECONDS := 120.0

var _passes := 0
var _fails := 0
var _done := false
var _example_on_disk := ""
var _look_on_disk := ""
var _high_on_disk := ""


func _enter_tree() -> void:
	if not OS.get_cmdline_user_args().has(ARG):
		return
	_run.call_deferred()


func _run() -> void:
	get_tree().create_timer(TIMEOUT_SECONDS).timeout.connect(_on_timeout)
	await _frames(30)
	_example_on_disk = FileAccess.get_file_as_string(EXAMPLE)
	_look_on_disk = FileAccess.get_file_as_string(LOOK)
	_high_on_disk = FileAccess.get_file_as_string(HIGH)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TMP))
	_check_the_classes()
	await _check_example()
	_check(
		"g: %s on disk is untouched" % EXAMPLE.get_file(), FileAccess.get_file_as_string(EXAMPLE) == _example_on_disk
	)
	_check("g: %s on disk is untouched" % LOOK.get_file(), FileAccess.get_file_as_string(LOOK) == _look_on_disk)
	_check("g: %s on disk is untouched" % HIGH.get_file(), FileAccess.get_file_as_string(HIGH) == _high_on_disk)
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
		print("POSTKIT EDITOR CHECK PASS (%d)" % total)
	else:
		print("POSTKIT EDITOR CHECK FAIL: %d of %d" % [_fails, total])
	get_tree().quit(0 if _fails == 0 else 1)


# --- the checks -------------------------------------------------------------------------------


func _check_the_classes() -> void:
	for kit_class: StringName in CLASSES:
		var found := {}
		for entry in ProjectSettings.get_global_class_list():
			if entry["class"] == kit_class:
				found = entry
		var base: String = CLASSES[kit_class][0]
		var icon: String = CLASSES[kit_class][1]
		_check(
			"a: %s is a class of the project, a %s" % [kit_class, base],
			not found.is_empty() and found["base"] == StringName(base)
		)
		if not icon.is_empty():
			_check("a: %s has its icon" % kit_class, not found.is_empty() and found["icon"] == icon)


func _check_example() -> void:
	EditorInterface.open_scene_from_path(EXAMPLE)
	await _frames(20)
	EditorInterface.set_main_screen_editor("3D")
	await _frames(10)
	var root := EditorInterface.get_edited_scene_root()
	var stack := root.get_node_or_null(^"PostStack") as PostStack
	_check("b: the example has its PostStack", stack != null)
	if stack == null:
		return
	_check("b: no warnings", stack._get_configuration_warnings().is_empty())
	_check("b: its camera and sun are set", stack.camera != null and stack.sun != null)
	_check("b: it runs in the editor (the preview)", stack.is_processing())
	_check("b: the pass is drawn through the RenderingServer", stack._instance.is_valid() and stack._shown)
	_check("b: and nothing is added to the scene", stack.get_child_count() == 0)
	var view := stack._view_camera()
	var editor_camera := EditorInterface.get_editor_viewport_3d(0).get_camera_3d()
	_check("b: the effects follow the editor's camera", view != null and view == editor_camera)
	_check("b: it draws a copy of the look", stack.material() != load(LOOK))
	_check("b: the main pass draws the look's shader", stack.material().shader == PostStack.PASS_SHADER)
	var shade_shader := PostStack.SHADE_SHADER if stack._compatibility else PostStack.SHADE_LIT_SHADER
	var shade_ok := stack.shade_material().shader == shade_shader
	_check("b: the shade pass lit where the renderer reads the sun's shadow", shade_ok)
	_check("b: and drawn too", stack._shade_instance.is_valid() and stack._shade_shown)
	_check("b: the blur pass draws the kit's blur shader", stack.blur_material().shader == PostStack.BLUR_SHADER)
	_check("b: and is drawn too (the depth of field)", stack._blur_instance.is_valid() and stack._blur_shown)
	await _select(stack)
	for property_name: StringName in [
		&"preset",
		&"look",
		&"kick",
		&"camera",
		&"layers",
		&"preview_in_editor",
		&"speed_amount",
		&"speed_heading",
		&"sun",
		&"rays_tint",
		&"rays_scale",
		&"rays_offscreen_margin",
	]:
		_check("c: the inspector shows %s" % property_name, _property(property_name) != null)
	_check("c: the inspector shows the Fire a kick button", _button("Fire a kick") != null)
	await _check_the_kick(stack)
	await _set_in_inspector(stack, &"preview_in_editor", false)
	await _frames(3)
	var hidden := not stack._shown and not stack._shade_shown and not stack._blur_shown
	_check("e: preview off: the passes are hidden", stack._instance.is_valid() and hidden)
	await _editor_undo()
	await _frames(3)
	var shown := stack._shown and stack._shade_shown and stack._blur_shown
	_check("e: undo with the shortcut: shown again", stack.preview_in_editor and shown)
	await _set_in_inspector(stack, &"preset", load(LOW))
	_check("f: preset low: no god rays", not stack.is_on(PostStack.Effect.GOD_RAYS))
	_check(
		"f: and the pass's switch is off",
		stack.material().get_shader_parameter(PostStack.SWITCHES[PostStack.Effect.GOD_RAYS]) == false
	)
	await _editor_undo()
	_check("f: undo: preset high, god rays on", stack.is_on(PostStack.Effect.GOD_RAYS))
	await _check_the_look_reaches_the_copy(stack)
	await _check_a_preset_switch_reaches_the_pass(stack)


func _check_the_kick(stack: PostStack) -> void:
	var fire := _button("Fire a kick")
	if fire == null:
		return
	fire.pressed.emit()
	await _frames(2)
	_check("d: Fire a kick plays a kick in the editor", stack.waves.is_active())
	var rings: PackedVector4Array = stack.material().get_shader_parameter(&"rings")
	_check("d: the pass gets its ring", rings.size() == PostWaves.RING_COUNT and rings[0].w > 0.0)
	var copy := TMP + "/minimal_copy.tscn"
	EditorInterface.save_scene_as(copy, false)
	await _frames(5)
	var saved := FileAccess.get_file_as_string(copy)
	_check("d: a copy saved while it plays has the stack", saved.contains("post_stack.gd"))
	_check(
		"d: and none of the kick (no material, no ring)",
		not saved.contains("shader_parameter/") and not saved.contains("ShaderMaterial")
	)
	var end := Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < end and stack.waves.is_active():
		await get_tree().process_frame
	_check("d: the kick ends by itself", not stack.waves.is_active())


# The look's file is the one tuned in the editor: a value changed there reaches the copy the stack draws.
func _check_the_look_reaches_the_copy(stack: PostStack) -> void:
	var look := load(LOOK) as ShaderMaterial
	var before: Variant = look.get_shader_parameter(&"glare_strength")
	look.set_shader_parameter(&"glare_strength", 1.37)
	await _frames(3)
	_check(
		"h: a look value tuned in its file reaches the copy",
		is_equal_approx(stack.material().get_shader_parameter(&"glare_strength"), 1.37)
	)
	look.set_shader_parameter(&"glare_strength", before)
	await _frames(3)
	_check("h: and back", stack.material().get_shader_parameter(&"glare_strength") == before)
	var radius: Variant = look.get_shader_parameter(&"dof_max_radius_px")
	look.set_shader_parameter(&"dof_max_radius_px", 4.4)
	await _frames(3)
	_check(
		"h: and the blur pass's copy",
		is_equal_approx(stack.blur_material().get_shader_parameter(&"dof_max_radius_px"), 4.4)
	)
	look.set_shader_parameter(&"dof_max_radius_px", radius)
	await _frames(3)
	var length: Variant = look.get_shader_parameter(&"contact_length_m")
	look.set_shader_parameter(&"contact_length_m", 0.77)
	await _frames(3)
	_check(
		"h: and the shade pass's copy, lit or not",
		is_equal_approx(stack.shade_material().get_shader_parameter(&"contact_length_m"), 0.77)
	)
	look.set_shader_parameter(&"contact_length_m", length)
	await _frames(3)


# A switch changed in the preset (in its inspector: the setter runs) reaches the pass at once; never saved.
func _check_a_preset_switch_reaches_the_pass(stack: PostStack) -> void:
	var high := load(HIGH) as PostPreset
	_check("i: the example uses the preset high", stack.preset == high)
	high.ao = false
	await _frames(3)
	_check("i: ao turned off in the preset: off in the stack", not stack.is_on(PostStack.Effect.AO))
	var ao_on: Variant = stack.shade_material().get_shader_parameter(PostStack.SWITCHES[PostStack.Effect.AO])
	_check("i: and in its pass (the shade pass)", ao_on == false)
	high.ao = true
	await _frames(3)
	_check("i: and back on", stack.is_on(PostStack.Effect.AO))
	high.ao = false
	high.contact_shadows = false
	await _frames(3)
	_check("i: no shade in the preset: the shade pass hides", not stack._shade_shown)
	high.ao = true
	high.contact_shadows = true
	await _frames(3)
	_check("i: and shows again", stack._shade_shown)
	high.dof = false
	await _frames(3)
	var blur_dof: Variant = stack.blur_material().get_shader_parameter(PostStack.SWITCHES[PostStack.Effect.DOF])
	_check("i: no depth of field in the preset: off in the blur pass", blur_dof == false)
	_check("i: and the blur pass hides (no speed, no kick)", not stack._blur_shown)
	high.dof = true
	await _frames(3)
	_check("i: and shows again with it", stack._blur_shown)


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
