@tool
extends EditorPlugin

## The lab's check of GrassKit in a real editor, the way a person uses it:
## - the grass shows around the 3D view's camera with the editor's smaller radius, the field warns
##   that its ground is flat, «Bake ground» reads the hills, saves next to the scene, and undoes;
## - selecting the field brings its toolbar; a brush paints where the mouse is (Ctrl erases), the
##   stroke undoes and redoes, the keys size the brush, saving the scene keeps the map;
## - the «Kind» brush names a kind and paints where it grows; the menu fills and clears a map;
## - the area's and a clearing's handles drag and undo, keeping what is painted where it is;
## - a field added to the scene sets itself up and bakes; a quality preset button undoes;
## - a tree drawn with a crown material gets «Fit crown» on top of its inspector, which fits the
##   crown to its leaves, undoes and redoes, and is kept in the material's file; the crown shows
##   while the tree is selected;
## - a model (.glb) whose leaf material has a file of its own (its import settings: Use External),
##   instanced: «Fit crown» on its root fits the leaves inside, undoes (the inspector and the rings
##   follow) and saving keeps it; a tree scene with its material built in is left alone, and the
##   inspector says why; a material built into a mesh's .tres is fitted and kept in that file; two
##   trees selected together get the button.
## Nothing unless the editor starts with GRASSKIT_EDITOR_CHECK=1:
##   GRASSKIT_EDITOR_CHECK=1 godot --headless --editor --path grasskit_lab
## (headless, the field is told to draw anyway). With a window, GRASSKIT_EDITOR_SHOTS=<folder>
## saves what the 3D view shows while painting, and a tree's crown with its inspector. Prints
## EDITOR CHECK PASS (exit 0) or EDITOR CHECK FAIL: n.

const SOURCE := "res://addons/grass_kit/examples/grass_3d/grass_3d.tscn"
const GROUND := "res://addons/grass_kit/examples/grass_3d/grass_3d_grass_ground.res"
const FOLDER := "res://scratch/editor_check"
const GROVE := "res://addons/grass_kit/examples/wind_3d/grove.gd"
const LEAF_SHADER := "res://addons/grass_kit/wind/sway_leaves.gdshader"

var _fails := 0
## This run's copy of the example: a folder of its own, so nothing a past run left open or cached
## gets in the way.
var _copy := ""


func _enter_tree() -> void:
	if OS.get_environment("GRASSKIT_EDITOR_CHECK") == "1":
		_run.call_deferred()
	elif not OS.get_environment("GRASSKIT_EDITOR_SHOTS").is_empty():
		_shots.call_deferred(OS.get_environment("GRASSKIT_EDITOR_SHOTS"))


func _check(ok: bool, what: String) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


# The editor's own save, without the thumbnail: headless has no viewport texture to make one from (the engine
# reports "Parameter t is null" in texture_2d_get when it tries).
func _save_edited_scene() -> void:
	EditorInterface.save_scene_as(EditorInterface.get_edited_scene_root().scene_file_path, false)


# Undo and redo as a person does, with the editor's shortcut: the editor keeps its own list of every history's
# steps, and calling `UndoRedo.undo()` on a history directly leaves that list behind ("Inconsistent redo history").
func _editor_undo() -> void:
	await _press_z(false)


func _editor_redo() -> void:
	await _press_z(true)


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


## A copy of the example and of its ground, so nothing here touches the addon's own files.
func _open_copy() -> Node:
	# The first run has no scratch folder yet.
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	var folder := FOLDER.path_join("run_%d" % Time.get_ticks_usec())
	_copy = folder.path_join("grass.tscn")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var ground_copy := _copy.get_basename() + "_grass_ground.res"
	DirAccess.copy_absolute(ProjectSettings.globalize_path(GROUND), ProjectSettings.globalize_path(ground_copy))
	var text := FileAccess.get_file_as_string(SOURCE)
	text = RegEx.create_from_string(' uid="uid://[a-z0-9]+"').sub(text, "", true)
	text = text.replace(GROUND, ground_copy)
	var file := FileAccess.open(_copy, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	EditorInterface.get_resource_filesystem().scan()
	await _frames(30)
	EditorInterface.open_scene_from_path(_copy)
	EditorInterface.set_main_screen_editor("3D")
	await _frames(30)
	return EditorInterface.get_edited_scene_root()


func _remove(folder: String) -> void:
	for name in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(folder.path_join(name)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))


