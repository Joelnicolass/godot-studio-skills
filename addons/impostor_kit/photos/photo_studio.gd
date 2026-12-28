@icon("../icons/photo_studio.svg")
class_name ImpostorStudio
extends Node

## Takes the photos of a model: the model stays still and several cameras go around it. Each photo is seen by four
## cameras at once, one per `ImpostorPhotoMaterial.Shot`, much bigger than needed, and shrunk into its place of three
## sheets.
## `ImpostorSet` uses it; nothing else has to.

## The photos that are taken in each frame.
const AT_ONCE := 4
## How many times bigger they are, per side, before they are shrunk.
const SHARPNESS := 4
## How many times smaller each sheet is: color, shape and matter.
const SMALLER: Array[int] = [1, 1, 2]
## The air around the model, so that no photo cuts it.
const AIR := 1.03
## The part of the height of a model that is its foot.
const FOOT := 0.1
const PACK := preload("pack_photo.gdshader")
const FILL := preload("fill_empty.gdshader")


## The sheets of a model, and its size in meters.
class Sheets:
	extends RefCounted

	## Color, and in alpha what is solid.
	var color: Image
	## Normal and depth.
	var shape: Image
	## Occlusion, roughness, metallic and emission, at half the size.
	var matter: Image
	## What is solid and the depth: all that a light needs.
	var shadow: Image
	var middle: Vector3
	## Half of its width, from its middle axis to the farthest point.
	var wide_m: float
	## Half of its height.
	var high_m: float
	## From its middle axis to the farthest point of its foot, the lowest part of it.
	var foot_m: float
	## Half of the height and of the depth that the photos cover.
	var photo_high_m: float
	var photo_deep_m: float


## Which photos to take.
class Plan:
	extends RefCounted

	var sides := 24
	var heights := 4
	var lowest := 0.0
	var highest := 0.0
	var photo_px := Vector2i(128, 192)
	var grid := Vector2i(12, 8)

	## Where the camera of a photo is, from the middle of the model: its right, its up and its way out.
	func turn_of(photo: int) -> Basis:
		var side := TAU * (photo % sides) / sides
		var height := lerpf(lowest, highest, float(photo / sides) / maxi(heights - 1, 1))
		var way := Vector3(sin(side) * cos(height), sin(height), cos(side) * cos(height))
		var right := Vector3(cos(side), 0.0, -sin(side))
		return Basis(right, way.cross(right), way)

	func count() -> int:
		return sides * heights


var _reader: ImpostorPhotoMaterial.NativeShaderReader
var _materials: Dictionary[Material, ShaderMaterial] = {}
var _sheets: Array[SubViewport] = []
var _views: Array[SubViewport] = []
var _places: Array[ColorRect] = []
var _stage: Node3D
var _model: Node3D


## The sheets of `model`, or null if it has nothing to photograph. The model is not touched. With `is_for_light` there
## is only the sheet of the shadow; otherwise, all but that one.
func shoot(model: Node3D, plan: Plan, skip_nodes: PackedStringArray, is_for_light: bool) -> Sheets:
	_reader = ImpostorPhotoMaterial.NativeShaderReader.new()
	add_child(_reader)
	_model = model
	_build(plan)
	var parts := visible_parts(model, skip_nodes)
	var sheets := _measure(parts, plan)
	var is_ready := sheets != null
	if is_ready:
		for part in parts:
			if not await _put_on_stage(part, sheets):
				is_ready = false
	if is_ready:
		var problem := await _shoot_all(sheets, plan, is_for_light)
		is_ready = problem.is_empty()
		if not is_ready:
			push_error("ImpostorKit: the photos of %s are not usable, %s." % [model.name, problem])
	for child in get_children():
		child.queue_free()
	_sheets.clear()
	_views.clear()
	_places.clear()
	_materials.clear()
	return sheets if is_ready else null


## What there is to see of a model from close up: its meshes, except the ones that only show from far away and the ones
## with a name like one of `skip_nodes`.
static func visible_parts(model: Node3D, skip_nodes: PackedStringArray = []) -> Array[GeometryInstance3D]:
	var found: Array[GeometryInstance3D] = []
	var waiting: Array[Node] = [model]
	while not waiting.is_empty():
		var node: Node = waiting.pop_back()
		var is_skipped: bool = node is Impostor3D or (node is Node3D and not node.visible and node != model)
		for pattern in skip_nodes:
			is_skipped = is_skipped or String(node.name).match(pattern)
		if is_skipped:
			continue
		waiting.append_array(node.get_children())
		if (node is MeshInstance3D and node.mesh != null) or (node is MultiMeshInstance3D and node.multimesh != null):
			var is_shadow: bool = node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			if node.visibility_range_begin <= 0.0 and not is_shadow:
				found.append(node)
	return found


