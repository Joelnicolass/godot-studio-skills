@tool
@icon("../icons/impostor_set.svg")
class_name ImpostorSet
extends Resource

## Photos of some models from all around, and the material that draws them in place of the models that are far away.
## Fill `models`, press **Take the photos** and save: `Impostor3D` shows one, `make_field()` shows thousands.

## The photos changed.
signal photos_taken

const SHADER := preload("../shaders/impostor.gdshader")
const SHADOW := preload("../shaders/impostor_shadow.gdshader")
## As many as `impostor.gdshaderinc` has room for.
const MAX_MODELS := 32
const MAX_SHEET_PX := 16383
const SHEETS: Array[StringName] = [&"color", &"shape", &"matter", &"shadow"]
## The photos for the shadows: a light can be anywhere above, whatever `lowest_deg` and `highest_deg` say.
const LIGHT_SIDES := 16
const LIGHT_HEIGHTS := 5
## The ones that are worth the slow, good compression.
const FINE_SHEETS: Array[StringName] = [&"color", &"shape"]
const IMPORT := """[remap]

importer="2d_array_texture"
type="CompressedTexture2DArray"

[params]

compress/mode=2
compress/high_quality=%s
mipmaps/generate=true
slices/horizontal=%d
slices/vertical=%d
"""

## Scenes or meshes. They are files and not resources so that a game does not load a model just to show its photos, and
## so that the scene of a model can have its own `Impostor3D` inside.
@export_file("*.tscn", "*.scn", "*.glb", "*.gltf", "*.blend", "*.fbx", "*.obj", "*.tres", "*.res", "*.mesh")
var models: Array[String] = []
## Nodes that stay out of the photos, by name: `*LOD1*`, `Shadow`.
@export var skip_nodes: PackedStringArray = []
## Takes the photos of all the models and saves them next to this file.
@export_tool_button("Take the photos", "Camera3D") var take_photos_button: Callable = take_photos

@export_group("Photos")
## From how many sides, all around.
@export_range(4, 128) var sides: int = 24
## From how many heights, between `lowest_deg` and `highest_deg`.
@export_range(1, 32) var heights: int = 4
## The lowest camera: 0 looks at the model from its side, -90 from right below.
@export_range(-90.0, 90.0, 1.0, "degrees") var lowest_deg: float = 0.0
## The highest camera: 90 looks at it from right above.
@export_range(-90.0, 90.0, 1.0, "degrees") var highest_deg: float = 60.0
## The size of each photo.
@export var photo_px: Vector2i = Vector2i(128, 192)

@export_group("Change")
## How far from the camera the impostor takes over from the model.
@export_range(0.0, 500.0, 0.5, "or_greater", "suffix:m") var from_m: float = 30.0:
	set(value):
		from_m = value
		_fill_materials()
		emit_changed()
## How many meters the change takes, half before `from_m` and half after.
@export_range(0.1, 50.0, 0.1, "or_greater", "suffix:m") var fade_m: float = 5.0:
	set(value):
		fade_m = value
		_fill_materials()
		emit_changed()

@export_group("Look")
## Draws the photos. Give it a copy of `impostor.gdshader` to change how they take the light.
@export var material: ShaderMaterial:
	set(value):
		material = value
		_fill_materials()
		emit_changed()

@export_storage var _color: TextureLayered
@export_storage var _shape: TextureLayered
@export_storage var _matter: TextureLayered
@export_storage var _shadow: TextureLayered
@export_storage var _names: PackedStringArray = []
@export_storage var _middles: PackedVector4Array = []
@export_storage var _sizes: PackedVector4Array = []
@export_storage var _light_sizes: PackedVector4Array = []
# Sides, heights, lowest and highest of the photos that are there, whatever the inspector says now.
@export_storage var _turns := Vector4.ZERO
@export_storage var _grid := Vector2i.ONE

var _shadow_material: ShaderMaterial
var _quads: Dictionary[int, Mesh] = {}
var _fadings: Dictionary[Array, BaseMaterial3D] = {}


## Takes the photos of `models` and saves them next to this resource. Needs a window: without one nothing is drawn.
func take_photos() -> Error:
	var nodes: Array[Node3D] = []
	var error := OK
	for path in models:
		var model := _model_from(path)
		if model == null:
			push_error("ImpostorKit: %s is not a scene nor a mesh." % path)
			error = ERR_FILE_UNRECOGNIZED
		nodes.append(model)
	if error == OK:
		error = await take_photos_of(nodes)
	for node in nodes:
		if node != null:
			node.free()
	return error