func _field(root: Node) -> GrassField3D:
	return root.find_children("*", "GrassField3D", true, false)[0] as GrassField3D


## GrassKit's own plugin, as the editor runs it.
func _grass_plugin() -> EditorPlugin:
	for node in get_tree().root.find_children("*", "EditorPlugin", true, false):
		var script := node.get_script() as Script
		if script != null and script.resource_path == "res://addons/grass_kit/plugin.gd":
			return node as EditorPlugin
	return null


func _history(object: Object) -> UndoRedo:
	var manager := EditorInterface.get_editor_undo_redo()
	return manager.get_history_undo_redo(manager.get_object_history_id(object))


## The density the field's ground has at `at` (x, z): 1 where nothing is painted.
func _density(ground: GrassGround, at: Vector2) -> float:
	var image := ground.export_map(GrassGround.DENSITY)
	if image == null:
		return 1.0
	var texel := (at - ground.area.position) / ground.area.size * Vector2(image.get_size())
	return image.get_pixelv(Vector2i(texel.floor())).r


func _click(plugin: EditorPlugin, camera: Camera3D, at: Vector2, pressed: bool, ctrl := false) -> int:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = at
	event.ctrl_pressed = ctrl
	event.meta_pressed = ctrl
	return plugin._forward_3d_gui_input(camera, event)


func _move(plugin: EditorPlugin, camera: Camera3D, at: Vector2, ctrl := false) -> int:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	event.ctrl_pressed = ctrl
	event.meta_pressed = ctrl
	return plugin._forward_3d_gui_input(camera, event)


func _key(plugin: EditorPlugin, camera: Camera3D, keycode: Key) -> int:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	return plugin._forward_3d_gui_input(camera, event)


