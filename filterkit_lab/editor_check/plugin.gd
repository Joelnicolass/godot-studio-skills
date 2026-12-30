@tool
extends EditorPlugin

## Checks FilterKit in the real editor, with a window (the preview reads the screen): the classes and their icons, the
## example opened as a person would (no warnings, nothing added to the scene, the style drawn over the 3D view),
## preview_in_editor, the style and the overrides changed in the inspector and undone with the shortcut, a value tuned
## in the style's file reaching the 3D view, a saved copy carrying none of the preview, HDR 2D on the 3D view followed,
## a second filter and one inside a SubViewport, a ScreenWarp3D (drawn, still, in the 3D view; its warning; its size
## dragged and undone), the Load palette button and its undo, the 2D-scene warning and another scene's preview gone
## when the scene changes. It does nothing at all unless the editor was started with
## `--filterkit-editor-check`:
##   godot --editor --path filterkit_lab -- --filterkit-editor-check
## It prints one PASS or FAIL line per check, then FILTERKIT EDITOR CHECK PASS (n) or FAIL: k of n, and exits with 0
## or 1. It never saves the example or a style: what it saves goes to res://editor_check/tmp, deleted at the end.

const ARG := "--filterkit-editor-check"
const TMP := "res://editor_check/tmp"
const EXAMPLE := "res://addons/filter_kit/examples/minimal/minimal.tscn"
const WARP := "res://addons/filter_kit/examples/warp/warp.tscn"
const SPOT := "res://addons/filter_kit/examples/spot/spot.tscn"
const SCOPE := "res://addons/filter_kit/examples/spot/scope.tres"
const NES := "res://addons/filter_kit/styles/nes.tres"
const WARM := "res://addons/filter_kit/styles/warm.tres"
const CLASSES := {
	&"ScreenFilter": ["Node", "res://addons/filter_kit/icons/screen_filter.svg"],
	&"FilterStyle": ["Resource", "res://addons/filter_kit/icons/filter_style.svg"],
	&"ScreenWarp3D": ["Node3D", "res://addons/filter_kit/icons/screen_warp_3d.svg"],
}
const TIMEOUT_SECONDS := 120.0

var _passes := 0
var _fails := 0
var _done := false
var _example_on_disk := ""
var _nes_on_disk := ""


func _enter_tree() -> void:
	if not OS.get_cmdline_user_args().has(ARG):
		return
	_run.call_deferred()


func _run() -> void:
	get_tree().create_timer(TIMEOUT_SECONDS).timeout.connect(_on_timeout)
	await _frames(30)
	_example_on_disk = FileAccess.get_file_as_string(EXAMPLE)
	_nes_on_disk = FileAccess.get_file_as_string(NES)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TMP))
	_check_the_classes()
	await _check_example()
	await _check_warp()
	await _check_spot()
	await _check_adrift()
	await _check_load_palette()
	await _check_a_2d_scene()
	_check(
		"h: %s on disk is untouched" % EXAMPLE.get_file(), FileAccess.get_file_as_string(EXAMPLE) == _example_on_disk
	)
	_check("h: %s on disk is untouched" % NES.get_file(), FileAccess.get_file_as_string(NES) == _nes_on_disk)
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
		print("FILTERKIT EDITOR CHECK PASS (%d)" % total)
	else:
		print("FILTERKIT EDITOR CHECK FAIL: %d of %d" % [_fails, total])
	get_tree().quit(0 if _fails == 0 else 1)


# --- the checks -------------------------------------------------------------------------------


func _check_the_classes() -> void:
	for kit_class: StringName in CLASSES:
		var found := {}
		for entry in ProjectSettings.get_global_class_list():
			if entry["class"] == kit_class:
				found = entry
		var base: String = CLASSES[kit_class][0]
		_check(
			"a: %s is a class of the project, a %s" % [kit_class, base],
			not found.is_empty() and found["base"] == StringName(base)
		)
		_check("a: %s has its icon" % kit_class, not found.is_empty() and found["icon"] == CLASSES[kit_class][1])