## The same with models that are not in files, such as the ones a script builds. Impostors number them in this order.
func take_photos_of(nodes: Array[Node3D]) -> Error:
	var problem := _problem_with(nodes.size())
	if not problem.is_empty():
		push_error("ImpostorKit: " + problem)
		return ERR_UNAVAILABLE
	var plan := plan_photos()
	var light_plan := _light_plan()
	var studio := ImpostorStudio.new()
	var tree := Engine.get_main_loop() as SceneTree
	# From a _ready() the root is still busy with its children.
	await tree.process_frame
	tree.root.add_child(studio)
	var all: Array[ImpostorStudio.Sheets] = []
	var light_sizes := PackedVector4Array()
	for node in nodes:
		var sheets := await studio.shoot(node, plan, skip_nodes, false)
		var shadow := await studio.shoot(node, light_plan, skip_nodes, true) if sheets != null else null
		if shadow == null:
			push_error("ImpostorKit: there is nothing to photograph in %s." % node.name)
			studio.queue_free()
			return ERR_CANT_CREATE
		sheets.shadow = shadow.shadow
		all.append(sheets)
		light_sizes.append(_size_of(shadow))
	studio.queue_free()

	_names.clear()
	_middles.clear()
	_sizes.clear()
	for i in nodes.size():
		_names.append(String(nodes[i].name))
		var middle := all[i].middle
		_middles.append(Vector4(middle.x, middle.y, middle.z, all[i].wide_m))
		_sizes.append(_size_of(all[i]))
	_light_sizes = light_sizes
	_turns = _turns_of(plan)
	_grid = plan.grid
	_quads.clear()
	var error := await _keep(all)
	if material == null:
		material = ShaderMaterial.new()
		material.shader = SHADER
	_fill_materials()
	if not resource_path.is_empty() and not resource_path.contains("::"):
		error = ResourceSaver.save(self) if error == OK else error
	photos_taken.emit()
	emit_changed()
	return error


## The number of a model from its name: the one of its file, without the extension. -1 if it has no photos.
func find_model(model_name: String) -> int:
	return _names.find(model_name)


## The names of the models that have photos.
func model_names() -> PackedStringArray:
	return _names


## The space that a model takes, from its origin and seen from any side.
func box_of(model: int) -> AABB:
	if model < 0 or model >= _middles.size():
		return AABB()
	var half := Vector3(_middles[model].w, _sizes[model].x, _middles[model].w)
	half = Vector3.ONE * half.length()
	return AABB(Vector3(_middles[model].x, _middles[model].y, _middles[model].z) - half, half * 2.0)


## The mesh of an impostor, with its materials, for a node of your own. `Impostor3D` uses it.
func quad_of(model: int) -> Mesh:
	if model not in _quads:
		_fill_materials()
		_quads[model] = _make_quad(model, box_of(model))
	return _quads[model]


## Thousands of impostors: one per transform, each one of the model that `which` says, or all of model 0. They come in
## square cells of `cell_m`, so that only the ones in front of the camera are drawn. Add the node where you want them.
func make_field(places: Array[Transform3D], which: PackedInt32Array = [], cell_m: float = 64.0) -> Node3D:
	var field := Node3D.new()
	field.name = "ImpostorField"
	var quad := quad_of(0)
	for cell: Array in cells_of(places, cell_m).values():
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = true
		many.mesh = quad
		many.instance_count = cell.size()
		var center := places[cell[0]].origin
		var box := AABB()
		for i in cell.size():
			var model := which[cell[i]] if cell[i] < which.size() else 0
			var place := places[cell[i]].translated(-center)
			many.set_instance_transform(i, place)
			many.set_instance_custom_data(i, Color(model, 0.0, 0.0))
			box = place * box_of(model) if i == 0 else box.merge(place * box_of(model))
		many.custom_aabb = box
		var drawn := MultiMeshInstance3D.new()
		drawn.multimesh = many
		drawn.position = center
		field.add_child(drawn)
	return field