func _run() -> void:
	GrassField3D.draw_anywhere = true
	await _frames(10)
	var root := await _open_copy()
	_check(root != null and root.scene_file_path == _copy, "the copy of the example is open")
	var field := _field(root)
	field.enabled = false
	field.enabled = true
	await _frames(30)
	_check(field.stats.cells > 0, "the grass shows in the editor, around the 3D view's camera (%s)" % field.stats)
	var play_ring := field.quality.blades_in_ring()
	_check(
		field.stats.blades < play_ring, "with the editor's smaller radius (%d < %d)" % [field.stats.blades, play_ring]
	)
	_check(field.get_child_count() == 0 and field.get_child_count(true) > 0, "its cells are internal: not in the scene")
	var warnings := "\n".join(field._get_configuration_warnings())
	_check(warnings.contains("Bake ground"), "it warns that the ground is flat (%s)" % warnings)
	await get_tree().physics_frame
	field.bake_button.call()
	var saved := _copy.get_basename() + "_grass_ground.res"
	_check(
		field.ground.data != null and field.ground.resource_path == saved,
		"«Bake ground» reads the hills, the ground kept next to the scene (%s)" % field.ground.resource_path
	)
	var hills := root.get_node("Hills")
	_check(
		absf(field.ground.height_at(Vector2(4, 7)) - float(hills.call(&"height_at", 4.0, 7.0))) < 0.1,
		"with the hills' height"
	)
	var on_disk := ResourceLoader.load(saved, "", ResourceLoader.CACHE_MODE_IGNORE) as GrassGround
	_check(on_disk != null and on_disk.data != null, "and saved")
	warnings = "\n".join(field._get_configuration_warnings())
	_check(not warnings.contains("Bake ground"), "the warning is gone (%s)" % warnings)
	await _editor_undo()
	_check(field.ground.data == null, "Ctrl+Z: the ground is flat again")
	await _editor_redo()
	_check(field.ground.data != null, "Ctrl+Shift+Z: baked again")
	var clear := root.find_children("*", "GrassClear3D", true, false)[0] as GrassClear3D
	_check(clear.get_gizmos().size() > 0, "the GrassClear3D has its gizmo")

	# The brushes.
	var plugin := _grass_plugin()
	_check(plugin != null, "GrassKit's plugin runs")
	var tool: Node = plugin.get(&"_tool")
	EditorInterface.edit_node(field)
	await _frames(5)
	var bars: Array[Control] = tool.call(&"bars")
	_check(
		tool.get(&"field") == field and bars[0].visible and bars[0].get_parent() != null,
		"selecting the field shows its toolbar in the 3D view"
	)
	tool.call(&"_set_tool", 1)
	var viewport := EditorInterface.get_editor_viewport_3d(0)
	var camera := viewport.get_camera_3d()
	camera.global_transform = Transform3D(Basis.looking_at(Vector3(0, -1, -0.001)), Vector3(-20, 40, 30))
	await _frames(3)
	var middle := Vector2(viewport.size) * 0.5
	var aim: Variant = field.ground.ray_hit(camera.project_ray_origin(middle), camera.project_ray_normal(middle))
	_check(aim != null, "the brush aims at the ground under the mouse (%s)" % [aim])
	var spot := Vector2(aim.x, aim.z) if aim != null else Vector2.ZERO
	var brush: GrassBrush = tool.get(&"brush")
	# As a person sets them: the sliders under the 3D view.
	(tool.get(&"_size") as EditorSpinSlider).value = 3.0
	(tool.get(&"_strength") as EditorSpinSlider).value = 1.0
	(tool.get(&"_noise") as EditorSpinSlider).value = 0.0
	_check(brush.radius == 3.0 and brush.strength == 1.0 and brush.noise == 0.0, "the sliders set the brush")
	var before := _density(field.ground, spot)
	var hover := _move(plugin, camera, middle)
	_check(
		hover == EditorPlugin.AFTER_GUI_INPUT_PASS and RID(tool.get(&"_cursor")).is_valid(),
		"hovering draws the brush's circle and leaves the view's input alone"
	)
	_check(field._editor_focus.distance_to(spot) < 0.5, "the grass follows the brush")
	var took := _click(plugin, camera, middle, true, true)
	for k in 4:
		_move(plugin, camera, middle + Vector2(k * 6, 0), true)
	_click(plugin, camera, middle + Vector2(18, 0), false, true)
	_check(took == EditorPlugin.AFTER_GUI_INPUT_STOP, "a click with a brush up paints instead of selecting")
	_check(
		field.ground.density_texture is GrassMap and _density(field.ground, spot) < 0.1 and before > 0.9,
		"Ctrl + drag erases the grass there (%.2f, was %.2f)" % [_density(field.ground, spot), before]
	)
	_check(_density(field.ground, spot + Vector2(-30, 0)) > 0.9, "and only there")
	var painted := field.ground.density_texture
	await _editor_undo()
	_check(
		field.ground.density_texture == painted and absf(_density(field.ground, spot) - before) < 0.01,
		"Ctrl+Z: the stroke goes"
	)
	await _editor_redo()
	_check(field.ground.density_texture == painted and _density(field.ground, spot) < 0.1, "Ctrl+Shift+Z: back")
	var empty := GrassGround.new()
	empty.area = field.ground.area
	var kept_ground := field.ground
	empty.take_over_path(_copy.get_basename() + "_empty_ground.res")
	field.ground = empty
	tool.call(&"edit", field)
	_click(plugin, camera, middle, true, true)
	_click(plugin, camera, middle, false, true)
	_check(empty.density_texture is GrassMap, "on a ground with no map, the first stroke makes one")
	await _editor_undo()
	_check(empty.density_texture == null, "Ctrl+Z: and takes it away")
	field.ground = kept_ground
	tool.call(&"edit", field)
	_click(plugin, camera, middle + Vector2(0, 40), true)
	_click(plugin, camera, middle + Vector2(0, 40), false)
	EditorInterface.edit_node(field)
	await _frames(3)
	var radius := brush.radius
	_key(plugin, camera, KEY_BRACKETRIGHT)
	_check(brush.radius > radius, "] makes the brush bigger (%.1f > %.1f)" % [brush.radius, radius])
	_save_edited_scene()
	await _frames(5)
	on_disk = ResourceLoader.load(saved, "", ResourceLoader.CACHE_MODE_IGNORE) as GrassGround
	var kept := on_disk.export_map(GrassGround.DENSITY) if on_disk != null else null
	_check(kept != null and _density(on_disk, spot) < 0.1, "saving the scene keeps the painted map in the ground")

	# A kind with no name yet, the «Kind» brush, and the menu.
	var look := GrassLook.new()
	var blade := GrassMesh.new()
	blade.weight = 9.0
	var bush := GrassMesh.new()
	bush.mesh = SphereMesh.new()
	look.meshes = [blade, bush]
	field.look = look
	tool.call(&"edit", field)
	tool.set(&"kind_index", 1)
	tool.call(&"_set_tool", 4)
	_click(plugin, camera, middle, true)
	_click(plugin, camera, middle, false)
	_check(
		bush.map_name == &"kind_2" and field.ground.kind_maps.has(&"kind_2"),
		"the «Kind» brush names the kind and paints where it grows (%s)" % bush.map_name
	)
	await _frames(3)
	await _editor_undo()
	_check(bush.map_name == &"" and not field.ground.kind_maps.has(&"kind_2"), "Ctrl+Z: no name, no map")
	tool.call(&"_set_tool", 2)
	tool.set(&"height", 0.4)
	tool.call(&"_on_menu", 10)
	var size_map := field.ground.export_map(GrassGround.SIZE)
	_check(
		size_map != null and absf(size_map.get_pixel(3, 3).r - 0.2) < 0.01,
		"GrassKit ▸ Fill the size map: the Height brush's value everywhere"
	)
	tool.call(&"_on_menu", 11)
	_check(field.ground.size_texture == null, "GrassKit ▸ Clear the size map")
	await _editor_undo()
	_check(field.ground.size_texture != null, "Ctrl+Z: back")
	var colour := field.ground.color_texture
	await tool.call(&"_bake_colour")
	_check(
		field.ground.color_texture == colour and not field.ground_bake_view and field.visible,
		"GrassKit ▸ Bake ground colour headless: nothing baked, nothing left hidden (it needs a window)"
	)

	# Handles.
	var gizmos: EditorNode3DGizmoPlugin = plugin.get(&"_gizmos")
	var area := field.ground.area
	var narrower := Rect2(area.position, area.size - Vector2(20, 0))
	gizmos.get(&"_dragging")[field] = narrower
	gizmos._commit_handle(field.get_gizmos()[0], 1, false, area, false)
	_check(
		field.ground.area == narrower and _density(field.ground, spot) < 0.1,
		"dragging the area's east side in: the painted path stays where it was"
	)
	_check(not field.ground.has_ground(Vector2(area.end.x - 10, 0)), "no ground past the new side")
	gizmos.get(&"_dragging")[field] = area
	gizmos._commit_handle(field.get_gizmos()[0], 1, false, narrower, false)
	_check(
		field.ground.area == area and field.ground.has_ground(Vector2(area.end.x - 10, 0)),
		"and out again: the new part is baked"
	)
	await _editor_undo()
	await _editor_undo()
	_check(field.ground.area == area and _density(field.ground, spot) < 0.1, "Ctrl+Z twice: the area as it was")
	var old_radius := clear.radius
	clear.radius = old_radius + 2.0
	gizmos._commit_handle(clear.get_gizmos()[0], 0, false, old_radius, false)
	await _editor_undo()
	_check(is_equal_approx(clear.radius, old_radius), "a clearing's radius handle drags and undoes")

	# A new field, and a preset.
	var fresh := GrassField3D.new()
	fresh.name = "Fresh"
	root.add_child(fresh)
	fresh.owner = root
	await _frames(5)
	_check(
		fresh.ground != null and fresh.look != null and fresh.quality != null and fresh.wind != null,
		"a field added to the scene sets itself up"
	)
	_check(
		fresh.ground.area.encloses(Rect2(-79, -79, 158, 158)) and fresh.ground.data != null,
		"fitted to the hills and baked (%s)" % fresh.ground.area
	)
	fresh.queue_free()
	var density := field.quality.density
	var bias := field.quality.lod_bias
	var gi := field.quality.gi_mode
	field.quality.lod_bias = 0.25
	field.quality.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	field.quality.low_button.call()
	_check(field.quality.density == GrassQuality.preset(GrassQuality.Level.LOW).density, "the quality's Low button")
	_check(
		field.quality.lod_bias == 0.25 and field.quality.gi_mode == GeometryInstance3D.GI_MODE_STATIC,
		"the Low button leaves the level of detail bias and the GI mode as they were"
	)
	await _editor_undo()
	_check(field.quality.density == density, "Ctrl+Z: the quality as it was")
	field.quality.lod_bias = bias
	field.quality.gi_mode = gi
	await _crown(root)
	await _crown_models(root)
	GrassField3D.draw_anywhere = false
	_remove_past_runs()
	print("EDITOR CHECK PASS" if _fails == 0 else "EDITOR CHECK FAIL: %d" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)