func _check_example() -> void:
	EditorInterface.open_scene_from_path(EXAMPLE)
	await _frames(20)
	EditorInterface.set_main_screen_editor("3D")
	await _frames(10)
	var root := EditorInterface.get_edited_scene_root()
	var filter := root.get_node_or_null(^"ScreenFilter") as ScreenFilter
	_check("b: the example has its ScreenFilter", filter != null)
	if filter == null:
		return
	_check("b: no warnings", filter._get_configuration_warnings().is_empty())
	_check("b: nothing is added to the scene", filter.get_child_count() == 0)
	var overlay := _overlay()
	_check("b: the style is drawn over the 3D view", overlay != null and overlay.visible)
	_check("b: with the style's values", overlay != null and _param(overlay, &"palette_count") == 55)
	_check("b: the 3D view's overlay lets the mouse through", overlay != null and overlay.mouse_filter == 2)

	await _select(filter)
	await _set_in_inspector(filter, &"preview_in_editor", false)
	_check("c: preview_in_editor off: no overlay", _overlay() == null)
	await _editor_undo()
	_check("c: undo with the shortcut: drawn again", filter.preview_in_editor and _overlay() != null)

	await _set_in_inspector(filter, &"style", load(WARM))
	overlay = _overlay()
	_check(
		"d: another style in the inspector reaches the view", overlay != null and _param(overlay, &"palette_count") == 0
	)
	_check("d: with its values", overlay != null and is_equal_approx(_param(overlay, &"temperature"), 0.6))
	await _editor_undo()
	_check("d: undo: the style again", filter.style == load(NES))

	await _set_in_inspector(filter, &"overrides", {&"pixel_size": 0.0})
	_check("j: an override in the inspector reaches the view", is_equal_approx(_param(_overlay(), &"pixel_size"), 0.0))
	await _editor_undo()
	_check("j: undo: none", filter.overrides.is_empty())
	_check(
		"j: and the style's own value",
		is_equal_approx(_param(_overlay(), &"pixel_size"), (load(NES) as FilterStyle).pixel_size)
	)

	# A copy of the style in TMP, so the shipped one is never touched.
	ResourceSaver.save((load(NES) as FilterStyle).duplicate(), TMP.path_join("tuned.tres"))
	var style := load(TMP.path_join("tuned.tres")) as FilterStyle
	filter.style = style
	style.pixel_size = 2.0
	await _frames(3)
	_check("e: a value tuned in the style reaches the view", is_equal_approx(_param(_overlay(), &"pixel_size"), 2.0))

	var copy := TMP.path_join("copy.tscn")
	EditorInterface.save_scene_as(copy, false)
	await _frames(5)
	var text := FileAccess.get_file_as_string(copy)
	_check("f: a saved copy has the filter", text.contains("ScreenFilter"))
	_check("f: and none of its preview", not text.contains('parent="ScreenFilter') and not text.contains("Preview"))

	var view := EditorInterface.get_editor_viewport_3d(0)
	var hdr := view.use_hdr_2d
	view.use_hdr_2d = true
	await _frames(5)
	var linear := ScreenFilter.linear_screen(view)
	_check("k: HDR 2D on the 3D view: the overlay follows", _param(_overlay(), &"linear_screen") == linear)
	view.use_hdr_2d = hdr
	await _frames(5)
	_check("k: and back", _param(_overlay(), &"linear_screen") == ScreenFilter.linear_screen(view))

	var second := ScreenFilter.new()
	second.style = load(WARM)
	root.add_child(second)
	await _frames(3)
	_check("l: a second filter draws its own overlay", _overlay_count() == 2)
	second.free()
	await _frames(3)
	_check("l: gone with it", _overlay_count() == 1)
	var holder := SubViewport.new()
	var inside := ScreenFilter.new()
	inside.style = load(WARM)
	holder.add_child(inside)
	root.add_child(holder)
	await _frames(3)
	_check("l: a filter inside a SubViewport draws over that viewport, not the 3D view", _overlay_count() == 1)
	holder.free()


