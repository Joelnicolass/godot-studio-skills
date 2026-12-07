@tool
extends Node

## Editor only: MistKit's mask brush in the 3D view while a MistField3D is selected.
##
## On top of the view: the «MistKit» menu (a new mask over the window or over the ground's
## colliders, fill, clear, import a grey image) and the «Mask» brush. Under the view: the brush's
## size, strength and falloff. The brush paints the field's [member MistField3D.mask] (a MistMap):
## where the mist can lie. The mist follows the brush as it paints (it fills in or clears at the
## field's refill speed), each stroke is one step of the editor's history, and the mask is saved in
## its own file next to the scene when the scene is saved.
##
## Over the view: left button paints, Ctrl (Cmd) + left button erases, [ and ] change the size, - and
## = the strength, Esc puts the brush down. A tablet pen's pressure scales the strength.

enum Item { NEW_WINDOW, NEW_GROUND, FILL = 10, CLEAR, IMPORT, SHOW = 20, HELP }

const SHORTCUTS := "Left button: paint · Ctrl (Cmd): erase · [ ]: size · - =: strength · Esc: put the brush down"
const OVERLAY_SHADER := preload("mist_mask_overlay.gdshader")
const EMBLEM := preload("res://addons/mist_kit/icons/mist_kit.svg")
const CIRCLE := 64
## Metres between the mask's texels when it is made.
const METRES_PER_TEXEL := 0.25
## Metres between the overlay's points over the ground.
const OVERLAY_STEP := 2.0

var field: MistField3D
var painting_on := false
var radius := 3.0
var strength := 0.5
var falloff := 0.5
var show_mask := true

var _top: HBoxContainer
var _bottom: HBoxContainer
var _menu: MenuButton
var _brush: Button
var _size: EditorSpinSlider
var _strength: EditorSpinSlider
var _falloff: EditorSpinSlider
var _erase: CheckBox
var _status: Label
var _file_dialog: EditorFileDialog

var _cursor_mesh := ImmediateMesh.new()
var _cursor_material := StandardMaterial3D.new()
var _cursor := RID()
var _overlay_mesh := ArrayMesh.new()
var _overlay_material := ShaderMaterial.new()
var _overlay := RID()
var _overlay_queued := false
# What the overlay was built for (the mask, its area, where the field was): it is built again when
# one of them changes.
var _overlay_for: Array = []
# Masks painted since the last save.
var _edited: Array[MistMap] = []

# The stroke being painted.
var _painting := false
var _before: Image
var _dirty := Rect2i()
var _last := Vector2.INF


func _init() -> void:
	_cursor_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_cursor_material.no_depth_test = true
	_cursor_material.render_priority = 1
	_overlay_material.shader = OVERLAY_SHADER


# The overlay follows a field dragged in the editor, a mask swapped in the inspector, an area that
# changed. Cheap checks a frame, and only while it shows.
func _process(_delta: float) -> void:
	if not painting_on or not show_mask or not is_instance_valid(field):
		return
	if _overlay_key() != _overlay_for:
		_queue_overlay()


func _overlay_key() -> Array:
	if not is_instance_valid(field) or field.mask == null:
		return []
	return [field.mask, field.mask.area, field.global_transform]


func _exit_tree() -> void:
	for rid in [_cursor, _overlay]:
		if rid.is_valid():
			RenderingServer.free_rid(rid)
	_cursor = RID()
	_overlay = RID()


## The top bar and the bottom bar, for the plugin to place in the 3D view (built on the first call).
func bars() -> Array[Control]:
	if _top == null:
		_load_settings()
		_build()
		set_visible(false)
	return [_top, _bottom]


## Starts editing `node` (null: none).
func edit(node: MistField3D) -> void:
	if _painting:
		_end_stroke()
	field = node
	_queue_overlay()
	_update_ui()


func set_visible(visible: bool) -> void:
	if _top == null:
		return
	_top.visible = visible
	_bottom.visible = visible
	if not visible:
		_set_brush(false)


