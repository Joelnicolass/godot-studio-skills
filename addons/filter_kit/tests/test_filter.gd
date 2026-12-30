extends "res://addons/filter_kit/tests/filter_test.gd"

## ScreenFilter: its own canvas layer (never saved), a rectangle shown only when the style draws, the style's values
## in its material, `amount`, `overrides` and the warnings.


func test_draws_on_its_own_layer() -> void:
	var filter := filter_in_tree()
	check(filter.get_child_count() == 0, "nothing is added to the scene")
	var layer := layer_of(filter)
	check(layer != null and layer.layer == -1, "its layer is -1")
	check(rect_of(filter).material == filter.material(), "the rectangle draws its material")
	check(rect_of(filter).mouse_filter == Control.MOUSE_FILTER_IGNORE, "and lets the mouse through")
	filter.layer = 3
	check(layer.layer == 3, "layer moves it")
	drop(filter)


func test_shows_only_when_it_draws() -> void:
	var filter := filter_in_tree()
	check(not rect_of(filter).visible, "no style: hidden")
	filter.style = WARM
	check(rect_of(filter).visible, "a style: shown")
	filter.amount = 0.0
	check(not rect_of(filter).visible, "amount 0: hidden")
	filter.amount = 1.0
	filter.style = FilterStyle.new()
	check(not rect_of(filter).visible, "a style with every stage off: hidden")
	drop(filter)


func test_writes_the_style() -> void:
	var filter := filter_in_tree(func(f: ScreenFilter) -> void: f.style = NES)
	var material := filter.material()
	check(material.get_shader_parameter(&"palette_count") == 55, "the palette's 55 colours")
	check(is_equal_approx(material.get_shader_parameter(&"pixel_size"), NES.pixel_size), "its pixel size")
	check(material.get_shader_parameter(&"linear_screen") == false, "a screen in sRGB")
	filter.amount = 0.5
	check(is_equal_approx(material.get_shader_parameter(&"amount"), 0.5 * NES.amount), "amount times the style's")
	filter.amount = 2.0
	check(filter.amount == 1.0, "amount stops at 1")
	drop(filter)


func test_enabled() -> void:
	var filter := filter_in_tree(func(f: ScreenFilter) -> void: f.style = WARM)
	check(filter.is_processing(), "it follows the screen while it draws")
	filter.enabled = false
	check(not rect_of(filter).visible and not filter.is_processing(), "off: hidden, and no work each frame")
	filter.style = NES
	check(not rect_of(filter).visible, "a new style while off: still hidden")
	filter.enabled = true
	check(rect_of(filter).visible, "on again")
	check(filter.material().get_shader_parameter(&"palette_count") == 55, "with the style set while it was off")
	drop(filter)


func test_follows_the_style() -> void:
	var style := style_with({"pixel_size": 4.0})
	var other := style_with({"pixel_size": 6.0})
	var filter := filter_in_tree(func(f: ScreenFilter) -> void: f.style = style)
	style.pixel_size = 5.0
	check(is_equal_approx(filter.material().get_shader_parameter(&"pixel_size"), 5.0), "a change reaches it at once")
	filter.style = other
	style.pixel_size = 2.0
	check(is_equal_approx(filter.material().get_shader_parameter(&"pixel_size"), 6.0), "the old style no longer")
	check(not style.changed.is_connected(filter._refresh), "and it is let go")
	drop(filter)


func test_overrides() -> void:
	var filter := filter_in_tree(func(f: ScreenFilter) -> void: f.style = NES)
	filter.overrides = {&"pixel_size": 0.0, &"palette_keep_light": 0.5}
	check(filter.drawn_style() != NES, "it draws a copy")
	check(filter.drawn_style().pixel_size == 0.0, "with the override")
	check(NES.pixel_size > 0.0, "the style's file is not changed")
	check(filter.material().get_shader_parameter(&"pixel_size") == 0.0, "the material has it")
	check(is_equal_approx(filter.material().get_shader_parameter(&"palette_keep_light"), 0.5), "every one")
	filter.style = GAME_BOY
	check(filter.drawn_style().pixel_size == 0.0, "over the next style too")
	check(filter._get_configuration_warnings().is_empty(), "no warning: %s" % [filter._get_configuration_warnings()])
	filter.overrides = {&"pixel_sise": 0.0}
	var warnings := filter._get_configuration_warnings()
	check(warnings.size() == 1 and warnings[0].contains("pixel_sise"), "a name that is not a value: %s" % [warnings])
	filter.overrides = {}
	check(filter.drawn_style() == GAME_BOY, "none: the style itself")
	drop(filter)


