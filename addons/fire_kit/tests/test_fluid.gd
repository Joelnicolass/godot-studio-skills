extends "res://addons/fire_kit/tests/fire_test.gd"

## The fluid with no picture: its time, how it goes out, its flare and what it knows of a shape.


func _style(values := {}) -> FlameStyle:
	var style := FlameStyle.new()
	for key: String in values:
		style.set(key, values[key])
	return style


# How many steps it draws in a second at that many frames, and how long they are together.
func _run(fluid: FlameFluid, hz: int) -> Vector2:
	var out := Vector2.ZERO
	for i in hz:
		var seconds := fluid.advance(1.0 / hz)
		if seconds > 0.0:
			out += Vector2(1.0, seconds)
	return out


func test_its_time_does_not_depend_on_the_frames() -> void:
	for hz: int in [30, 60, 90, 120, 144, 240]:
		var fluid := FlameFluid.new()
		fluid.write_style(_style())
		var steps := _run(fluid, hz)
		check(near(steps.y, 1.0, 0.05), "at %d frames a second, a second is %.3f s of fire" % [hz, steps.y])
		check(steps.x <= 80.0, "and never many more than 60 steps: %d" % int(steps.x))
	var slow := FlameFluid.new()
	slow.write_style(_style({"speed": 0.5}))
	check(near(_run(slow, 60).y, 0.5, 0.02), "half the speed, half the time")


func test_a_long_frame_does_not_tear_it() -> void:
	var fluid := FlameFluid.new()
	fluid.write_style(_style({"speed": 3.0}))
	check(fluid.advance(2.0) <= FlameFluid.LONGEST_S, "a step is never longer than %.3f s" % FlameFluid.LONGEST_S)


func test_it_goes_out() -> void:
	var fluid := FlameFluid.new()
	var out: Array[int] = [0]
	fluid.went_out.connect(func() -> void: out[0] += 1)
	fluid.advance(STEP)
	check(fluid.is_alive() and fluid.heat() == 1.0, "it burns from the start")
	fluid.burning = false
	fluid.advance(STEP)
	check(fluid.heat() == 0.0 and fluid.is_alive(), "put out, its last flames are still there")
	for i in 200:
		fluid.advance(STEP)
	check(not fluid.is_alive() and out[0] == 1, "and then it is over, once: %d" % out[0])
	check(fluid.advance(STEP) == 0.0, "with nothing to draw")
	fluid.burning = true
	fluid.strength = 0.5
	check(fluid.advance(STEP) > 0.0 and fluid.heat() == 0.5, "it can be lit again")
	fluid.strength = 0.0
	for i in 200:
		fluid.advance(STEP)
	check(out[0] == 2, "no strength is the same as put out")


func test_flare() -> void:
	var fluid := FlameFluid.new()
	fluid.flare(1.0, 0.5)
	check(near(fluid.heat(), 2.0), "all of it at once")
	for i in 15:
		fluid.advance(STEP)
	check(near(fluid.heat(), 1.5, 0.01), "half way in half its time: %.2f" % fluid.heat())
	for i in 20:
		fluid.advance(STEP)
	check(near(fluid.heat(), 1.0), "and back")
	fluid.burning = false
	fluid.flare()
	check(fluid.heat() == 0.0, "one that does not burn does not flare")


func test_glow_trembles() -> void:
	var fluid := FlameFluid.new()
	fluid.write_style(_style({"flicker": 0.4}))
	var low := INF
	var high := 0.0
	for i in 600:
		fluid.advance(STEP)
		low = minf(low, fluid.glow())
		high = maxf(high, fluid.glow())
	check(low >= 0.6 and high <= 1.001 and high - low > 0.2, "between %.2f and %.2f" % [low, high])
	fluid.write_style(_style({"flicker": 0.0}))
	check(near(fluid.glow(), 1.0), "or not at all")


func test_which_way_it_catches() -> void:
	var line := FlameFluid.Shape.LINE
	var by_shape := FlameFluid.Catches.BY_SHAPE
	check(FlameFluid.way_of(line, by_shape) == FlameFluid.Catches.LEFT_TO_RIGHT, "a line, from left to right")
	check(FlameFluid.way_of(FlameFluid.Shape.RING, by_shape) == FlameFluid.Catches.AROUND, "a ring, around")
	for shape: FlameFluid.Shape in [FlameFluid.Shape.IMAGE, FlameFluid.Shape.BODIES]:
		check(FlameFluid.way_of(shape, by_shape) == FlameFluid.Catches.BOTTOM_UP, "the rest, from the bottom up")
	check(
		FlameFluid.way_of(line, FlameFluid.Catches.BOTTOM_UP) == FlameFluid.Catches.BOTTOM_UP, "or the one it is told"
	)


func test_size_of_its_textures() -> void:
	check(FlameFluid.pixels_of(Vector2(2.0, 1.0), 256) == Vector2i(256, 128), "the longer side is the one it is told")
	check(FlameFluid.pixels_of(Vector2(1.0, 2.5), 256) == Vector2i(104, 256), "in eights")
	check(FlameFluid.pixels_of(Vector2(100.0, 0.1), 256).y == 16, "and never too thin")


func test_what_burns_in_a_drawing() -> void:
	var picture := Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)
	picture.fill(Color.WHITE)
	check(not FlameFluid.is_cut_out(ImageTexture.create_from_image(picture)), "all opaque: where it is light")
	picture.set_pixel(2, 2, Color.TRANSPARENT)
	check(FlameFluid.is_cut_out(ImageTexture.create_from_image(picture)), "with a hole: where it is opaque")
	picture.convert(Image.FORMAT_RGB8)
	check(not FlameFluid.is_cut_out(ImageTexture.create_from_image(picture)), "with no alpha: where it is light")
