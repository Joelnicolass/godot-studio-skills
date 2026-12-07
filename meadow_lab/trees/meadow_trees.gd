@tool
class_name MeadowTrees
extends Node3D

## Many copies of one tree, drawn with MultiMeshes: one per square of ground (`cell_m`), so each
## square is culled on its own and takes its own level of detail, and a few hundred trees cost a
## few hundred draws. Godot makes the levels of detail when it imports a model (generate_lods) and
## picks one for a whole square from its nearest point: a small square fits each tree's distance.
## Beyond `far_from_m` from the camera a square draws `far_model` instead (a lighter trunk, half the
## cards). Nearer, the tree you see is `model` and its shadow is `far_model`'s, drawn for the shadow
## only: the sun's shadow draws every tree once or twice more, and half the cards hardly show in a
## shadow on the grass. Squares farther than `shadow_reach_m` from this node cast no shadow.
## Built when the node enters the tree and whenever a value changes, in the editor too. Only
## `trees` is saved; the MultiMeshes are made again from it.

## The tree: a scene with a MeshInstance3D (the first one found is drawn, with its materials).
@export var model: PackedScene:
	set(value):
		model = value
		_rebuild()
## The same tree with fewer triangles, drawn beyond `far_from_m`. Empty: `model` at every distance.
@export var far_model: PackedScene:
	set(value):
		far_model = value
		_rebuild()
## Where each tree stands, in this node's space, with its turn and size.
@export var trees: Array[Transform3D] = []:
	set(value):
		trees = value
		_rebuild()
## The side of a square (m).
@export_range(5.0, 200.0, 1.0, "suffix:m") var cell_m := 16.0:
	set(value):
		cell_m = value
		_rebuild()
## From how far from the camera a square draws `far_model` (m).
@export_range(0.0, 1000.0, 1.0, "suffix:m") var far_from_m := 60.0:
	set(value):
		far_from_m = value
		_rebuild()
## Squares whose middle is farther than this from this node cast no shadow (m).
@export_range(0.0, 1000.0, 1.0, "suffix:m") var shadow_reach_m := 88.0:
	set(value):
		shadow_reach_m = value
		_rebuild()

var _built: Array[MultiMeshInstance3D] = []


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for node in _built:
		node.queue_free()
	_built.clear()
	var near := _mesh_of(model)
	if near.is_empty():
		return
	var far := _mesh_of(far_model)
	var cells: Dictionary[Vector2i, Array] = {}
	for tree in trees:
		var key := Vector2i(floori(tree.origin.x / cell_m), floori(tree.origin.z / cell_m))
		if not cells.has(key):
			cells[key] = []
		cells[key].append(tree)
	for key in cells:
		var middle := Vector3((key.x + 0.5) * cell_m, 0.0, (key.y + 0.5) * cell_m)
		var shadow := Vector2(middle.x, middle.z).length() <= shadow_reach_m
		var on := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if far.is_empty():
			_cell(near, cells[key], middle, on)
			continue
		var near_cell := _cell(near, cells[key], middle, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		near_cell.visibility_range_end = far_from_m
		near_cell.visibility_range_end_margin = 4.0
		if shadow:
			var near_shadow := _cell(far, cells[key], middle, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
			near_shadow.visibility_range_end = far_from_m
			near_shadow.visibility_range_end_margin = 4.0
		var far_cell := _cell(far, cells[key], middle, on)
		far_cell.visibility_range_begin = far_from_m
		far_cell.visibility_range_begin_margin = 4.0


# The mesh of a scene's first MeshInstance3D and where it sits in the scene: [mesh, transform].
func _mesh_of(scene: PackedScene) -> Array:
	if scene == null:
		return []
	var root := scene.instantiate()
	var found: Array = []
	var instances := root.find_children("*", "MeshInstance3D", true, false)
	if not instances.is_empty():
		var instance := instances[0] as MeshInstance3D
		var place := Transform3D.IDENTITY
		var node: Node = instance
		while node != root:
			place = (node as Node3D).transform * place
			node = node.get_parent()
		found = [instance.mesh, place]
	root.free()
	return found


func _cell(mesh: Array, cell_trees: Array, middle: Vector3,
		casting: GeometryInstance3D.ShadowCastingSetting) -> MultiMeshInstance3D:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh[0] as Mesh
	multimesh.instance_count = cell_trees.size()
	for i in cell_trees.size():
		var tree: Transform3D = cell_trees[i]
		tree.origin -= middle
		multimesh.set_instance_transform(i, tree * (mesh[1] as Transform3D))
	var cell := MultiMeshInstance3D.new()
	cell.multimesh = multimesh
	cell.position = middle
	cell.cast_shadow = casting
	add_child(cell, false, INTERNAL_MODE_FRONT)
	_built.append(cell)
	return cell