func test_overrides_from_any_code() -> void:
	var filter := filter_in_tree(func(f: ScreenFilter) -> void: f.style = NES)
	var node: Node = filter
	node.set(&"overrides", {"pixel_size": 0.0, "amount": 0.5, "title": "Colours only"})
	check(filter.overrides.has(&"pixel_size"), "String keys work: %s" % filter.overrides)
	check(filter.drawn_style().pixel_size == 0.0, "untyped code reaches it")
	var amount: float = filter.material().get_shader_parameter(&"amount")
	check(is_equal_approx(amount, 0.5), "the style's amount too: %s" % amount)
	check(filter.drawn_style().title == "Colours only", "and its title")
	filter.overrides = {&"pixel_size": "big"}
	check(filter.drawn_style().pixel_size == NES.pixel_size, "a value of the wrong type is left out")
	var warnings := filter._get_configuration_warnings()
	check(warnings.size() == 1 and warnings[0].contains("float"), "and warned: %s" % [warnings])
	filter.overrides = {&"pixel_size": 0}
	check(filter.drawn_style().pixel_size == 0.0, "an int for a float works")
	drop(filter)


func test_warns_on_a_short_zones_palette() -> void:
	var short := style_with(
		{"palette_colors": PackedColorArray([Color.BLACK, Color.WHITE]), "palette_mode": 2, "palette_row_size": 4}
	)
	var filter := filter_in_tree(func(f: ScreenFilter) -> void: f.style = short)
	check(not rect_of(filter).visible, "it draws nothing")
	var warnings := filter._get_configuration_warnings()
	check(warnings.size() == 1 and warnings[0].contains("palette_row_size"), "and says why: %s" % [warnings])
	drop(filter)


func test_set_and_clear_one_override() -> void:
	var filter := filter_in_tree(func(f: ScreenFilter) -> void: f.style = NES)
	filter.set_override(&"pixel_size", 0.0)
	check(filter.material().get_shader_parameter(&"pixel_size") == 0.0, "set_override reaches the material")
	filter.set_override(&"dither_size", 2.0)
	check(filter.overrides.size() == 2, "a second one keeps the first")
	filter.clear_override(&"pixel_size")
	check(not filter.overrides.has(&"pixel_size") and filter.overrides.has(&"dither_size"), "clear_override drops one")
	var size: float = filter.material().get_shader_parameter(&"pixel_size")
	check(is_equal_approx(size, NES.pixel_size), "and the style's own value is back")
	filter.clear_override(&"not_there")
	check(filter.overrides.size() == 1, "clearing one that is not there changes nothing")
	drop(filter)


func test_warns_without_a_style() -> void:
	var filter := filter_in_tree()
	var warnings := filter._get_configuration_warnings()
	check(warnings.size() == 1 and warnings[0].contains("No style"), "no style: %s" % [warnings])
	drop(filter)


func test_not_saved() -> void:
	var filter := filter_in_tree(func(f: ScreenFilter) -> void: f.style = WARM)
	filter.owner = null
	var packed := PackedScene.new()
	check(packed.pack(filter) == OK, "the filter packs")
	var copy := packed.instantiate() as ScreenFilter
	check(copy.get_child_count(true) == 0, "with no layer of its own in the file")
	check(copy.style == WARM, "and its style")
	tree.root.add_child(copy)
	check(copy.get_child_count(true) == 1 and rect_of(copy).visible, "a copy makes its own layer")
	copy.free()
	var twin := filter.duplicate() as ScreenFilter
	check(twin.get_child_count(true) == 0, "duplicate() copies no layer")
	tree.root.add_child(twin)
	check(twin.get_child_count(true) == 1 and rect_of(twin).visible, "and the twin makes its own")
	check(twin.material() != filter.material(), "with its own material")
	twin.free()
	drop(filter)


func test_picture_turn() -> void:
	var lens := Projection.create_perspective(62.0, 16.0 / 9.0, 0.1, 100.0)
	var still := ScreenFilter.picture_turn(Basis.IDENTITY, Basis.IDENTITY, 0.1, lens)
	check(still == Vector3.ZERO, "a camera that stands moves nothing: %s" % still)
	var left := ScreenFilter.picture_turn(Basis.IDENTITY, Basis(Vector3.UP, 0.1), 0.1, lens)
	check(left.x > 0.0 and absf(left.y) < 0.001 and absf(left.z) < 0.001, "turning left moves it right: %s" % left)
	# A turn of `angle` moves the middle of the picture tan(angle) of the way the projection shows.
	check(absf(left.x - lens.x.x * 0.5) < 0.001, "one radian a second, in screens: %s" % left.x)
	var up := ScreenFilter.picture_turn(Basis.IDENTITY, Basis(Vector3.RIGHT, 0.1), 0.1, lens)
	check(up.y > 0.0 and absf(up.x) < 0.001, "looking up moves it down: %s" % up)
	var roll := ScreenFilter.picture_turn(Basis.IDENTITY, Basis(Vector3.BACK, 0.1), 0.1, lens)
	check(absf(roll.z - 1.0) < 0.001, "tilting left turns it clockwise: %s" % roll)
	var cut := ScreenFilter.picture_turn(Basis.IDENTITY, Basis(Vector3.UP, 2.0), 0.1, lens)
	check(cut == Vector3.INF, "a jump of 115 degrees in a frame is a cut: %s" % cut)
	check(
		ScreenFilter.picture_turn(Basis.IDENTITY, Basis(Vector3.UP, 0.1), 0.0, lens) == Vector3.ZERO, "no time: still"
	)


