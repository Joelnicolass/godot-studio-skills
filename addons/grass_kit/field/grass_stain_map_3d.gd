@tool
@icon("res://addons/grass_kit/icons/grass_stain_map_3d.svg")
class_name GrassStainMap3D
extends Node3D

## Stains on the grass and the ground around this node (oil, paint, snow, mud, blood): put it in the middle of
## the area, and call `stain()` where something lands or `pool()` where something spreads. The blades
## standing there wear the stain, and keep it as they bend in the wind; the game's ground wears the same
## one with `grasskit_ground_stain()` (field/grass_ground.gdshaderinc).
##
## The stains are kept as a list (`marks`) and drawn into one small map, only when one falls or changes.
## So they pile up and mix, each can spread, dry or fade on its own (its GrassStain says how), and
## `clear()` takes no time. Moving this node moves the area; the stains stay where they are in the
## world, and those outside the area do not show. What stains is seen from above: one level of ground.
##
## The map is global (shader globals), so there is one of these in a world, for every GrassField3D in it.
## Nothing is kept or drawn headless or on a dedicated server. The stains are never saved.

const GROUP := &"grass_stain_map_3d"
const SHADER := preload("grass_stain_map.gdshader")
## Longest side of the map (texels): a bigger area gets bigger texels.
const MAX_SIDE := 2048
## Silhouettes of the game's in use at the same time (the textures of grass_stain_map.gdshader).
const MAX_SHAPES := 4
## How often the map is drawn again while a stain spreads, and while one only dries or fades (s).
const SPREAD_EVERY_S := 0.03
const DRY_EVERY_S := 0.25

## The one whose map the shaders read.
static var _shown_id := 0

## The area that can be stained, around this node (m): x is its width, y its depth (z). It does not turn
## with the node.
@export var size_m := Vector2(16.0, 16.0):
	set(value):
		size_m = value.max(Vector2(0.5, 0.5))
		_refresh()
## Metres a texel of the map covers. Smaller = finer edges and drops, and a bigger map. The blades
## stand a few centimetres apart, so finer than that only shows on bare ground.
@export_range(0.01, 0.5, 0.005, "or_greater", "suffix:m") var texel_m := 0.04:
	set(value):
		texel_m = maxf(value, 0.005)
		_refresh()
## The most stains kept. One more, and the oldest goes.
@export_range(1, 4096) var max_stains := 256:
	set(value):
		max_stains = maxi(value, 1)
		marks.limit = max_stains
		_refresh()

@export_group("Try it")
## What the buttons below stain with. They are never saved with the scene.
@export var try_stain: GrassStain
## How big (m).
@export_range(0.05, 10.0, 0.05, "or_greater", "suffix:m") var try_radius_m := 0.7
## A stain, each press at another place of the area.
@export_tool_button("Stain", "Paint") var stain_button := _try.bind(Vector3.ZERO, 0.0)
## A long one, flying to the right.
@export_tool_button("Long stain", "Paint") var long_button := _try.bind(Vector3(1.5, 0.0, 0.4), 0.0)
## One that spreads for four seconds.
@export_tool_button("Pool", "Paint") var pool_button := _try.bind(Vector3.ZERO, 4.0)
@export_tool_button("Clear", "Clear") var clear_button := clear

## The stains, as data: what is on the ground now.
var marks := GrassStainMarks.new()

var _view: SubViewport
var _multimesh: MultiMesh
## One per half of the map.
var _materials: Array[ShaderMaterial] = []
var _watched: Array[GrassStain] = []
var _draw_asked := false
var _wait_s := 0.0
var _tried := 0


func _init() -> void:
	marks.limit = max_stains


func _enter_tree() -> void:
	add_to_group(GROUP)
	# Back in the tree (moved to another parent): its stains show again.
	if _view != null:
		_refresh()


func _ready() -> void:
	set_notify_transform(true)
	set_process(false)
	if not can_draw():
		return
	GrassGlobals.declare()
	_build()
	# Drawn once empty: its shader is ready before the first stain falls.
	_refresh()


func _exit_tree() -> void:
	if _shown_id == get_instance_id():
		_shown_id = 0
		GrassGlobals.write_no_stains()