func _check_warp() -> void:
	EditorInterface.open_scene_from_path(WARP)
	await _frames(20)
	var root := EditorInterface.get_edited_scene_root()
	var warp := root.get_node(^"%ScreenWarp3D") as ScreenWarp3D
	var filter := root.get_node(^"%ScreenFilter") as ScreenFilter
	var view := EditorInterface.get_editor_viewport_3d(0)
	view.get_camera_3d().look_at_from_position(warp.global_position + Vector3(0.0, 0.5, 4.0), warp.global_position)
	await _frames(5)
	_check("m: the 3D view warps around it", _param(_overlay(), &"warp_count") == 1)
	var seen: PackedVector4Array = _param(_overlay(), &"warps")
	_check("m: in the middle of that view's camera", Vector2(seen[0].x, seen[0].y).length() < 0.01)
	_check("m: still", not _param(_overlay(), &"warp_time"))
	_check("m: no warning", warp._get_configuration_warnings().is_empty())
	var look := filter.style
	filter.style = load(WARM)
	await _frames(3)
	_check("m: with a style that does not warp it says so", warp._get_configuration_warnings().size() == 1)
	_check("m: and the view lets it go", _param(_overlay(), &"warp_count") == 0)
	filter.style = look
	await _frames(3)

	var gizmos := load("res://addons/filter_kit/editor/warp_gizmo_3d.gd") as GDScript
	await _select(warp)
	_check("n: it has its gizmo", warp.get_gizmos().any(func(g: Object) -> bool: return g is EditorNode3DGizmo))
	var middle := warp.global_position
	gizmos.call(&"drag", warp, middle + Vector3(1.25, 0.0, 5.0), Vector3(0.0, 0.0, -1.0))
	_check("n: its handle dragged to 1.25 m", is_equal_approx(warp.radius, 1.25))
	warp.scale = Vector3.ONE * 2.0
	gizmos.call(&"drag", warp, middle + Vector3(0.8, 0.0, 5.0), Vector3(0.0, 0.0, -1.0))
	_check("n: in metres, whatever its scale", is_equal_approx(warp.radius, 0.8))
	warp.scale = Vector3.ONE
	warp.radius = 0.6
	await _set_in_inspector(warp, &"radius", 0.9)
	_check("n: radius in the inspector", is_equal_approx(warp.radius, 0.9))
	await _editor_undo()
	_check("n: undone with the shortcut", is_equal_approx(warp.radius, 0.6))
	await _set_in_inspector(warp, &"fray", 1.0)
	await _frames(3)
	var frays: PackedVector2Array = _param(_overlay(), &"warp_frays")
	_check("n: fray in the inspector reaches the 3D view", not frays.is_empty() and frays[0].x == 1.0)
	await _editor_undo()


func _check_spot() -> void:
	EditorInterface.open_scene_from_path(SPOT)
	await _frames(20)
	var filter := EditorInterface.get_edited_scene_root().get_node(^"%ScreenFilter") as ScreenFilter
	_check("o: the 3D view shows the spot", _param(_overlay(), &"spot") == Vector4(0.5, 0.5, 0.3, 1.0))
	_check("o: no warning", filter._get_configuration_warnings().is_empty())
	await _select(filter)
	await _set_in_inspector(filter, &"spot_radius", 0.5)
	_check("o: its radius in the inspector reaches the view", (_param(_overlay(), &"spot") as Vector4).z == 0.5)
	await _editor_undo()
	_check("o: undone with the shortcut", is_equal_approx((_param(_overlay(), &"spot") as Vector4).z, 0.3))
	var look := filter.style
	filter.style = load(WARM)
	await _frames(3)
	_check("o: with a style that has none it says so", filter._get_configuration_warnings().size() == 1)
	filter.style = load(SCOPE)
	filter.spot_strength = 0.0
	await _frames(3)
	_check("o: off, a style that is only a spot leaves the view", _overlay_count() == 0)
	filter.spot_strength = 1.0
	await _frames(3)
	_check("o: and comes back", _overlay_count() > 0)
	filter.style = look