## Makes a real model leave where its impostor comes. A StandardMaterial3D fades by itself, and so does a shader with
## the uniforms of `impostor_fade.gdshaderinc`; anything else is there until the impostor covers it.
func hide_far(model: Node3D) -> void:
	var starts: Dictionary[ShaderMaterial, float] = {}
	for part in ImpostorStudio.visible_parts(model):
		# Each part measures from its own origin and the impostor from the one of the model: the difference is waited for,
		# or there would be holes in between.
		var aside := part.global_position.distance_to(model.global_position)
		var box := part.get_aabb()
		var reach := box.get_center().length() + (box.size.length() * 0.5 if part is MultiMeshInstance3D else 0.0)
		part.visibility_range_end = from_m + fade_m * 0.5 + aside + reach * part.global_basis.get_scale().length()
		var needs_shadow := false
		for i in _surfaces_of(part):
			var original := _material_of(part, i)
			if original is ShaderMaterial and original.shader != null:
				var own: ShaderMaterial = original
				starts[own] = maxf(starts.get(own, 0.0), aside)
			elif original == null or original is BaseMaterial3D:
				_replace_material(part, i, _fading(original, ceilf(aside * 4.0) / 4.0))
				needs_shadow = true
		if needs_shadow:
			_keep_shadow(part)
	for own: ShaderMaterial in starts:
		own.set_shader_parameter(&"impostor_from_m", from_m + starts[own])
		own.set_shader_parameter(&"impostor_fade_m", fade_m)


## Which photos to take, and how they are laid out in the sheet of a model: as square as possible.
func plan_photos() -> ImpostorStudio.Plan:
	return _plan(sides, heights, minf(lowest_deg, highest_deg), maxf(lowest_deg, highest_deg), 1)


# The photos for the shadows, that nobody sees from close up.
func _light_plan() -> ImpostorStudio.Plan:
	return _plan(LIGHT_SIDES, LIGHT_HEIGHTS, 0.0, 90.0, 2)


func _plan(sides_of_it: int, heights_of_it: int, from_deg: float, to_deg: float, smaller: int) -> ImpostorStudio.Plan:
	var plan := ImpostorStudio.Plan.new()
	plan.sides = sides_of_it
	plan.heights = heights_of_it
	plan.lowest = deg_to_rad(from_deg)
	plan.highest = deg_to_rad(to_deg)
	# There are sheets of half of the size, and mipmaps need whole pixels.
	plan.photo_px = (photo_px.clampi(32, 1024) / 16) * 16 / smaller
	plan.grid = grid_for(plan.count(), plan.photo_px)
	return plan


## Columns and rows for `count` pictures of `size_px`, as square as possible.
static func grid_for(count: int, size_px: Vector2i) -> Vector2i:
	var best := Vector2i(count, 1)
	for columns in range(1, count + 1):
		var grid := Vector2i(columns, ceili(float(count) / columns))
		var side := maxi(grid.x * size_px.x, grid.y * size_px.y)
		if side < maxi(best.x * size_px.x, best.y * size_px.y):
			best = grid
	return best


## The numbers of the places that share each cell of `cell_m`.
static func cells_of(places: Array[Transform3D], cell_m: float) -> Dictionary[Vector2i, Array]:
	var cells: Dictionary[Vector2i, Array] = {}
	for i in places.size():
		var at := places[i].origin / maxf(cell_m, 0.1)
		var cell := Vector2i(floori(at.x), floori(at.z))
		if cell not in cells:
			cells[cell] = []
		cells[cell].append(i)
	return cells


## Columns and rows for the sheets of `count` models in one image: no more than an image can have, and with the fewest
## empty ones. Zero if they do not fit.
static func layers_for(count: int, size_px: Vector2i) -> Vector2i:
	var best := Vector2i.ZERO
	for columns in range(1, count + 1):
		var grid := Vector2i(columns, ceili(float(count) / columns))
		if grid.x * size_px.x > MAX_SHEET_PX or grid.y * size_px.y > MAX_SHEET_PX:
			continue
		if best == Vector2i.ZERO or grid.x * grid.y < best.x * best.y:
			best = grid
	return best


func _size_of(sheets: ImpostorStudio.Sheets) -> Vector4:
	return Vector4(sheets.high_m, sheets.photo_high_m, sheets.photo_deep_m, sheets.foot_m)