func _get_configuration_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if is_inside_tree():
		if get_tree().get_nodes_in_group(GROUP).size() > 1:
			out.append("There is another GrassStainMap3D: the shaders read one map, the last one drawn.")
		if not global_basis.is_equal_approx(Basis.IDENTITY):
			out.append("The area does not turn or scale with this node: set size_m instead.")
	if maxf(size_m.x, size_m.y) / texel_m > MAX_SIDE:
		out.append("The map would pass %d texels a side: its texels cover %.3f m." % [MAX_SIDE, texel_in_use()])
	return out


## True when this process can draw stains: not headless, not a dedicated server.
func can_draw() -> bool:
	if GrassField3D.draw_anywhere:
		return true
	return DisplayServer.get_name() != "headless" and not OS.has_feature("dedicated_server")


## Stains the ground and the grass at `at` (world; its height does not matter) with `kind`, about
## `radius_m` around. `strength` (0..1) is how much it covers: less leaves blades clean here and there.
## `along` is the way it flew: the stain stretches that way over the ground, `along.length()` times
## longer than a round one (0 = round). The same call always gives the same shape.
func stain(kind: GrassStain, at: Vector3, radius_m: float, strength := 1.0, along := Vector3.ZERO) -> void:
	_add(kind, at, radius_m, strength, along, 0.0)


## Stains as `stain()` does, spreading from a small spot to `radius_m` in `grow_s` seconds.
func pool(kind: GrassStain, at: Vector3, radius_m: float, grow_s := 4.0, strength := 1.0) -> void:
	_add(kind, at, radius_m, strength, Vector3.ZERO, grow_s)


## Everything clean again, at once.
func clear() -> void:
	marks.clear()
	_tried = 0
	set_process(false)
	_watch([])
	if _shown_id == get_instance_id():
		GrassGlobals.write_no_stains()


## The area the map covers on the ground (x, z), on whole texels, so moving the node never makes the
## stains shimmer.
func area() -> Rect2:
	var texel := texel_in_use()
	var texels := map_size()
	var here := Vector2(global_position.x, global_position.z) if is_inside_tree() else Vector2.ZERO
	return Rect2((here - Vector2(texels) * texel * 0.5).snappedf(texel), Vector2(texels) * texel)


## Metres a texel covers: `texel_m`, or more when the area is too big for it.
func texel_in_use() -> float:
	return maxf(texel_m, maxf(size_m.x, size_m.y) / MAX_SIDE)


## Texels of the map over the area (the texture is twice as tall: grass_stain.gdshaderinc).
func map_size() -> Vector2i:
	return Vector2i((size_m / texel_in_use()).ceil()).clampi(1, MAX_SIDE)


func _process(delta: float) -> void:
	marks.advance(delta)
	_wait_s -= delta
	if _wait_s <= 0.0:
		_draw_map()


func _add(kind: GrassStain, at: Vector3, radius_m: float, strength: float, along: Vector3, grow_s: float) -> void:
	if kind == null:
		push_error("%s: stain with what? The GrassStain is null" % name)
		return
	if not can_draw() or radius_m <= 0.0 or strength <= 0.0:
		return
	var mark := marks.add(kind, Vector2(at.x, at.z), radius_m, strength, Vector2(along.x, along.z), grow_s)
	if mark == null:
		push_warning("%s: at most %d kinds of stain at once" % [name, GrassStainMarks.MAX_KINDS])
		return
	_refresh()


## Asks for the map to be drawn at the end of this frame, once however many stains fell in it.
func _refresh() -> void:
	update_gizmos()
	update_configuration_warnings()
	if _view == null or _draw_asked:
		return
	_draw_asked = true
	_draw_map.call_deferred()