## What is wrong with a color sheet; empty if it is good. Every photo has something of the model, and never in all of
## its corners: that would be a solid background.
static func problem_with(color: Image, plan: Plan) -> String:
	for photo in plan.count():
		var from := Vector2i(photo % plan.grid.x, photo / plan.grid.x) * plan.photo_px
		var to := from + plan.photo_px - Vector2i.ONE
		var is_full := true
		for corner: Vector2i in [from, Vector2i(to.x, from.y), Vector2i(from.x, to.y), to]:
			is_full = is_full and color.get_pixelv(corner).a > 0.5
		if is_full:
			return "photo %d has nothing empty around the model" % photo
		if color.get_region(Rect2i(from, plan.photo_px)).is_invisible():
			return "photo %d is empty" % photo
	return ""


## Where `node` is inside `model`, even outside of the scene.
static func place_in(model: Node3D, node: Node3D) -> Transform3D:
	var place := Transform3D.IDENTITY
	var at: Node = node
	while at != null and at != model:
		if at is Node3D:
			place = at.transform * place
		at = at.get_parent()
	return place


func _build(plan: Plan) -> void:
	var parent: Node = self
	# Inside out: a SubViewport is drawn after the ones inside it, so one frame does it all.
	for i in 3:
		var sheet := SubViewport.new()
		sheet.size = plan.photo_px * plan.grid / SMALLER[i]
		sheet.use_hdr_2d = true
		sheet.transparent_bg = true
		sheet.disable_3d = true
		sheet.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_sheets.append(sheet)
	for i in [2, 1, 0]:
		parent.add_child(_sheets[i])
		parent = _sheets[i]
	var world := World3D.new()
	for i in AT_ONCE * 4:
		var view := SubViewport.new()
		view.world_3d = world
		view.use_hdr_2d = true
		view.transparent_bg = true
		view.mesh_lod_threshold = 0.0
		# Said one by one, or they come from the project: with FSR or MetalFX nothing is transparent any more.
		view.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		view.scaling_3d_scale = 1.0
		view.use_taa = false
		view.msaa_3d = Viewport.MSAA_DISABLED
		view.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		view.use_debanding = false
		view.use_occlusion_culling = false
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		var eye := Camera3D.new()
		eye.projection = Camera3D.PROJECTION_ORTHOGONAL
		eye.cull_mask = 1 | ImpostorPhotoMaterial.layer_of(i % 4)
		eye.environment = Environment.new()
		view.add_child(eye)
		parent.add_child(view)
		_views.append(view)
	_stage = Node3D.new()
	_views[0].add_child(_stage)
	for i in 3:
		for k in AT_ONCE:
			var photo := ColorRect.new()
			photo.size = plan.photo_px / SMALLER[i]
			photo.material = ShaderMaterial.new()
			photo.material.shader = PACK
			photo.material.set_shader_parameter(&"sheet", i)
			photo.material.set_shader_parameter(&"many", SHARPNESS * SMALLER[i])
			photo.material.set_shader_parameter(&"photo_px", photo.size)
			for shot: String in ImpostorPhotoMaterial.Shot:
				var seen := _views[k * 4 + ImpostorPhotoMaterial.Shot[shot]].get_texture()
				photo.material.set_shader_parameter(StringName(shot.to_lower()), seen)
			_sheets[i].add_child(photo)
			_places.append(photo)


# The smallest cylinder around the model, and what the photos have to cover to see all of it.
func _measure(parts: Array[GeometryInstance3D], plan: Plan) -> Sheets:
	var points := PackedVector3Array()
	for part in parts:
		var place := place_in(_model, part)
		if part is MeshInstance3D:
			points.append_array(place * _points_of(part.mesh))
		elif part.multimesh.mesh != null:
			var one := _points_of(part.multimesh.mesh)
			for i in part.multimesh.instance_count:
				points.append_array(place * part.multimesh.get_instance_transform(i) * one)
	if points.is_empty():
		return null
	var box := AABB(points[0], Vector3.ZERO)
	for point in points:
		box = box.expand(point)
	var sheets := Sheets.new()
	sheets.middle = box.get_center()
	var foot := box.position.y + box.size.y * FOOT
	for point in points:
		var aside := Vector2(point.x - sheets.middle.x, point.z - sheets.middle.z).length()
		sheets.wide_m = maxf(sheets.wide_m, aside)
		if point.y <= foot:
			sheets.foot_m = maxf(sheets.foot_m, aside)
	sheets.wide_m = maxf(sheets.wide_m * AIR, 0.001)
	sheets.high_m = maxf(box.size.y * 0.5 * AIR, 0.001)
	for height in plan.heights:
		var way := plan.turn_of(height * plan.sides).z.abs()
		var level := sqrt(1.0 - way.y * way.y)
		sheets.photo_high_m = maxf(sheets.photo_high_m, sheets.high_m * level + sheets.wide_m * way.y)
		sheets.photo_deep_m = maxf(sheets.photo_deep_m, sheets.wide_m * level + sheets.high_m * way.y)
	return sheets


