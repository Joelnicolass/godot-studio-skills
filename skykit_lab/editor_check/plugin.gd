@tool
extends EditorPlugin

## Checks SkyKit in the real editor, with a window (the sky in the 3D view needs a display): the classes and their
## icons, the shader globals in Project Settings, the example opened as a person would (no warnings, the sky drawn
## through the RenderingServer, the Environment resource untouched), the inspector (the fields and the Bake button),
## the hour scrubbed in the inspector turning the sun and undone with the shortcut, the hour standing still in the
## editor, preview_in_editor, Bake, a scene saved meanwhile carrying none of the sky's runtime state, the kit's
## recipe and palette warned about once that scene is out of the kit and no more after Make Unique (Recursive) from
## the inspector's menu, and a new composer and day cycle each getting their own copy of the default recipe and
## palette. It does nothing at all unless the
## editor was started with `--skykit-editor-check`:
##   godot --editor --path skykit_lab -- --skykit-editor-check
## It prints one PASS or FAIL line per check, then SKYKIT EDITOR CHECK PASS (n) or FAIL: k of n, and exits with 0 or
## 1. It never saves the example, a recipe or a palette: the saves go to res://editor_check/tmp, deleted at the end.

const ARG := "--skykit-editor-check"
const TMP := "res://editor_check/tmp"
const EXAMPLE := "res://addons/sky_kit/examples/minimal/minimal.tscn"
const RECIPE := "res://addons/sky_kit/recipes/clear_day.tres"
const PALETTE := "res://addons/sky_kit/palettes/earth.tres"
const ICONS := "res://addons/sky_kit/icons/"
const KIT_FILES := preload("res://addons/sky_kit/core/sky_kit_files.gd")
const MAKE_UNIQUE := "Make Unique (Recursive)"
const CLASSES := {
	&"SkyComposer": ["Node", "sky_composer.svg"],
	&"SkyDayCycle": ["Node", "sky_day_cycle.svg"],
	&"SkyWeather": ["Node", "sky_weather.svg"],
	&"SkyCloudShadows": ["Node", "sky_cloud_shadows.svg"],
	&"SkyCloudBuffer": ["Node", "sky_cloud_buffer.svg"],
	&"SkyCloudPass": ["Node", "sky_cloud_pass.svg"],
	&"SkyCloudPuffs3D": ["Node3D", "sky_cloud_puffs_3d.svg"],
	&"SkyRecipe": ["Resource", "sky_recipe.svg"],
	&"SkyPalette": ["Resource", "sky_palette.svg"],
	&"SkyPuffProfile": ["Resource", "sky_puff_profile.svg"],
	&"SkyLayer": ["Resource", "sky_layer.svg"],
	&"SkyGradient": ["SkyLayer", "sky_gradient.svg"],
	&"SkyAtmosphere": ["SkyLayer", "sky_atmosphere.svg"],
	&"SkyPanorama": ["SkyLayer", "sky_panorama.svg"],
	&"SkySpace": ["SkyLayer", "sky_space.svg"],
	&"SkySun": ["SkyLayer", "sky_sun.svg"],
	&"SkyMoon": ["SkyLayer", "sky_moon.svg"],
	&"SkyStars": ["SkyLayer", "sky_stars.svg"],
	&"SkyAurora": ["SkyLayer", "sky_aurora.svg"],
	&"SkyPlanet": ["SkyLayer", "sky_planet.svg"],
	&"SkyClouds": ["SkyLayer", "sky_clouds.svg"],
	&"SkyVolumetric": ["SkyLayer", "sky_volumetric.svg"],
	&"SkyHills": ["SkyLayer", "sky_hills.svg"],
	&"SkyHaze": ["SkyLayer", "sky_haze.svg"],
	&"SkyRays": ["SkyLayer", "sky_rays.svg"],
	&"SkyLightning": ["SkyLayer", "sky_lightning.svg"],
	&"SkyClock": ["RefCounted", ""],
	&"SkyAir": ["RefCounted", ""],
	&"SkyForecast": ["RefCounted", ""],
	&"SkyPuffField": ["RefCounted", ""],
	&"SkyGlobals": ["RefCounted", ""],
}
const TIMEOUT_SECONDS := 150.0

