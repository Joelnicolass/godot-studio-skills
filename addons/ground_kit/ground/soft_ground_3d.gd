@tool
@icon("res://addons/ground_kit/icons/soft_ground_3d.svg")
class_name SoftGround3D
extends Node3D

## A ground that gives way: its mesh is fine enough around the camera to sink under a foot, and it keeps every mark.
## Give it up to four `layers`; its shape and where each layer goes come from two images, with `set_shape`. Without
## them it is flat and all of the first layer. Whatever walks on it leaves marks with a `GroundSteps3D`, and anything
## else with `press`. For Forward+: Mobile draws it too, and Compatibility cannot.

const SHADER := preload("res://addons/ground_kit/ground/soft_ground.gdshader")
const WATER_SHADER := preload("res://addons/ground_kit/ground/soft_ground_water.gdshader")
const LUMPS := preload("res://addons/ground_kit/ground/lumps.exr")
## Every ground is in this group.
const GROUP := &"soft_ground"
const MAX_LAYERS := 4
## Water farther than this reflects only the sky.
const REFLECTED_M := 40.0

# How far below and above the ground its relief, marks and rims can get.
const _MARGIN_M := 0.8
## The height of the water where there is none.
const NO_WATER := -1000.0
## How finely the shade of `shade_feet` is drawn, when `set_shade` gave no image before.
const FOOT_TEXEL_M := 0.25

## What it is made of, up to four layers. The first one is the ground where no image says otherwise.
@export var layers: Array[GroundLayer] = []:
	set(value):
		for layer in layers:
			if layer != null and layer.changed.is_connected(_show_layers):
				layer.changed.disconnect(_show_layers)
		layers = value
		for layer in layers:
			if layer != null and not layer.changed.is_connected(_show_layers):
				layer.changed.connect(_show_layers)
		_show_layers()
## Multiplies how wet every layer is: 0 for a drought.
@export_range(0.0, 2.0, 0.05) var wetness := 1.0:
	set(value):
		wetness = value
		_show_layers()

@export_group("Detail")
## The side of the cells next to the camera. Smaller ones sink with a sharper edge and cost more.
@export_range(0.01, 0.2, 0.005, "suffix:m") var finest_cell_m := 0.03:
	set(value):
		finest_cell_m = value
		_queue_blocks()
## Cells along each ring. More of them keep the fine detail farther, and cost more.
@export_enum("64:64", "128:128", "192:192", "256:256") var cells := 192:
	set(value):
		cells = value
		_queue_blocks()
## How far from the camera there is ground.
@export_range(10.0, 1000.0, 1.0, "suffix:m") var reach_m := 120.0:
	set(value):
		reach_m = value
		_queue_blocks()
## How far from the camera the relief and the marks can be seen.
@export_range(4.0, 40.0, 0.5, "suffix:m") var detail_reach_m := 12.0:
	set(value):
		detail_reach_m = value
		_set_in_shaders(&"detail_reach_m", value)
		_restart_marks()
## The relief and the marks cast shadows of a few centimeters.
@export var fine_shadows := true:
	set(value):
		fine_shadows = value
		_set_in_shaders(&"fine_shadows", value)

## The puddles reflect what the camera sees around them: trees, walls, a fire, whoever walks by. What is out of the
## picture is not there, and they reflect the sky instead. Much cheaper than the reflections of the Environment
## (`ssr_enabled`), which every pixel pays for; with those on, leave this off. With an orthogonal camera, only the sky.
@export var water_reflections := false:
	set(value):
		water_reflections = value
		_show_water()
## How hard it rains on the puddles, from 0 to 1: each drop makes a ring. It can change in play.
@export_range(0.0, 1.0, 0.01) var rain := 0.0:
	set(value):
		rain = clampf(value, 0.0, 1.0)
		_set_in_shaders(&"rain", rain)
## In how many steps a reflection looks for what it meets: fewer cost less, miss thin things, like far trunks, and leave
## grain at the edges. It can change in play (a graphics option).
@export_range(4, 64) var reflection_steps := 24:
	set(value):
		reflection_steps = clampi(value, 4, 64)
		_set_in_shaders(&"reflection_steps", reflection_steps)