func _points_of(mesh: Mesh) -> PackedVector3Array:
	var points := PackedVector3Array()
	for i in mesh.get_surface_count():
		points.append_array(mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
	return points


# A copy of one part, with the materials for the photos.
func _put_on_stage(part: GeometryInstance3D, sheets: Sheets) -> bool:
	var copy: GeometryInstance3D
	var mesh: Mesh
	if part is MeshInstance3D:
		copy = MeshInstance3D.new()
		mesh = part.mesh
		copy.mesh = mesh
	else:
		copy = MultiMeshInstance3D.new()
		copy.multimesh = part.multimesh.duplicate()
		mesh = part.multimesh.mesh.duplicate()
		copy.multimesh.mesh = mesh
	copy.transform = place_in(_model, part)
	_stage.add_child(copy)
	for i in mesh.get_surface_count():
		var material: Material = part.material_override
		if material == null and part is MeshInstance3D:
			material = part.get_surface_override_material(i)
		if material == null:
			material = mesh.surface_get_material(i)
		if material not in _materials:
			_materials[material] = await ImpostorPhotoMaterial.make(material, _reader)
		if _materials[material] == null:
			return false
		ImpostorPhotoMaterial.set_distances(_materials[material], _away_of(sheets), sheets.photo_deep_m)
		if copy is MeshInstance3D:
			copy.set_surface_override_material(i, _materials[material])
		else:
			mesh.surface_set_material(i, _materials[material])
	for property in part.get_property_list():
		if String(property["name"]).begins_with("instance_shader_parameters/"):
			copy.set(property["name"], part.get(property["name"]))
	return true


# From the middle of the model to the camera: just outside of it.
func _away_of(sheets: Sheets) -> float:
	return sheets.photo_deep_m + 1.0


# Returns what is wrong with the photos; empty if they are good.
func _shoot_all(sheets: Sheets, plan: Plan, is_for_light: bool) -> String:
	for sheet in _sheets:
		sheet.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE
	# Square pixels, whatever the shape of the photo: it is stretched when it is shrunk.
	var tall := sqrt(plan.photo_px.x * plan.photo_px.y * sheets.photo_high_m / sheets.wide_m)
	var size := Vector2i(roundi(tall * sheets.wide_m / sheets.photo_high_m), roundi(tall)) * SHARPNESS
	for view in _views:
		view.size = size
	# So that everything is in its place before the first photo.
	await _draw_frame()
	for first in range(0, plan.count(), AT_ONCE):
		for k in AT_ONCE:
			var photo := first + k
			for i in 3:
				var place := _places[i * AT_ONCE + k]
				place.visible = photo < plan.count()
				place.position = Vector2(photo % plan.grid.x, photo / plan.grid.x) * place.size
			for i in 4:
				var eye: Camera3D = _views[k * 4 + i].get_child(0)
				var turn := plan.turn_of(photo)
				eye.transform = Transform3D(turn, sheets.middle + turn.z * _away_of(sheets))
				# Now, and not at the end of the frame: a game may draw before that.
				eye.force_update_transform()
				eye.size = sheets.photo_high_m * 2.0
				eye.near = 0.05
				eye.far = _away_of(sheets) + sheets.photo_deep_m + 1.0
		for view: SubViewport in _views + _sheets:
			view.render_target_update_mode = SubViewport.UPDATE_ONCE
		await _draw_frame()
	var solid := _sheets[0].get_texture().get_image()
	var shape := _sheets[1].get_texture().get_image()
	if is_for_light:
		sheets.shadow = await _finish(shape, solid, plan.grid, 2)
	else:
		sheets.color = await _finish(solid, solid, plan.grid, 1)
		sheets.shape = await _finish(shape, solid, plan.grid, 0)
		sheets.matter = await _finish(_sheets[2].get_texture().get_image(), solid, plan.grid, 0)
	return problem_with(solid, plan)


func _finish(sheet: Image, solid: Image, grid: Vector2i, kind: int) -> Image:
	var view := SubViewport.new()
	view.size = sheet.get_size()
	view.transparent_bg = true
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var rect := ColorRect.new()
	rect.size = view.size
	rect.material = ShaderMaterial.new()
	rect.material.shader = FILL
	rect.material.set_shader_parameter(&"sheet", _with_mipmaps(sheet))
	rect.material.set_shader_parameter(&"solid", _with_mipmaps(solid))
	rect.material.set_shader_parameter(&"grid", Vector2(grid))
	rect.material.set_shader_parameter(&"kind", kind)
	rect.material.set_shader_parameter(&"solid_blur", log(float(solid.get_width()) / sheet.get_width()) / log(2.0))
	view.add_child(rect)
	add_child(view)
	await _draw_frame()
	await _draw_frame()
	var image := view.get_texture().get_image()
	view.queue_free()
	return image


# Hidden windows are not drawn, and a hidden editor would wait forever for its photos: this draws anyway.
func _draw_frame() -> void:
	await get_tree().process_frame
	RenderingServer.force_draw(false)


func _with_mipmaps(image: Image) -> ImageTexture:
	if not image.has_mipmaps():
		image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