func _turns_of(plan: ImpostorStudio.Plan) -> Vector4:
	return Vector4(plan.sides, plan.heights, plan.lowest, plan.highest)


func _problem_with(count: int) -> String:
	if count == 0:
		return "there are no models to photograph."
	if count > MAX_MODELS:
		return "%d models are too many: %d at most in each set." % [count, MAX_MODELS]
	if DisplayServer.get_name() == "headless":
		return "photos need a window: run Godot without --headless."
	var plan := plan_photos()
	if layers_for(count, plan.grid * plan.photo_px) == Vector2i.ZERO:
		return "the photos of %d models do not fit in an image: smaller photos, fewer of them, or two sets." % count
	return ""


func _model_from(path: String) -> Node3D:
	var file := load(path) if ResourceLoader.exists(path) else null
	var model: Node3D = null
	if file is PackedScene:
		var root: Node = file.instantiate()
		model = root as Node3D
		if model == null:
			root.free()
	elif file is Mesh:
		model = MeshInstance3D.new()
		model.mesh = file
	if model != null:
		model.name = file.resource_path.get_file().get_basename()
	return model


# With a file of its own the sheets are saved as images next to it, that Godot imports compressed. Without one they stay
# in memory.
func _keep(all: Array[ImpostorStudio.Sheets]) -> Error:
	var is_saved := resource_path.begins_with("res://") and not resource_path.contains("::")
	var paths: PackedStringArray = []
	for sheet in SHEETS:
		var images: Array[Image] = []
		for sheets in all:
			images.append(sheets.get(sheet))
		if is_saved and OS.has_feature("editor"):
			var path := "%s_%s.webp" % [resource_path.get_basename(), sheet]
			var error := _save_sheet(path, images, sheet in FINE_SHEETS)
			if error != OK:
				push_error("ImpostorKit: %s could not be written." % path)
				return error
			paths.append(path)
		else:
			for image in images:
				image.generate_mipmaps()
			var layers := Texture2DArray.new()
			layers.create_from_images(images)
			set("_" + sheet, layers)
	if paths.is_empty():
		return OK
	await _import(paths)
	for i in SHEETS.size():
		var layers := ResourceLoader.load(paths[i], "", ResourceLoader.CACHE_MODE_REPLACE) as TextureLayered
		if layers == null:
			push_error("ImpostorKit: %s could not be imported." % paths[i])
			return ERR_CANT_ACQUIRE_RESOURCE
		set("_" + SHEETS[i], layers)
	return OK


func _save_sheet(path: String, images: Array[Image], is_fine: bool) -> Error:
	var size := images[0].get_size()
	var grid := layers_for(images.size(), size)
	var sheet := Image.create_empty(grid.x * size.x, grid.y * size.y, false, Image.FORMAT_RGBA8)
	for i in images.size():
		images[i].convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(images[i], Rect2i(Vector2i.ZERO, size), Vector2i(i % grid.x, i / grid.x) * size)
	var error := sheet.save_webp(path, true, 0.8)
	# What somebody changed in the Import dock stays, except for how the image is cut.
	var settings := ConfigFile.new()
	if settings.load(path + ".import") != OK:
		settings.parse(IMPORT % [is_fine, grid.x, grid.y])
	settings.set_value("params", "slices/horizontal", grid.x)
	settings.set_value("params", "slices/vertical", grid.y)
	return error if error != OK else settings.save(path + ".import")


func _import(paths: PackedStringArray) -> void:
	if Engine.is_editor_hint():
		var files: Object = Engine.get_singleton(&"EditorInterface").get_resource_filesystem()
		for path in paths:
			files.update_file(path)
		files.reimport_files(paths)
		return
	# Out of the editor, another Godot does it.
	var project := ProjectSettings.globalize_path("res://")
	var other := OS.create_process(OS.get_executable_path(), ["--headless", "--path", project, "--import"])
	while OS.is_process_running(other):
		await (Engine.get_main_loop() as SceneTree).create_timer(0.1).timeout


