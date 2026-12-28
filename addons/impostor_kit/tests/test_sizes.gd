extends "res://addons/impostor_kit/tests/impostor_test.gd"

## How the photos are laid out, and how thousands of places are split.


func test_a_sheet_is_as_square_as_it_can() -> void:
	check(ImpostorSet.grid_for(96, Vector2i(128, 128)) == Vector2i(10, 10), "square photos, square sheet")
	var grid := ImpostorSet.grid_for(96, Vector2i(128, 192))
	check(grid.x * grid.y >= 96, "all the photos fit")
	check(absi(grid.x * 128 - grid.y * 192) <= 192, "tall photos, more columns: %s" % grid)


func test_the_sheets_of_all_the_models_fit_in_an_image() -> void:
	for count: int in [1, 7, 32]:
		var layers := ImpostorSet.layers_for(count, Vector2i(1500, 1500))
		check(layers.x * layers.y >= count, "%d models fit" % count)
		check(maxi(layers.x, layers.y) * 1500 <= ImpostorSet.MAX_SHEET_PX, "and the image is not too big")
	check(ImpostorSet.layers_for(5, Vector2i(9000, 9000)) == Vector2i.ZERO, "these do not, and it says so")


func test_photos_shrink_in_whole_pixels() -> void:
	var photos := ImpostorSet.new()
	photos.photo_px = Vector2i(131, 4000)
	var plan := photos.plan_photos()
	check(plan.photo_px == Vector2i(128, 1024), "rounded, and no bigger than the most: %s" % plan.photo_px)
	check(plan.count() == photos.sides * photos.heights, "one photo per side and height")


func test_every_place_is_in_one_cell() -> void:
	var places: Array[Transform3D] = []
	for i in 500:
		places.append(Transform3D(Basis.IDENTITY, Vector3(sin(i) * 200.0, 0.0, cos(i * 1.7) * 200.0)))
	var seen := {}
	for cell: Vector2i in ImpostorSet.cells_of(places, 50.0):
		for i: int in ImpostorSet.cells_of(places, 50.0)[cell]:
			seen[i] = true
			var at := places[i].origin / 50.0 - Vector3(cell.x, 0.0, cell.y)
			if at.x < 0.0 or at.x > 1.0 or at.z < 0.0 or at.z > 1.0:
				check(false, "%s is not in the cell %s" % [places[i].origin, cell])
	check(seen.size() == 500, "none is lost")


func test_the_cameras_go_all_around() -> void:
	var photos := ImpostorSet.new()
	photos.lowest_deg = -10.0
	photos.highest_deg = 90.0
	var plan := photos.plan_photos()
	check(plan.turn_of(0).z.is_equal_approx(Vector3(0.0, sin(deg_to_rad(-10.0)), cos(deg_to_rad(-10.0)))), "the first")
	check(plan.turn_of(plan.sides / 4).z.x > 0.98, "a quarter of the way there, from the right")
	check(plan.turn_of(plan.count() - 1).z.is_equal_approx(Vector3.UP), "the last ones, from above")
	check(plan.turn_of(plan.count() - 1).is_finite(), "even there it has a right and an up")