var _passes := 0
var _fails := 0
var _done := false
var _on_disk := {}


func _enter_tree() -> void:
	if not OS.get_cmdline_user_args().has(ARG):
		return
	_run.call_deferred()


func _run() -> void:
	get_tree().create_timer(TIMEOUT_SECONDS).timeout.connect(_on_timeout)
	await _frames(30)
	for path: String in [EXAMPLE, RECIPE, PALETTE]:
		_on_disk[path] = FileAccess.get_file_as_string(path)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TMP))
	_check_the_classes()
	_check_the_globals()
	await _check_example()
	for path: String in _on_disk:
		_check("j: %s on disk is untouched" % path.get_file(), FileAccess.get_file_as_string(path) == _on_disk[path])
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
		print("SKYKIT EDITOR CHECK PASS (%d)" % total)
	else:
		print("SKYKIT EDITOR CHECK FAIL: %d of %d" % [_fails, total])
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
			_check("a: %s has its icon" % kit_class, not found.is_empty() and found["icon"] == ICONS + icon)


func _check_the_globals() -> void:
	var missing: Array[String] = []
	for name: StringName in SkyGlobals.ALL:
		if not ProjectSettings.has_setting("shader_globals/" + name):
			missing.append(name)
	_check(
		"a: every SkyKit global is in Project Settings > Shader Globals (%s missing)" % ", ".join(missing),
		missing.is_empty()
	)