## The 3D view's input while a field is selected: EditorPlugin.AFTER_GUI_INPUT_STOP when the brush
## took it.
func input(camera: Camera3D, event: InputEvent) -> int:
	if not is_instance_valid(field) or _top == null or not _top.visible or not painting_on:
		return EditorPlugin.AFTER_GUI_INPUT_PASS
	if event is InputEventKey:
		return _key(event as InputEventKey)
	if event is InputEventMouseMotion:
		return _motion(camera, event as InputEventMouseMotion)
	if event is InputEventMouseButton:
		return _button(camera, event as InputEventMouseButton)
	return EditorPlugin.AFTER_GUI_INPUT_PASS


## Writes the masks painted, filled, imported, undone or redone since the last save to their files
## (the plugin's _save_external_data).
func save_painted() -> void:
	for map: MistMap in _edited:
		var path := map.resource_path
		if map.image != null and not path.is_empty() and not path.contains("::"):
			ResourceSaver.save(map, path, ResourceSaver.FLAG_COMPRESS)
	_edited.clear()
	_update_status()


# --- painting ------------------------------------------------------------------------------------


func _motion(camera: Camera3D, motion: InputEventMouseMotion) -> int:
	# The button's release was lost (the window lost the focus mid-stroke): the stroke ends here.
	if _painting and (motion.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
		_end_stroke()
	var hit: Variant = _aim(camera, motion.position)
	_show_cursor(hit, _erasing(motion))
	if _painting and hit != null:
		_drag_to(_flat(hit), motion)
	return EditorPlugin.AFTER_GUI_INPUT_STOP if _painting else EditorPlugin.AFTER_GUI_INPUT_PASS


func _button(camera: Camera3D, button: InputEventMouseButton) -> int:
	if button.button_index != MOUSE_BUTTON_LEFT:
		return EditorPlugin.AFTER_GUI_INPUT_PASS
	if button.pressed:
		var hit: Variant = _aim(camera, button.position)
		if hit == null:
			return EditorPlugin.AFTER_GUI_INPUT_PASS
		if _begin_stroke():
			_dab(_flat(hit), button, 1.0)
		return EditorPlugin.AFTER_GUI_INPUT_STOP
	if _painting:
		_end_stroke()
		return EditorPlugin.AFTER_GUI_INPUT_STOP
	return EditorPlugin.AFTER_GUI_INPUT_PASS


func _key(key: InputEventKey) -> int:
	if not key.pressed or key.echo:
		return EditorPlugin.AFTER_GUI_INPUT_PASS
	match key.keycode:
		KEY_BRACKETLEFT:
			_set_setting(_size, "size", maxf(radius / 1.2, _size.min_value))
		KEY_BRACKETRIGHT:
			_set_setting(_size, "size", radius * 1.2)
		KEY_MINUS, KEY_KP_SUBTRACT:
			_set_setting(_strength, "strength", clampf(strength - 0.05, 0.01, 1.0))
		KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
			_set_setting(_strength, "strength", clampf(strength + 0.05, 0.01, 1.0))
		KEY_ESCAPE:
			_set_brush(false)
		_:
			return EditorPlugin.AFTER_GUI_INPUT_PASS
	return EditorPlugin.AFTER_GUI_INPUT_STOP


# Where the camera's ray at `at` meets the ground (the colliders on the field's ground_mask, or the
# field's plane), in the field's space; null when it misses.
func _aim(camera: Camera3D, at: Vector2) -> Variant:
	if not is_instance_valid(field) or not field.is_inside_tree():
		return null
	var from := camera.project_ray_origin(at)
	var toward := camera.project_ray_normal(at)
	var query := PhysicsRayQueryParameters3D.create(from, from + toward * camera.far, field.ground_mask)
	var hit := field.get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		return field.to_local(hit["position"] as Vector3)
	var plane := Plane(field.global_basis.y.normalized(), field.global_position)
	var crossing: Variant = plane.intersects_ray(from, toward)
	return field.to_local(crossing as Vector3) if crossing != null else null


static func _flat(local: Variant) -> Vector2:
	var at := local as Vector3
	return Vector2(at.x, at.z)


func _erasing(event: InputEventWithModifiers) -> bool:
	return event.is_command_or_control_pressed() != _erase.button_pressed


func _begin_stroke() -> bool:
	var map := field.mask
	if map == null or map.image == null:
		_say("Make a mask first: MistKit ▸ New mask.")
		return false
	_before = map.image.duplicate() as Image
	_dirty = Rect2i()
	_last = Vector2.INF
	_painting = true
	return true


func _drag_to(at: Vector2, event: InputEventMouseMotion) -> void:
	var pressure := event.pressure if event.pressure > 0.0 else 1.0
	if _last == Vector2.INF:
		_dab(at, event, pressure)
		return
	# Dabs a quarter of the brush apart along the way, so a fast stroke leaves no gaps.
	var spacing := maxf(radius * 0.25, 0.05)
	var gap := _last.distance_to(at)
	if gap < spacing:
		return
	var steps := floori(gap / spacing)
	var from := _last
	for k in range(1, steps + 1):
		_dab(from.lerp(at, float(k) / float(steps)), event, pressure)


func _dab(at: Vector2, event: InputEventWithModifiers, pressure: float) -> void:
	var changed := field.mask.paint(at, radius, strength * pressure, _erasing(event), falloff)
	if changed.has_area():
		_dirty = changed if not _dirty.has_area() else _dirty.merge(changed)
	_last = at


# One step of the editor's history: the texels the stroke changed, before and after.
func _end_stroke() -> void:
	_painting = false
	var map := field.mask if is_instance_valid(field) else null
	if map == null or not _dirty.has_area():
		return
	_remember("Paint mist mask", map, _before.get_region(_dirty), map.region(_dirty), _dirty.position)
	_before = null


# One step of the editor's history for a change already made to `map`: its texels at `at` were
# `before` and are `after`. Undoing and redoing it mark the mask as changed too, so it is saved.
func _remember(action: String, map: MistMap, before: Image, after: Image, at: Vector2i) -> void:
	var history := EditorInterface.get_editor_undo_redo()
	history.create_action(action, UndoRedo.MERGE_DISABLE, field)
	history.add_do_method(map, &"put", after, at)
	history.add_undo_method(map, &"put", before, at)
	history.add_do_method(self, &"_mark_edited", map)
	history.add_undo_method(self, &"_mark_edited", map)
	history.commit_action(false)
	_mark_edited(map)


func _mark_edited(map: MistMap) -> void:
	if not _edited.has(map):
		_edited.append(map)
	# The scene shows as changed, so saving it writes the mask too.
	EditorInterface.mark_scene_as_unsaved()
	_update_status()


# --- the menu ------------------------------------------------------------------------------------


func _on_menu(id: int) -> void:
	if not is_instance_valid(field):
		return
	match id:
		Item.NEW_WINDOW:
			var corner := field.patch.center - field.size * 0.5
			_new_mask(Rect2(corner, field.size))
		Item.NEW_GROUND:
			var area := _colliders_area()
			if not area.has_area():
				# CSG, a GridMap or a collision polygon is ground for the field, but has no shape to
				# measure here: the window it is.
				_say("No CollisionShape3D on the field's ground_mask in this scene: the mask covers the window.")
				area = Rect2(field.patch.center - field.size * 0.5, field.size)
			_new_mask(area)
		Item.FILL:
			_fill(1.0, "Fill mist mask")
		Item.CLEAR:
			_fill(0.0, "Clear mist mask")
		Item.IMPORT:
			if field.mask == null or field.mask.image == null:
				_say("Make a mask first: the image is laid over its area.")
				return
			_file_dialog.popup_file_dialog()
		Item.SHOW:
			show_mask = not show_mask
			_save_setting("show_mask", show_mask)
		Item.HELP:
			_say(SHORTCUTS)


# A new mask over `area` (the field's space), full, in its own file next to the scene: one step of
# the history.
func _new_mask(area: Rect2) -> void:
	var scene := EditorInterface.get_edited_scene_root()
	if scene == null or scene.scene_file_path.is_empty():
		_say("Save the scene first: the mask is kept next to it.")
		return
	var map := MistMap.new(area, METRES_PER_TEXEL, 1.0)
	var path := _free_path("%s_%s_mask.res" % [scene.scene_file_path.get_basename(), String(field.name).to_snake_case()])
	if ResourceSaver.save(map, path, ResourceSaver.FLAG_COMPRESS) != OK:
		_say("Could not write %s." % path)
		return
	map.take_over_path(path)
	# The FileSystem dock shows it. Undoing the new mask leaves the file (the scene stops using it).
	EditorInterface.get_resource_filesystem().update_file(path)
	var history := EditorInterface.get_editor_undo_redo()
	history.create_action("New mist mask", UndoRedo.MERGE_DISABLE, field)
	history.add_do_property(field, &"mask", map)
	history.add_undo_property(field, &"mask", field.mask)
	history.add_do_method(self, &"_queue_overlay")
	history.add_undo_method(self, &"_queue_overlay")
	history.commit_action()
	var texels := map.image.get_size()
	_say("New mask %s (%d × %d, %.1f × %.1f m)." % [path.get_file(), texels.x, texels.y, area.size.x, area.size.y])


func _fill(value: float, action: String) -> void:
	var map := field.mask
	if map == null or map.image == null:
		return
	var before := map.image.duplicate() as Image
	map.fill(value)
	_remember(action, map, before, map.image.duplicate() as Image, Vector2i.ZERO)


func _on_file(path: String) -> void:
	var map := field.mask if is_instance_valid(field) else null
	var image := Image.load_from_file(path)
	if map == null or map.image == null:
		_say("Make a mask first: the image is laid over its area.")
		return
	if image == null or image.is_empty():
		_say("Could not read %s." % path)
		return
	var grey := MistMap.grey_of(image)
	grey.resize(map.image.get_width(), map.image.get_height(), Image.INTERPOLATE_BILINEAR)
	var before := map.image.duplicate() as Image
	map.put(grey, Vector2i.ZERO)
	_remember("Import mist mask", map, before, grey, Vector2i.ZERO)
	_say("Imported %s over the mask." % path.get_file())


# The area (the field's space, x and z) the colliders on the field's ground_mask cover in the open
# scene.
func _colliders_area() -> Rect2:
	var scene := EditorInterface.get_edited_scene_root()
	var out := Rect2()
	var found := false
	if scene == null:
		return out
	for node in scene.find_children("*", "CollisionShape3D", true, false):
		var shape := node as CollisionShape3D
		var body := shape.get_parent() as CollisionObject3D
		if shape.shape == null or body == null or (body.collision_layer & field.ground_mask) == 0:
			continue
		var box := shape.global_transform * shape.shape.get_debug_mesh().get_aabb()
		for i in 8:
			var corner := field.to_local(box.get_endpoint(i))
			var at := Vector2(corner.x, corner.z)
			out = out.expand(at) if found else Rect2(at, Vector2.ZERO)
			found = true
	return out


static func _free_path(wanted: String) -> String:
	var path := wanted
	var n := 2
	while ResourceLoader.exists(path) or FileAccess.file_exists(path):
		path = "%s_%d.res" % [wanted.get_basename(), n]
		n += 1
	return path


# --- the cursor and the overlay ------------------------------------------------------------------


func _show_cursor(hit: Variant, erase: bool) -> void:
	if hit == null or not is_instance_valid(field) or not field.is_inside_tree():
		if _cursor.is_valid():
			RenderingServer.instance_set_visible(_cursor, false)
		return
	var scenario := field.get_world_3d().scenario
	if not _cursor.is_valid():
		_cursor = RenderingServer.instance_create2(_cursor_mesh.get_rid(), scenario)
	RenderingServer.instance_set_scenario(_cursor, scenario)
	RenderingServer.instance_set_visible(_cursor, true)
	RenderingServer.instance_set_transform(_cursor, field.global_transform)
	_cursor_material.albedo_color = Color(1.0, 0.35, 0.3) if erase else Color(0.85, 0.92, 1.0)
	var at := hit as Vector3
	_cursor_mesh.clear_surfaces()
	for r: float in [radius, radius * (1.0 - falloff)]:
		if r < 0.05:
			continue
		_cursor_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP, _cursor_material)
		for k in CIRCLE + 1:
			var a := TAU * k / CIRCLE
			_cursor_mesh.surface_add_vertex(at + Vector3(cos(a) * r, 0.05, sin(a) * r))
		_cursor_mesh.surface_end()
	_cursor_mesh.surface_begin(Mesh.PRIMITIVE_LINES, _cursor_material)
	_cursor_mesh.surface_add_vertex(at)
	_cursor_mesh.surface_add_vertex(at + Vector3.UP * maxf(radius * 0.25, 0.3))
	_cursor_mesh.surface_end()