func test_a_turn_is_the_same_at_every_frame_rate() -> void:
	var lens := Projection.create_perspective(62.0, 16.0 / 9.0, 0.1, 100.0)
	var start := Basis.from_euler(Vector3(0.3, 1.1, 0.0))
	for degrees: float in [2.0, 10.0, 40.0, 200.0]:
		var expected := deg_to_rad(degrees) * lens.x.x * 0.5
		for fps: float in [30.0, 60.0, 144.0, 240.0]:
			var after := start * Basis(Vector3.UP, deg_to_rad(degrees) / fps)
			var got := ScreenFilter.picture_turn(start, after, 1.0 / fps, lens).x
			check(absf(got - expected) < expected * 0.02 + 0.0005, "%d at %d fps: %f" % [degrees, fps, got])


func test_shutter_follows_the_camera() -> void:
	var camera := Camera3D.new()
	tree.root.add_child(camera)
	camera.make_current()
	var filter := filter_in_tree()
	filter.style = style_with({"shutter_open": 0.01})
	await frames(3)
	check(_turn_of(filter) == Vector3.ZERO, "still while the camera is: %s" % _turn_of(filter))
	for i in 4:
		camera.rotate_y(0.02)
		await frames(1)
	check(_turn_of(filter).x > 0.0, "it follows a turn: %s" % _turn_of(filter))
	filter.enabled = false
	check(_turn_of(filter) == Vector3.ZERO, "and forgets it when it stops drawing: %s" % _turn_of(filter))
	filter.enabled = true
	filter.style = style_with({"grain_strength": 0.1})
	for i in 3:
		camera.rotate_y(0.02)
		await frames(1)
	check(_turn_of(filter) == Vector3.ZERO, "a style with no shutter does not look at the camera")
	drop(filter)
	camera.free()


func test_the_shutter_starts_from_still() -> void:
	var camera := Camera3D.new()
	tree.root.add_child(camera)
	camera.make_current()
	var filter := filter_in_tree()
	filter.style = style_with({"shutter_open": 0.01})
	filter.set_process(false)
	filter._follow_turn(0.02)
	camera.rotate_y(0.02)
	filter._follow_turn(0.02)
	var turn := _turn_of(filter)
	check(turn.x > 0.0, "turning: %s" % turn)
	# Slow motion: the same turn of the hand, in the same real time.
	filter._forget_turn()
	Engine.time_scale = 0.05
	filter._follow_turn(0.001)
	camera.rotate_y(0.02)
	filter._follow_turn(0.001)
	Engine.time_scale = 1.0
	check(_turn_of(filter).is_equal_approx(turn), "slow motion smears no more: %s" % _turn_of(filter))
	tree.paused = true
	check(_turn_of(filter) == Vector3.ZERO, "a paused game stands still")
	tree.paused = false
	# The camera turns while the style has no shutter: that turn is not smeared later.
	filter._follow_turn(0.02)
	filter.style = style_with({"grain_strength": 0.1})
	filter._follow_turn(0.02)
	camera.rotate_y(0.4)
	filter.style = style_with({"shutter_open": 0.01})
	filter._follow_turn(0.02)
	check(_turn_of(filter) == Vector3.ZERO, "an old turn is forgotten: %s" % _turn_of(filter))
	camera.free()
	filter._follow_turn(0.02)
	check(_turn_of(filter) == Vector3.ZERO, "and a camera that is gone")
	drop(filter)


func test_the_shutter_follows_the_drawn_camera() -> void:
	tree.physics_interpolation = true
	var ticks_per_second := Engine.physics_ticks_per_second
	Engine.physics_ticks_per_second = 10
	var camera := Camera3D.new()
	tree.root.add_child(camera)
	camera.make_current()
	var filter := filter_in_tree()
	filter.style = style_with({"shutter_open": 0.01})
	var turner := func() -> void: camera.rotate_y(0.02)
	tree.physics_frame.connect(turner)
	await tree.create_timer(0.3).timeout
	# Between ticks the camera stands but its picture does not: a filter that read the ticks would stutter.
	var moved := 0
	var ticks := Engine.get_physics_frames()
	for i in 60:
		var before := filter._camera_basis
		await frames(1)
		moved += int(filter._camera_basis != before)
	ticks = Engine.get_physics_frames() - ticks
	check(moved > ticks * 2, "it follows the picture between ticks: %d frames, %d ticks" % [moved, ticks])
	tree.physics_frame.disconnect(turner)
	tree.physics_interpolation = false
	Engine.physics_ticks_per_second = ticks_per_second
	drop(filter)
	camera.free()