func _fill_materials() -> void:
	if _shadow_material == null:
		_shadow_material = ShaderMaterial.new()
		_shadow_material.shader = SHADOW
	# While it loads there are no photos yet, and the material comes with its own values.
	if material == null or _color == null:
		return
	for each: ShaderMaterial in [material, _shadow_material]:
		each.set_shader_parameter(&"impostor_middles", _middles)
		each.set_shader_parameter(&"impostor_from_m", from_m)
		each.set_shader_parameter(&"impostor_fade_m", fade_m)
	material.set_shader_parameter(&"impostor_color", _color)
	material.set_shader_parameter(&"impostor_shape", _shape)
	material.set_shader_parameter(&"impostor_matter", _matter)
	material.set_shader_parameter(&"impostor_sizes", _sizes)
	material.set_shader_parameter(&"impostor_turns", _turns)
	material.set_shader_parameter(&"impostor_grid", Vector2(_grid))
	var light_plan := _light_plan()
	_shadow_material.set_shader_parameter(&"impostor_shape", _shadow)
	_shadow_material.set_shader_parameter(&"impostor_sizes", _light_sizes)
	_shadow_material.set_shader_parameter(&"impostor_turns", _turns_of(light_plan))
	_shadow_material.set_shader_parameter(&"impostor_grid", Vector2(light_plan.grid))
	for quad: Mesh in _quads.values():
		quad.surface_set_material(0, material)


func _make_quad(model: int, box: AABB) -> Mesh:
	var corners := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(
		[Vector3(-1, 1, 0), Vector3(1, 1, 0), Vector3(1, -1, 0), Vector3(-1, -1, 0)]
	)
	arrays[Mesh.ARRAY_TEX_UV] = corners
	arrays[Mesh.ARRAY_TEX_UV2] = PackedVector2Array(
		[Vector2(model, 0), Vector2(model, 0), Vector2(model, 0), Vector2(model, 0)]
	)
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var quad := ArrayMesh.new()
	for look: Material in [material, _shadow_material]:
		quad.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		quad.surface_set_material(quad.get_surface_count() - 1, look)
	quad.custom_aabb = box
	return quad


func _surfaces_of(part: GeometryInstance3D) -> int:
	if part.material_override != null:
		return 1
	var mesh: Mesh = part.mesh if part is MeshInstance3D else part.multimesh.mesh
	return mesh.get_surface_count() if mesh != null else 0


# What a surface really has, even if `hide_far()` was already here.
func _material_of(part: GeometryInstance3D, surface: int) -> Material:
	var material := part.material_override
	if material == null and part is MeshInstance3D:
		material = part.get_active_material(surface)
	elif material == null:
		material = part.multimesh.mesh.surface_get_material(surface)
	return (
		material.get_meta(&"impostor_original")
		if material != null and material.has_meta(&"impostor_original")
		else material
	)


func _replace_material(part: GeometryInstance3D, surface: int, material: Material) -> void:
	if part is MeshInstance3D and part.material_override == null:
		part.set_surface_override_material(surface, material)
	elif _surfaces_of(part) == 1:
		part.material_override = material


# The Distance Fade of Godot measures from the light when it draws the shadow, and then there is none: a copy of the
# part, with its original materials, throws it until the impostor does.
func _keep_shadow(part: GeometryInstance3D) -> void:
	var shadow := part.get_node_or_null(^"ImpostorShadow") as GeometryInstance3D
	if shadow == null and part.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		shadow = MeshInstance3D.new() if part is MeshInstance3D else MultiMeshInstance3D.new()
		shadow.name = "ImpostorShadow"
		if part is MeshInstance3D:
			shadow.mesh = part.mesh
			for i in _surfaces_of(part):
				shadow.set_surface_override_material(i, _material_of(part, i))
		else:
			shadow.multimesh = part.multimesh
			shadow.material_override = _material_of(part, 0) if part.material_override != null else null
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.add_child(shadow)
	if shadow != null:
		shadow.visibility_range_end = part.visibility_range_end


# A copy of a StandardMaterial3D that leaves far away, `later_m` after the impostor starts to come.
func _fading(original: BaseMaterial3D, later_m: float) -> BaseMaterial3D:
	var key := [original, later_m]
	if key not in _fadings:
		var fading: BaseMaterial3D = original.duplicate() if original != null else StandardMaterial3D.new()
		fading.set_meta(&"impostor_original", original)
		fading.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_OBJECT_DITHER
		_fadings[key] = fading
	_fadings[key].distance_fade_min_distance = from_m + later_m + fade_m * 0.5
	_fadings[key].distance_fade_max_distance = from_m + later_m - fade_m * 0.5
	return _fadings[key]
