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
