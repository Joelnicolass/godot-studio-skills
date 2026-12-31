@tool
extends EditorPlugin

## Checks TreeKit in the real editor: the classes and their icons; a recipe in the inspector, with what its program is
## doing; the sheet of a scan, where a click chooses a branch and can be undone; and, if Blender is there, the Grow
## button from end to end: a tree that is grown, imported and ready, with its materials, and grown again. It does
## nothing at all unless the editor was started with `--treekit-editor-check`:
##   godot --headless --editor --path treekit_lab -- --treekit-editor-check
## It prints one PASS or FAIL line per check, then TREEKIT EDITOR CHECK PASS (n) or FAIL: k of n, and exits with 0 or 1.
## What it makes goes to res://editor_check/tmp, deleted at the end.

const ARG := "--treekit-editor-check"
const TMP := "res://editor_check/tmp"
const TREES := "res://addons/tree_kit/examples/minimal/trees/"
const CLASSES: Array[StringName] = [&"TreeRecipe", &"TreeSpecies", &"TreeScan"]
const TIMEOUT_SECONDS := 70.0
const SHEET_PX := Vector2i(880, 220)

var _passes := 0
var _fails := 0
var _done := false


func _enter_tree() -> void:
	if OS.get_cmdline_user_args().has(ARG):
		_run.call_deferred()


func _run() -> void:
	get_tree().create_timer(TIMEOUT_SECONDS).timeout.connect(_on_timeout)
	await _frames(20)
	_remove(TMP)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TMP))
	for each in ProjectSettings.get_global_class_list():
		if each["class"] in CLASSES:
			_check("%s has its icon" % each["class"], ResourceLoader.exists(str(each["icon"])))
	await _check_picker()
	await _check_grow()
	_finish()


func _check_picker() -> void:
	var scan := TreeScan.new()
	scan.sheet_path = ProjectSettings.globalize_path(TMP.path_join("sheet.png"))
	scan.fills = PackedFloat32Array([0.1, 0.1, 0.1, 0.1])
	Image.create(SHEET_PX.x, SHEET_PX.y, false, Image.FORMAT_RGB8).save_png(scan.sheet_path)
	EditorInterface.edit_resource(scan)
	await _frames(10)
	var picker := _find_in_inspector("branch_picker.gd")
	_check("a scan shows its sheet in the inspector", picker != null)
	if picker == null:
		return
	picker.size = Vector2(400.0, 100.0)
	_click(picker, Vector2(250.0, 50.0))
	_check("a click chooses a branch: %s" % scan.branches, scan.branches == PackedInt32Array([2]))
	_click(picker, Vector2(20.0, 50.0))
	_check("and another: %s" % scan.branches, scan.branches == PackedInt32Array([2, 0]))
	_click(picker, Vector2(20.0, 150.0))
	_check("out of the sheet there is none", scan.branches == PackedInt32Array([2, 0]))
	_click(picker, Vector2(250.0, 50.0))
	_check("again, and it is out: %s" % scan.branches, scan.branches == PackedInt32Array([0]))
	var undo := EditorInterface.get_editor_undo_redo()
	undo.get_history_undo_redo(undo.get_object_history_id(scan)).undo()
	_check("it can be undone: %s" % scan.branches, scan.branches == PackedInt32Array([2, 0]))


func _check_grow() -> void:
	for file: String in ["leaves_color.png", "leaves_normal.png", "leaves.json", "bark_color.jpg", "bark_normal.jpg"]:
		DirAccess.copy_absolute(
			ProjectSettings.globalize_path(TREES + file), ProjectSettings.globalize_path(TMP.path_join(file))
		)
	var recipe := (load(TREES + "grove.tres") as TreeRecipe).duplicate(true) as TreeRecipe
	recipe.folder = TMP
	recipe.species = [recipe.species[2]]
	EditorInterface.edit_resource(recipe)
	await _frames(10)
	var status := _find_in_inspector("maker_status.gd") as Label
	_check(
		"a recipe says how it is: %s" % (status.text if status else ""), status != null and not status.text.is_empty()
	)
	if TreeMaker.blender_path().is_empty():
		print("SKIPPED the rest: there is no Blender in this machine")
		return
	var is_well := await recipe.grow()
	_check("Grow grows", is_well)
	var tree := load(TMP.path_join("small.glb")) as PackedScene
	_check("and the tree is there to be planted", tree != null)
	if tree == null:
		return
	var made := tree.instantiate()
	var crown := made.find_child("Crown") as MeshInstance3D
	var leaves := crown.mesh.surface_get_material(0) as ShaderMaterial
	_check("with its own leaves: %s" % leaves.resource_path, leaves.resource_path == TMP.path_join("tree_leaves.tres"))
	_check("and their sheet", leaves.get_shader_parameter(&"leaf_color") is Texture2D)
	_check("and it is solid", not made.find_children("*", "StaticBody3D", true, false).is_empty())
	made.free()
	_check("nothing is off in the imports: %s" % [TreeImports.problems(TMP)], TreeImports.problems(TMP).is_empty())
	recipe.species[0].tall = 14.0
	is_well = await recipe.grow()
	made = (
		(ResourceLoader.load(TMP.path_join("small.glb"), "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene)
		. instantiate()
	)
	var top := (made.find_child("Crown") as MeshInstance3D).get_aabb().end.y
	_check("grown again with another height, it is the new one: %.1f m" % top, is_well and top > 13.0)
	made.free()
	var checked := await recipe.check()
	_check("Check looks at it: %s" % checked, checked.has("small"))


func _find_in_inspector(script: String) -> Control:
	for control in EditorInterface.get_inspector().find_children("*", "Control", true, false):
		var its := control.get_script() as Script
		if its != null and its.resource_path.ends_with(script):
			return control as Control
	return null


func _click(control: Control, at: Vector2) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = at
	control._gui_input(click)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _check(what: String, ok: bool) -> void:
	if ok:
		_passes += 1
	else:
		_fails += 1
	print("%s %s" % ["PASS" if ok else "FAIL", what])


func _on_timeout() -> void:
	if not _done:
		_check("finishes in time", false)
		_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	EditorInterface.edit_resource(null)
	_remove(TMP)
	var total := _passes + _fails
	print("TREEKIT EDITOR CHECK %s" % ("PASS (%d)" % total if _fails == 0 else "FAIL: %d of %d" % [_fails, total]))
	get_tree().quit(mini(_fails, 1))


func _remove(folder: String) -> void:
	var path := ProjectSettings.globalize_path(folder)
	if not DirAccess.dir_exists_absolute(path):
		return
	for file in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)
