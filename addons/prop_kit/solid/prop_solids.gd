extends RefCounted

## Makes thousands of props solid with no node: one body of the physics server for each square of them, near or far.
## Measured with 2200 trees of four capsules: 3 MB and nothing per frame, against 28 MB with a StaticBody3D for each
## tree. So few bodies also stay far from the limit of Jolt, 10240.

const PropShapes := preload("res://addons/prop_kit/solid/prop_shapes.gd")
const _SQUARE_M := 16.0

## Whether the shapes are drawn, for Debug > Visible Collision Shapes. For the ones added from here on.
var are_seen := false

# By square, layers and material.
var _lots: Dictionary[Array, Lot] = {}
var _ratio := 1.0


## Adds what a prop at `place` is solid with. Its `luck` says when it goes: see `keep`.
func add(its: PropShapes, place: Transform3D, luck: float) -> void:
	var square := Vector3(place.origin.x, 0.0, place.origin.z).snappedf(_SQUARE_M)
	var key := [square, its.layer, its.mask, its.material]
	var lot := _lots.get(key) as Lot
	if not lot:
		lot = Lot.new(its, square)
		_lots[key] = lot
	place.origin -= square
	var is_out := luck >= _ratio
	for i in its.shapes.size():
		PhysicsServer3D.body_add_shape(lot.body, its.shapes[i].get_rid(), place * its.places[i], is_out)
		lot.lucks.append(luck)
		if are_seen:
			var outline := RenderingServer.instance_create()
			RenderingServer.instance_set_base(outline, its.shapes[i].get_debug_mesh().get_rid())
			RenderingServer.instance_set_visible(outline, not is_out)
			lot.outlines.append(outline)


## Puts all of them in the world, with the field at `at`. What hits one gets `met`.
func stand(world: World3D, at: Transform3D, met: Node) -> void:
	move(at)
	for lot: Lot in _lots.values():
		PhysicsServer3D.body_attach_object_instance_id(lot.body, met.get_instance_id())
		PhysicsServer3D.body_set_space(lot.body, world.space)
		for outline in lot.outlines:
			RenderingServer.instance_set_scenario(outline, world.scenario)


## Takes all of them to `at`, where the field is now.
func move(at: Transform3D) -> void:
	for lot: Lot in _lots.values():
		var there := at * lot.middle
		PhysicsServer3D.body_set_state(lot.body, PhysicsServer3D.BODY_STATE_TRANSFORM, there)
		for i in lot.outlines.size():
			var place := there * PhysicsServer3D.body_get_shape_transform(lot.body, i)
			RenderingServer.instance_set_transform(lot.outlines[i], place)


## Keeps the ones with a luck under `ratio`. The others are not solid until it goes up again.
func keep(ratio: float) -> void:
	var least := minf(ratio, _ratio)
	var most := maxf(ratio, _ratio)
	var is_out := ratio < _ratio
	_ratio = ratio
	for lot: Lot in _lots.values():
		var changed := PackedInt32Array()
		for i in lot.lucks.size():
			if lot.lucks[i] >= least and lot.lucks[i] < most:
				changed.append(i)
		if changed.is_empty():
			continue
		# In a space, Jolt makes the whole body again after each shape: ten times slower with a forest.
		var space := PhysicsServer3D.body_get_space(lot.body)
		PhysicsServer3D.body_set_space(lot.body, RID())
		for i in changed:
			PhysicsServer3D.body_set_shape_disabled(lot.body, i, is_out)
			if lot.outlines:
				RenderingServer.instance_set_visible(lot.outlines[i], not is_out)
		PhysicsServer3D.body_set_space(lot.body, space)


## Takes them out of the world.
func clear() -> void:
	for lot: Lot in _lots.values():
		PhysicsServer3D.free_rid(lot.body)
		for outline in lot.outlines:
			RenderingServer.free_rid(outline)
	_lots.clear()


## The props of one square that share their layers and their material: one body.
class Lot:
	var body := PhysicsServer3D.body_create()
	var middle: Transform3D
	## Of the prop of each shape.
	var lucks := PackedFloat32Array()
	var outlines: Array[RID] = []

	func _init(like: PropShapes, square: Vector3) -> void:
		middle.origin = square
		PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
		PhysicsServer3D.body_set_collision_layer(body, like.layer)
		PhysicsServer3D.body_set_collision_mask(body, like.mask)
		var material := like.material
		if material:
			# The signs are how the engine is told of `rough` and `absorbent`.
			var friction := -material.friction if material.rough else material.friction
			var bounce := -material.bounce if material.absorbent else material.bounce
			PhysicsServer3D.body_set_param(body, PhysicsServer3D.BODY_PARAM_FRICTION, friction)
			PhysicsServer3D.body_set_param(body, PhysicsServer3D.BODY_PARAM_BOUNCE, bounce)
