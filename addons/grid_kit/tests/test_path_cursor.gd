extends "res://addons/grid_kit/tests/grid_test.gd"

## GridPathCursor: a step on each cell but the last, turned to the next cell, and the end on the last; marks handed over
## in order before they enter the tree; scenes of your own; heights; clear.

const STEP := preload("res://addons/grid_kit/examples/squares_3d/tiles/wall.tscn")


func _path_cursor(board: GridBoard) -> GridPathCursor:
	var cursor := GridPathCursor.new()
	cursor.name = "Route"
	board.get_node(^"View").add_child(cursor)
	return cursor


## Where the mark's forward (-Z) points, on the board plane.
func _forward(mark: Node3D) -> Vector2:
	var ahead := -mark.transform.basis.z
	return Vector2(ahead.x, ahead.z).normalized()


func test_steps_face_the_next_cell_and_the_last_is_the_end() -> void:
	var board := build_square_board(4, 4)
	var cursor := _path_cursor(board)
	var made: Array = []
	cursor.mark_created.connect(
		func(index: int, cell: Vector2i, mark: Node3D) -> void: made.append([index, cell, mark.is_inside_tree()])
	)
	var route: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1)]
	cursor.show_path(route)
	check(cursor.path() == route and cursor.get_child_count() == 3, "three marks, the path as given")
	check(str(made) == "[[0, (0, 0), false], [1, (1, 0), false], [2, (1, 1), false]]", "in order, before the tree")
	var marks := cursor.get_children()
	check(_forward(marks[0]).is_equal_approx(Vector2(1, 0)), "the first points to (1, 0): %s" % _forward(marks[0]))
	check(_forward(marks[1]).is_equal_approx(Vector2(0, 1)), "the second points to (1, 1): %s" % _forward(marks[1]))
	var step_mesh := (marks[0] as MeshInstance3D).mesh
	var end_mesh := (marks[2] as MeshInstance3D).mesh
	check(step_mesh == (marks[1] as MeshInstance3D).mesh and end_mesh != step_mesh, "arrows share a mesh; the end not")
	check(marks[2].transform.basis.is_equal_approx(Basis.IDENTITY), "the end is not turned")
	var lifted := board.cell_to_position(Vector2i(1, 1)) + Vector3.UP * cursor.lift
	check(marks[2].position.is_equal_approx(lifted), "on its cell, a little above")
	board.free()


func test_a_new_path_replaces_the_old_one_and_clear() -> void:
	var board := build_square_board(4, 4)
	var cursor := _path_cursor(board)
	cursor.show_path(board.find_path(Vector2i(0, 0), Vector2i(3, 0)))
	check(cursor.path().size() == 4, "four cells")
	cursor.show_path([Vector2i(2, 2)] as Array[Vector2i])
	await tree.process_frame
	check(cursor.get_child_count() == 1 and cursor.path() == ([Vector2i(2, 2)] as Array[Vector2i]), "one cell: the end")
	cursor.show_path([] as Array[Vector2i])
	await tree.process_frame
	check(cursor.get_child_count() == 0 and cursor.path().is_empty(), "an empty path shows nothing")
	cursor.show_path(board.find_path(Vector2i(0, 0), Vector2i(0, 2)))
	cursor.clear()
	await tree.process_frame
	check(cursor.get_child_count() == 0 and cursor.path().is_empty(), "clear takes it away")
	board.free()


func test_scenes_of_your_own_and_hexes() -> void:
	var board := build_board(2)
	var cursor := _path_cursor(board)
	cursor.step = STEP
	var from := Vector2i(0, 0)
	var to := board.neighbor(from, 1)
	cursor.show_path([from, to] as Array[Vector2i])
	var first := cursor.get_child(0) as Node3D
	check(first.scene_file_path == STEP.resource_path, "the step scene")
	var ahead := board.cell_to_position(to) - board.cell_to_position(from)
	var want := Vector2(ahead.x, ahead.z).normalized()
	check(_forward(first).is_equal_approx(want), "turned toward its neighbor on hexes: %s" % _forward(first))
	check(cursor.get_child(1) is MeshInstance3D, "no end scene: the default end")
	board.free()


func test_marks_follow_the_heights() -> void:
	var board := build_square_board(3, 3)
	board.height_key = &"height"
	var cursor := _path_cursor(board)
	cursor.show_path([Vector2i(0, 0), Vector2i(1, 0)] as Array[Vector2i])
	board.set_value(Vector2i(1, 0), &"height", 2)
	var end := cursor.get_child(1) as Node3D
	check(is_equal_approx(end.position.y, 2.0 + cursor.lift), "the end climbs with its cell: %s" % end.position.y)
	var step := cursor.get_child(0) as Node3D
	check(_forward(step).is_equal_approx(Vector2(1, 0)), "the step still points flat to it")
	board.free()


func test_warning() -> void:
	var lone := GridPathCursor.new()
	check(lone._get_configuration_warnings().size() == 1, "no GridView3D parent")
	lone.free()


func test_a_copy_a_bad_scene_and_another_board() -> void:
	var board := build_square_board(4, 4)
	var cursor := _path_cursor(board)
	var route := board.find_path(Vector2i(0, 0), Vector2i(2, 0))
	cursor.show_path(route)
	var copy := cursor.duplicate() as GridPathCursor
	var brought := copy.get_child_count()
	board.get_node(^"View").add_child(copy)
	await tree.process_frame
	check(brought == 3 and copy.get_child_count() == 0, "a copy keeps none of the 3 marks it brought (%d)" % brought)
	check(copy.path().is_empty(), "and shows no path")
	var bad := PackedScene.new()
	var plain := Node.new()
	bad.pack(plain)
	plain.free()
	cursor.step = bad
	cursor.show_path(route)
	await tree.process_frame
	check(cursor.get_child_count() == 0 and cursor.path().is_empty(), "a step that is not a Node3D shows nothing")
	cursor.step = null
	cursor.show_path(route)
	var other := build_square_board(4, 4)
	other.cell_size = 2.0
	cursor.reparent(other.get_node(^"View"), false)
	var end := cursor.get_child(2) as Node3D
	var lifted := func(cell: Vector2i) -> Vector3: return other.cell_to_position(cell) + Vector3.UP * cursor.lift
	check(end.position.is_equal_approx(lifted.call(Vector2i(2, 0))), "on another board, the marks go to its cells")
	other.cell_size = 3.0
	check(end.position.is_equal_approx(lifted.call(Vector2i(2, 0))), "and follow its cell size")
	cursor.lift = 0.5
	check(is_equal_approx(end.position.y, 0.5), "lift moves them up")
	board.free()
	other.free()
