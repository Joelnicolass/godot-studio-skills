@tool
extends EditorPlugin

## Checks JiggleKit in the real editor: the classes and their icons, the example opened as a person would (no
## warnings, nothing runs, every material as in the file, the lattice drawn by the gizmo), the inspector (its fields,
## a held side and a lattice too big, each undone with the shortcut), the Wobble button (it shakes the hat for a few
## seconds through the RenderingServer only, so a scene saved meanwhile carries none of it, then lets go of its copies;
## a new lattice stops it) and a JiggleSphere3D's Fit to parent mesh (one step of the history). It does nothing at all
## unless the editor was started with `--jigglekit-editor-check`:
##   godot --headless --editor --path jigglekit_lab -- --jigglekit-editor-check
## It prints one PASS or FAIL line per check, then JIGGLEKIT EDITOR CHECK PASS (n) or FAIL: k of n, and exits with 0
## or 1. It never saves the example: the one save is a copy in res://editor_check/tmp, which it deletes at the end.

const ARG := "--jigglekit-editor-check"
const TMP := "res://editor_check/tmp"
const EXAMPLE := "res://addons/jiggle_kit/examples/minimal/minimal.tscn"
const Gizmo := preload("res://addons/jiggle_kit/editor/jiggle_gizmo_3d.gd")
const ICONS := {
	&"Jiggle3D": ["Node3D", "res://addons/jiggle_kit/icons/jiggle_3d.svg"],
	&"JiggleSphere3D": ["Node3D", "res://addons/jiggle_kit/icons/jiggle_sphere_3d.svg"],
	&"JiggleProfile": ["Resource", "res://addons/jiggle_kit/icons/jiggle_profile.svg"],
}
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
		print("JIGGLEKIT EDITOR CHECK PASS (%d)" % total)
	else:
		print("JIGGLEKIT EDITOR CHECK FAIL: %d of %d" % [_fails, total])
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
	var hat := root.get_node_or_null(^"Walker/Head/Hat") as Jiggle3D
	var ball := root.get_node_or_null(^"Walker/Head/HeadBall") as JiggleSphere3D
	_check("b: the example has its hat and head ball", hat != null and ball != null)
	if hat == null or ball == null:
		return
	var crown := hat.mesh_list()[0]
	for jiggle in root.find_children("*", "Jiggle3D", true, false):
		_check("b: %s has no warnings" % jiggle.name, (jiggle as Jiggle3D)._get_configuration_warnings().is_empty())
		_check("b: %s runs nothing in the editor" % jiggle.name, not jiggle.is_processing())
	_check("b: the crown draws with the file's material", crown.get_surface_override_material(0) == null)
	var lines := Gizmo.lattice_lines(hat)
	_check("b: the gizmo draws the held layer and the soft part", not lines[0].is_empty() and not lines[1].is_empty())
	_check("b: the hat has its gizmo in the 3D view", not hat.get_gizmos().is_empty())
	await _select(hat)
	for property_name: StringName in [
		&"profile",
		&"meshes",
		&"held_side",
		&"colliders",
		&"particles_per_axis",
		&"margin_m",
		&"step_hz",
		&"max_steps_per_frame"
	]:
		_check("c: the inspector shows %s" % property_name, _property(property_name) != null)
	_check("c: the inspector shows the Wobble button", _button("Wobble") != null)
	var held_before := Gizmo.lattice_lines(hat)[0]
	await _set_in_inspector(hat, &"held_side", Jiggle3D.HeldSide.TOP)
	var held_top := Gizmo.lattice_lines(hat)[0]
	_check("d: held at the top, the gizmo's held layer moves up", _mean_y(held_top) > _mean_y(held_before) + 0.1)
	await _editor_undo()
	_check("d: undo with the shortcut: held at the bottom again", hat.held_side == Jiggle3D.HeldSide.BOTTOM)
	await _set_in_inspector(hat, &"particles_per_axis", Vector3i(5, 5, 5))
	var warnings := hat._get_configuration_warnings()
	_check("d: 125 particles is a warning", warnings.size() == 1 and warnings[0].contains("particles_per_axis"))
	await _editor_undo()
	_check(
		"d: undo: 3 x 3 x 3, no warning",
		hat.particles_per_axis == Vector3i(3, 3, 3) and hat._get_configuration_warnings().is_empty()
	)
	await _check_wobble(hat, crown)
	await _select(ball)
	var fit := _button("Fit to parent mesh")
	_check("f: the head ball shows Fit to parent mesh", fit != null)
	if fit != null:
		fit.pressed.emit()
		await _frames(5)
		_check("f: fit: the head's radius (%.3f)" % ball.radius_m, absf(ball.radius_m - 0.24) < 0.001)
		await _editor_undo()
		_check("f: undo: its own radius again (%.3f)" % ball.radius_m, absf(ball.radius_m - 0.26) < 0.001)


func _check_wobble(hat: Jiggle3D, crown: MeshInstance3D) -> void:
	var wobble := _button("Wobble")
	if wobble == null:
		return
	wobble.pressed.emit()
	var fastest := 0.0
	for i in 20:
		await get_tree().process_frame
		fastest = maxf(fastest, hat.lattice.max_speed())
	_check("e: Wobble shakes the hat in the editor (%.2f m/s)" % fastest, hat.is_processing() and fastest > 0.1)
	_check("e: its meshes' material properties stay as in the file", crown.get_surface_override_material(0) == null)
	var copy := TMP + "/minimal_copy.tscn"
	EditorInterface.save_scene_as(copy, false)
	await _frames(10)
	var saved := FileAccess.get_file_as_string(copy)
	_check("e: a copy saved while it wobbles has the hat", saved.contains("jiggle_3d.gd"))
	# A headless editor writes every uniform it was not given as "= null"; a value would be the wobble's.
	var offsets := RegEx.create_from_string("jiggle_\\w+ = (?!null)")
	_check(
		"e: and none of the wobble (no material override, no jiggle value)",
		not saved.contains("surface_material_override") and offsets.search(saved) == null
	)
	var preview_copy: WeakRef = weakref(hat._targets[0].material) if not hat._targets.is_empty() else weakref(null)
	var end := Time.get_ticks_msec() + int((Jiggle3D.PREVIEW_S + 1.0) * 1000.0)
	while Time.get_ticks_msec() < end and hat.is_processing():
		await get_tree().process_frame
	_check("e: after a few seconds it stops and rests", not hat.is_processing() and not hat.lattice.is_started())
	_check(
		"e: and lets go of its copies (the meshes draw their own again)",
		hat._targets.is_empty() and preview_copy.get_ref() == null
	)
	wobble.pressed.emit()
	await _frames(3)
	await _set_in_inspector(hat, &"particles_per_axis", Vector3i(2, 3, 2))
	_check("e: a new lattice while it wobbles stops the wobble", not hat.is_processing() and hat._targets.is_empty())
	await _editor_undo()
	_check("e: undo: 3 x 3 x 3 again", hat.particles_per_axis == Vector3i(3, 3, 3))


func _mean_y(points: PackedVector3Array) -> float:
	var total := 0.0
	for point in points:
		total += point.y
	return total / maxf(points.size(), 1.0)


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