func _queue_overlay() -> void:
	if not _overlay_queued:
		_overlay_queued = true
		_update_overlay.call_deferred()


# The mask drawn over the ground while the brush is up.
func _update_overlay() -> void:
	_overlay_queued = false
	_overlay_for = _overlay_key()
	var shown := is_instance_valid(field) and field.is_inside_tree() and painting_on and show_mask
	shown = shown and field.mask != null and field.mask.image != null
	if not shown:
		if _overlay.is_valid():
			RenderingServer.instance_set_visible(_overlay, false)
		return
	_overlay_material.set_shader_parameter(&"mask", field.mask.texture())
	_build_overlay_mesh(field.mask.area)
	var scenario := field.get_world_3d().scenario
	if not _overlay.is_valid():
		_overlay = RenderingServer.instance_create2(_overlay_mesh.get_rid(), scenario)
	RenderingServer.instance_set_scenario(_overlay, scenario)
	RenderingServer.instance_set_transform(_overlay, field.global_transform)
	RenderingServer.instance_set_visible(_overlay, true)


# A grid over `area` laid on the ground (rays onto the colliders, the field's plane where none).
func _build_overlay_mesh(area: Rect2) -> void:
	var steps := Vector2i(
		clampi(ceili(area.size.x / OVERLAY_STEP), 2, 160), clampi(ceili(area.size.y / OVERLAY_STEP), 2, 160)
	)
	var space := field.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.new()
	query.collision_mask = field.ground_mask
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	for y in steps.y + 1:
		for x in steps.x + 1:
			var uv := Vector2(float(x) / steps.x, float(y) / steps.y)
			var at := area.position + area.size * uv
			var point := Vector3(at.x, 0.0, at.y)
			query.from = field.to_global(point + Vector3.UP * MistField3D.GROUND_REACH)
			query.to = field.to_global(point - Vector3.UP * MistField3D.GROUND_REACH)
			var hit := space.intersect_ray(query)
			if not hit.is_empty():
				point.y = field.to_local(hit["position"] as Vector3).y
			points.append(point + Vector3.UP * 0.04)
			uvs.append(uv)
	var indices := PackedInt32Array()
	var row := steps.x + 1
	for y in steps.y:
		for x in steps.x:
			var i := y * row + x
			indices.append_array([i, i + 1, i + row, i + 1, i + row + 1, i + row])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	_overlay_mesh.clear_surfaces()
	_overlay_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_overlay_mesh.surface_set_material(0, _overlay_material)


