extends "res://addons/mist_kit/tests/mist_test.gd"

## The mask: where the mist can lie, painted, filled, put back (the editor's history), made from an
## image.


func test_loaded_has_no_image() -> void:
	var map := MistMap.new()
	check(map.image == null and map.texture() == null, "with no area: no image yet (as loaded from a file)")
	check(map.value_at(Vector2.ZERO, 0.3) == 0.3, "and it counts as off its area")


func test_create() -> void:
	var map := MistMap.new(Rect2(-5.0, -5.0, 10.0, 4.0), 0.5, 0.25)
	check(map.image.get_size() == Vector2i(20, 8), "a texel every half metre: %s" % map.image.get_size())
	check(map.image.get_format() == Image.FORMAT_L8, "one grey channel")
	check(absf(map.value_at(Vector2(0.0, -3.0)) - 0.25) < 0.01, "filled")
	check(map.value_at(Vector2(50.0, 0.0), 0.7) == 0.7, "off its area: what the field says")
	var huge := MistMap.new(Rect2(0.0, 0.0, 10000.0, 10.0), 0.25)
	check(huge.image.get_width() == 2048, "at most 2048 across: %d" % huge.image.get_width())
	check(map.texture() != null and map.texture() == map.texture(), "one texture, the same each call")


func test_paint_and_erase() -> void:
	var map := MistMap.new(Rect2(0.0, 0.0, 10.0, 10.0), 0.25, 0.0)
	var told := [0]
	map.changed.connect(func() -> void: told[0] += 1)
	var rect := map.paint(Vector2(5.0, 5.0), 1.0, 1.0, false, 0.5)
	check(rect.has_area() and rect.size.x <= 10 and rect.size.x >= 7, "changes the texels under the dab: %s" % rect)
	check(map.value_at(Vector2(5.0, 5.0)) > 0.95, "full in the middle: %f" % map.value_at(Vector2(5.0, 5.0)))
	check(
		map.value_at(Vector2(5.0, 5.8)) < 0.6 and map.value_at(Vector2(5.0, 5.8)) > 0.0,
		"fading at the edge: %f" % map.value_at(Vector2(5.0, 5.8)),
	)
	check(map.value_at(Vector2(8.0, 8.0)) == 0.0, "nothing far away")
	check(told[0] == 1, "it tells it changed")
	map.paint(Vector2(5.0, 5.0), 1.0, 0.5, true, 0.5)
	check(
		absf(map.value_at(Vector2(5.0, 5.0)) - 0.5) < 0.02,
		"erasing at half strength: halfway back: %f" % map.value_at(Vector2(5.0, 5.0)),
	)
	check(not map.paint(Vector2(50.0, 50.0), 1.0, 1.0).has_area(), "off the area: nothing")


func test_region_and_put() -> void:
	var map := MistMap.new(Rect2(0.0, 0.0, 4.0, 4.0), 0.25, 0.0)
	var before := map.image.duplicate() as Image
	var rect := map.paint(Vector2(2.0, 2.0), 1.0, 1.0)
	var after := map.region(rect)
	map.put(before.get_region(rect), rect.position)
	check(map.value_at(Vector2(2.0, 2.0)) == 0.0, "undone")
	map.put(after, rect.position)
	check(map.value_at(Vector2(2.0, 2.0)) > 0.95, "redone")
	map.fill(0.5)
	check(absf(map.value_at(Vector2(1.0, 3.0)) - 0.5) < 0.01, "filled")
	check(is_equal_approx(map.texture().get_image().get_pixel(0, 0).r, map.image.get_pixel(0, 0).r), "the texture follows")


func test_from_image() -> void:
	var source := Image.create_empty(4, 2, false, Image.FORMAT_RGBA8)
	source.fill(Color(1.0, 1.0, 1.0))
	source.set_pixel(0, 0, Color(0.0, 0.0, 0.0))
	var map := MistMap.new()
	map.area = Rect2(0.0, 0.0, 8.0, 4.0)
	map.image = MistMap.grey_of(source)
	check(map.image.get_format() == Image.FORMAT_L8 and map.image.get_size() == Vector2i(4, 2), "made grey, the same size")
	check(map.value_at(Vector2(0.5, 0.5)) < 0.3 and map.value_at(Vector2(7.0, 3.0)) > 0.99, "its grey is the mask")
	check(source.get_format() == Image.FORMAT_RGBA8, "the source is left as it was")


func test_a_thin_image() -> void:
	var map := MistMap.new(Rect2(0.0, 0.0, 4.0, 4.0))
	var thin := Image.create_empty(1, 3, false, Image.FORMAT_L8)
	thin.fill(Color(0.6, 0.6, 0.6))
	map.image = thin
	check(
		absf(map.value_at(Vector2(2.0, 2.0)) - 0.6) < 0.01,
		"an image a texel wide reads that texel: %f" % map.value_at(Vector2(2.0, 2.0)),
	)
	check(MistMap.new().region(Rect2i(0, 0, 1, 1)) == null, "no image: no region")