func _turn_of(filter: ScreenFilter) -> Vector3:
	var turn: Variant = filter.material().get_shader_parameter(&"turn")
	return turn if turn != null else Vector3.ZERO


## The spot is only numbers in the shader: it moves without drawing the style again, and the style says if it shows.
func test_the_spot_moves_alone() -> void:
	var style := style_with({"spot_dim": 0.5})
	var filter := filter_in_tree(func(f: ScreenFilter) -> void: f.style = style)
	check(style.spots(), "a style that dims outside the spot has one")
	check(not style_with({"spot_warp": 1.0}).spots(), "but not one that would only boil with no warp")
	check((filter.material().get_shader_parameter(&"spot") as Vector4).w == 0.0, "off until the game turns it on")
	filter.spot_center = Vector2(0.25, 0.75)
	filter.spot_radius = 0.2
	filter.spot_strength = 0.5
	filter.spot_stir = 2.0
	filter.spot_reach = 0.5
	check(filter.material().get_shader_parameter(&"spot") == Vector4(0.25, 0.75, 0.2, 0.5), "where the game says")
	check(filter.material().get_shader_parameter(&"spot_stir") == 2.0, "boiling as hard as the game says")
	check(filter.material().get_shader_parameter(&"spot_reach") == 0.5, "and as far")
	check(filter.drawn_style() == style, "with the same style")
	filter.spot_radius = -1.0
	check(filter.spot_radius == 0.0, "closed, and no smaller")
	filter.spot_reach = -1.0
	check(filter.spot_reach == 0.0, "nor does it boil inward")


## Slow motion slows the air around the things of the world; around the spot it is the lens's, in real seconds.
func test_the_spot_boils_in_real_seconds() -> void:
	var style := style_with({"warp_bend": 20.0, "warp_speed": 1.0, "spot_warp": 1.0})
	var filter := filter_in_tree(func(f: ScreenFilter) -> void: f.style = style)
	filter.set_process(false)
	check(is_equal_approx(_flowed(filter, 0.02), 0.02), "a second of whorls in a second")
	Engine.time_scale = 0.05
	check(is_equal_approx(_flowed(filter, 0.001), 0.001), "slow motion slows them")
	filter.spot_strength = 1.0
	filter.spot_stir = 0.4
	check(is_equal_approx(_flowed(filter, 0.001), 0.02), "not while the spot boils")
	filter.spot_stir = 2.0
	check(is_equal_approx(_flowed(filter, 0.001), 0.04), "stirred: twice as fast")
	filter.spot_reach = 0.0
	check(is_equal_approx(_flowed(filter, 0.001), 0.001), "a spot that does not boil leaves them alone")
	filter.spot_reach = 1.0
	Engine.time_scale = 0.0
	check(_flowed(filter, 0.0) == 0.0, "a stopped game: still")
	Engine.time_scale = 1.0
	drop(filter)


func _flowed(filter: ScreenFilter, delta: float) -> float:
	filter._warp_time = 0.0
	filter._process(delta)
	return filter._warp_time


## A style that is only a spot costs nothing while it is off, and one that has none says so when it is on.
func test_a_spot_that_is_off_draws_nothing() -> void:
	var filter := filter_in_tree(func(f: ScreenFilter) -> void: f.style = style_with({"spot_dim": 0.5}))
	check(not rect_of(filter).visible and not filter.is_processing(), "off: hidden, and no work each frame")
	check(filter._get_configuration_warnings().is_empty(), "with no warning: the game turns it on")
	filter.spot_strength = 0.5
	check(rect_of(filter).visible, "on: shown")
	filter.spot_strength = 0.0
	check(not rect_of(filter).visible, "off again")
	filter.style = style_with({"mono": 1.0, "spot_dim": 0.5})
	check(rect_of(filter).visible, "a style with more than a spot is drawn anyway")
	filter.spot_strength = 1.0
	check(filter._get_configuration_warnings().is_empty(), "no warning")
	filter.style = NES
	check(filter._get_configuration_warnings().size() == 1, "a spot with nothing to do says so")
	filter.enabled = false
	filter.spot_strength = 0.0
	filter.spot_strength = 1.0
	check(not rect_of(filter).visible, "it does not turn on a filter that is off")