func _draw_map() -> void:
	_draw_asked = false
	if _view == null or not is_inside_tree():
		return
	var texels := map_size()
	var covered := area()
	var kinds := marks.kinds()
	_watch(kinds)
	_view.size = Vector2i(texels.x, texels.y * 2)
	if _multimesh.instance_count != max_stains:
		_multimesh.instance_count = max_stains
	_multimesh.buffer = marks.buffer(covered.position, texel_in_use(), max_stains)
	# One at least: an empty square, so the first draw compiles the shader.
	_multimesh.visible_instance_count = clampi(marks.list.size(), 1, max_stains)
	_write_kinds(kinds, Vector2(texels))
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_wait_s = SPREAD_EVERY_S if marks.growing() else DRY_EVERY_S
	set_process(marks.changing())
	if marks.list.is_empty():
		if _shown_id == get_instance_id():
			GrassGlobals.write_no_stains()
		return
	_shown_id = get_instance_id()
	GrassGlobals.write_stains(_view.get_texture(), covered)


## The kinds' values for the shader, and the size of a half of the map.
func _write_kinds(kinds: Array[GrassStain], texels: Vector2) -> void:
	var colors := PackedVector4Array()
	var looks := PackedVector4Array()
	var more := PackedVector4Array()
	var shapes: Array[Texture2D] = []
	for kind in kinds:
		var shape := -1
		if kind.shape_texture != null:
			if not shapes.has(kind.shape_texture) and shapes.size() < MAX_SHAPES:
				shapes.append(kind.shape_texture)
			shape = shapes.find(kind.shape_texture)
			if shape < 0:
				push_warning("%s: at most %d silhouettes at once" % [name, MAX_SHAPES])
		colors.append(Vector4(kind.color.r, kind.color.g, kind.color.b, kind.thick_shade))
		looks.append(Vector4(kind.wet, kind.climb, kind.ragged, kind.drops))
		more.append(Vector4(kind.dry_shade, shape, 0.0, 0.0))
	for values: PackedVector4Array in [colors, looks, more]:
		values.resize(GrassStainMarks.MAX_KINDS)
	for index in _materials.size():
		var material := _materials[index]
		material.set_shader_parameter(&"half_size", texels)
		material.set_shader_parameter(&"kind_color", colors)
		material.set_shader_parameter(&"kind_look", looks)
		material.set_shader_parameter(&"kind_more", more)
		for shape in shapes.size():
			material.set_shader_parameter("shape_%d" % shape, shapes[shape])
		(_view.get_child(index) as Node2D).position.y = texels.y * index


## Keeps an ear on the kinds on the ground: a value changed in the inspector shows at once.
func _watch(kinds: Array[GrassStain]) -> void:
	for kind in _watched:
		if not kinds.has(kind) and kind.changed.is_connected(_refresh):
			kind.changed.disconnect(_refresh)
	for kind in kinds:
		if not kind.changed.is_connected(_refresh):
			kind.changed.connect(_refresh)
	_watched = kinds


## The map: a small 2D viewport nobody sees (internal, never saved), drawn only when asked.
func _build() -> void:
	_view = SubViewport.new()
	_view.disable_3d = true
	_view.transparent_bg = true
	_view.gui_disable_input = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_multimesh = MultiMesh.new()
	_multimesh.transform_format = MultiMesh.TRANSFORM_2D
	_multimesh.use_colors = true
	var square := QuadMesh.new()
	square.size = Vector2(2.0, 2.0)
	_multimesh.mesh = square
	for layer in 2:
		var material := ShaderMaterial.new()
		material.shader = SHADER
		material.set_shader_parameter(&"layer", layer)
		_materials.append(material)
		var half := MultiMeshInstance2D.new()
		half.multimesh = _multimesh
		half.material = material
		_view.add_child(half)
	add_child(_view, false, Node.INTERNAL_MODE_BACK)


## The inspector's buttons: a stain at the next of a spiral of places over the area.
func _try(along: Vector3, grow_s: float) -> void:
	if try_stain == null:
		push_warning("%s: set try_stain first (addons/grass_kit/stains/ has some)" % name)
		return
	var reach := size_m * 0.5 * sqrt(fmod(_tried * 0.15, 1.0))
	var way := Vector2.from_angle(_tried * 2.4)
	_tried += 1
	_add(try_stain, global_position + Vector3(way.x * reach.x, 0.0, way.y * reach.y), try_radius_m, 1.0, along, grow_s)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		_refresh()