## The ground casts shadows on itself: banks, clods and hollows. A light close to the horizon needs them.
@export var cast_shadows := true:
	set(value):
		cast_shadows = value
		_queue_blocks()

@export_group("Marks")
## How long a mark takes to come up, patch by patch. 0 is at once.
@export_range(0.0, 10.0, 0.05, "suffix:s") var appear_s := 0.5:
	set(value):
		appear_s = value
		if marks != null:
			marks.appear_s = value
## The oldest marks go once there are more than these.
@export_range(16, 65536, 1) var max_marks := 8192:
	set(value):
		max_marks = value
		if marks != null:
			marks.max_marks = value

@export_group("Collision")
## The physics layers of the ground. It follows the heights, not the marks. With none there is no body.
@export_flags_3d_physics var collision_layer := 1:
	set(value):
		collision_layer = value
		_shape_body()

## Every mark on it: `marks.count()`, `marks.clear()`, `marks.near(at)`. `press` adds them. A change of
## `detail_reach_m` makes it another object, with the same marks.
var marks: GroundMarks

var _heights := PackedFloat32Array([0.0])
var _side := 1
var _area := Rect2(-0.5, -0.5, 1.0, 1.0)
var _cover: Image
var _shade: Image
var _map := HeightMapShape3D.new()
var _step_m := 1.0
var _material := ShaderMaterial.new()
var _water := ShaderMaterial.new()
var _mesh := Node3D.new()
var _body: StaticBody3D
var _is_blocks_queued := false
# The room over the blocks for a wave (m).
var _lifted_m := 0.0


func _init() -> void:
	_material.shader = SHADER
	_water.shader = WATER_SHADER
	# Before anything see-through: mist, smoke and glass are in front of the water, never under it.
	_water.render_priority = Material.RENDER_PRIORITY_MIN
	_set_in_shaders(&"lumps", LUMPS)
	_water.set_shader_parameter(&"reflected_m", REFLECTED_M)
	add_to_group(GROUP)
	add_child(_mesh, false, Node.INTERNAL_MODE_BACK)
	_restart_marks()
	_show_layers()
	set_shape(null, null, Rect2())


func _ready() -> void:
	_make_blocks()
	_shape_body()


func _process(delta: float) -> void:
	_set_in_shaders(&"origin", global_position)
	var camera := _camera()
	if camera == null:
		return
	var at := camera.global_position - global_position
	_set_in_shaders(&"eye", at)
	var place := Vector3(snappedf(at.x, _step_m), 0.0, snappedf(at.z, _step_m))
	if place != _mesh.position:
		_move_mesh(place)
	marks.refresh(Vector2(snappedf(at.x, 1.0), snappedf(at.z, 1.0)), delta)
	_set_in_shaders(&"marks_area", Vector3(marks.center.x, marks.center.y, marks.area_m))


func _get_configuration_warnings() -> PackedStringArray:
	var warnings := PackedStringArray()
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		warnings.append(
			"Compatibility cannot draw this ground: it needs more textures at once than it allows. Use Forward+."
		)
	if layers.is_empty():
		warnings.append("Without layers the ground is one plain color. Add a GroundLayer to `layers`.")
	if layers.size() > MAX_LAYERS:
		warnings.append("Only the first %d layers are drawn." % MAX_LAYERS)
	return warnings


## The ground of the scene where `node` is, or null. With several, the first one in the tree.
static func of(node: Node) -> SoftGround3D:
	return node.get_tree().get_first_node_in_group(GROUP) as SoftGround3D


