extends Node
## StrokeKit's pixel check, with a window (headless, Godot draws nothing):
##   godot --path strokekit_lab --resolution 640x360 res://checks/stroke_check.tscn [--rendering-method forward_plus]
## Prints one line per case and STROKE CHECK PASS (exit 0) or STROKE CHECK FAIL (exit 1).
##   rest        at rest, and once it finished, the frame is the picture, to the bit.
##   covers      a fill hides the picture with its own colour; with `fill_light` 1 it adds to it (with HDR 2D too).
##   size        the width in metres is as many pixels as the camera says, near and far, and with an orthogonal one; in
##               2D, as many as the zoom says.
##   far         farther than the style's reach the picture is the same, to the bit.
##   air         near the line the picture moves; with `strength` 0 it does not.
##   tiles       each of the eight styles is the same with a grid laid out in another way: no seam, nothing cut.
##   over        a post in front hides the stroke in the world, and not the one over the picture.
##   behind      a line that goes behind the camera is drawn up to there, and leaves the rest alone.
##   crossing    in 2D, a stroke bends the one under it.
##   modulate    under a CanvasModulate, the air does not darken the picture twice.

const NAMES: Array[String] = ["claw", "blade", "crescent", "fire_whip", "magic_circle", "ink", "ice_crack", "gust"]
const STEP := 1.0 / 255.0 + 0.0001

var _fails := 0
var _size: Vector2i
var _world: Node3D
var _camera: Camera3D
var _picture: Image


func _ready() -> void:
	_size = Vector2i(get_viewport().get_visible_rect().size)
	_build_world()
	_picture = await _shot()
	await _check_rest_and_covers()
	await _check_size()
	await _check_air()
	await _check_tiles()
	await _check_over()
	await _check_behind()
	_world.free()
	await _check_2d()
	print("STROKE CHECK %s" % ("PASS" if _fails == 0 else "FAIL: %d" % _fails))
	get_tree().quit(0 if _fails == 0 else 1)


func _check_rest_and_covers() -> void:
	var stroke := _stroke(_style({"fill": _plain(Color.RED)}))
	_say("rest", _max_diff(await _shot(), _picture) == 0.0, "")
	_hold(stroke)
	var middle := _size / 2
	var red := (await _shot()).get_pixelv(middle)
	_say("covers", _off(red, Color.RED) <= STEP, "%s" % red)
	get_viewport().use_hdr_2d = true
	red = (await _shot()).get_pixelv(middle)
	_say("covers, HDR 2D", _off(red, Color.RED) <= STEP * 2.0, "%s" % red)
	get_viewport().use_hdr_2d = false
	stroke.style = _style({"fill": _plain(Color(0.2, 0.0, 0.0)), "fill_light": 1.0})
	_hold(stroke)
	var lit := (await _shot()).get_pixelv(middle)
	var wanted := _picture.get_pixelv(middle) + Color(0.2, 0.0, 0.0, 0.0)
	_say("adds light", _off(lit, wanted) <= STEP * 2.0, "%s, not %s" % [lit, wanted])
	stroke.close()
	stroke.run.step(5.0)
	_say("finished", _max_diff(await _shot(), _picture) == 0.0, "")
	stroke.free()


func _check_size() -> void:
	for draws_on: Stroke3D.DrawsOn in [Stroke3D.DrawsOn.PICTURE, Stroke3D.DrawsOn.WORLD]:
		for away: float in [2.0, 4.0]:
			var stroke := _stroke(_style({"fill": _plain(Color.RED), "profile": _flat_profile()}))
			stroke.draws_on = draws_on
			stroke.position.z = _camera.position.z - away
			_hold(stroke)
			var wanted := stroke.width * _size.y / (2.0 * tan(deg_to_rad(_camera.fov) * 0.5) * away)
			var tall := _red_rows(await _shot())
			_say("size, %d at %d m" % [draws_on, away], absf(tall - wanted) <= 2.0, "%d px, not %.1f" % [tall, wanted])
			stroke.free()
		_camera.set_orthogonal(4.0, 0.05, 50.0)
		var flat := _stroke(_style({"fill": _plain(Color.RED), "profile": _flat_profile()}))
		flat.draws_on = draws_on
		_hold(flat)
		var rows := _red_rows(await _shot())
		var asked := flat.width * _size.y / 4.0
		_say("size, %d orthogonal" % draws_on, absf(rows - asked) <= 2.0, "%d px, not %.1f" % [rows, asked])
		flat.free()
		_camera.set_perspective(60.0, 0.05, 50.0)