func _check_example() -> void:
	EditorInterface.open_scene_from_path(EXAMPLE)
	await _frames(20)
	EditorInterface.set_main_screen_editor("3D")
	await _frames(20)
	var root := EditorInterface.get_edited_scene_root()
	var composer := root.get_node_or_null(^"SkyComposer") as SkyComposer
	var cycle := root.get_node_or_null(^"SkyDayCycle") as SkyDayCycle
	var sun := root.get_node_or_null(^"Sun") as DirectionalLight3D
	_check(
		"b: the example has its composer, its day cycle and its sun", composer != null and cycle != null and sun != null
	)
	if composer == null or cycle == null or sun == null:
		return
	_check(
		"b: the composer has no warnings: %s" % composer._get_configuration_warnings(),
		composer._get_configuration_warnings().is_empty()
	)
	_check(
		"b: the day cycle has no warnings: %s" % cycle._get_configuration_warnings(),
		cycle._get_configuration_warnings().is_empty()
	)
	var env := composer.environment()
	_check("b: the sky is drawn through the RenderingServer", composer._attached and composer._env == env)
	_check("b: the Environment resource keeps no sky of its own", env != null and env.sky == null)
	_check(
		"b: the composer draws the recipe's shader",
		composer.material().shader != null and composer.material().shader.code.contains("skykit_atmosphere_draw")
	)
	_check(
		"b: the cycle follows the example's sun and the composer follows the cycle",
		cycle.sun_light() == sun and composer.sun_light() == sun
	)
	_check("b: and the composer's moon is the cycle's", composer.moon_light() == cycle.moon and cycle.moon != null)
	_check(
		"b: the sun light points where the clock says", sun.global_basis.z.angle_to(cycle.clock.sun_direction()) < 1e-3
	)

	await _select(composer)
	for property_name: StringName in [
		&"recipe",
		&"sun",
		&"moon",
		&"world_environment",
		&"preview_in_editor",
		&"bake_path",
		&"time_scale",
		&"animate_in_editor",
		&"wind",
		&"reflections_every",
		&"reflections_size",
		&"reflections_mode",
	]:
		_check("c: the composer's inspector shows %s" % property_name, _property(property_name) != null)
	_check("c: the composer's inspector shows the Bake button", _button("Bake to files") != null)
	await _set_in_inspector(composer, &"preview_in_editor", false)
	await _frames(3)
	_check("e: preview off: the sky is given back", not composer._attached)
	await _editor_undo()
	await _frames(5)
	_check("e: undo with the shortcut: drawn again", composer.preview_in_editor and composer._attached)
	await _set_in_inspector(composer, &"bake_path", TMP + "/baked_sky.gdshader")
	var bake := _button("Bake to files")
	if bake != null:
		bake.pressed.emit()
		await _frames(10)
	var baked := FileAccess.get_file_as_string(TMP + "/baked_sky.gdshader")
	_check("f: Bake writes the shader", baked == composer.material().shader.code)
	var baked_material := (
		ResourceLoader.load(TMP + "/baked_sky.tres", "", ResourceLoader.CACHE_MODE_IGNORE) as ShaderMaterial
	)
	_check(
		"f: and its material, with the values",
		baked_material != null and baked_material.get_shader_parameter(&"atmosphere_sun_intensity") != null
	)

	await _select(cycle)
	for property_name: StringName in [
		&"palette",
		&"hour",
		&"running",
		&"day_length",
		&"sun",
		&"moon",
		&"world_environment",
		&"sun_energy",
		&"moon_energy",
		&"light_step",
		&"latitude",
		&"season",
		&"north",
		&"moon_start",
		&"month_days",
		&"weather",
		&"overcast_light",
		&"overcast_color",
		&"storm_fog",
	]:
		_check("c: the day cycle's inspector shows %s" % property_name, _property(property_name) != null)
	var hour_before := cycle.hour
	await _frames(30)
	_check("d: the hour stands still in the editor", is_equal_approx(cycle.hour, hour_before))
	var basis_before := sun.global_basis
	await _set_in_inspector(cycle, &"hour", 8.0)
	await _frames(3)
	_check(
		"d: an hour scrubbed in the inspector turns the sun",
		is_equal_approx(cycle.hour, 8.0) and not sun.global_basis.is_equal_approx(basis_before)
	)
	_check("d: to where the clock says", sun.global_basis.z.angle_to(cycle.clock.sun_direction()) < 1e-3)
	var copy := TMP + "/minimal_copy.tscn"
	EditorInterface.save_scene_as(copy, false)
	await _frames(5)
	var saved := FileAccess.get_file_as_string(copy)
	_check(
		"g: a copy saved meanwhile has the composer and the cycle at 8:00",
		saved.contains("sky_composer.gd") and saved.contains("hour = 8.0")
	)
	_check(
		"g: and none of the sky's runtime state (no ShaderMaterial, no Sky)",
		not saved.contains("ShaderMaterial") and not saved.contains('type="Sky"')
	)
	# Saved out of the kit, the scene is a game's: the kit's recipe and palette there are warned about.
	_check(
		"g: saved out of the kit, the composer warns about the kit's recipe (%s)" % root.scene_file_path,
		"\n".join(composer._get_configuration_warnings()).contains("clear_day.tres")
	)
	_check(
		"g: and the day cycle about the kit's palette",
		"\n".join(cycle._get_configuration_warnings()).contains("earth.tres")
	)
	await _editor_undo()
	await _frames(3)
	_check(
		"d: undo with the shortcut: the hour and the sun are back",
		is_equal_approx(cycle.hour, hour_before) and sun.global_basis.z.angle_to(cycle.clock.sun_direction()) < 1e-3
	)
	await _check_made_unique(composer, cycle)
	await _check_new_nodes(root)


# The fix the warning gives, done as a person does it: Make Unique (Recursive) from the inspector's menu for the
# recipe and the palette. The warning goes, the copy has its own parts, and its layers still reach the sky.
func _check_made_unique(composer: SkyComposer, cycle: SkyDayCycle) -> void:
	await _select(composer)
	_check("i: the recipe's menu has Make Unique (Recursive)", await _pick_in_menu(&"recipe", MAKE_UNIQUE))
	await _frames(5)
	var recipe := composer.recipe
	_check(
		"i: the composer's recipe is a copy with layers of its own",
		recipe != SkyComposer.DEFAULT_RECIPE and KIT_FILES.file_in(recipe).is_empty() and not recipe.layers.is_empty()
	)
	_check(
		"i: no warning about the kit's recipe: %s" % composer._get_configuration_warnings(),
		not "\n".join(composer._get_configuration_warnings()).contains("clear_day.tres")
	)
	var code := composer.material().shader.code
	var last := recipe.layers[recipe.layers.size() - 1]
	last.enabled = false
	await _frames(5)
	_check("i: a layer of the copy still reaches the sky", composer.material().shader.code != code)
	last.enabled = true
	await _select(cycle)
	_check("i: the palette's menu has Make Unique (Recursive)", await _pick_in_menu(&"palette", MAKE_UNIQUE))
	await _frames(5)
	_check(
		"i: the day cycle's palette is a copy, and no warning: %s" % cycle._get_configuration_warnings(),
		(
			cycle.palette != SkyDayCycle.DEFAULT_PALETTE
			and KIT_FILES.file_in(cycle.palette).is_empty()
			and not "\n".join(cycle._get_configuration_warnings()).contains("earth.tres")
		)
	)
	await _editor_undo()
	await _editor_undo()
	await _frames(3)