## Gives the ground its shape. Both images are square and cover `area`, in meters from the node (x and z). `heights`
## has meters in its red (FORMAT_RF). In `cover`, red, green, blue and alpha say how much of each layer there is; null
## is all of the first one. `water` has the height of the still water in its red (FORMAT_RF), and `NO_WATER` where there
## is none: it shows wherever it is above the ground. Past the edge of the area the ground goes on as it is there.
func set_shape(heights: Image, cover: Image, area: Rect2, water: Image = null) -> void:
	if heights == null:
		heights = Image.create_empty(2, 2, false, Image.FORMAT_RF)
		area = Rect2(-0.5, -0.5, 1.0, 1.0)
	if heights.get_width() != heights.get_height() or heights.get_format() != Image.FORMAT_RF:
		push_error("SoftGround3D: `heights` has to be square and FORMAT_RF")
		return
	_side = heights.get_width()
	_heights = heights.get_data().to_float32_array()
	_map.map_width = _side
	_map.map_depth = _side
	_map.map_data = _heights
	_area = area
	_cover = cover
	if _cover == null:
		_cover = Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
		_cover.fill(Color(1.0, 0.0, 0.0, 0.0))
	var smaller_too := heights.duplicate() as Image
	smaller_too.generate_mipmaps()
	if water == null:
		water = Image.create_empty(1, 1, false, Image.FORMAT_RF)
		water.fill(Color(NO_WATER, 0.0, 0.0))
	_set_in_shaders(&"heights", ImageTexture.create_from_image(smaller_too))
	_set_in_shaders(&"still_water", ImageTexture.create_from_image(water))
	_set_in_shaders(&"cover", ImageTexture.create_from_image(_cover))
	_set_in_shaders(&"area", Vector4(area.position.x, area.position.y, area.size.x, area.size.y))
	_shape_body()
	_queue_blocks()


## Darkens the foot of what stands on the ground: grass, trees, walls. The image covers the same area as the shape, and
## its red says how much of the light it hides, from 0 to 1. Null is none.
func set_shade(shade: Image) -> void:
	_shade = shade
	var texture := ImageTexture.create_from_image(shade) if shade != null else null
	_set_in_shaders(&"shade", texture)


## Adds to the shade the foot of each thing that stands on the ground: trees, posts, rocks. `places` are in the world
## and `radii` in meters. It is darkest against the thing and is gone at twice its radius. Call it once with them all.
func shade_feet(places: PackedVector3Array, radii: PackedFloat32Array, strength := 0.85) -> void:
	var side := Vector2i(_area.size / FOOT_TEXEL_M).clampi(1, 4096)
	var shade := Image.create_empty(side.x, side.y, false, Image.FORMAT_R8)
	if _shade != null:
		shade = _shade.duplicate() as Image
		shade.convert(Image.FORMAT_R8)
		side = shade.get_size()
	var per_m := Vector2(side) / _area.size
	var values := shade.get_data()
	for i in places.size():
		var at := _to_area(places[i]) * Vector2(side) - Vector2(0.5, 0.5)
		var reach := radii[i] * 2.0
		var first := Vector2i((at - per_m * reach).ceil()).max(Vector2i.ZERO)
		var last := Vector2i((at + per_m * reach).floor()).min(side - Vector2i.ONE)
		for y in range(first.y, last.y + 1):
			for x in range(first.x, last.x + 1):
				var away := ((Vector2(x, y) - at) / per_m).length()
				var hidden := strength * smoothstep(reach, reach * 0.4, away)
				values[y * side.x + x] = maxi(values[y * side.x + x], int(hidden * 255.0))
	set_shade(Image.create_from_data(side.x, side.y, false, Image.FORMAT_R8, values))


## The height of the ground under `where`, in the world and without counting marks.
func height_at(where: Vector3) -> float:
	var at := _to_area(where) * _side - Vector2(0.5, 0.5)
	at = at.clamp(Vector2.ZERO, Vector2.ONE * (_side - 1))
	var corner := Vector2i(at)
	var next := (corner + Vector2i.ONE).min(Vector2i.ONE * (_side - 1))
	var part := at - Vector2(corner)
	var near := lerpf(_heights[corner.y * _side + corner.x], _heights[corner.y * _side + next.x], part.x)
	var far := lerpf(_heights[next.y * _side + corner.x], _heights[next.y * _side + next.x], part.x)
	return global_position.y + lerpf(near, far, part.y)