# The folders of the runs before this one, removed once this run has saved for the last time: the
# editor loads a past run's files when it starts (it updates the files that run saved), and a save
# after their folder is gone would try to write them there.
func _remove_past_runs() -> void:
	for old in DirAccess.get_directories_at(FOLDER):
		if FOLDER.path_join(old) != _copy.get_base_dir():
			_remove(FOLDER.path_join(old))


## A tree of leaf cards drawn with a crown material kept in its own file, added to the open scene.
func _crown_tree(root: Node) -> MeshInstance3D:
	var grove := load(GROVE) as GDScript
	var cards: ArrayMesh = grove.call(&"card_crown", 80, Vector3(0, 3, 0), Vector3(2.4, 2.0, 2.4), 0.85, 5)
	var path := _copy.get_base_dir().path_join("leaves.tres")
	var fresh := ShaderMaterial.new()
	fresh.shader = load(LEAF_SHADER) as Shader
	fresh.set_shader_parameter(&"albedo_texture", load("res://addons/grass_kit/examples/wind_3d/leaves.png"))
	ResourceSaver.save(fresh, path)
	var tree := MeshInstance3D.new()
	tree.name = "Tree"
	tree.mesh = cards
	tree.material_override = load(path) as ShaderMaterial
	tree.position = Vector3(6, float(root.get_node("Hills").call(&"height_at", 6.0, 20.0)), 20)
	root.add_child(tree)
	tree.owner = root
	return tree