# --- the bars ------------------------------------------------------------------------------------


func _build() -> void:
	_top = HBoxContainer.new()
	_menu = MenuButton.new()
	_menu.text = "MistKit"
	_menu.icon = EMBLEM
	_menu.flat = false
	_menu.theme_type_variation = &"FlatMenuButton"
	_menu.tooltip_text = "MistKit: where the mist can lie."
	var popup := _menu.get_popup()
	popup.add_item("New mask over the window", Item.NEW_WINDOW)
	popup.add_item("New mask over the ground's colliders", Item.NEW_GROUND)
	popup.add_separator()
	popup.add_item("Fill the mask", Item.FILL)
	popup.add_item("Clear the mask", Item.CLEAR)
	popup.add_item("Import the mask from an image…", Item.IMPORT)
	popup.add_separator()
	popup.add_check_item("Show the mask", Item.SHOW)
	popup.add_item("Shortcuts", Item.HELP)
	popup.id_pressed.connect(_on_menu)
	popup.about_to_popup.connect(_update_menu)
	_top.add_child(_menu)
	_top.add_child(VSeparator.new())
	_brush = Button.new()
	_brush.text = "Mask"
	_brush.toggle_mode = true
	_brush.theme_type_variation = &"FlatButton"
	_brush.tooltip_text = "Paint where the mist can lie (Ctrl: where it cannot).\n%s" % SHORTCUTS
	_brush.toggled.connect(_set_brush)
	_top.add_child(_brush)

	_bottom = HBoxContainer.new()
	_size = _slider("Size", 0.1, 50.0, 0.1, radius, "m")
	_size.allow_greater = true
	_size.tooltip_text = "The brush's radius ([ and ])."
	_strength = _slider("Strength", 0.01, 1.0, 0.01, strength, "")
	_strength.tooltip_text = "How far one dab goes (- and =). A pen's pressure scales it."
	_falloff = _slider("Falloff", 0.0, 1.0, 0.01, falloff, "")
	_falloff.tooltip_text = "How much of the radius fades out."
	_erase = CheckBox.new()
	_erase.text = "Erase"
	_erase.tooltip_text = "Erase instead of paint (Ctrl or Cmd swaps it while held)."
	_status = Label.new()
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.clip_text = true
	_status.mouse_filter = Control.MOUSE_FILTER_PASS
	_status.tooltip_text = SHORTCUTS
	for control: Control in [_size, _strength, _falloff, _erase, _status]:
		_bottom.add_child(control)
	_size.value_changed.connect(_on_setting.bind("size"))
	_strength.value_changed.connect(_on_setting.bind("strength"))
	_falloff.value_changed.connect(_on_setting.bind("falloff"))

	_file_dialog = EditorFileDialog.new()
	_file_dialog.access = EditorFileDialog.ACCESS_FILESYSTEM
	_file_dialog.file_mode = EditorFileDialog.FILE_MODE_OPEN_FILE
	_file_dialog.title = "Import the mask from an image (grey: where the mist lies)"
	_file_dialog.filters = PackedStringArray(["*.png ; PNG", "*.exr ; EXR", "*.webp ; WebP", "*.jpg ; JPEG"])
	_file_dialog.file_selected.connect(_on_file)
	add_child(_file_dialog)
	_update_ui()


