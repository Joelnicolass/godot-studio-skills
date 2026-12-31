@tool
@icon("res://addons/prop_kit/icons/prop_field_3d.svg")
class_name PropField3D
extends Node3D

## Draws thousands of props that the game sets by code, without a node for each one:
##     field.add(tree, place)   # for each prop
##     field.build()
## A prop is any scene with meshes, or a PropTree3D of the kit. Only its meshes are drawn, and with `is_solid` its
## StaticBody3D is there to bump into; its scripts do not run. When the props should be nodes (to edit them by hand,
## chop them down or cut the navmesh), use PropScatter3D and PropBatch3D. It draws in the editor too. With no display it
## draws nothing, and it is as solid as anywhere.

const PropPart := preload("res://addons/prop_kit/draw/prop_part.gd")
const PropShapes := preload("res://addons/prop_kit/solid/prop_shapes.gd")
const PropSolids := preload("res://addons/prop_kit/solid/prop_solids.gd")
# The golden ratio: its multiples, without their whole part, never crowd together.
const _SPREAD := 0.618034
# How many props in a row share a start: see _luck_of.
const _RUN := 8

## The side of the squares of props that are drawn together. With 0 each prop goes by itself and shows each level at
## its own distance: for the big ones, like trees. Small ones, like ferns or stones, go by squares: a small square
## leaves out more of what is not seen, and a big one takes fewer draws.
@export_range(0.0, 200.0, 1.0, "or_greater", "suffix:m") var square_m := 0.0:
	set(value):
		square_m = value
		_build_again()
## How far each level is drawn, by the name of the meshes: see PropTreeLevels. With none, a tree of the kit has its own,
## and any other mesh the range it has in its scene.
@export var levels: PropTreeLevels:
	set(value):
		if levels and levels.changed.is_connected(_build_again):
			levels.changed.disconnect(_build_again)
		levels = value
		if levels:
			levels.changed.connect(_build_again)
		_build_again()
## How far a shader takes the props out of their place, like the wind does with the leaves.
@export_range(0.0, 20.0, 0.1, "or_greater", "suffix:m") var moved_m := 0.0:
	set(value):
		moved_m = value
		_build_again()
## Whether the props are solid: characters, bodies and rays hit them, near or far. Each one has the shapes, the layers
## and the physics material of the StaticBody3D in its scene; a prop with none is only drawn. There is no node for each
## one: what hits a prop gets this PropField3D. Scale the props evenly: capsules, spheres and cylinders do not take
## another scale. To see the shapes in play, turn on Debug > Visible Collision Shapes.
@export var is_solid := false:
	set(value):
		is_solid = value
		_build_again()
## How many of the props there are, from none (0) to all (1). It can change in play, at once: a graphics option. The
## ones that go are spread all over, are always the same, and stop being solid. So in a networked game leave alone the
## fields with `is_solid`: each player would walk in a different forest.
@export_range(0.0, 1.0, 0.01) var amount_ratio := 1.0:
	set(value):
		amount_ratio = clampf(value, 0.0, 1.0)
		_show_amount()

var _props: Array[Prop] = []
var _is_built := false
var _is_waiting := false
# What the engine draws: its instances, where each one is, and the lots of the ones that go together.
var _drawn: Array[RID] = []
var _places: Array[Transform3D] = []
var _lots: Array[MultiMesh] = []
# For each instance, the luck of its props, from least to most.
var _lucks: Array[PackedFloat32Array] = []
# What is there to bump into.
var _solids := PropSolids.new()
var _solid_count := 0


## Sets a prop of `model` at `place`, as if it was a child of this node. It is drawn from the next `build` on.
## Nobody gets closer to it than `closest_m`, so the levels that are only for nearer than that are left out.
## `data` is its INSTANCE_CUSTOM, for a shader that reads it; it only goes with `square_m`.
func add(model: PackedScene, place: Transform3D, closest_m := 0.0, data := Color(0.0, 0.0, 0.0, 0.0)) -> void:
	var prop := Prop.new(model, place, closest_m, data)
	prop.luck = _luck_of(_props.size())
	_props.append(prop)