func _find_button(node: Node, text: String) -> Button:
	if node is Button and (node as Button).text == text:
		return node as Button
	for child in node.get_children():
		var found := _find_button(child, text)
		if found != null:
			return found
	return null


func _crown(root: Node) -> void:
	var tree := _crown_tree(root)
	var material := tree.material_override as ShaderMaterial
	var bare := MeshInstance3D.new()
	bare.mesh = BoxMesh.new()
	root.add_child(bare)
	bare.owner = root
	EditorInterface.edit_node(bare)
	await _frames(5)
	_check(
		_find_button(EditorInterface.get_inspector(), "Fit crown") == null,
		"a mesh with no crown material: no «Fit crown»"
	)
	EditorInterface.edit_node(tree)
	await _frames(5)
	var button := _find_button(EditorInterface.get_inspector(), "Fit crown")
	_check(button != null, "a tree drawn with a crown material: «Fit crown» on top of its inspector")
	if button == null:
		return
	_check(GrassCrown.box_of(material).size == Vector3.ZERO, "before it, no crown")
	button.pressed.emit()
	await _frames(3)
	var box := GrassCrown.box_of(material)
	_check(
		box.size != Vector3.ZERO and box.is_equal_approx(GrassCrown.measure(tree.mesh)),
		"«Fit crown» fits the crown to the leaves (%s)" % box
	)
	await _editor_undo()
	_check(GrassCrown.box_of(material).size == Vector3.ZERO, "Ctrl+Z: no crown")
	await _editor_redo()
	_check(GrassCrown.box_of(material).is_equal_approx(box), "Ctrl+Shift+Z: fitted again")
	var gizmos: EditorNode3DGizmoPlugin = _grass_plugin().get(&"_crown_gizmos")
	_check(
		not (gizmos.call(&"lines_of", tree) as PackedVector3Array).is_empty(),
		"the crown's rings are drawn while the tree is selected"
	)
	_save_edited_scene()
	await _frames(3)
	var on_disk := ResourceLoader.load(material.resource_path, "", ResourceLoader.CACHE_MODE_IGNORE) as ShaderMaterial
	_check(
		on_disk != null and GrassCrown.box_of(on_disk).is_equal_approx(box),
		(
			"saving the scene keeps it in the material's file (%s)"
			% (GrassCrown.box_of(on_disk) if on_disk != null else null)
		)
	)
	EditorInterface.edit_node(bare)
	await _frames(3)
	_check((gizmos.call(&"lines_of", tree) as PackedVector3Array).is_empty(), "another node selected: no rings")


