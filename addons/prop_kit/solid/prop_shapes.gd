extends RefCounted

## What one StaticBody3D of a scene is solid with: its shapes, its layers and its physics material.

const PropPart := preload("res://addons/prop_kit/draw/prop_part.gd")

# The ones of each scene: thousands of props open theirs once.
static var _known: Dictionary[PackedScene, Array] = {}

var layer: int
var mask: int
var material: PhysicsMaterial
var shapes: Array[Shape3D] = []
## Where each shape is in its scene.
var places: Array[Transform3D] = []


## One for each StaticBody3D of `scene` that has a shape. A disabled shape is left out.
static func of(scene: PackedScene) -> Array:
	if scene not in _known:
		var found := []
		var open := scene.instantiate()
		var bodies := open.find_children("*", "StaticBody3D", true, false)
		if open is StaticBody3D:
			bodies.append(open)
		for body: StaticBody3D in bodies:
			var its := new(body, open)
			if its.shapes:
				found.append(its)
		open.free()
		_known[scene] = found
	return _known[scene]


func _init(body: StaticBody3D, top: Node) -> void:
	layer = body.collision_layer
	mask = body.collision_mask
	material = body.physics_material_override
	var place := PropPart.place_in(top, body)
	for owner in body.get_shape_owners():
		if body.is_shape_owner_disabled(owner):
			continue
		for i in body.shape_owner_get_shape_count(owner):
			shapes.append(body.shape_owner_get_shape(owner, i))
			places.append(place * body.shape_owner_get_transform(owner))
