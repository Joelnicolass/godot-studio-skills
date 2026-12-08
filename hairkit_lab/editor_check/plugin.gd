@tool
extends EditorPlugin

## Checks HairKit in the real editor: the classes and their icons, the minimal example opened as a person would (the
## locks found, no warnings, the inspector's fields and buttons, a prefix with no locks warned and undone with the
## shortcut, Shake moving the hair in the editor), the gallery (every node with no warnings, the fur's shells made
## from its parent's mesh, fewer shells from the inspector and undone), a HairCardMesh changed from the inspector, and
## a copy of a strands atlas baked with its inspector button. It does nothing at all unless the editor was started
## with `--hairkit-editor-check`:
##   godot --headless --editor --path hairkit_lab -- --hairkit-editor-check
## It prints one PASS or FAIL line per check, then HAIRKIT EDITOR CHECK PASS (n) or FAIL: k of n, and exits with 0 or
## 1. It never saves the examples: what it saves goes in res://editor_check/tmp, which it deletes at the end.

const ARG := "--hairkit-editor-check"
const TMP := "res://editor_check/tmp"
const MINIMAL := "res://addons/hair_kit/examples/minimal/minimal.tscn"
const GALLERY := "res://addons/hair_kit/examples/gallery/gallery.tscn"
const STRAIGHT := "res://addons/hair_kit/presets/strands/straight.tres"
const ICONS := {
	&"HairLocks3D": ["SpringBoneSimulator3D", "res://addons/hair_kit/icons/hair_locks_3d.svg"],
	&"HairShells3D": ["MeshInstance3D", "res://addons/hair_kit/icons/hair_shells_3d.svg"],
	&"HairCardMesh": ["PrimitiveMesh", "res://addons/hair_kit/icons/hair_card_mesh.svg"],
	&"HairStrands": ["Resource", "res://addons/hair_kit/icons/hair_strands.svg"],
	&"HairStrandKind": ["Resource", "res://addons/hair_kit/icons/hair_strand_kind.svg"],
}
const TIMEOUT_SECONDS := 180.0

var _passes := 0
var _fails := 0
var _done := false
var _on_disk := {}
var _kit_md5 := {}


func _enter_tree() -> void:
	if not OS.get_cmdline_user_args().has(ARG):
		return
	_run.call_deferred()


func _run() -> void:
	get_tree().create_timer(TIMEOUT_SECONDS).timeout.connect(_on_timeout)
	await _frames(30)
	for path in [MINIMAL, GALLERY, STRAIGHT]:
		_on_disk[path] = FileAccess.get_file_as_string(path)
	for path in _files_in("res://addons/hair_kit"):
		_kit_md5[path] = FileAccess.get_md5(path)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TMP))
	# A folder made outside the editor: let it find it, as it finds one made in the FileSystem dock.
	EditorInterface.get_resource_filesystem().scan()
	while EditorInterface.get_resource_filesystem().is_scanning():
		await _frames(1)
	_check_the_classes()
	await _check_minimal()
	await _check_gallery()
	await _check_bake()
	for path: String in _on_disk:
		_check("h: %s on disk is untouched" % path.get_file(), FileAccess.get_file_as_string(path) == _on_disk[path])
	var changed: Array[String] = []
	for path: String in _kit_md5:
		if FileAccess.get_md5(path) != _kit_md5[path]:
			changed.append(path.trim_prefix("res://addons/hair_kit/"))
	_check("h: no other file of the kit changed (%d): %s" % [_kit_md5.size(), changed], changed.is_empty())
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
		print("HAIRKIT EDITOR CHECK PASS (%d)" % total)
	else:
		print("HAIRKIT EDITOR CHECK FAIL: %d of %d" % [_fails, total])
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