## The model of a tree as an artist exports it (leaf cards with a standard material named Foliage),
## written as a .glb whose import settings give the leaves a crown material file of their own
## (Use External), and imported.
func _oak_glb(folder: String) -> String:
	var grove := load(GROVE) as GDScript
	var cards: ArrayMesh = grove.call(&"card_crown", 60, Vector3(0, 3, 0), Vector3(2.0, 1.8, 2.0), 0.8, 9)
	var standard := StandardMaterial3D.new()
	standard.resource_name = "Foliage"
	cards.surface_set_material(0, standard)
	var model := Node3D.new()
	model.name = "Oak"
	var leaves := MeshInstance3D.new()
	leaves.name = "Leaves"
	leaves.mesh = cards
	model.add_child(leaves)
	leaves.owner = model
	var glb := folder.path_join("oak.glb")
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	document.append_from_scene(model, state)
	document.write_to_filesystem(state, glb)
	model.free()
	var external := folder.path_join("oak_leaves.tres")
	var material := ShaderMaterial.new()
	material.shader = load(LEAF_SHADER) as Shader
	ResourceSaver.save(material, external)
	var settings := FileAccess.open(glb + ".import", FileAccess.WRITE)
	settings.store_string(
		(
			(
				'[remap]\n\nimporter="scene"\nimporter_version=1\ntype="PackedScene"\n\n[deps]\n\nsource_file="%s"\n\n'
				+ '[params]\n\n_subresources={\n"materials": {\n"Foliage": {\n"use_external/enabled": true,\n'
				+ '"use_external/path": "%s"\n}\n}\n}\n'
			)
			% [glb, external]
		)
	)
	settings.close()
	return glb


## A tree scene with its crown material built into it (not a file of its own).
func _bush_scene(folder: String) -> String:
	var grove := load(GROVE) as GDScript
	var bush := Node3D.new()
	bush.name = "Bush"
	var leaves := MeshInstance3D.new()
	leaves.name = "Leaves"
	leaves.mesh = grove.call(&"card_crown", 30, Vector3(0, 0.8, 0), Vector3(1.4, 1.0, 1.4), 0.5, 4)
	var built_in := ShaderMaterial.new()
	built_in.shader = load(LEAF_SHADER) as Shader
	built_in.resource_name = "Bush leaves"
	leaves.material_override = built_in
	bush.add_child(leaves)
	leaves.owner = bush
	var packed := PackedScene.new()
	packed.pack(bush)
	var path := folder.path_join("bush.tscn")
	ResourceSaver.save(packed, path)
	bush.free()
	return path


func _scan() -> void:
	EditorInterface.get_resource_filesystem().scan()
	await _frames(5)
	for i in 600:
		if not EditorInterface.get_resource_filesystem().is_scanning():
			break
		await _frames(1)
	await _frames(10)


