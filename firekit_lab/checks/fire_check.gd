extends SceneTree

## FireKit's pixel check, with a window (headless, Godot draws nothing). About 20 s, once per renderer:
##   godot --path firekit_lab --script res://checks/fire_check.gd [--rendering-method forward_plus]
## Prints one line per case and FIRE CHECK PASS (exit 0) or FIRE CHECK FAIL (exit 1).
##   height   the flames are about as tall as `flame_height` says, a small fire and a big one.
##   around   far from the flames the picture is the same: the window of a fire is not seen, with fog either.
##   out      put out, nothing is left: the picture of before, to the bit.
##   charge   a ring half lit burns on its right half; with `unlit`, a little on the other one.
##   image    a drawing burns where it is drawn, and in the order that its green says.
##   bodies   the body it hangs from burns, from the ground up, and the one next to it does not.
##   behind   a wall in front of a fire hides it.
##   trails   a fire that moves leaves its flames behind, and with `trails` at 0 it does not.
##   rate     at 30 steps a second it is as big as at 60.
##   bits     with textures of 8 bits a channel, for a phone or a browser that has no other: as big, and it goes out.
##   flat     in 2D, the same: it burns where it says, `modulate` fades it, and out it leaves nothing.

const CAMPFIRE := preload("res://addons/fire_kit/styles/campfire.tres")
const SIDE := 320
const STEP := 1.0 / 60.0

var _fails := 0
var _view: SubViewport
var _camera: Camera3D
var _environment: Environment
var _empty: Image


func _initialize() -> void:
	_view = SubViewport.new()
	_view.size = Vector2i(SIDE, SIDE)
	_view.own_world_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	_build()
	await _frames(10)
	_empty = _read()
	await _check_height()
	await _check_charge()
	await _check_image()
	await _check_bodies()
	await _check_behind()
	await _check_trails()
	await _check_rate()
	await _check_bits()
	await _check_flat()
	var method := RenderingServer.get_current_rendering_method()
	print("FIRE CHECK %s (%s)" % ["PASS" if _fails == 0 else "FAIL: %d" % _fails, method])
	quit(0 if _fails == 0 else 1)


func _check_height() -> void:
	for tall: float in [0.5, 1.5]:
		var fire := _fire({"flame_height": tall, "width": tall * 0.8, "thickness": tall * 0.15})
		fire.position.y = -1.5
		await _burn(fire, 1.5)
		# From one moment to another they change: the middle of many.
		var tops := 0.0
		var most := _empty
		for i in 12:
			await _burn(fire, 0.15)
			most = _read()
			tops += _top(most) / 12.0
		var high := (tops - fire.position.y) / tall
		_check("height: %.2f of its %.1f m" % [high, tall], high > 0.75 and high < 1.9)
		if tall == 0.5:
			_check("around: nothing at the edges", _apart(_part(most, Rect2(0.0, 0.0, 1.0, 0.3))) == 0.0)
			await _check_fog(fire)
			fire.burning = false
			await _burn(fire, 2.2)
			_check("out: the picture of before", _read().get_data() == _empty.get_data())
			await _frames(2)
			_check("out: with nothing left of it", fire.get_child_count(true) == 0)
		fire.free()


# What a window with no light in it does to the fog behind it: nothing.
func _check_fog(fire: Flames3D) -> void:
	_environment.fog_enabled = true
	_environment.fog_light_color = Color(0.5, 0.6, 0.7)
	_environment.fog_density = 0.2
	fire.visible = false
	await _frames(4)
	var fog := _read()
	fire.visible = true
	await _burn(fire, 1.0)
	var with_fire := _read()
	var window: Rect2 = fire.get(&"_window")
	# The upper corners of its window, where no flame gets.
	var most := 0.0
	for side: float in [window.position.x * 0.95, window.end.x * 0.95]:
		var at := _pixel(fire.position + Vector3(side, -window.position.y * 0.95, 0.0))
		most = maxf(most, _off(with_fire.get_pixelv(at), fog.get_pixelv(at)))
	_check("around, with fog: %.4f" % most, most <= 1.5 / 255.0)
	_environment.fog_enabled = false
	await _frames(4)


