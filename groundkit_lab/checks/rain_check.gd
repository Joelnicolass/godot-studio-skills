extends SceneTree

## GroundKit's rain (SoftGround3D.rain) in a real renderer (it renders, so it needs a window):
##   godot --path groundkit_lab --script res://checks/rain_check.gd [--rendering-method mobile] [-- <folder>]
## A flat ground, half of it under water, seen from 1.6 m under a sky with a sun.
## 1. With rain the water moves and the dry half does not change.
## 2. The harder it rains, the more the water changes; and with its reflections on, it changes them too.
## 3. Far from the camera (`detail_reach_m`) there are no rings.
## 4. Back at 0: the frame of before, pixel by pixel.
## With a folder, it saves the pictures there. Prints GROUND RAIN CHECK PASS (exit 0) or GROUND RAIN CHECK FAIL: n.

const SIDE := 64

var _fails := 0
var _ground: SoftGround3D
var _folder := ""


func _check(ok: bool, what: String) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _initialize() -> void:
	root.size = Vector2i(960, 540)
	if not OS.get_cmdline_user_args().is_empty():
		_folder = OS.get_cmdline_user_args()[0]
	_build()
	# The first frames: the shaders compile and the sky is drawn.
	for i in 90:
		await process_frame
	var still := await _shot("still")
	_ground.rain = 0.3
	var little := await _shot("little")
	_ground.rain = 1.0
	var hard := await _shot("hard")
	var wet := _part(still, Rect2(0.62, 0.6, 0.38, 0.4))
	var dry := _part(still, Rect2(0.0, 0.6, 0.45, 0.4))
	var far := _part(still, Rect2(0.62, 0.23, 0.38, 0.06))
	_check(_apart(still, hard, dry) == 0.0, "the dry ground stays as it was")
	_check(_apart(still, little, wet) > 0.0005, "the rain is seen in the water: %.5f" % _apart(still, little, wet))
	_check(
		_apart(still, hard, wet) > _apart(still, little, wet) * 1.5,
		"and more, the harder it rains: %.5f" % _apart(still, hard, wet)
	)
	_check(_apart(still, hard, far) == 0.0, "no rings far away: %.5f" % _apart(still, hard, far))
	_ground.rain = 0.0
	var over := await _shot("over")
	var whole := Rect2i(Vector2i.ZERO, over.get_size())
	_check(over.get_data() == still.get_data(), "over: the frame of before: %.6f" % _apart(still, over, whole))

	_ground.water_reflections = true
	for i in 20:
		await process_frame
	var mirror := await _shot("mirror")
	_ground.rain = 1.0
	var broken := await _shot("mirror_rain")
	_check(
		_apart(mirror, broken, wet) > 0.0005,
		"the rain bends what the water reflects: %.5f" % _apart(mirror, broken, wet)
	)
	print("GROUND RAIN CHECK %s" % ("PASS" if _fails == 0 else "FAIL: %d" % _fails))
	quit(0 if _fails == 0 else 1)


func _build() -> void:
	var area := Rect2(-32.0, -32.0, 64.0, 64.0)
	var heights := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RF)
	var cover := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGBA8)
	cover.fill(Color(1.0, 0.0, 0.0, 0.0))
	var water := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RF)
	water.fill(Color(SoftGround3D.NO_WATER, 0.0, 0.0))
	water.fill_rect(Rect2i(SIDE / 2, 0, SIDE / 2, SIDE), Color(0.2, 0.0, 0.0))
	_ground = SoftGround3D.new()
	_ground.wetness = 0.0
	_ground.layers = [load("res://addons/ground_kit/layers/mud.tres")]
	root.add_child(_ground)
	_ground.set_shape(heights, cover, area, water)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_SKY
	environment.environment.sky = Sky.new()
	environment.environment.sky.sky_material = ProceduralSkyMaterial.new()
	root.add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.6, 2.7, 0.0)
	root.add_child(sun)
	for i in 3:
		var post := MeshInstance3D.new()
		post.mesh = BoxMesh.new()
		(post.mesh as BoxMesh).size = Vector3(0.3, 3.0, 0.3)
		post.position = Vector3(1.0 + i * 1.6, 1.5, -5.0)
		root.add_child(post)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.look_at_from_position(Vector3(0.0, 1.6, 0.0), Vector3(0.0, 0.3, -3.0))
	camera.make_current()


# Two pictures a frame apart look alike: what is compared is with rain and without.
func _shot(name: String) -> Image:
	for i in 4:
		await process_frame
	RenderingServer.force_draw(false, 0.016)
	var image := root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	if _folder != "":
		image.save_png(_folder.path_join("rain_%s.png" % name))
	return image


func _part(image: Image, of: Rect2) -> Rect2i:
	return Rect2i(Rect2(of.position * Vector2(image.get_size()), of.size * Vector2(image.get_size())))


# How far apart two pictures are in `where`, on average, from 0 to 1.
func _apart(one: Image, other: Image, where: Rect2i) -> float:
	var a := one.get_region(where).get_data()
	var b := other.get_region(where).get_data()
	var sum := 0
	for i in a.size():
		sum += absi(a[i] - b[i])
	return sum / (a.size() * 255.0)
