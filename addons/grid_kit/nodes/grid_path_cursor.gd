@tool
@icon("res://addons/grid_kit/icons/grid_path_cursor.svg")
class_name GridPathCursor
extends Node3D

## Shows a path on the board its parent `GridView3D` draws, in order: `show_path(cells)` puts a step on each cell but
## the last, turned to face the next cell, and the end on the last one (the route a unit would walk, from
## `find_path`). `clear()` takes it away. On a board with heights each mark sits on top of its cell and follows it.

## A mark was made for the cell at `index` of the path (the last index is the end). It is not in the tree yet: number
## it, color it. Every `show_path` makes its marks again.
signal mark_created(index: int, cell: Vector2i, mark: Node3D)

## Marks the marks it made: a copy of the node (Ctrl+D, `duplicate()`) frees the ones it brought.
const MARK_META := &"_grid_path_mark"

## The scene on each cell but the last, turned so its forward (-Z) faces the next cell. Empty: a flat arrow in `color`.
@export var step: PackedScene
## The scene on the last cell. Empty: a flat cell shape in `color`.
@export var end: PackedScene
## Color of the default marks.
@export var color := Color(1.0, 0.89, 0.48, 0.8):
	set(value):
		color = value
		if _material != null:
			_material.albedo_color = value
## How high above its cell each mark floats, so it never fights with the tile.
@export_range(0.0, 1.0, 0.001, "or_greater") var lift := 0.03:
	set(value):
		lift = value
		_place_all()
## Size of the default marks relative to a cell.
@export_range(0.1, 1.0, 0.01) var fill := 0.6:
	set(value):
		fill = value
		_mesh_key = ""
		_place_all()

var _path: Array[Vector2i] = []
var _marks: Array[Node3D] = []
var _arrow := ArrayMesh.new()
var _cap := ArrayMesh.new()
var _mesh_key := ""
var _material: StandardMaterial3D
var _board: GridBoard


func _enter_tree() -> void:
	var view := get_parent() as GridView3D
	_board = view.board() if view != null else null
	if _board != null and not _board.rebuilt.is_connected(_place_all):
		_board.rebuilt.connect(_place_all)
		_board.cell_changed.connect(_on_cell_changed)
	for child in get_children():
		if child.has_meta(MARK_META) and not _marks.has(child):
			remove_child(child)
			child.queue_free()
	_place_all()


func _exit_tree() -> void:
	if _board != null and _board.rebuilt.is_connected(_place_all):
		_board.rebuilt.disconnect(_place_all)
		_board.cell_changed.disconnect(_on_cell_changed)
	_board = null


## Shows exactly this path, in this order (the marks of the path before are taken away). Cells off the board are
## shown too, at height 0. An empty list is `clear()`.
func show_path(cells: Array[Vector2i]) -> void:
	clear()
	if _board == null:
		return
	_path = cells.duplicate()
	_fit_meshes()
	var made: Array[Node3D] = []
	for i in _path.size():
		var mark := _make_mark(i == _path.size() - 1)
		if mark == null:
			for other in made:
				other.free()
			_path.clear()
			return
		mark.set_meta(MARK_META, true)
		made.append(mark)
	for i in made.size():
		_marks.append(made[i])
		_place(i, made[i])
		mark_created.emit(i, _path[i], made[i])
		add_child(made[i])


func clear() -> void:
	for mark in _marks:
		if is_instance_valid(mark):
			remove_child(mark)
			mark.queue_free()
	_marks.clear()
	_path.clear()


## The path shown now (empty when none).
func path() -> Array[Vector2i]:
	return _path.duplicate()


# The board changed its cells, its size or a height: every mark goes where its cell is now.
func _place_all() -> void:
	if _board == null or _marks.is_empty():
		return
	_fit_meshes()
	for i in _marks.size():
		_place(i, _marks[i])


func _on_cell_changed(cell: Vector2i, key: StringName, _value: Variant) -> void:
	if key == _board.height_key and _path.has(cell):
		_place_all()


# On its cell, turned toward the next one (the end is not turned).
func _place(index: int, mark: Node3D) -> void:
	var here := _board.cell_to_position(_path[index])
	var turn := Basis.IDENTITY
	if index < _path.size() - 1:
		var ahead := _board.cell_to_position(_path[index + 1]) - here
		if Vector2(ahead.x, ahead.z).length() > 0.0001:
			turn = Basis(Vector3.UP, atan2(-ahead.x, -ahead.z))
	mark.transform = Transform3D(turn, here + Vector3.UP * lift)


func _make_mark(last: bool) -> Node3D:
	var scene := end if last else step
	if scene != null:
		var made := scene.instantiate()
		if made is Node3D:
			return made
		if made != null:
			made.free()
		push_error("GridPathCursor: a step or end scene must have a Node3D root; nothing is shown")
		return null
	var mesh_node := MeshInstance3D.new()
	mesh_node.mesh = _cap if last else _arrow
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.albedo_color = color
		_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh_node.material_override = _material
	return mesh_node


# The default arrow (pointing to -Z) and end mark, made again in place only when the shape, size or `fill` change.
func _fit_meshes() -> void:
	var key := "%s|%s|%s" % [_board.grid.shape_name(), _board.cell_size, fill]
	if key == _mesh_key:
		return
	_mesh_key = key
	var size := _board.cell_size * fill
	var shaft := 0.12 * size
	var head := 0.3 * size
	var arrow := PackedVector2Array(
		[
			Vector2(-shaft, 0.4 * size),
			Vector2(shaft, 0.4 * size),
			Vector2(shaft, -0.05 * size),
			Vector2(head, -0.05 * size),
			Vector2(0.0, -0.5 * size),
			Vector2(-head, -0.05 * size),
			Vector2(-shaft, -0.05 * size),
		]
	)
	_fill_mesh(_arrow, Geometry2D.triangulate_polygon(arrow), arrow)
	var outline := _board.grid.cell_outline(size)
	_fill_mesh(_cap, Geometry2D.triangulate_polygon(outline), outline)


func _fill_mesh(mesh: ArrayMesh, triangles: PackedInt32Array, points: PackedVector2Array) -> void:
	mesh.clear_surfaces()
	if triangles.is_empty():
		return
	var vertices := PackedVector3Array()
	for index in triangles:
		vertices.append(Vector3(points[index].x, 0.0, points[index].y))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


func _get_configuration_warnings() -> PackedStringArray:
	if not get_parent() is GridView3D:
		return PackedStringArray(["GridPathCursor marks a path on its parent: make it a child of a GridView3D."])
	return PackedStringArray()
