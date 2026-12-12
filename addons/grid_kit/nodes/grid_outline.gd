@tool
@icon("res://addons/grid_kit/icons/grid_outline.svg")
class_name GridOutline
extends Node3D

## Draws a scene on every cell around the board its parent `GridView3D` draws (`GridBoard.outline(rings)`): the walls
## around a room, a fence, a frame, a coast. It follows the board, in the editor too: paint or remove cells and the
## outline is drawn again. Each tile sits on its cell's center (those cells are off the board: height 0) and
## `tile_created` hands it to you before it enters the tree, to turn it toward the room or pick another piece
## (`board.neighbors(cell)` lists the board cells next to it).

## A tile for `cell` was made and placed on the cell's center. It is not in the tree yet: what you set on it here is
## already there in its `_ready`.
signal tile_created(cell: Vector2i, tile: Node3D)
## The tiles match the board's outline again.
signal drawn

## Marks the tiles it made: a copy of the node (Ctrl+D, `duplicate()`) frees the ones it brought and draws its own.
const TILE_META := &"_grid_outline_tile"

## The scene drawn on each cell of the outline. Empty: nothing is drawn.
@export var tile: PackedScene:
	set(value):
		tile = value
		_full_redraw = true
		_queue_sync()
		update_configuration_warnings()
## How many cells thick the outline is: 1, the cells that touch the board (on squares a corner is enough); 2, those
## and the ones around them, and so on.
@export_range(1, 8) var rings := 1:
	set(value):
		rings = maxi(value, 1)
		_queue_sync()

var _tiles: Dictionary[Vector2i, Node3D] = {}
## The tile scene last checked for a Node3D root, and the answer: a bad one is reported once, not on every stroke.
var _checked_tile: PackedScene
var _tile_ok := false
var _board: GridBoard
var _sync_queued := false
var _full_redraw := false


func _enter_tree() -> void:
	var view := get_parent() as GridView3D
	_board = view.board() if view != null else null
	if _board != null and not _board.rebuilt.is_connected(_queue_sync):
		_board.rebuilt.connect(_queue_sync)
	var mine := _tiles.values()
	for child in get_children():
		if child.has_meta(TILE_META) and not mine.has(child):
			remove_child(child)
			child.queue_free()
	_queue_sync()


func _exit_tree() -> void:
	if _board != null and _board.rebuilt.is_connected(_queue_sync):
		_board.rebuilt.disconnect(_queue_sync)
	_board = null


## Draws every tile again now.
func redraw() -> void:
	_full_redraw = false
	for cell: Vector2i in _tiles.keys():
		_free_tile(cell)
	_sync()


## The tile drawn at `cell`, or null.
func tile_at(cell: Vector2i) -> Node3D:
	return _tiles.get(cell)


## The cells with a tile, sorted by row and then column.
func cells() -> Array[Vector2i]:
	var list: Array[Vector2i] = []
	list.assign(_tiles.keys())
	list.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	return list


# Many changes in a frame (a brush stroke, the inspector) make one pass.
func _queue_sync() -> void:
	if _sync_queued or not is_inside_tree():
		return
	_sync_queued = true
	_flush.call_deferred()


func _flush() -> void:
	_sync_queued = false
	if _full_redraw:
		redraw()
	else:
		_sync()


# Frees the tiles of cells that are no longer around the board, draws the missing ones and moves the rest to where
# the board puts them now (its cell size may have changed).
func _sync() -> void:
	if _board == null or not _tile_ready():
		for cell: Vector2i in _tiles.keys():
			_free_tile(cell)
		drawn.emit()
		return
	var wanted := _board.outline(rings)
	var present: Dictionary[Vector2i, bool] = {}
	for cell in wanted:
		present[cell] = true
	for cell: Vector2i in _tiles.keys():
		if not present.has(cell):
			_free_tile(cell)
	for cell in wanted:
		if _tiles.has(cell):
			_tiles[cell].position = _board.cell_to_position(cell)
		else:
			_draw_cell(cell)
	drawn.emit()


func _draw_cell(cell: Vector2i) -> void:
	var made := tile.instantiate()
	var node := made as Node3D
	if node == null:
		if made != null:
			made.free()
		return
	node.set_meta(TILE_META, true)
	node.position = _board.cell_to_position(cell)
	_tiles[cell] = node
	tile_created.emit(cell, node)
	add_child(node)


func _free_tile(cell: Vector2i) -> void:
	var node: Node3D = _tiles.get(cell)
	_tiles.erase(cell)
	if node != null and is_instance_valid(node):
		remove_child(node)
		node.queue_free()


# True when `tile` makes a Node3D (checked once per scene).
func _tile_ready() -> bool:
	if tile == null:
		return false
	if _checked_tile != tile:
		_checked_tile = tile
		var probe := tile.instantiate()
		_tile_ok = probe is Node3D
		if probe != null:
			probe.free()
		if not _tile_ok:
			push_error("GridOutline: the tile scene must have a Node3D root")
		update_configuration_warnings()
	return _tile_ok


func _get_configuration_warnings() -> PackedStringArray:
	var warnings := PackedStringArray()
	if not get_parent() is GridView3D:
		warnings.append("GridOutline draws around its parent's board: make it a child of a GridView3D.")
	if tile == null:
		warnings.append("No tile: set the scene drawn on each cell around the board.")
	elif _checked_tile == tile and not _tile_ok:
		warnings.append("The tile scene's root is not a Node3D: nothing is drawn.")
	return warnings
