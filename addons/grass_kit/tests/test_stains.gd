extends "res://addons/grass_kit/tests/grass_test.gd"

## The stains: GrassStainMarks (the same stain gives the same shape, the oldest goes past the limit, a
## pool spreads, a stain dries and fades, what the MultiMesh gets) and GrassStainMap3D (nothing kept
## headless, drawn only when something changes, cleared at once, nothing saved in the scene).


func _stain(props := {}) -> GrassStain:
	var stain := GrassStain.new()
	for key: String in props:
		stain.set(key, props[key])
	return stain


func _map() -> GrassStainMap3D:
	GrassField3D.draw_anywhere = true
	var map := GrassStainMap3D.new()
	map.size_m = Vector2(8, 4)
	map.texel_m = 0.1
	map.max_stains = 4
	root.add_child(map)
	return map


func _frames(count := 2) -> void:
	for i in count:
		await tree.process_frame


func _view(map: GrassStainMap3D) -> SubViewport:
	for child in map.get_children(true):
		if child is SubViewport:
			return child
	return null


func test_the_same_stain_has_the_same_shape() -> void:
	var paint := _stain()
	var one := GrassStainMarks.new()
	var two := GrassStainMarks.new()
	for marks: GrassStainMarks in [one, two]:
		marks.add(paint, Vector2(1.5, -2.0), 0.7)
		marks.add(paint, Vector2(1.6, -2.0), 0.7)
	check(one.buffer(Vector2.ZERO, 0.1, 4) == two.buffer(Vector2.ZERO, 0.1, 4), "the same data, the same stains")
	check(one.list[0].shape_seed != one.list[1].shape_seed, "10 cm away: another edge")
	check(one.list[0].turn != one.list[1].turn, "and another turn")


func test_the_oldest_goes_past_the_limit() -> void:
	var marks := GrassStainMarks.new()
	marks.limit = 3
	for x in 5:
		marks.add(_stain() if x == 0 else marks.list[0].kind, Vector2(x, 0), 0.5)
	check(marks.list.size() == 3 and near(marks.list[0].at.x, 2.0), "3 left, the first two gone")
	marks.limit = 1
	check(marks.list.size() == 1 and near(marks.list[0].at.x, 4.0), "a lower limit keeps the newest")


func test_a_pool_spreads_and_stops() -> void:
	var marks := GrassStainMarks.new()
	var pool := marks.add(_stain(), Vector2.ZERO, 1.0, 1.0, Vector2.ZERO, 4.0)
	var start := marks.radius_of(pool)
	check(near(start, GrassStainMarks.GROW_FROM), "it starts small (%.2f m)" % start)
	marks.advance(1.0)
	var second := marks.radius_of(pool) - start
	marks.advance(1.0)
	var third := marks.radius_of(pool) - start - second
	check(second > third and third > 0.0, "fast at first, then slower (%.2f, %.2f m)" % [second, third])
	check(marks.growing() and marks.changing(), "still spreading")
	marks.advance(3.0)
	check(near(marks.radius_of(pool), 1.0), "its radius in the end")
	check(not marks.growing() and not marks.changing(), "and nothing left to redraw")


func test_a_stain_dries_and_fades() -> void:
	var still := GrassStainMarks.new()
	still.add(_stain(), Vector2.ZERO, 1.0)
	still.advance(10000.0)
	check(still.list.size() == 1 and not still.changing(), "by default it stays for good, as it fell")
	var marks := GrassStainMarks.new()
	marks.add(_stain({"dry_s": 10.0, "stay_s": 20.0, "fade_s": 10.0}), Vector2.ZERO, 1.0, 0.8)
	marks.advance(5.0)
	var buffer := marks.buffer(Vector2.ZERO, 0.1, 1)
	check(near(buffer[8], 0.8) and near(buffer[9], 0.5), "half dry, all there (%.2f, %.2f)" % [buffer[8], buffer[9]])
	marks.advance(20.0)
	buffer = marks.buffer(Vector2.ZERO, 0.1, 1)
	check(near(buffer[8], 0.4) and near(buffer[9], 1.0), "dry, half faded (%.2f, %.2f)" % [buffer[8], buffer[9]])
	marks.advance(6.0)
	check(marks.list.is_empty(), "gone, and out of the list")


func test_what_the_multimesh_gets() -> void:
	var marks := GrassStainMarks.new()
	var paint := _stain()
	var snow := _stain()
	marks.add(paint, Vector2(3, 2), 0.5, 1.0, Vector2(0, 1))
	marks.add(snow, Vector2(4, 2), 0.5)
	var buffer := marks.buffer(Vector2(1, 1), 0.1, 3)
	check(buffer.size() == 3 * GrassStainMarks.STRIDE, "a row per place of the MultiMesh")
	var x_axis := Vector2(buffer[0], buffer[4])
	var y_axis := Vector2(buffer[1], buffer[5])
	var half := 0.5 * GrassStainMarks.REACH / 0.1
	check(near(x_axis, Vector2(0, half * 2.0), 0.001), "twice as long, the way it flew (%s)" % x_axis)
	check(near(y_axis, Vector2(-half, 0), 0.001), "as wide as a round one (%s)" % y_axis)
	check(x_axis.cross(y_axis) > 0.0, "a silhouette is turned, never mirrored")
	check(near(Vector2(buffer[3], buffer[7]), Vector2(20, 12.5), 0.001), "in texels, ahead of where it hit")
	check(near(buffer[11], 0.0) and near(buffer[23], 1.0), "each with its kind's index")
	check(near(buffer[32], 0.0), "an empty place covers nothing")


