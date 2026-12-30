extends SceneTree

## GroundKit's wave (SoftGround3D.show_wave) in a real renderer (it renders, so it needs a window):
##   godot --path groundkit_lab --script res://checks/wave_check.gd [--rendering-method mobile]
## A flat ground, moved and turned, seen from the side by a camera with no perspective.
## 1. The ground's edge stands a wave higher where the crest is, on both sides of its middle, and nowhere else.
## 2. Looking up at a tall crest close by, none of it is missing: its ground, when flat, is out of the picture.
## 3. A height of 0: the frame of before, pixel by pixel.
## Prints GROUND WAVE CHECK PASS (exit 0) or GROUND WAVE CHECK FAIL: n.

const SKY := Color(1.0, 0.0, 1.0)
const HIGH := 1.0
const CREST := 4.0
const MIDDLE := Vector3(5.0, 1.0, -3.0)

var _fails := 0
var _camera: Camera3D


func _check(ok: bool, what: String) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _initialize() -> void:
	root.size = Vector2i(960, 540)
	var ground := SoftGround3D.new()
	ground.position = MIDDLE
	ground.rotation.y = 0.8
	ground.reach_m = 40.0
	root.add_child(ground)
	_camera = Camera3D.new()
	_camera.environment = Environment.new()
	_camera.environment.background_mode = Environment.BG_COLOR
	_camera.environment.background_color = SKY
	_camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_camera.environment.ambient_light_color = Color.GRAY
	root.add_child(_camera)
	_camera.make_current()
	_camera.set_orthogonal(12.0, 0.1, 60.0)
	_camera.position = MIDDLE + Vector3(0.0, 2.0, 15.0)
	# The first frames: the shaders compile.
	for i in 30:
		await process_frame
	var still := await _shot()
	# Flat and seen from the side, it is as thin as a line.
	_check(_top(still, CREST) < 0.06, "flat")

	ground.show_wave(MIDDLE, CREST, HIGH, 1.0)
	var lifted := await _shot()
	for x: float in [-CREST, CREST]:
		_check(absf(_top(lifted, x) - HIGH) < 0.1, "the crest at %.0f m: %.2f m high" % [x, _top(lifted, x)])
	_check(_top(lifted, CREST + 4.0) < 0.06, "beyond it: %.2f m" % _top(lifted, CREST + 4.0))
	ground.show_wave(MIDDLE, 0.0, 0.0)
	_check((await _shot()).get_data() == still.get_data(), "over: the frame of before")

	# Looking up from a person's height, at a tall crest close by: the ground it lifts is under the picture when flat.
	_camera.set_perspective(60.0, 0.05, 100.0)
	_camera.position = MIDDLE + Vector3(0.0, 1.7, 0.0)
	_camera.rotation.x = deg_to_rad(38.0)
	ground.show_wave(MIDDLE, 5.0, 5.0, 2.0)
	var near := await _shot()
	var holes := 0
	for x in range(-3, 4):
		var at := _camera.unproject_position(MIDDLE + Vector3(x * 0.5, 4.2, -4.6))
		holes += int(_is_sky(near.get_pixelv(at * near.get_width() / root.get_visible_rect().size.x)))
	_check(holes == 0, "a crest close by is all there (%d of 7 places missing)" % holes)
	print("GROUND WAVE CHECK %s" % ("PASS" if _fails == 0 else "FAIL: %d" % _fails))
	quit(0 if _fails == 0 else 1)


func _shot() -> Image:
	for i in 4:
		await process_frame
	RenderingServer.force_draw(false, 0.016)
	return root.get_texture().get_image()


# How high over MIDDLE the highest thing is, `x` metres to its side.
func _top(image: Image, x: float) -> float:
	var per_pixel := root.get_visible_rect().size.x / image.get_width()
	var column := int(_camera.unproject_position(MIDDLE + Vector3(x, 0.0, 0.0)).x / per_pixel)
	for y in image.get_height():
		if not _is_sky(image.get_pixel(column, y)):
			return _camera.project_position(Vector2(column, y) * per_pixel, 10.0).y - MIDDLE.y
	return -INF


func _is_sky(color: Color) -> bool:
	return absf(color.r - SKY.r) + absf(color.g - SKY.g) + absf(color.b - SKY.b) < 0.1
