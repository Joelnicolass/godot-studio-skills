@tool
extends EditorPlugin

## Checks GroundKit in the real editor, on a copy of its example: the classes and their icons, no warnings, the values
## changed as the inspector does and undone with the shortcut, and a saved scene that carries nothing the kit builds.
## It does nothing at all unless the editor was started with `--groundkit-editor-check`:
##   godot --headless --editor --path groundkit_lab -- --groundkit-editor-check
## It prints one PASS or FAIL line per check, then GROUNDKIT EDITOR CHECK PASS (n) or FAIL: k of n, and exits with 0
## or 1. The copy goes to res://editor_check/tmp, deleted at the end.

const ARG := "--groundkit-editor-check"
const TMP := "res://editor_check/tmp"
const EXAMPLE := "res://addons/ground_kit/examples/surfaces/surfaces.tscn"
const CLASSES := {
	"SoftGround3D": "res://addons/ground_kit/icons/soft_ground_3d.svg",
	"GroundLayer": "res://addons/ground_kit/icons/ground_layer.svg",
	"GroundMark": "res://addons/ground_kit/icons/ground_mark.svg",
	"GroundSteps3D": "res://addons/ground_kit/icons/ground_steps_3d.svg",
}
const TIMEOUT_SECONDS := 90.0

var _passes := 0
var _fails := 0
var _done := false
# A script error cuts a check short without a word: the last line of the checks turns this on.
var _is_whole := false


func _enter_tree() -> void:
	if OS.get_cmdline_user_args().has(ARG):
		_run.call_deferred()


func _run() -> void:
	get_tree().create_timer(TIMEOUT_SECONDS).timeout.connect(_on_timeout)
	await _frames(30)
	_check_classes()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TMP))
	var copy := TMP.path_join("copy.tscn")
	DirAccess.copy_absolute(ProjectSettings.globalize_path(EXAMPLE), ProjectSettings.globalize_path(copy))
	var files := EditorInterface.get_resource_filesystem()
	files.scan()
	await _frames(5)
	while files.is_scanning():
		await _frames(2)
	EditorInterface.open_scene_from_path(copy)
	await _frames(20)
	await _check_scene(EditorInterface.get_edited_scene_root(), copy)
	_check("e: every check ran", _is_whole)
	_finish()


func _check_scene(scene: Node, path: String) -> void:
	var ground := scene.get_node(^"SoftGround3D") as SoftGround3D
	var steps := scene.get_node(^"Boots/GroundSteps3D") as GroundSteps3D
	_check("b: no warnings", _warnings_of(ground) == 0 and steps._get_configuration_warnings().is_empty())
	_check("b: nobody has walked on it", ground.marks.count() == 0)
	var layers := ground.layers
	await _set_value(ground, &"layers", [] as Array[GroundLayer])
	_check("c: without layers it warns", _warnings_of(ground) == 1)
	await _undo()
	_check("c: and undoing it brings them back", ground.layers == layers and _warnings_of(ground) == 0)
	await _set_value(ground, &"detail_reach_m", 6.0)
	_check("c: the marks follow the detail", is_equal_approx(ground.marks.area_m, 12.0))
	EditorInterface.save_scene_as(path, false)
	await _frames(10)
	var packed := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	var saved := packed.instantiate()
	_check(
		"d: the saved scene has the new value", (saved.get_node(^"SoftGround3D") as SoftGround3D).detail_reach_m == 6.0
	)
	saved.free()
	var nodes := packed.get_state().get_node_count()
	_check("d: and nothing that the node builds", nodes == (load(EXAMPLE) as PackedScene).get_state().get_node_count())
	_is_whole = true


# Headless there is no renderer to complain about, so only what the scene is missing counts.
func _warnings_of(ground: SoftGround3D) -> int:
	return ground._get_configuration_warnings().size()


func _check_classes() -> void:
	var found := 0
	for each in ProjectSettings.get_global_class_list():
		if CLASSES.has(str(each["class"])):
			found += 1
			_check("a: %s has its icon" % each["class"], each["icon"] == CLASSES[str(each["class"])])
	_check("a: every class is registered", found == CLASSES.size())


# A property change as the inspector makes it: one step in the scene's undo history.
func _set_value(node: Node, property: StringName, value: Variant) -> void:
	var undo_redo := EditorInterface.get_editor_undo_redo()
	undo_redo.create_action("Set %s" % property)
	undo_redo.add_do_property(node, property, value)
	undo_redo.add_undo_property(node, property, node.get(property))
	undo_redo.commit_action()
	await _frames(4)


# Undo as a person does, with the editor's shortcut.
func _undo() -> void:
	for is_pressed: bool in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_Z
		key.command_or_control_autoremap = true
		key.pressed = is_pressed
		Input.parse_input_event(key)
		Input.flush_buffered_events()
		await _frames(2)
	await _frames(4)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _check(what: String, ok: bool) -> void:
	_passes += int(ok)
	_fails += int(not ok)
	print("%s %s" % ["PASS" if ok else "FAIL", what])


func _on_timeout() -> void:
	if not _done:
		_check("finishes in time", false)
		_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	var folder := DirAccess.open(TMP)
	if folder != null:
		for file in folder.get_files():
			folder.remove(file)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))
	var total := _passes + _fails
	print("GROUNDKIT EDITOR CHECK %s" % ("PASS (%d)" % total if _fails == 0 else "FAIL: %d of %d" % [_fails, total]))
	get_tree().quit(0 if _fails == 0 else 1)
