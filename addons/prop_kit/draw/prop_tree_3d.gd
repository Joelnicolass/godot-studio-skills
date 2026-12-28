@tool
@icon("res://addons/prop_kit/icons/prop_tree_3d.svg")
class_name PropTree3D
extends StaticBody3D

## A tree ready to plant: drag one of the scenes of `trees/` into yours, or put it in the variants of a PropScatter3D.
## It shows its near or its lighter mesh by distance, one melting into the other, and casts the shadow of a mesh of its
## own, much lighter. The crown takes the light by masses of leaves: the normals are in the model. PropBatch3D leaves
## these trees alone: the engine already draws equal meshes together, and each one needs its own distance.
## Your own tree works too: a scene with the meshes `Near`, `Middle`, `Crown` and `Shadow` (all of them optional).
## For thousands of them, PropField3D draws these same scenes without a node for each one.

const PropPart := preload("res://addons/prop_kit/draw/prop_part.gd")

## The tree: a scene with its meshes.
@export var model: PackedScene:
	set(value):
		model = value
		_refresh()
## What climbs it and hangs from it, if anything: the same kind of scene.
@export var vines: PackedScene:
	set(value):
		vines = value
		_refresh()
## Whether it shows its vines.
@export var has_vines := true:
	set(value):
		has_vines = value
		_refresh()
## How far each level is shown. Share one between all the trees.
@export var levels: PropTreeLevels:
	set(value):
		if levels and levels.changed.is_connected(_refresh):
			levels.changed.disconnect(_refresh)
		levels = value
		if levels:
			levels.changed.connect(_refresh)
		_refresh()

var _shown: Array[MeshInstance3D] = []
# The levels it uses when it has none.
var _plain_levels := PropTreeLevels.new()


func _ready() -> void:
	_refresh()


## Its models: the tree, and what climbs it.
func models() -> Array[PackedScene]:
	var found: Array[PackedScene] = []
	if model:
		found.append(model)
	if vines and has_vines:
		found.append(vines)
	return found


func _refresh() -> void:
	if not is_node_ready():
		return
	for old in _shown:
		old.queue_free()
	_shown.clear()
	for part: PropPart in PropPart.of_all(models()):
		_show(part)


func _show(part: PropPart) -> void:
	var limits := levels if levels else _plain_levels
	var shown := MeshInstance3D.new()
	shown.mesh = part.mesh
	shown.transform = part.place
	shown.material_override = part.material
	shown.layers = part.layers
	shown.cast_shadow = part.casts_with(limits)
	shown.custom_aabb = part.box(limits)
	var reach := part.reach(limits)
	shown.visibility_range_begin = reach.x
	shown.visibility_range_end = reach.y
	part.tell(limits)
	add_child(shown, false, Node.INTERNAL_MODE_BACK)
	_shown.append(shown)