## Draws all that was added, and makes it solid with `is_solid`.
func build() -> void:
	_take_down()
	_is_built = true
	if not is_inside_tree():
		return
	if is_solid:
		_build_solids()
	if _can_draw():
		_build_drawn()
	_show_amount()


## Takes everything out.
func clear() -> void:
	_props.clear()
	_take_down()
	_is_built = false


## How many props there are.
func prop_count() -> int:
	return _props.size()


## How many draws they take, if all of them were in view and `amount_ratio` was 1.
func draw_count() -> int:
	return _drawn.size()


## How many props are solid, if `amount_ratio` was 1: the ones with a StaticBody3D in their scene.
func solid_count() -> int:
	return _solid_count


## The materials of all that was added, to give them what their shaders ask for.
func materials() -> Array[Material]:
	var found: Dictionary[Material, bool] = {}
	var seen: Dictionary[PackedScene, bool] = {}
	for prop in _props:
		if prop.model not in seen:
			seen[prop.model] = true
			for part: PropPart in PropPart.of(prop.model):
				for material in part.materials():
					found[material] = true
	return found.keys()


func _init() -> void:
	set_notify_transform(true)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_ENTER_WORLD:
			if _is_built:
				build()
		NOTIFICATION_EXIT_WORLD, NOTIFICATION_PREDELETE:
			_take_down()
		NOTIFICATION_TRANSFORM_CHANGED:
			for i in _drawn.size():
				RenderingServer.instance_set_transform(_drawn[i], global_transform * _places[i])
			_solids.move(global_transform)
		NOTIFICATION_VISIBILITY_CHANGED:
			_show_amount()


# The luck of the prop added in that place, from 0 up to 1. Each one is far from the ones added just before, which are
# usually beside it: so they go spread all over. Every run starts somewhere else: with a single one, props planted in
# even rows would go in stripes.
static func _luck_of(order: int) -> float:
	var start := hash(order / _RUN) / 4294967296.0
	# Under 1 also with the 32 bits that it is kept in: with a ratio of 1 all are drawn.
	return minf(fposmod(order * _SPREAD + start, 1.0), 0.9999)


# A prop is out, with all its parts, when its luck is not under `amount_ratio`.
func _show_amount() -> void:
	for i in _drawn.size():
		var is_any := _lucks[i][0] < amount_ratio
		RenderingServer.instance_set_visible(_drawn[i], is_any and is_visible_in_tree())
	for i in _lots.size():
		_lots[i].visible_instance_count = _lucks[i].bsearch(amount_ratio)
	_solids.keep(amount_ratio)


func _build_drawn() -> void:
	var told: Dictionary[PropPart, bool] = {}
	var together: Dictionary[Array, Array] = {}
	for prop in _props:
		var on := Vector2(prop.place.origin.x, prop.place.origin.z)
		var square := Vector2i((on / square_m).floor()) if square_m > 0.0 else Vector2i.ZERO
		for part: PropPart in PropPart.of(prop.model):
			if part not in told:
				told[part] = true
				part.tell(levels)
			var end := part.reach(levels).y
			if end > 0.0 and prop.closest_m > end:
				continue
			if square_m > 0.0:
				together.get_or_add([square, part], []).append(prop)
			else:
				var one := _draw(part.mesh.get_rid(), prop.place * part.place, part, part.reach(levels))
				RenderingServer.instance_set_custom_aabb(one, part.box(levels))
				_lucks.append(PackedFloat32Array([prop.luck]))
	for lot in together:
		_draw_lot(lot[1], together[lot])