func _check_adrift() -> void:
	EditorInterface.open_scene_from_path(WARP)
	await _frames(20)
	var filter := EditorInterface.get_edited_scene_root().get_node(^"%ScreenFilter") as ScreenFilter
	await _select(filter)
	await _set_in_inspector(filter, &"adrift", 0.5)
	_check("p: adrift in the inspector reaches the 3D view", _param(_overlay(), &"adrift") == 0.5)
	_check("p: still", not _param(_overlay(), &"warp_time"))
	await _editor_undo()
	_check("p: undone with the shortcut", _param(_overlay(), &"adrift") == 0.0)
	var look := filter.style
	filter.style = FilterStyle.new()
	await _frames(3)
	_check("p: a style that does nothing leaves the view", _overlay_count() == 0)
	filter.echoes = 0.5
	await _frames(3)
	_check("p: with echoes it is there", _overlay_count() > 0 and _param(_overlay(), &"echoes") == 0.5)
	filter.echoes = 0.0
	filter.style = look


func _check_load_palette() -> void:
	var kit := _filter_kit_plugin()
	_check("g: the FilterKit plugin is on", kit != null)
	if kit == null:
		return
	var path := TMP.path_join("palette.hex")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("ff0000\n00ff00\n0000ff\n")
	file.close()
	var style := (load(NES) as FilterStyle).duplicate() as FilterStyle
	ResourceSaver.save(style, TMP.path_join("style.tres"))
	style = load(TMP.path_join("style.tres")) as FilterStyle
	EditorInterface.edit_resource(style)
	await _frames(10)
	_check("g: a FilterStyle's inspector has Load palette", _button("Load palette…") != null)
	var before := style.palette_colors
	_check("g: it reads a .hex file", kit.call(&"load_palette", style, path))
	_check("g: into the colours", style.palette_colors == PackedColorArray([Color.RED, Color.GREEN, Color.BLUE]))
	await _editor_undo()
	_check("g: undo with the shortcut: the colours before", style.palette_colors == before)
	_check("g: a file with no colour changes nothing", not kit.call(&"load_palette", style, TMP.path_join("none.hex")))


func _check_a_2d_scene() -> void:
	var root := Node2D.new()
	root.name = "Level"
	var filter := ScreenFilter.new()
	filter.name = "ScreenFilter"
	filter.style = load(WARM)
	root.add_child(filter)
	filter.owner = root
	var packed := PackedScene.new()
	packed.pack(root)
	root.free()
	var path := TMP.path_join("level_2d.tscn")
	ResourceSaver.save(packed, path)
	EditorInterface.open_scene_from_path(path)
	await _frames(10)
	var opened := EditorInterface.get_edited_scene_root().get_node(^"ScreenFilter") as ScreenFilter
	var warnings := opened._get_configuration_warnings()
	_check("i: a 2D scene with the filter at -1 warns", warnings.size() == 1 and warnings[0].contains("layer 0"))
	opened.layer = 1
	_check("i: at 1 it does not", opened._get_configuration_warnings().is_empty())
	_check("i: the other scene's preview is gone, this one's drawn", _overlay_count() == 1)


# --- helpers ----------------------------------------------------------------------------------


func _overlay_count() -> int:
	var count := 0
	for child in EditorInterface.get_editor_viewport_3d(0).get_children(true):
		count += int(child.name.begins_with("ScreenFilterPreview"))
	return count


func _overlay() -> ColorRect:
	var view := EditorInterface.get_editor_viewport_3d(0)
	for child in view.get_children(true):
		if child.name.begins_with("ScreenFilterPreview") and child is ColorRect:
			return child as ColorRect
	return null


func _param(overlay: ColorRect, name: StringName) -> Variant:
	return (overlay.material as ShaderMaterial).get_shader_parameter(name) if overlay != null else null


func _filter_kit_plugin() -> EditorPlugin:
	for node in get_tree().root.find_children("*", "EditorPlugin", true, false):
		var script := node.get_script() as Script
		if script != null and script.resource_path == "res://addons/filter_kit/plugin.gd":
			return node as EditorPlugin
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