## How much of each of `layers` there is under `where`, from 0 to 1.
func layers_at(where: Vector3) -> PackedFloat32Array:
	var at := Vector2i((_to_area(where) * Vector2(_cover.get_size())).floor())
	var amount := _cover.get_pixelv(at.clamp(Vector2i.ZERO, _cover.get_size() - Vector2i.ONE))
	var found := PackedFloat32Array()
	var total := 0.0
	for i in mini(layers.size(), MAX_LAYERS):
		found.append(amount[i])
		total += amount[i]
	for i in found.size():
		found[i] /= maxf(total, 0.001)
	return found


## Leaves `mark` under `where`, turned `angle` radians around the vertical (0 looks at -Z, as a node). `strength`
## multiplies its depth. `is_mirrored` is for the other foot. What the ground is made of there decides the rest.
func press(mark: GroundMark, where: Vector3, angle := 0.0, strength := 1.0, is_mirrored := false) -> void:
	var added := GroundMarks.Print.new()
	added.mark = mark
	added.at = Vector2(where.x - global_position.x, where.z - global_position.z)
	added.turn = -angle
	added.is_mirrored = is_mirrored
	var softness := 0.0
	var rim := 0.0
	var amounts := layers_at(where)
	for i in amounts.size():
		if layers[i] != null:
			softness += amounts[i] * layers[i].softness
			rim += amounts[i] * layers[i].softness * layers[i].rim
			added.crumbled += amounts[i] * (1.0 - layers[i].holds_shape)
	if amounts.is_empty():
		softness = 1.0
		rim = 1.0
	added.depth = mark.depth_m * strength * softness
	added.rim = mark.rim_m * strength * rim
	if added.depth > 0.0 or added.rim > 0.0:
		marks.add(added)


## A wave running over the ground: it lifts it by `height` meters where its crest is, `radius` meters from `center` (in
## the world), `width` meters wide. Only to look at: what stands on the ground is not moved. Call it every frame while
## it runs, and with a `height` of 0 when it is over.
func show_wave(center: Vector3, radius: float, height: float, width := 5.0) -> void:
	var from := center - global_position
	_set_in_shaders(&"wave", Vector4(from.x, from.z, radius, maxf(height, 0.0)))
	_set_in_shaders(&"wave_width", maxf(width, 0.01))
	# Without room for it, Godot takes away the blocks right under the camera. In whole meters: a wave that grows does
	# not touch them in every frame.
	var room := ceilf(maxf(height, 0.0))
	if room != _lifted_m:
		_lifted_m = room
		for block: MeshInstance3D in _mesh.get_children():
			block.extra_cull_margin = room


func _to_area(where: Vector3) -> Vector2:
	var at := where - global_position
	return (Vector2(at.x, at.z) - _area.position) / _area.size


func _camera() -> Camera3D:
	if Engine.is_editor_hint():
		return Engine.get_singleton(&"EditorInterface").get_editor_viewport_3d(0).get_camera_3d()
	return get_viewport().get_camera_3d()


func _show_layers() -> void:
	var colors: Array[Texture2D] = []
	var normals: Array[Texture2D] = []
	var details: Array[Texture2D] = []
	var tints := PackedColorArray()
	var pressed_tints := PackedColorArray()
	var shapes := PackedVector4Array()
	var lumps_m := Vector4.ZERO
	for i in MAX_LAYERS:
		var layer: GroundLayer = layers[i] if i < layers.size() else null
		var shown := layer if layer != null else GroundLayer.new()
		colors.append(shown.color if shown.color != null else _plain(Color.WHITE))
		normals.append(shown.normal if shown.normal != null else _plain(Color(0.5, 0.5, 1.0)))
		details.append(shown.detail if shown.detail != null else _plain(Color(0.5, 0.9, 1.0)))
		tints.append(shown.tint)
		pressed_tints.append(shown.pressed_tint)
		lumps_m[i] = shown.lumps_m if layer != null else 0.0
		var pixels := shown.detail.get_width() if shown.detail != null else 1
		shapes.append(Vector4(shown.tile_m, shown.relief_m, minf(shown.wetness * wetness, 1.0), pixels / shown.tile_m))
	_set_in_shaders(&"colors", colors)
	_set_in_shaders(&"normals", normals)
	_set_in_shaders(&"details", details)
	_set_in_shaders(&"tints", tints)
	_set_in_shaders(&"pressed_tints", pressed_tints)
	_set_in_shaders(&"shapes", shapes)
	_set_in_shaders(&"lumps_m", lumps_m)
	_set_in_shaders(&"layer_count", mini(layers.size(), MAX_LAYERS))
	update_configuration_warnings()