func _instance(root: Node, path: String, at: Vector3) -> Node3D:
	var node := (load(path) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	root.add_child(node)
	node.owner = root
	node.position = at
	return node


func _crown_label(button: Button) -> String:
	return (button.get_parent().get_child(1) as Label).text


func _crown_models(root: Node) -> void:
	var folder := _copy.get_base_dir()
	var glb := _oak_glb(folder)
	var bush_path := _bush_scene(folder)
	await _scan()
	_check(load(glb) is PackedScene, "the .glb imported")
	if not load(glb) is PackedScene:
		return
	var oak := _instance(root, glb, Vector3(-6, float(root.get_node("Hills").call(&"height_at", -6.0, 20.0)), 20))
	var inner := oak.find_children("*", "MeshInstance3D", true, false)
	_check(inner.size() == 1, "the model's leaves inside its instance")
	var leaves := inner[0] as MeshInstance3D
	var materials := GrassCrown.materials_of(leaves).keys()
	_check(
		materials.size() == 1 and (materials[0] as Resource).resource_path == folder.path_join("oak_leaves.tres"),
		"its leaves drawn with their own material file (Use External)"
	)
	if materials.size() != 1:
		return
	var material := materials[0] as ShaderMaterial
	EditorInterface.edit_node(oak)
	await _frames(5)
	var button := _find_button(EditorInterface.get_inspector(), "Fit crown")
	_check(button != null, "the model's instance: «Fit crown» on its root")
	if button == null:
		return
	button.pressed.emit()
	await _frames(3)
	var box := GrassCrown.box_of(material)
	_check(
		box.size != Vector3.ZERO and box.is_equal_approx(GrassCrown.measure(leaves.mesh)),
		"it fits the leaves inside (%s)" % box
	)
	var gizmos: EditorNode3DGizmoPlugin = _grass_plugin().get(&"_crown_gizmos")
	_check(
		not (gizmos.call(&"lines_of", leaves) as PackedVector3Array).is_empty(),
		"the rings of the leaves inside are drawn while the root is selected"
	)
	var rings := gizmos.get(&"_rings") as StandardMaterial3D
	_check(
		rings != null and rings.no_depth_test and rings.albedo_color == gizmos.get(&"COLOR"),
		"in their own colour, on top: not the grey the editor gives what is inside an instance"
	)
	var history := EditorInterface.get_editor_undo_redo()
	_check(
		(
			history.history_changed.is_connected(Callable(gizmos, &"refresh"))
			and history.version_changed.is_connected(Callable(gizmos, &"refresh"))
		),
		"the rings are redrawn when a crown is fitted, undone or redone"
	)
	await _editor_undo()
	_check(GrassCrown.box_of(material).size == Vector3.ZERO, "Ctrl+Z: no crown")
	button = _find_button(EditorInterface.get_inspector(), "Fit crown")
	_check(button != null and _crown_label(button).contains("no crown yet"), "and the inspector says so")
	_check((gizmos.call(&"lines_of", leaves) as PackedVector3Array).is_empty(), "and no rings")
	await _editor_redo()
	_save_edited_scene()
	await _frames(3)
	var on_disk := ResourceLoader.load(material.resource_path, "", ResourceLoader.CACHE_MODE_IGNORE) as ShaderMaterial
	_check(
		on_disk != null and GrassCrown.box_of(on_disk).is_equal_approx(box),
		(
			"saving the scene keeps it in the leaves' material file (%s)"
			% (GrassCrown.box_of(on_disk) if on_disk != null else null)
		)
	)
	var inspector: EditorInspectorPlugin = _grass_plugin().get(&"_crown_inspector")
	var embedded := ShaderMaterial.new()
	embedded.resource_path = glb + "::ShaderMaterial_check"
	_check(
		str(inspector.call(&"not_kept", embedded, _copy)).contains("imported oak.glb"),
		"a crown material inside the imported model: it says it would not be kept"
	)
	embedded.resource_path = ""
	var bush := _instance(
		root, bush_path, Vector3(-3, float(root.get_node("Hills").call(&"height_at", -3.0, 20.0)), 20)
	)
	var built_in := bush.get_node("Leaves").get(&"material_override") as ShaderMaterial
	EditorInterface.edit_node(bush)
	await _frames(5)
	button = _find_button(EditorInterface.get_inspector(), "Fit crown")
	_check(
		button != null and _crown_label(button).contains("bush.tscn"),
		"a tree scene with its material built in: the inspector says where it lives"
	)
	if button == null:
		return
	button.pressed.emit()
	await _frames(3)
	_check(GrassCrown.box_of(built_in).size == Vector3.ZERO, "and «Fit crown» leaves it alone")
	_check(
		_crown_label(button).contains("left alone: it lives inside bush.tscn"), "saying why (%s)" % _crown_label(button)
	)
	await _crown_in_a_mesh_file(root, folder)
	# Two trees selected together: one button for both.
	var selection := EditorInterface.get_selection()
	selection.clear()
	selection.add_node(oak)
	selection.add_node(bush)
	await _frames(10)
	var edited := EditorInterface.get_inspector().get_edited_object()
	_check(
		(
			edited != null
			and edited.get_class() == "MultiNodeEdit"
			and _find_button(EditorInterface.get_inspector(), "Fit crown") != null
		),
		"two trees selected together: «Fit crown» for both"
	)


## A tree whose leaf material is built into its mesh's own file (a .tres): «Fit crown» fits it, and
## saving the scene keeps it in that file.
func _crown_in_a_mesh_file(root: Node, folder: String) -> void:
	var grove := load(GROVE) as GDScript
	var cards: ArrayMesh = grove.call(&"card_crown", 40, Vector3(0, 2, 0), Vector3(1.6, 1.4, 1.6), 0.6, 3)
	var built_in := ShaderMaterial.new()
	built_in.shader = load(LEAF_SHADER) as Shader
	cards.surface_set_material(0, built_in)
	var path := folder.path_join("birch_cards.tres")
	ResourceSaver.save(cards, path)
	var birch := MeshInstance3D.new()
	birch.name = "Birch"
	birch.mesh = load(path) as Mesh
	birch.position = Vector3(-9, float(root.get_node("Hills").call(&"height_at", -9.0, 20.0)), 20)
	root.add_child(birch)
	birch.owner = root
	var material := birch.mesh.surface_get_material(0) as ShaderMaterial
	_check(
		material.resource_path.begins_with(path + "::"),
		"a leaf material built into the mesh's file (%s)" % material.resource_path
	)
	EditorInterface.edit_node(birch)
	await _frames(5)
	var button := _find_button(EditorInterface.get_inspector(), "Fit crown")
	_check(button != null and not _crown_label(button).contains("left alone"), "«Fit crown» does not leave it alone")
	if button == null:
		return
	button.pressed.emit()
	await _frames(3)
	var box := GrassCrown.box_of(material)
	_check(box.size != Vector3.ZERO, "it fits it (%s)" % box)
	_save_edited_scene()
	await _frames(3)
	var on_disk := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as Mesh
	var kept := GrassCrown.box_of(on_disk.surface_get_material(0)) if on_disk != null else AABB()
	_check(kept.is_equal_approx(box), "saving the scene keeps it in the mesh's file (%s)" % kept)


func _shots(folder: String) -> void:
	await _frames(30)
	var root := await _open_copy()
	var field := _field(root)
	await get_tree().physics_frame
	field.bake_button.call()
	var viewport := EditorInterface.get_editor_viewport_3d(0)
	var camera := viewport.get_camera_3d()
	camera.global_transform = Transform3D(Basis.looking_at(Vector3(-0.5, -0.45, -1.0)), Vector3(12, 14, 28))
	EditorInterface.edit_node(root.find_children("*", "GrassClear3D", true, false)[0])
	await _frames(90)
	viewport.get_texture().get_image().save_png(folder.path_join("editor_3d.png"))
	# Painting: the field selected, the «Grass» brush up over the painted path.
	var plugin := _grass_plugin()
	var tool: Node = plugin.get(&"_tool")
	EditorInterface.edit_node(field)
	await _frames(10)
	tool.call(&"_set_tool", 1)
	camera.global_transform = Transform3D(Basis.looking_at(Vector3(0.2, -0.7, -1.0)), Vector3(-10, 22, 48))
	await _frames(20)
	_move(plugin, camera, Vector2(viewport.size) * Vector2(0.45, 0.55))
	await _frames(60)
	viewport.get_texture().get_image().save_png(folder.path_join("editor_paint.png"))
	get_tree().root.get_texture().get_image().save_png(folder.path_join("editor_window.png"))
	# Bake ground colour from the menu, and its undo.
	print("SHOTS colour bake")
	await tool.call(&"_bake_colour")
	var baked := field.ground.color_texture
	print("%s Bake ground colour makes the colour map" % ("PASS" if baked is GrassMap else "FAIL"))
	await _editor_undo()
	print("%s Ctrl+Z: the colour map as it was" % ("PASS" if field.ground.color_texture != baked else "FAIL"))
	await _editor_redo()
	field.look = root.get(&"flowers")
	tool.call(&"edit", field)
	tool.set(&"kind_index", 1)
	tool.call(&"_set_tool", 4)
	await _frames(60)
	viewport.get_texture().get_image().save_png(folder.path_join("editor_kind.png"))
	print("SHOTS crown")
	# A tree's crown: «Fit crown» pressed, the tree selected, its crown drawn.
	var tree := _crown_tree(root)
	EditorInterface.edit_node(tree)
	await _frames(10)
	var button := _find_button(EditorInterface.get_inspector(), "Fit crown")
	if button != null:
		button.pressed.emit()
	camera.global_transform = Transform3D(
		Basis.looking_at(Vector3(-0.3, -0.1, -1.0)), tree.position + Vector3(2.5, 3.5, 9)
	)
	await _frames(60)
	viewport.get_texture().get_image().save_png(folder.path_join("editor_crown.png"))
	get_tree().root.get_texture().get_image().save_png(folder.path_join("editor_crown_window.png"))
	# A model (.glb) instanced: «Fit crown» on the instance's root, the leaves inside drawn with rings.
	print("SHOTS glb")
	var glb := _oak_glb(_copy.get_base_dir())
	await _scan()
	if load(glb) is PackedScene:
		var oak := _instance(root, glb, tree.position + Vector3(-4, 0, 0))
		EditorInterface.edit_node(oak)
		await _frames(10)
		button = _find_button(EditorInterface.get_inspector(), "Fit crown")
		if button != null:
			button.pressed.emit()
		camera.global_transform = Transform3D(
			Basis.looking_at(Vector3(0.2, -0.1, -1.0)), oak.position + Vector3(-1.5, 3.5, 9)
		)
		await _frames(60)
		get_tree().root.get_texture().get_image().save_png(folder.path_join("editor_crown_glb_window.png"))
	print("SHOTS done")
	_remove_past_runs()
	get_tree().quit(0)
