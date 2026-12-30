extends "res://addons/filter_kit/tests/filter_test.gd"

## ScreenFilter's `adrift` (the whole picture warped) and `echoes` (seen again over itself).


## The whole picture adrift takes the style's warp: with one that does not warp nothing is asked of the shader, and it
## says so.
func test_the_whole_picture_adrift() -> void:
	var style := style_with({"warp_bend": 20.0})
	var filter := filter_in_tree(func(f: ScreenFilter) -> void: f.style = style)
	var material := filter.material()
	check(material.get_shader_parameter(&"adrift") == 0.0, "off until the game turns it on")
	filter.adrift = 3.0
	check(material.get_shader_parameter(&"adrift") == 3.0, "as far as the game says, over 1 too")
	check(filter._get_configuration_warnings().is_empty(), "with no warning")
	style.warp_bend = 0.0
	check(material.get_shader_parameter(&"adrift") == 0.0, "a style that does not warp: no taps for nothing")
	check(filter._get_configuration_warnings().size() == 1, "and it says so")
	style.warp_smear = 60.0
	check(material.get_shader_parameter(&"adrift") == 3.0, "it is back with the warp")
	filter.adrift = -1.0
	check(filter.adrift == 0.0, "never less than none")
	drop(filter)


## The echoes take nothing from the style: with one that changes nothing the filter draws only while there are some,
## and they move.
func test_echoes_with_any_style() -> void:
	var filter := filter_in_tree(func(f: ScreenFilter) -> void: f.style = FilterStyle.new())
	check(not rect_of(filter).visible and not filter.is_processing(), "off: hidden, and no work each frame")
	filter.echoes = 0.5
	check(rect_of(filter).visible and filter.is_processing(), "on: shown, with a style that changes nothing")
	check(filter.material().get_shader_parameter(&"echoes") == 0.5, "as much as the game says")
	check(flowed(filter, 0.1) > 0.0, "and they move, with a style that does not warp")
	filter.amount = 0.0
	check(not rect_of(filter).visible, "amount 0 hides them too")
	filter.amount = 1.0
	filter.enabled = false
	filter.echoes = 0.0
	filter.echoes = 2.0
	check(not rect_of(filter).visible, "they do not turn on a filter that is off")
	check(filter.echoes == 1.0, "nor go over 1")
	filter.enabled = true
	filter.echoes = 0.0
	check(not rect_of(filter).visible, "off again")
	filter.style = null
	filter.echoes = 1.0
	check(not rect_of(filter).visible, "with no style there is nothing")
	drop(filter)


## A picture adrift, or seen twice, is in front of the lens: in slow motion it goes on in real seconds.
func test_adrift_in_real_seconds() -> void:
	var style := style_with({"warp_bend": 20.0, "warp_speed": 1.0})
	var filter := filter_in_tree(func(f: ScreenFilter) -> void: f.style = style)
	filter.set_process(false)
	Engine.time_scale = 0.05
	check(is_equal_approx(flowed(filter, 0.001), 0.001), "slow motion slows the air")
	filter.adrift = 3.0
	check(is_equal_approx(flowed(filter, 0.001), 0.02), "not of a picture that is adrift")
	filter.adrift = 0.0
	filter.echoes = 1.0
	check(is_equal_approx(flowed(filter, 0.001), 0.02), "nor of one seen twice")
	Engine.time_scale = 1.0
	drop(filter)