# A composer and a day cycle made in the editor (no owner yet) get their own copy of the defaults, so editing them
# never edits the kit's files.
func _check_new_nodes(root: Node) -> void:
	var composer := SkyComposer.new()
	var cycle := SkyDayCycle.new()
	root.add_child(composer)
	root.add_child(cycle)
	await _frames(5)
	_check("h: a new composer gets a recipe", composer.recipe != null)
	_check(
		"h: its own copy of clear_day",
		(
			composer.recipe != null
			and composer.recipe != SkyComposer.DEFAULT_RECIPE
			and composer.recipe.resource_path.is_empty()
			and composer.recipe.layers.size() == SkyComposer.DEFAULT_RECIPE.layers.size()
		)
	)
	_check(
		"h: a new day cycle gets its own copy of earth",
		(
			cycle.palette != null
			and cycle.palette != SkyDayCycle.DEFAULT_PALETTE
			and cycle.palette.resource_path.is_empty()
		)
	)
	_check("h: a second composer is warned about", not composer._get_configuration_warnings().is_empty())
	root.remove_child(composer)
	root.remove_child(cycle)
	composer.free()
	cycle.free()
	await _frames(3)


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
# Picks `item` (its English text) in the menu of the resource the inspector shows for `name`, as a person does: the
# picker's menu button, then the item, in the editor's language.
func _pick_in_menu(name: StringName, item: String) -> bool:
	var property := _property(name)
	if property == null:
		return false
	var pickers := _every_child(property).filter(func(n: Node) -> bool: return n is EditorResourcePicker)
	if pickers.is_empty():
		return false
	var picker := pickers[0] as EditorResourcePicker
	var buttons := _every_child(picker).filter(func(n: Node) -> bool: return n is Button)
	if buttons.is_empty():
		return false
	(buttons[buttons.size() - 1] as Button).pressed.emit()
	await _frames(3)
	var menus := _every_child(picker).filter(func(n: Node) -> bool: return n is PopupMenu)
	if menus.is_empty():
		return false
	var menu := menus[0] as PopupMenu
	var texts := [item, TranslationServer.get_or_add_domain(&"godot.editor").translate(item)]
	var seen: Array[String] = []
	for index in menu.item_count:
		seen.append(menu.get_item_text(index))
		if menu.get_item_text(index) in texts:
			menu.hide()
			menu.id_pressed.emit(menu.get_item_id(index))
			await _frames(3)
			# Make Unique (Recursive) asks first, with its parts listed: OK.
			for dialog in _every_child(picker).filter(func(n: Node) -> bool: return n is ConfirmationDialog):
				if (dialog as ConfirmationDialog).visible:
					(dialog as ConfirmationDialog).get_ok_button().pressed.emit()
			return true
	menu.hide()
	print("  the menu has: %s" % [seen])
	return false


# Every child of `node`, the editor's internal ones too, all the way down.
func _every_child(node: Node) -> Array[Node]:
	var out: Array[Node] = []
	for child in node.get_children(true):
		out.append(child)
		out.append_array(_every_child(child))
	return out


func _set_in_inspector(node: Node, name: StringName, value: Variant) -> void:
	var property := _property(name)
	if property == null:
		_check("the inspector shows %s" % name, false)
		return
	property.emit_changed(name, value)
	await _frames(5)
	if EditorInterface.get_inspector().get_edited_object() != node:
		await _select(node)


# Undo as a person does, with the editor's shortcut (calling UndoRedo.undo() on a history directly leaves the
# editor's own list behind).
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
