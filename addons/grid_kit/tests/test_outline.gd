extends "res://addons/grid_kit/tests/grid_test.gd"

## GridOutline: a scene on every cell around the board, drawn again when the board gets or loses cells (the tiles
## that stay are kept), more rings, the tile handed over before it enters the tree, and its warnings.

const WALL := preload("res://addons/grid_kit/examples/squares_3d/tiles/wall.tscn")


func _outline(board: GridBoard) -> GridOutline:
	var outline := GridOutline.new()
	outline.name = "Walls"
	outline.tile = WALL
	board.get_node(^"View").add_child(outline)
	return outline


func test_a_tile_on_every_cell_around_the_board() -> void:
	var board := build_square_board(3, 3)
	var outline := _outline(board)
	var made: Array = []
	outline.tile_created.connect(
		func(cell: Vector2i, tile: Node3D) -> void: made.append([cell, tile.is_inside_tree(), tile.position])
	)
	var drawn: Array[int] = [0]
	outline.drawn.connect(func() -> void: drawn[0] += 1)
	await tree.process_frame
	check(outline.cells() == board.outline(1), "the cells of outline(1): %s" % [outline.cells()])
	check(outline.cells().size() == 16 and outline.get_child_count() == 16, "16 around a 3 x 3 board")
	check(made.size() == 16 and not made[0][1], "each tile handed over before it enters the tree")
	var corner := Vector2i(-1, -1)
	check(made[0][0] == corner and made[0][2].is_equal_approx(board.cell_to_position(corner)), "on its cell's center")
	check(drawn[0] == 1, "drawn once")
	board.free()


func test_it_follows_the_board() -> void:
	var board := build_square_board(3, 3)
	var outline := _outline(board)
	await tree.process_frame
	var kept := outline.tile_at(Vector2i(1, -1))
	board.set_cells([Vector2i(3, 0), Vector2i(3, 1)] as Array[Vector2i], [] as Array[Vector2i])
	await tree.process_frame
	check(outline.cells() == board.outline(1), "drawn again around the new cells")
	check(outline.tile_at(Vector2i(3, 0)) == null and outline.tile_at(Vector2i(4, 0)) != null, "the wall moved out")
	check(outline.tile_at(Vector2i(1, -1)) == kept, "a tile that stays is the same node")
	board.cell_size = 2.0
	await tree.process_frame
	check(kept.position.is_equal_approx(board.cell_to_position(Vector2i(1, -1))), "a bigger cell moves the tiles")
	outline.rings = 2
	await tree.process_frame
	check(outline.cells() == board.outline(2) and outline.cells().size() == board.outline(2).size(), "two rings")
	outline.tile = null
	await tree.process_frame
	check(outline.cells().is_empty(), "no tile, nothing drawn")
	board.free()


func test_hexes_and_redraw() -> void:
	var board := build_board(1)
	var outline := _outline(board)
	await tree.process_frame
	check(outline.cells().size() == 12, "12 around a hex board of radius 1: %d" % outline.cells().size())
	var before := outline.tile_at(outline.cells()[0])
	outline.redraw()
	check(outline.tile_at(outline.cells()[0]) != before and outline.cells().size() == 12, "redraw makes new tiles")
	board.free()


func test_warnings() -> void:
	var lone := GridOutline.new()
	check(lone._get_configuration_warnings().size() == 2, "no GridView3D parent and no tile")
	lone.tile = WALL
	check(lone._get_configuration_warnings().size() == 1, "still no parent")
	lone.free()


func test_a_copy_and_a_tile_that_is_not_a_node3d() -> void:
	var board := build_square_board(2, 2)
	var outline := _outline(board)
	await tree.process_frame
	var copy := outline.duplicate() as GridOutline
	var brought := copy.get_child_count()
	board.get_node(^"View").add_child(copy)
	await tree.process_frame
	check(copy.cells() == outline.cells(), "the copy draws the same outline")
	check(brought == 12 and copy.get_child_count() == 12, "once: the 12 tiles it brought are freed (%d)" % brought)
	var bad := PackedScene.new()
	var plain := Node.new()
	bad.pack(plain)
	plain.free()
	outline.tile = bad
	await tree.process_frame
	check(outline.get_child_count() == 0 and outline.cells().is_empty(), "a tile that is not a Node3D draws nothing")
	var warned: PackedStringArray = outline._get_configuration_warnings()
	check(warned.size() == 1 and warned[0].contains("not a Node3D"), "and says so (%s)" % [warned])
	outline.tile = WALL
	await tree.process_frame
	check(outline.get_child_count() == 12 and outline.cells().size() == 12, "a good tile draws again")
	board.free()
