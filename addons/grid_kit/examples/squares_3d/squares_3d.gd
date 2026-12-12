extends Node3D

## A board of squares, 8 x 8, with two tiles in a checker pattern and a wall around it (`GridOutline`). Click a cell:
## the cells within 2 steps light up (white) and arrows show the path from the cell you clicked before
## (`GridPathCursor`, yellow).

@export var board: GridBoard
@export var view: GridView3D
@export var reach: GridCursor
@export var route: GridPathCursor

var _last_clicked := CellGrid.NO_CELL


func _ready() -> void:
	for cell in board.cells():
		board.set_value(cell, &"terrain", &"light" if (cell.x + cell.y) % 2 == 0 else &"dark")
	view.cell_clicked.connect(_on_cell_clicked)


func _on_cell_clicked(cell: Vector2i) -> void:
	reach.highlight(board.cells_in_range(cell, 2))
	if _last_clicked == CellGrid.NO_CELL:
		route.clear()
	else:
		route.show_path(board.find_path(_last_clicked, cell))
	_last_clicked = cell