func _check_charge() -> void:
	var fire := _fire(
		{"shape": FlameFluid.Shape.RING, "width": 2.0, "thickness": 0.14, "flame_height": 0.6, "lit": 0.5}
	)
	await _burn(fire, 1.0)
	var image := _read()
	var right := _apart(_part(image, Rect2(0.7, 0.35, 0.2, 0.35)))
	var left := _apart(_part(image, Rect2(0.1, 0.35, 0.2, 0.35)))
	_check("charge: the right half %.3f, the left one %.3f" % [right, left], right > 0.03 and left < right * 0.02)
	fire.unlit = 0.4
	await _burn(fire, 0.8)
	var low := _apart(_part(_read(), Rect2(0.1, 0.35, 0.2, 0.35)))
	_check("charge: with unlit, a little: %.3f" % low, low > right * 0.03 and low < right * 0.8)
	fire.unlit = 0.0
	fire.lit = 0.0
	await _burn(fire, 1.6)
	_check("charge: empty, nothing", _apart(_read()) < 0.0005)
	fire.free()


func _check_image() -> void:
	# Two bars: the left one white and late, the right one white and early.
	var bars := Image.create_empty(64, 64, false, Image.FORMAT_RGB8)
	bars.fill_rect(Rect2i(8, 8, 12, 48), Color(1.0, 0.9, 0.0))
	bars.fill_rect(Rect2i(44, 8, 12, 48), Color(1.0, 0.1, 0.0))
	var fire := _fire(
		{
			"shape": FlameFluid.Shape.IMAGE,
			"image": ImageTexture.create_from_image(bars),
			"width": 2.4,
			"flame_height": 0.4,
			"covers": 1.0,
		}
	)
	await _burn(fire, 1.0)
	var image := _read()
	var bar := _apart(_part(image, _around(Vector3(-0.68, 0.0, 0.0), 8)))
	var gap := _apart(_part(image, _around(Vector3(0.0, -0.4, 0.0), 8)))
	_check("image: where it is drawn %.3f, where it is not %.3f" % [bar, gap], bar > 0.1 and gap < bar * 0.1)
	fire.catches = FlameFluid.Catches.FROM_IMAGE
	fire.lit = 0.5
	await _burn(fire, 1.2)
	image = _read()
	var late := _apart(_part(image, _around(Vector3(-0.68, 0.0, 0.0), 8)))
	var early := _apart(_part(image, _around(Vector3(0.68, 0.0, 0.0), 8)))
	_check("image: first the one its green says, %.3f and %.3f" % [early, late], early > 0.1 and late < early * 0.05)
	fire.free()


func _check_bodies() -> void:
	var body := _solid(Vector3(0.7, 2.0, 0.7), Vector3(-0.8, -0.5, 0.0))
	var other := _solid(Vector3(0.7, 2.0, 0.7), Vector3(0.8, -0.5, 0.0))
	await _frames(4)
	var fire := Flames3D.new()
	fire.style = CAMPFIRE
	fire.burning = false
	fire.shape = FlameFluid.Shape.BODIES
	fire.covers = 1.0
	fire.lit = 0.5
	fire.flame_height = 0.4
	body.add_child(fire)
	# A foot that the game puts on later burns too.
	var foot := _solid(Vector3(0.3, 0.3, 0.3), Vector3.ZERO)
	foot.reparent(body, false)
	foot.position = Vector3(-0.5, -0.8, 0.0)
	await _frames(4)
	var before := _read()
	fire.burning = true
	await _burn(fire, 1.2)
	var image := _read()
	var low := _apart(
		_part(image, _around(Vector3(-0.8, -1.2, 0.35), 10)), _part(before, _around(Vector3(-0.8, -1.2, 0.35), 10))
	)
	var high := _apart(
		_part(image, _around(Vector3(-0.8, 0.35, 0.35), 5)), _part(before, _around(Vector3(-0.8, 0.35, 0.35), 5))
	)
	_check("bodies: half way up, %.3f below and %.3f above" % [low, high], low > 0.05 and high < low * 0.3)
	var spot := _around(Vector3(-1.3, -1.3, 0.15), 5)
	_check("bodies: what it was given later too", _apart(_part(image, spot), _part(before, spot)) > 0.05)
	spot = _around(Vector3(0.8, -0.8, 0.35), 10)
	_check("bodies: not the other one", _apart(_part(image, spot), _part(before, spot)) < 0.01)
	fire.lit = 1.0
	await _burn(fire, 0.8)
	var above := _around(Vector3(-0.8, 0.65, 0.0), 6)
	_check("bodies: whole, it burns over it", _apart(_part(_read(), above), _part(before, above)) > 0.02)
	_camera.set_orthogonal(4.0, 0.1, 40.0)
	await _burn(fire, 0.6)
	spot = _around(Vector3(-0.8, -0.5, 0.35), 10)
	_check("bodies: with an orthogonal camera too", _apart(_part(_read(), spot), _part(before, spot)) > 0.05)
	_camera.set_perspective(50.0, 0.05, 50.0)
	fire.free()
	await _frames(4)
	_check("bodies: without it, as they were", _read().get_data() == before.get_data())
	body.free()
	other.free()