func _check_air() -> void:
	var style := _style({"air_drag": 0.6, "air_boil": 0.4, "air_smear": 1.0, "air_fringe": 1.0, "air_reach": 0.5})
	var stroke := _stroke(style)
	_hold(stroke)
	var image := await _shot()
	var reach := int(style.reach() * stroke.width * _pixels_per_metre()) + 2
	var band := Rect2i(0, _size.y / 2 - reach, _size.x, reach * 2)
	_say("far", _max_diff(image, _picture, band) == 0.0, "changed farther than %d px" % reach)
	_say("air", _max_diff(image, _picture) > 0.1, "the picture did not move")
	stroke.strength = 0.0
	_say("no strength", _max_diff(await _shot(), _picture) == 0.0, "")
	stroke.free()


# The same stroke with the grid laid over more ground: other tiles, the same picture.
func _check_tiles() -> void:
	for draws_on: Stroke3D.DrawsOn in [Stroke3D.DrawsOn.PICTURE, Stroke3D.DrawsOn.WORLD]:
		for index in NAMES.size():
			var stroke := _stroke(load("res://addons/stroke_kit/styles/%s.tres" % NAMES[index]))
			stroke.draws_on = draws_on
			stroke.curve = StrokeShapes.circle(0.7) if NAMES[index] == "magic_circle" else StrokeShapes.arc(2.4, 0.35)
			_hold(stroke)
			var image := await _shot()
			var material: ShaderMaterial = ((stroke.get(&"_paints") as Array)[0] as Object).get(&"material")
			var reach: float = material.get_shader_parameter(&"reach")
			material.set_shader_parameter(&"reach", reach * 1.7)
			var again := await _shot()
			# Where two pieces or two cuts are just as near, a pixel may take either.
			var off := _count_diff(image, again, 4)
			_say("tiles, %d %s" % [draws_on, NAMES[index]], off <= 20, "%d pixels apart" % off)
			stroke.free()


func _check_over() -> void:
	var post := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.2, 3.0, 0.1)
	post.mesh = box
	post.material_override = _unshaded(Color.BLUE)
	post.position.z = 1.0
	_world.add_child(post)
	for draws_on: Stroke3D.DrawsOn in [Stroke3D.DrawsOn.PICTURE, Stroke3D.DrawsOn.WORLD]:
		var stroke := _stroke(_style({"fill": _plain(Color.RED), "wave_push": 0.3}))
		stroke.draws_on = draws_on
		_hold(stroke)
		var image := await _shot()
		var there := image.get_pixelv(_size / 2)
		var wanted := Color.RED if draws_on == Stroke3D.DrawsOn.PICTURE else Color.BLUE
		_say("over, %d" % draws_on, _off(there, wanted) <= STEP, "%s, not %s" % [there, wanted])
		var beside := image.get_pixelv(_size / 2 + Vector2i(_size.x / 8, 0))
		_say("over, %d beside the post" % draws_on, _off(beside, Color.RED) <= STEP * 2.0, "%s" % beside)
		stroke.free()
	post.free()


func _check_behind() -> void:
	for draws_on: Stroke3D.DrawsOn in [Stroke3D.DrawsOn.PICTURE, Stroke3D.DrawsOn.WORLD]:
		var stroke := _stroke(_style({"fill": _plain(Color.RED), "profile": _flat_profile()}))
		stroke.draws_on = draws_on
		var line := Curve3D.new()
		line.add_point(Vector3(0.0, -0.6, 0.0))
		line.add_point(Vector3(0.0, -0.6, 12.0))
		stroke.curve = line
		_hold(stroke)
		var image := await _shot()
		var bottom := image.get_pixel(_size.x / 2, _size.y - 3)
		_say("behind, %d" % draws_on, _off(bottom, Color.RED) <= STEP * 2.0, "it stops short: %s" % bottom)
		var top := Rect2i(0, _size.y / 2, _size.x, _size.y / 2)
		_say("behind, %d above" % draws_on, _max_diff(image, _picture, top) == 0.0, "it spills where it is not")
		stroke.free()


func _check_2d() -> void:
	var scene := Node2D.new()
	add_child(scene)
	var ground := ColorRect.new()
	ground.color = Color(0.2, 0.4, 0.6)
	ground.size = _size
	scene.add_child(ground)
	var middle := Vector2(_size) * 0.5
	var under := _stroke_2d(scene, _style({"fill": _plain(Color.GREEN), "profile": _flat_profile()}), middle)
	var over := _stroke_2d(scene, _style({"air_drag": 0.4, "air_reach": 1.0}), middle)
	over.rotation = PI / 2.0
	var image := await _shot()
	_say("crossing", _off(image.get_pixelv(_size / 2), Color.GREEN) <= STEP, "%s" % image.get_pixelv(_size / 2))
	_say("size, 2D", absi(_rows_of(image, Color.GREEN) - int(under.width)) <= 1, "%d px" % _rows_of(image, Color.GREEN))
	under.free()
	var shade := CanvasModulate.new()
	shade.color = Color(0.5, 0.5, 0.5)
	scene.add_child(shade)
	image = await _shot()
	var wanted := Color(0.1, 0.2, 0.3)
	_say("modulate", _off(image.get_pixelv(_size / 2), wanted) <= STEP * 2.0, "%s" % image.get_pixelv(_size / 2))
	shade.free()
	over.free()
	var eye := Camera2D.new()
	eye.zoom = Vector2(2, 2)
	eye.position = middle
	scene.add_child(eye)
	under = _stroke_2d(scene, _style({"fill": _plain(Color.RED), "profile": _flat_profile()}), middle)
	under.scale = Vector2(1.5, 0.5)
	image = await _shot()
	var tall := _rows_of(image, Color.RED)
	_say("size, 2D zoomed", absi(tall - int(under.width) * 2) <= 2, "%d px, not %d" % [tall, int(under.width) * 2])
	scene.free()