# What a layer without one of its textures shows.
func _plain(color: Color) -> Texture2D:
	var image := Image.create_empty(1, 1, false, Image.FORMAT_RGB8)
	image.fill(color)
	return ImageTexture.create_from_image(image)


func _queue_blocks() -> void:
	if is_node_ready() and not _is_blocks_queued:
		_is_blocks_queued = true
		_make_blocks.call_deferred()


func _make_blocks() -> void:
	_is_blocks_queued = false
	for old in _mesh.get_children():
		old.free()
	var rings := GroundBlocks.ring_count(cells, finest_cell_m, reach_m)
	_step_m = GroundBlocks.step_m(finest_cell_m, rings)
	var lowest := _map.get_min_height() - _MARGIN_M
	var highest := _map.get_max_height() + _MARGIN_M
	_set_in_shaders(&"finest_m", finest_cell_m)
	_set_in_shaders(&"cell_per_m", 4.0 / cells)
	for block in GroundBlocks.make(cells, finest_cell_m, rings, lowest, highest, cast_shadows):
		block.material_override = _material
		block.extra_cull_margin = _lifted_m
		_mesh.add_child(block)
	_show_water()


# The water is drawn over the blocks that get close enough to reflect something.
func _show_water() -> void:
	for block: MeshInstance3D in _mesh.get_children():
		var box := block.transform * block.mesh.get_aabb()
		var nearest := box.position.max(-box.end).max(Vector3.ZERO)
		var is_near := Vector2(nearest.x, nearest.z).length() < REFLECTED_M
		block.material_overlay = _water if water_reflections and is_near else null


# The ground and its water read the same.
func _set_in_shaders(value_name: StringName, value: Variant) -> void:
	_material.set_shader_parameter(value_name, value)
	_water.set_shader_parameter(value_name, value)


# The mesh jumps and the ground stays. Whoever smooths over time (TAA, FSR 2, MetalFX) has to know, or it takes the
# jump for ground that moved and smears the frame before over this one.
func _move_mesh(place: Vector3) -> void:
	_mesh.position = place
	for block: MeshInstance3D in _mesh.get_children():
		block.force_update_transform()
		RenderingServer.instance_teleport(block.get_instance())


func _restart_marks() -> void:
	var before := marks
	marks = GroundMarks.new()
	marks.max_marks = max_marks
	marks.appear_s = appear_s
	marks.area_m = detail_reach_m * 2.0
	if before != null:
		marks.take_from(before)
		before.queue_free()
	add_child(marks, false, Node.INTERNAL_MODE_BACK)
	_set_in_shaders(&"marks", marks.get_texture())


# A height map has a meter between points, so the node that holds it is scaled.
func _shape_body() -> void:
	if not is_node_ready():
		return
	if _body != null:
		_body.queue_free()
		_body = null
	if collision_layer == 0 or Engine.is_editor_hint():
		return
	_body = StaticBody3D.new()
	_body.collision_layer = collision_layer
	_body.collision_mask = 0
	var holder := CollisionShape3D.new()
	if _side <= 2:
		holder.shape = WorldBoundaryShape3D.new()
	else:
		holder.shape = _map
		holder.scale = Vector3(_area.size.x / _side, 1.0, _area.size.y / _side)
		var middle := _area.get_center()
		holder.position = Vector3(middle.x, 0.0, middle.y)
	_body.add_child(holder)
	add_child(_body, false, Node.INTERNAL_MODE_BACK)