func _check_minimal() -> void:
	EditorInterface.open_scene_from_path(MINIMAL)
	await _frames(20)
	EditorInterface.set_main_screen_editor("3D")
	await _frames(10)
	var root := EditorInterface.get_edited_scene_root()
	var skeleton := root.get_node_or_null(^"Chibi/Rig/Skeleton3D") as Skeleton3D
	var locks := root.get_node_or_null(^"Chibi/Rig/Skeleton3D/HairLocks3D") as HairLocks3D
	var hair := root.get_node_or_null(^"Chibi/Rig/Skeleton3D/Hair") as MeshInstance3D
	_check("b: the minimal example has its skeleton, hair and HairLocks3D", skeleton and locks and hair)
	if skeleton == null or locks == null or hair == null:
		return
	_check("b: the 24 locks are found in the editor: %s" % locks.found, locks.locks.count() == 24)
	_check("b: one setting a lock", locks.get_setting_count() == locks.locks.count())
	_check("b: no warnings", locks._get_configuration_warnings().is_empty())
	_check("b: the hair wears its material", hair.material_override is ShaderMaterial)
	_check("b: the settings are not saved", not _on_disk[MINIMAL].contains("settings/"))
	var before := _stiffness_of(locks)
	await _select(locks)
	await _select(hair)
	await _select(locks)
	_check("c: selected again, the same locks and the same settings", _stiffness_of(locks) == before)
	for property_name: StringName in [
		&"prefix", &"stiffness", &"loose_tip", &"drag", &"gravity", &"thickness_m", &"variation", &"wind", &"rng_seed"
	]:
		_check("c: the inspector shows %s" % property_name, _property(property_name) != null)
	_check("c: and what it found", _property(&"found") != null)
	_check("c: but not the settings made from them", _property(&"setting_count") == null)
	_check("c: nor the external force the wind owns", _property(&"external_force") == null)
	_check("c: nor any of the settings (settings/N/…)", _properties_under("settings/") == 0)
	_check("c: the inspector has Shake and Find locks", _button("Shake") != null and _button("Find locks") != null)
	var count := locks.locks.count()
	await _set_in_inspector(locks, &"prefix", "Nope")
	_check("d: a prefix with no locks: none found", locks.locks.count() == 0 and locks.found == "No locks found.")
	_check("d: and a warning", locks._get_configuration_warnings().size() == 1)
	await _editor_undo()
	_check("d: undo with the shortcut: the locks again", locks.prefix == "Hair" and locks.locks.count() == count)
	_check("d: and no warning", locks._get_configuration_warnings().is_empty())
	await _check_shake(skeleton, locks)
	await _check_save(locks)


# Each lock's stiffness, as its setting has it.
func _stiffness_of(locks: HairLocks3D) -> Array[float]:
	var stiffness: Array[float] = []
	for i in locks.get_setting_count():
		stiffness.append(locks.get_stiffness(i))
	return stiffness


# Saved from the editor (as a copy, in TMP): the file holds none of the settings, and the locks have theirs again.
func _check_save(locks: HairLocks3D) -> void:
	var stiffness := _stiffness_of(locks)
	var copy := TMP + "/minimal_copy.tscn"
	EditorInterface.save_scene_as(copy, false)
	await _frames(5)
	var text := FileAccess.get_file_as_string(copy)
	_check("b: saved from the editor, the scene file is written", text.contains("HairLocks3D"))
	_check("b: and holds none of the settings", not text.contains("settings/") and not text.contains("setting_count"))
	var again := _stiffness_of(locks)
	_check("b: after the save, the locks have the same settings again", again == stiffness and not again.is_empty())


# Shake in the inspector tosses the hair in the editor: the lock bones leave their pose. The skeleton gives the
# animated pose back after drawing, so the swung one is read as the locks finish each frame.
func _check_shake(skeleton: Skeleton3D, locks: HairLocks3D) -> void:
	var chain := locks.locks.chains[0]
	var tip := chain[chain.size() - 1]
	var seen: Array[Vector3] = []
	var read := func() -> void: seen.append(skeleton.get_bone_global_pose(tip).origin)
	locks.modification_processed.connect(read)
	await _frames(30)
	var still: Vector3 = seen[seen.size() - 1] if not seen.is_empty() else Vector3.ZERO
	var shake := _button("Shake")
	if shake != null:
		seen.clear()
		shake.pressed.emit()
		await _frames(40)
	locks.modification_processed.disconnect(read)
	var farthest := 0.0
	for at in seen:
		farthest = maxf(farthest, at.distance_to(still))
	_check(
		"e: Shake tosses the hair in the editor (a tip moved %.3f m over %d frames)" % [farthest, seen.size()],
		farthest > 0.01
	)


func _check_gallery() -> void:
	EditorInterface.open_scene_from_path(GALLERY)
	await _frames(30)
	var root := EditorInterface.get_edited_scene_root()
	var all_locks := root.find_children("*", "HairLocks3D", true, false)
	var all_shells := root.find_children("*", "HairShells3D", true, false)
	_check(
		"f: the gallery has its locks (%d) and fur (%d)" % [all_locks.size(), all_shells.size()],
		all_locks.size() >= 4 and all_shells.size() == 4
	)
	var quiet := true
	for node: Node in all_locks + all_shells:
		quiet = quiet and node._get_configuration_warnings().is_empty()
	_check("f: none has a warning", quiet)
	var found := true
	for locks: HairLocks3D in all_locks:
		found = found and locks.locks.count() > 0
	_check("f: every HairLocks3D found its locks", found)
	var teddy := root.get_node_or_null(^"Fur/Teddy/Rig/Skeleton3D/Body/HairShells3D") as HairShells3D
	_check("f: the teddy's fur", teddy != null)
	if teddy == null:
		return
	var body := teddy.get_parent() as MeshInstance3D
	_check(
		"f: its shells are its parent's mesh, %d times, skinned" % teddy.shells,
		_vertices(teddy.mesh) == _vertices(body.mesh) * teddy.shells and teddy.skin == body.skin
	)
	_check("f: the copies are not saved", not _on_disk[GALLERY].contains("ArrayMesh"))
	await _select(teddy)
	_check("f: the inspector shows shells", _property(&"shells") != null)
	var shells := teddy.shells
	await _set_in_inspector(teddy, &"shells", 4)
	_check("f: 4 shells from the inspector: 4 copies", _vertices(teddy.mesh) == _vertices(body.mesh) * 4)
	await _editor_undo()
	_check(
		"f: undo with the shortcut: %d again" % shells,
		teddy.shells == shells and _vertices(teddy.mesh) == _vertices(body.mesh) * shells
	)
	await _check_card(root)


