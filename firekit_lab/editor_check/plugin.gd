@tool
extends EditorPlugin

## Checks FireKit in the real editor, with a window: the classes and their icons; the campfire of the example burning in
## the 3D view with nothing added to the scene; its style, its shape and `lit` changed in the inspector, and their undo;
## a body on fire whose layers stay as they were; the 2D one in the 2D view; a saved copy with none of the preview. It
## does nothing at all unless the editor was started with `--firekit-editor-check`:
##   godot --editor --path firekit_lab -- --firekit-editor-check
## It prints one PASS or FAIL line per check, then FIREKIT EDITOR CHECK PASS (n) or FAIL: k of n, and exits with 0 or 1.
## It never saves an example or a style: what it saves goes to res://editor_check/tmp, deleted at the end.

const ARG := "--firekit-editor-check"
const TMP := "res://editor_check/tmp"
const EXAMPLE := "res://addons/fire_kit/examples/minimal/minimal.tscn"
const FLAT := "res://addons/fire_kit/examples/minimal_2d/minimal_2d.tscn"
const CLASSES := {
	&"Flames3D": ["Node3D", "res://addons/fire_kit/icons/flames_3d.svg"],
	&"Flames2D": ["Node2D", "res://addons/fire_kit/icons/flames_2d.svg"],
	&"FlameStyle": ["Resource", "res://addons/fire_kit/icons/flame_style.svg"],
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
		print("FIREKIT EDITOR CHECK PASS (%d)" % total)
	else:
		print("FIREKIT EDITOR CHECK FAIL: %d of %d" % [_fails, total])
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
	await _drawn(60)
	var root := EditorInterface.get_edited_scene_root()
	var fire := root.get_node(^"Campfire") as Flames3D
	_check("the campfire burns in the 3D view: %s" % _state(fire), _heat(fire) > 0.02)
	_check("nothing is added to the scene", fire.get_child_count() == 0)
	_check("no warnings", fire._get_configuration_warnings().is_empty())
	_check("the light of the scene is not touched", (root.get_node(^"CampfireLight") as Light3D).light_energy == 2.0)

	await _select(fire)
	await _set_in_inspector(fire, &"style", load("res://addons/fire_kit/styles/witch.tres"))
	_check("another style reaches the view", _look(fire, &"energy") == (fire.style as FlameStyle).energy)
	await _editor_undo()
	_check("and its undo", fire.style.resource_path.ends_with("campfire.tres"))
	_check("the inspector shows no drawing for a line", _property(&"image") == null and _property(&"thickness") != null)
	await _set_in_inspector(fire, &"shape", FlameFluid.Shape.IMAGE)
	_check("for a drawing, it does", _property(&"image") != null and _property(&"thickness") == null)
	_check("with none it warns", fire._get_configuration_warnings().size() == 1)
	await _editor_undo()
	await _set_in_inspector(fire, &"lit", 0.0)
	await _frames(150)
	_check("lit at 0: nothing burns", _heat(fire) < 0.01)
	await _editor_undo()
	await _set_in_inspector(fire, &"preview_in_editor", false)
	_check("preview_in_editor off hides it", not fire.fluid.is_built())
	await _editor_undo()
	await _frames(5)
	_check("undo: it burns", fire.fluid.is_built())

	var on_fire := root.get_node(^"Dummy/OnFire") as Flames3D
	var head := root.get_node(^"Dummy/Head") as MeshInstance3D
	await _select(on_fire)
	await _set_in_inspector(on_fire, &"burning", true)
	await _set_in_inspector(on_fire, &"lit", 1.0)
	await _drawn(60)
	_check("the dummy burns: %s" % _state(on_fire), _heat(on_fire) > 0.02)
	_check("and its meshes keep their layers", head.layers == 1)

	var packed := PackedScene.new()
	packed.pack(root)
	ResourceSaver.save(packed, TMP.path_join("copy.tscn"))
	var saved := FileAccess.get_file_as_string(TMP.path_join("copy.tscn"))
	_check(
		"a saved scene carries none of the preview",
		not saved.contains("ShaderMaterial") and not saved.contains("SubViewport") and not saved.contains("layers =")
	)


func _check_2d() -> void:
	EditorInterface.open_scene_from_path(FLAT)
	await _frames(20)
	EditorInterface.set_main_screen_editor("2D")
	await _drawn(60)
	var fire := EditorInterface.get_edited_scene_root().get_node(^"Torch/TorchFlames") as Flames2D
	_check("the torch burns in the 2D view: %s" % _state(fire), _heat(fire) > 0.005)
	_check("nothing is added to its scene", fire.get_child_count() == 0)
	await _select(fire)
	_check("in 2D there are no bodies", _property(&"bodies") == null)


# --- helpers ----------------------------------------------------------------------------------


# How hot its picture is, on average.
func _heat(fire: Node) -> float:
	var fluid: FlameFluid = fire.get(&"fluid")
	if not fluid.is_built():
		return 0.0
	var image := fluid.texture().get_image()
	image.resize(1, 1, Image.INTERPOLATE_TRILINEAR)
	return image.get_pixel(0, 0).r


func _state(fire: Node) -> String:
	var fluid: FlameFluid = fire.get(&"fluid")
	return "%d steps, %.4f of heat" % [fluid.get(&"_drawn"), _heat(fire)]


# Drawn by hand: macOS stops drawing a window that another one covers.
func _drawn(count: int) -> void:
	for i in count:
		await get_tree().process_frame
		RenderingServer.force_draw(false, 0.016)


func _look(fire: Node, key: StringName) -> Variant:
	return (fire.get(&"_look") as ShaderMaterial).get_shader_parameter(key)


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
