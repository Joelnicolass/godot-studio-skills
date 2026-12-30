extends "res://addons/stroke_kit/tests/stroke_test.gd"

## How a camera sees a line: where it goes on the screen, how wide it is there, and where it is cut.

const Paint := preload("res://addons/stroke_kit/core/stroke_paint.gd")


func _seen(places: Array[Vector3], lens := Projection.create_perspective(90.0, 2.0, 0.05, 100.0)) -> PackedVector4Array:
	var line := StrokeLine.through(PackedVector3Array(places))
	return Paint.seen(line.places, line.far, 0.5, lens, 2.0)


func test_places_and_sizes() -> void:
	var seen := _seen([Vector3(0, 0, -1), Vector3(1, 1, -2)])
	check(near(seen[0].x, 0.0) and near(seen[0].y, 0.0), "the middle of the screen")
	check(near(seen[0].z, 0.25), "half a metre at 1 m, with 90 degrees: a quarter of the height (%s)" % seen[0].z)
	check(near(seen[1].x, 0.25) and near(seen[1].y, -0.25), "right, and up is less: %s" % seen[1])
	check(near(seen[1].z, 0.125), "twice as far, half as wide")
	check(near(seen[1].w, sqrt(3.0) / 0.5), "how far along it is, in widths")


func test_an_orthogonal_camera() -> void:
	var seen := _seen([Vector3(0, 0, -1), Vector3(0, 1, -9)], Projection.create_orthogonal(-4, 4, -2, 2, 0.05, 100.0))
	check(near(seen[0].z, 0.125) and near(seen[1].z, 0.125), "as wide near and far: %s" % seen)
	check(near(seen[1].y, -0.25), "and in its place")


func test_what_goes_behind_is_cut() -> void:
	var seen := _seen([Vector3(0, -1, -4), Vector3(0, -1, 4)])
	check(seen.size() == 2, "up to the eye: %s" % seen)
	check(near(seen[1].w, 3.95 / 0.5, 0.001), "how far along it is there (%s)" % seen[1].w)
	seen = _seen([Vector3(0, 0, -1), Vector3(0, 0, 1), Vector3(1, 0, 1), Vector3(1, 0, -1)])
	check(seen.size() == 5 and seen[2].z == 0.0, "out and in again: two lines, and a break between them: %s" % seen)
	check(_seen([Vector3(0, 0, 1), Vector3(1, 0, 2)]).is_empty(), "all behind: nothing")


func test_the_grid() -> void:
	var grid := Paint.grid()
	check(grid == Paint.grid(), "one for every stroke")
	var arrays := grid.surface_get_arrays(0)
	check(
		(arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() == Paint.TILES * Paint.TILES * 4, "four corners a tile"
	)
	var text := FileAccess.get_file_as_string("res://addons/stroke_kit/shaders/stroke.gdshaderinc")
	check(text.contains("STROKE_TILES = %.1f" % Paint.TILES), "as many as the shader thinks")
	check(text.contains("line[%d]" % StrokeLine.MOST), "and as many places")
	check(text.contains("STROKE_NEAR = %s" % Paint.NEAR), "cut at the same place")