func _check_behind() -> void:
	var wall := _solid(Vector3(1.5, 4.0, 0.1), Vector3(-0.75, 0.0, 1.0))
	await _frames(4)
	var before := _read()
	var fire := _fire({"width": 2.4, "flame_height": 1.2})
	fire.position.y = -0.6
	await _burn(fire, 1.0)
	var image := _read()
	var hidden := Rect2i(20, 60, SIDE / 2 - 40, SIDE - 120)
	_check("behind: a wall hides it", image.get_region(hidden).get_data() == before.get_region(hidden).get_data())
	var seen := Rect2i(SIDE / 2 + 20, SIDE / 2, 60, 60)
	_check("behind: and nothing else", _apart(_part(image, seen), _part(before, seen)) > 0.02)
	fire.free()
	wall.free()


func _check_trails() -> void:
	var found: Array[float] = []
	for trails: float in [1.0, 0.0]:
		var fire := _fire({"width": 0.3, "flame_height": 0.8, "trails": trails, "room": 2.0})
		fire.position = Vector3(-0.9, -0.6, 0.0)
		await _burn(fire, 0.8)
		for i in 12:
			fire.position.x += 0.12
			await _burn(fire, STEP)
		# Where it was some moments ago.
		found.append(_apart(_part(_read(), _around(Vector3(-0.1, -0.3, 0.0), 14))))
		fire.free()
	_check("trails: %.3f left behind, %.3f with none" % [found[0], found[1]], found[0] > 0.05 and found[1] < 0.005)


func _check_rate() -> void:
	var lit: Array[float] = []
	for every: int in [1, 2]:
		var fire := _fire({"width": 1.2, "flame_height": 1.0})
		fire.position.y = -0.8
		await _burn(fire, 1.0, every)
		var sum := 0.0
		for i in 10:
			await _burn(fire, 0.15, every)
			sum += _apart(_read()) / 10.0
		lit.append(sum)
		fire.free()
	_check("rate: %.4f at 60, %.4f at 30" % [lit[0], lit[1]], absf(lit[0] / lit[1] - 1.0) < 0.3)


func _check_bits() -> void:
	var lit: Array[float] = []
	for is_short: bool in [false, true]:
		var fire := _fire({"width": 1.2, "flame_height": 1.0})
		fire.position.y = -0.8
		fire._process(0.0)
		for child in fire.get_children(true):
			if child is SubViewport and is_short:
				(child as SubViewport).use_hdr_2d = false
		await _burn(fire, 1.0)
		var sum := 0.0
		for i in 10:
			await _burn(fire, 0.15)
			sum += _apart(_read()) / 10.0
		lit.append(sum)
		if is_short:
			_check("bits: it knows that it has 8", fire.fluid.get(&"_eight_bits") == 1)
			fire.lit = 0.0
			await _burn(fire, 1.8)
			_check("bits: it goes out, %.5f left" % _apart(_read()), _apart(_read()) < 0.0005)
		fire.free()
	_check("bits: %.4f, and %.4f with 8" % [lit[0], lit[1]], absf(lit[0] / lit[1] - 1.0) < 0.3)


func _check_flat() -> void:
	_view.free()
	_view = SubViewport.new()
	_view.size = Vector2i(SIDE, SIDE)
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	var back := ColorRect.new()
	back.color = Color(0.1, 0.12, 0.16)
	back.size = Vector2.ONE * SIDE
	_view.add_child(back)
	await _frames(4)
	_empty = _read()
	var fire := Flames2D.new()
	fire.style = CAMPFIRE
	fire.shape = FlameFluid.Shape.RING
	fire.width = 160.0
	fire.thickness = 12.0
	fire.flame_height = 50.0
	fire.lit = 0.5
	fire.position = Vector2.ONE * SIDE * 0.5
	_view.add_child(fire)
	await _burn(fire, 1.0)
	var image := _read()
	var right := _apart(_part(image, Rect2(0.68, 0.35, 0.2, 0.35)))
	var left := _apart(_part(image, Rect2(0.12, 0.35, 0.2, 0.35)))
	_check("flat: the right half %.3f, the left one %.3f" % [right, left], right > 0.03 and left < right * 0.02)
	_check("flat: nothing at the edges", _apart(_part(image, Rect2(0.0, 0.0, 1.0, 0.06))) == 0.0)
	fire.modulate.a = 0.5
	await _burn(fire, STEP)
	var faded := _apart(_part(_read(), Rect2(0.68, 0.35, 0.2, 0.35)))
	_check("flat: modulate fades it, %.3f" % faded, faded < right * 0.8 and faded > right * 0.2)
	fire.burning = false
	await _burn(fire, 2.2)
	_check("flat: out, the picture of before", _read().get_data() == _empty.get_data())
	fire.free()