func _slider(label: String, low: float, high: float, step: float, value: float, suffix: String) -> EditorSpinSlider:
	var slider := EditorSpinSlider.new()
	slider.label = label
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.value = value
	slider.suffix = suffix
	slider.custom_minimum_size = Vector2(150, 0) * EditorInterface.get_editor_scale()
	return slider


func _on_setting(value: Variant, key: String) -> void:
	match key:
		"size":
			radius = value
		"strength":
			strength = value
		"falloff":
			falloff = value
	_save_setting(key, value)


# A key's change: the brush and its slider together.
func _set_setting(slider: EditorSpinSlider, key: String, value: float) -> void:
	slider.set_value_no_signal(value)
	_on_setting(value, key)


func _set_brush(on: bool) -> void:
	if _painting:
		_end_stroke()
	painting_on = on
	if _brush != null:
		_brush.set_pressed_no_signal(on)
	if not on and _cursor.is_valid():
		RenderingServer.instance_set_visible(_cursor, false)
	_queue_overlay()
	_update_ui()


func _update_ui() -> void:
	if _bottom == null:
		return
	for control: Control in [_size, _strength, _falloff, _erase]:
		control.visible = painting_on
	_update_status()


func _update_menu() -> void:
	var popup := _menu.get_popup()
	var has_mask := is_instance_valid(field) and field.mask != null and field.mask.image != null
	for item in [Item.FILL, Item.CLEAR, Item.IMPORT]:
		popup.set_item_disabled(popup.get_item_index(item), not has_mask)
	popup.set_item_checked(popup.get_item_index(Item.SHOW), show_mask)