func test_sixteen_kinds_at_most() -> void:
	var marks := GrassStainMarks.new()
	for index in GrassStainMarks.MAX_KINDS:
		marks.add(_stain(), Vector2(index, 0), 0.5)
	check(marks.add(_stain(), Vector2.ZERO, 0.5) == null, "a kind too many is refused")
	check(marks.add(marks.list[0].kind, Vector2.ZERO, 0.5) != null, "one already there is not")


func test_nothing_kept_headless() -> void:
	GrassField3D.draw_anywhere = false
	var map := GrassStainMap3D.new()
	root.add_child(map)
	map.stain(_stain(), Vector3.ZERO, 1.0)
	map.pool(_stain(), Vector3.ZERO, 1.0)
	await _frames()
	check(not map.can_draw() and _view(map) == null, "no viewport")
	check(map.marks.list.is_empty() and not map.is_processing(), "no stains, no work")
	map.clear()


func test_drawn_when_something_changes() -> void:
	var map := _map()
	var paint := _stain()
	await _frames()
	var view := _view(map)
	check(view != null and view.size == Vector2i(80, 80), "two halves of 80 x 40 texels (%s)" % view.size)
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	await _frames()
	check(view.render_target_update_mode == SubViewport.UPDATE_DISABLED, "nothing falls: not drawn again")
	map.stain(paint, Vector3(1, 5, 0), 0.5)
	map.stain(paint, Vector3(-1, 0, 0), 0.5)
	await _frames()
	check(view.render_target_update_mode == SubViewport.UPDATE_ONCE, "a stain: drawn once")
	check(map.marks.list.size() == 2 and not map.is_processing(), "two stains, and no work after")
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	paint.color = Color.RED
	await _frames()
	check(view.render_target_update_mode == SubViewport.UPDATE_ONCE, "another colour in the inspector: drawn again")
	map.pool(paint, Vector3.ZERO, 0.5, 60.0)
	await _frames()
	check(map.is_processing(), "a pool: drawn while it spreads")
	map.clear()
	check(map.marks.list.is_empty() and not map.is_processing(), "clear: clean and still")
	GrassField3D.draw_anywhere = false


func test_the_area_moves_by_whole_texels() -> void:
	var map := _map()
	check(map.area().is_equal_approx(Rect2(-4, -2, 8, 4)), "centred on the node (%s)" % map.area())
	map.position = Vector3(0.234, 0, 0)
	var corner := map.area().position.x / 0.1
	check(near(corner, roundf(corner), 0.001), "on the grid of texels (%.3f)" % corner)
	map.size_m = Vector2(500, 10)
	check(map.map_size().x <= GrassStainMap3D.MAX_SIDE and map.texel_in_use() > 0.2, "a huge area: bigger texels")
	GrassField3D.draw_anywhere = false


## The inspector's buttons stain, and saving the scene afterwards stores none of it.
func test_the_buttons_stain_and_nothing_is_saved() -> void:
	var map := _map()
	map.try_stain = _stain()
	map.stain_button.call()
	map.long_button.call()
	map.pool_button.call()
	await _frames()
	check(map.marks.list.size() == 3, "three stains")
	check(map.marks.list[0].at != map.marks.list[1].at, "in different places")
	map.owner = null
	var packed := PackedScene.new()
	packed.pack(map)
	check(packed.get_state().get_node_count() == 1, "only the node is saved")
	var again := packed.instantiate() as GrassStainMap3D
	check(again.marks.list.is_empty(), "with no stains")
	again.free()
	map.clear_button.call()
	check(map.marks.list.is_empty(), "Clear cleans them")
	GrassField3D.draw_anywhere = false


## WebGL 2 gives a shader 16 textures, and Godot takes several of them for itself.
func test_the_blades_read_ten_textures() -> void:
	var names := {}
	var pattern := RegEx.create_from_string("uniform\\s+(?:highp\\s+)?sampler2D\\s+(\\w+)")
	for file in ["grass_body", "grass_wind", "grass_color", "grass_stain"]:
		var code := FileAccess.get_file_as_string("res://addons/grass_kit/field/%s.gdshaderinc" % file)
		for found in pattern.search_all(code):
			names[found.get_string(1)] = true
	check(names.size() <= 10, "%d textures: %s" % [names.size(), names.keys()])
	check(GrassGlobals.ALL.has(&"grasskit_stain_map"), "the map is a global the plugin adds")
	check(GrassGlobals.ALL.has(&"grasskit_stain_area"), "and so is its area")