# --- helpers ----------------------------------------------------------------------------------


# A dark world seen from the front: the camera sees some 4 m at the middle.
func _build() -> void:
	var world := WorldEnvironment.new()
	_environment = Environment.new()
	_environment.background_mode = Environment.BG_COLOR
	_environment.background_color = Color(0.05, 0.07, 0.1)
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_color = Color(0.4, 0.4, 0.4)
	world.environment = _environment
	_view.add_child(world)
	var wall := MeshInstance3D.new()
	wall.mesh = QuadMesh.new()
	(wall.mesh as QuadMesh).size = Vector2(30.0, 30.0)
	wall.position.z = -4.0
	_view.add_child(wall)
	_camera = Camera3D.new()
	_camera.fov = 50.0
	_camera.position.z = 4.3
	_view.add_child(_camera)
	_camera.make_current()


func _fire(values: Dictionary) -> Flames3D:
	var fire := Flames3D.new()
	fire.style = CAMPFIRE
	for key: String in values:
		fire.set(key, values[key])
	_view.add_child(fire)
	return fire


func _solid(size: Vector3, place: Vector3) -> MeshInstance3D:
	var solid := MeshInstance3D.new()
	solid.mesh = BoxMesh.new()
	(solid.mesh as BoxMesh).size = size
	solid.position = place
	_view.add_child(solid)
	return solid


# Lets a fire burn that many seconds, by hand: the same on any machine. One step in `every` frames.
func _burn(fire: Node, seconds: float, every := 1) -> void:
	fire.set_process(false)
	fire.call(&"_process", 0.0)
	# So that it knows that it is on the screen.
	for i in 2:
		await process_frame
		RenderingServer.force_draw(false, STEP)
	for i in maxi(roundi(seconds / STEP / every), 1):
		fire.call(&"_process", STEP * every)
		RenderingServer.force_draw(false, STEP)


func _frames(count: int) -> void:
	for i in count:
		await process_frame
		RenderingServer.force_draw(false, STEP)


func _read() -> Image:
	var image := _view.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	return image


func _pixel(place: Vector3) -> Vector2i:
	return Vector2i(_camera.unproject_position(place)).clamp(Vector2i.ZERO, Vector2i.ONE * (SIDE - 1))


func _around(place: Vector3, half: int) -> Rect2i:
	return Rect2i(_pixel(place) - Vector2i.ONE * half, Vector2i.ONE * half * 2).intersection(Rect2i(0, 0, SIDE, SIDE))


# A part of a picture, in its own size (Rect2) or in pixels, with the same part of the empty one.
func _part(image: Image, of: Variant) -> Array[Image]:
	var area: Rect2i = of if of is Rect2i else Rect2i((of as Rect2).position * SIDE, (of as Rect2).size * SIDE)
	return [image.get_region(area), _empty.get_region(area)]


# How far apart two pictures are, on average, from 0 to 1: `one` from what it was empty, or from `other`.
func _apart(one: Variant, other: Variant = null) -> float:
	var first: Image = one[0] if one is Array else one
	var second: Image = _empty
	if other != null:
		second = other[0]
	elif one is Array:
		second = one[1]
	var a := first.get_data()
	var b := second.get_data()
	var sum := 0
	for i in a.size():
		sum += absi(a[i] - b[i])
	return sum / (a.size() * 255.0)


# How high the flames get, in metres at the middle of the world.
func _top(image: Image) -> float:
	for y in range(0, SIDE, 2):
		for x in range(0, SIDE, 2):
			if _off(image.get_pixel(x, y), _empty.get_pixel(x, y)) > 0.12:
				return _camera.project_position(Vector2(x, y), _camera.position.z).y
	return -INF


func _off(one: Color, other: Color) -> float:
	return maxf(absf(one.r - other.r), maxf(absf(one.g - other.g), absf(one.b - other.b)))


func _check(what: String, ok: bool) -> void:
	if not ok:
		_fails += 1
		# With a folder after `--`, what each case that fails saw.
		if not OS.get_cmdline_user_args().is_empty():
			_read().save_png(OS.get_cmdline_user_args()[0].path_join("fire_check_%d.png" % _fails))
	print("%s %s" % ["PASS" if ok else "FAIL", what])