func _update_status() -> void:
	if _status == null or not is_instance_valid(field):
		return
	var map := field.mask
	if map == null or map.image == null:
		_status.text = "No mask: the mist lies wherever its banks do. MistKit ▸ New mask to paint where it can lie."
		return
	var texels := map.image.get_size()
	var unsaved := " (unsaved)" if _edited.has(map) else ""
	var where := map.resource_path.get_file() if not map.resource_path.is_empty() else "in the scene"
	var size := map.area.size
	_status.text = "Mask %s%s · %d × %d · %.1f × %.1f m" % [where, unsaved, texels.x, texels.y, size.x, size.y]
	if not painting_on:
		_status.text += " · press Mask to paint"


func _say(text: String) -> void:
	if _status != null:
		_status.text = text
	print("MistKit: %s" % text)


# --- settings ------------------------------------------------------------------------------------


func _load_settings() -> void:
	radius = _setting("size", radius)
	strength = _setting("strength", strength)
	falloff = _setting("falloff", falloff)
	show_mask = _setting("show_mask", show_mask)


func _setting(key: String, fallback: Variant) -> Variant:
	return EditorInterface.get_editor_settings().get_project_metadata("mist_kit", key, fallback)


func _save_setting(key: String, value: Variant) -> void:
	EditorInterface.get_editor_settings().set_project_metadata("mist_kit", key, value)
	if key == "show_mask":
		_queue_overlay()