func _build_solids() -> void:
	_solids.are_seen = get_tree().debug_collisions_hint
	for prop in _props:
		var bodies := PropShapes.of(prop.model)
		_solid_count += int(not bodies.is_empty())
		for its: PropShapes in bodies:
			_solids.add(its, prop.place, prop.luck)
	if _props and _solid_count == 0:
		push_warning("%s: is_solid is on, but no scene of its props has a StaticBody3D with a shape." % name)
	_solids.stand(get_world_3d(), global_transform, self)


# The props of one square, with one part of their model.
func _draw_lot(part: PropPart, props: Array) -> void:
	props.sort_custom(func(a: Prop, b: Prop) -> bool: return a.luck < b.luck)
	_lucks.append(PackedFloat32Array(props.map(func(prop: Prop) -> float: return prop.luck)))
	var has_data := props.any(func(prop: Prop) -> bool: return prop.data != Color(0.0, 0.0, 0.0, 0.0))
	var lot := MultiMesh.new()
	lot.transform_format = MultiMesh.TRANSFORM_3D
	lot.use_custom_data = has_data
	# In Compatibility, Godot 4.8 hands the custom data to COLOR when there are no colors.
	lot.use_colors = has_data
	lot.mesh = part.mesh
	lot.instance_count = props.size()
	var around := part.mesh.get_aabb()
	var box := AABB((props[0] as Prop).place.origin, Vector3.ZERO)
	for i in props.size():
		var prop: Prop = props[i]
		var place := prop.place * part.place
		lot.set_instance_transform(i, place)
		if has_data:
			lot.set_instance_custom_data(i, prop.data)
			lot.set_instance_color(i, Color.WHITE)
		box = box.merge(place * around).expand(prop.place.origin)
	_lots.append(lot)
	# The engine measures up to the middle of the lot, and any of its props can be closer or farther.
	var slack := box.size.length() * 0.5
	var reach := part.reach(levels)
	reach = Vector2(maxf(0.0, reach.x - slack), reach.y + slack if reach.y > 0.0 else 0.0)
	_draw(lot.get_rid(), Transform3D.IDENTITY, part, reach)


func _draw(what: RID, place: Transform3D, part: PropPart, reach: Vector2) -> RID:
	var one := RenderingServer.instance_create2(what, get_world_3d().scenario)
	RenderingServer.instance_set_transform(one, global_transform * place)
	RenderingServer.instance_set_layer_mask(one, part.layers)
	RenderingServer.instance_set_extra_visibility_margin(one, moved_m)
	var casts := part.casts_with(levels) as RenderingServer.ShadowCastingSetting
	RenderingServer.instance_geometry_set_cast_shadows_setting(one, casts)
	RenderingServer.instance_geometry_set_visibility_range(
		one, reach.x, reach.y, 0.0, 0.0, RenderingServer.VISIBILITY_RANGE_FADE_DISABLED
	)
	RenderingServer.instance_geometry_set_flag(one, RenderingServer.INSTANCE_FLAG_USE_BAKED_LIGHT, true)
	if part.material:
		RenderingServer.instance_geometry_set_material_override(one, part.material.get_rid())
	_drawn.append(one)
	_places.append(place)
	return one


func _take_down() -> void:
	for each in _drawn:
		RenderingServer.free_rid(each)
	_drawn.clear()
	_places.clear()
	_lots.clear()
	_lucks.clear()
	_solids.clear()
	_solid_count = 0


# After a change in the inspector: once, however many changes there were.
func _build_again() -> void:
	if _is_built and not _is_waiting and is_inside_tree():
		_is_waiting = true
		await get_tree().process_frame
		_is_waiting = false
		if _is_built:
			build()


static func _can_draw() -> bool:
	return PropBatch3D.draw_anywhere or DisplayServer.get_name() != "headless"


## One prop of the field.
class Prop:
	var model: PackedScene
	var place: Transform3D
	var closest_m: float
	var data: Color
	var luck := 0.0

	func _init(new_model: PackedScene, new_place: Transform3D, closest: float, new_data: Color) -> void:
		model = new_model
		place = new_place
		closest_m = closest
		data = new_data