func _check_card(root: Node) -> void:
	var flat := root.get_node_or_null(^"Cards/Flat") as MeshInstance3D
	var card := flat.mesh as HairCardMesh if flat != null else null
	_check("g: the gallery's flat card is a HairCardMesh", card != null)
	if card == null:
		return
	EditorInterface.edit_resource(card)
	await _frames(10)
	for property_name: StringName in [&"shape", &"length_m", &"width_m", &"bend_deg", &"curl_turns", &"atlas_cell"]:
		_check("g: the inspector shows %s" % property_name, _property(property_name) != null)
	var before := _vertices(card)
	await _set_resource_in_inspector(&"shape", HairCardMesh.Shape.CROSS)
	_check("g: crossed from the inspector: twice the vertices", _vertices(card) == before * 2)
	await _editor_undo()
	_check("g: undo: flat again", card.shape == HairCardMesh.Shape.FLAT and _vertices(card) == before)


# A copy of the straight atlas, baked with its inspector button, writes its two images and loads them.
func _check_bake() -> void:
	var copy := (load(STRAIGHT) as HairStrands).duplicate() as HairStrands
	copy.strands_texture = null
	copy.flow_texture = null
	copy.height = 256
	var path := TMP + "/straight_copy.tres"
	ResourceSaver.save(copy, path)
	EditorInterface.get_resource_filesystem().update_file(path)
	var strands := load(path) as HairStrands
	EditorInterface.edit_resource(strands)
	await _frames(10)
	var bake := _button("Bake")
	_check("i: a HairStrands shows Bake", bake != null)
	if bake == null:
		return
	bake.pressed.emit()
	await _frames(20)
	_check(
		"i: Bake writes the strands and the flow",
		FileAccess.file_exists(TMP + "/straight_copy.png") and FileAccess.file_exists(TMP + "/straight_copy_flow.png")
	)
	_check(
		"i: and loads them, 512 × 256",
		(
			strands.strands_texture != null
			and strands.flow_texture != null
			and strands.strands_texture.get_size() == Vector2(512, 256)
		)
	)
	_check("i: and saves the resource with them", FileAccess.get_file_as_string(path).contains("straight_copy.png"))


# --- reading the inspector --------------------------------------------------------------------


func _property(name: StringName) -> EditorProperty:
	for node in EditorInterface.get_inspector().find_children("*", "EditorProperty", true, false):
		if (node as EditorProperty).get_edited_property() == name:
			return node as EditorProperty
	return null


func _properties_under(prefix: String) -> int:
	var count := 0
	for node in EditorInterface.get_inspector().find_children("*", "EditorProperty", true, false):
		if String((node as EditorProperty).get_edited_property()).begins_with(prefix):
			count += 1
	return count


func _button(text: String) -> Button:
	for node in EditorInterface.get_inspector().find_children("*", "Button", true, false):
		if (node as Button).text == text and (node as Button).is_visible_in_tree():
			return node as Button
	return null


func _vertices(mesh: Mesh) -> int:
	if mesh == null or mesh.get_surface_count() == 0:
		return 0
	var count := 0
	for surface in mesh.get_surface_count():
		count += (mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	return count


# --- driving the editor -----------------------------------------------------------------------


func _select(node: Node) -> void:
	EditorInterface.get_selection().clear()
	EditorInterface.edit_node(node)
	EditorInterface.get_selection().add_node(node)
	await _frames(10)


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


func _set_resource_in_inspector(name: StringName, value: Variant) -> void:
	var property := _property(name)
	if property == null:
		_check("the inspector shows %s" % name, false)
		return
	property.emit_changed(name, value)
	await _frames(5)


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


# Every file under `path` (its presets, examples, shaders, scripts), not the editor's own (.import, .uid).
func _files_in(path: String) -> Array[String]:
	var found: Array[String] = []
	for file in DirAccess.get_files_at(path):
		if not file.ends_with(".import") and not file.ends_with(".uid"):
			found.append(path.path_join(file))
	for dir in DirAccess.get_directories_at(path):
		found.append_array(_files_in(path.path_join(dir)))
	return found


func _remove_dir(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for sub in dir.get_directories():
		_remove_dir(path.path_join(sub))
	for file in dir.get_files():
		dir.remove(file)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