func _build_world() -> void:
	_world = Node3D.new()
	add_child(_world)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(0.2, 0.4, 0.6)
	_world.add_child(environment)
	_camera = Camera3D.new()
	_camera.fov = 60.0
	_camera.position.z = 3.0
	_world.add_child(_camera)
	# Something to bend, off the middle: bars of every colour, each one plain.
	for i in 40:
		var bar := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.1, 6.0, 0.1)
		bar.mesh = box
		bar.position = Vector3(-6.0 + 0.3 * i + (0.0 if i < 20 else 0.45), 0.0, -2.0)
		bar.material_override = _unshaded(Color.from_hsv(i * 0.137, 0.5, 0.5 + 0.4 * (i % 2)))
		_world.add_child(bar)


func _stroke(style: StrokeStyle) -> Stroke3D:
	var stroke := Stroke3D.new()
	stroke.style = style
	stroke.curve = StrokeShapes.arc(3.0, 0.0)
	stroke.width = 0.4
	_world.add_child(stroke)
	return stroke


func _stroke_2d(scene: Node2D, style: StrokeStyle, at: Vector2) -> Stroke2D:
	var stroke := Stroke2D.new()
	stroke.style = style
	stroke.curve = StrokeShapes.flat(StrokeShapes.arc(1.0, 0.0))
	stroke.width = 40.0
	stroke.position = at
	scene.add_child(stroke)
	stroke.run.open()
	stroke.run.head = 1.0
	stroke.run.air = 1.0
	return stroke


# Open and still.
func _hold(stroke: Stroke3D) -> void:
	stroke.run.open()
	stroke.run.head = 1.0
	stroke.run.air = 1.0
	stroke.set_process(false)


func _style(values: Dictionary) -> StrokeStyle:
	var style := StrokeStyle.new()
	style.stays_open = true
	for key: String in values:
		style.set(key, values[key])
	return style


func _plain(color: Color) -> Gradient:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([color, color])
	return gradient


func _flat_profile() -> Curve:
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(1.0, 1.0))
	return curve


func _unshaded(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	return material


func _shot() -> Image:
	for i in 2:
		await get_tree().process_frame
	RenderingServer.force_draw(false, 0.016)
	var image := get_viewport().get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	return image


func _pixels_per_metre() -> float:
	return _size.y / (2.0 * tan(deg_to_rad(_camera.fov) * 0.5) * _camera.position.z)


func _red_rows(image: Image) -> int:
	return _rows_of(image, Color.RED)


# How many pixels of the middle column are of a colour.
func _rows_of(image: Image, color: Color) -> int:
	var rows := 0
	for y in image.get_height():
		rows += int(_off(image.get_pixel(image.get_width() / 2 - 60, y), color) < 0.3)
	return rows


func _off(a: Color, b: Color) -> float:
	return maxf(maxf(absf(a.r - b.r), absf(a.g - b.g)), absf(a.b - b.b))


# The biggest difference of a channel, outside `but`.
func _max_diff(a: Image, b: Image, but := Rect2i()) -> float:
	var one := a.get_data()
	var other := b.get_data()
	if one == other:
		return 0.0
	var most := 0
	var wide := a.get_width()
	for i in range(0, one.size(), 4):
		if one.decode_u32(i) != other.decode_u32(i):
			var at := i / 4
			if not but.has_point(Vector2i(at % wide, at / wide)):
				for channel in 3:
					most = maxi(most, absi(one[i + channel] - other[i + channel]))
	return most / 255.0


# How many pixels are more than `by` / 255 apart.
func _count_diff(a: Image, b: Image, by: int) -> int:
	var one := a.get_data()
	var other := b.get_data()
	var count := 0
	for i in range(0, one.size(), 4):
		if one.decode_u32(i) != other.decode_u32(i):
			for channel in 3:
				if absi(one[i + channel] - other[i + channel]) > by:
					count += 1
					break
	return count


func _say(what: String, ok: bool, why: String) -> void:
	print("%s %s%s" % ["PASS" if ok else "FAIL", what, "" if ok or why.is_empty() else ": " + why])
	if not ok:
		_fails += 1
