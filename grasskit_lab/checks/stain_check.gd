extends SceneTree

## GrassKit's stains (GrassStainMap3D) in a real renderer (it renders, so it needs a window):
##   godot --path grasskit_lab --script res://checks/stain_check.gd [--rendering-method gl_compatibility|mobile]
## It plays the stains_3d example from above, its wind frozen, so two frames differ only by a stain.
## 1. On bare ground a stain gives a floor the colour a StandardMaterial3D of that colour has, in the
##    same light: Compatibility takes colours as they are, the others in linear.
## 2. On the grass, the middle of a stain takes its hue and what is beyond it stays as it was, pixel by
##    pixel.
## 3. A stain with a way to fly lies ahead of where it hit.
## 4. Other texels for the same area, then a node somewhere else: the stain stays where it is.
## 5. clear(): the frame of before the first stain, pixel by pixel.
## Prints STAIN CHECK PASS (exit 0) or STAIN CHECK FAIL: n. With STAIN_PNG=<folder> it also saves the
## frames, and the example with every substance of `stains/` from its own camera (stains.png).

const EXAMPLE := "res://addons/grass_kit/examples/stains_3d/stains_3d.tscn"
## Most a channel may differ between the floor and its reference, in 0..1 (two steps of 8 bits).
const TOLERANCE := 2.0 / 255.0
const RED := Color(0.75, 0.05, 0.08)
const AT := Vector3(-1.0, 0.0, 0.0)
const RADIUS_M := 1.2

var _fails := 0
var _png := OS.get_environment("STAIN_PNG")
var _camera: Camera3D


func _check(ok: bool, what: String) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _initialize() -> void:
	print("STAINS renderer: %s" % RenderingServer.get_current_rendering_method())
	var scene := (load(EXAMPLE) as PackedScene).instantiate() as Node3D
	var field := scene.get_node(^"GrassField3D") as GrassField3D
	field.wind = field.wind.duplicate() as GrassWind
	field.wind.time_override = 1.0
	root.add_child(scene)
	var stains := scene.get_node(^"Stains") as GrassStainMap3D
	var own_camera := scene.get_node(^"Camera") as Camera3D
	_camera = Camera3D.new()
	_camera.transform = Transform3D(Basis.looking_at(Vector3(0.0, -8.0, -1.0)), Vector3(0.0, 8.0, 1.0))
	scene.add_child(_camera)
	_camera.make_current()

	var red := GrassStain.new()
	red.color = RED
	red.thick_shade = 0.0
	red.ragged = 0.0
	red.drops = 0.0
	await _bare_ground(scene, field, stains, red)
	await _grass(stains, red)
	if not _png.is_empty():
		_camera.clear_current()
		own_camera.make_current()
		await _every_substance(stains)
	print("STAIN CHECK %s" % ("PASS" if _fails == 0 else "FAIL: %d" % _fails))
	quit(0 if _fails == 0 else 1)


## 1. The floor with no grass, beside a square of the colour it should take.
func _bare_ground(scene: Node3D, field: GrassField3D, stains: GrassStainMap3D, red: GrassStain) -> void:
	field.enabled = false
	var reference := MeshInstance3D.new()
	var square := PlaneMesh.new()
	square.size = Vector2(1.0, 1.0)
	reference.mesh = square
	var material := StandardMaterial3D.new()
	material.albedo_color = RED
	material.roughness = 0.95
	reference.material_override = material
	reference.position = Vector3(1.5, 0.01, 0.0)
	scene.add_child(reference)
	stains.stain(red, AT, RADIUS_M)
	var frame := await _frame("bare")
	var floor_color := _average(frame, AT)
	var expected := _average(frame, reference.position)
	_check(
		_worst(floor_color, expected) <= TOLERANCE,
		"bare ground: %s, a material of that colour: %s" % [floor_color.to_html(false), expected.to_html(false)]
	)
	reference.queue_free()
	stains.clear()
	field.enabled = true


func _grass(stains: GrassStainMap3D, red: GrassStain) -> void:
	var clean := await _frame("clean")
	var again := await _frame("")
	_check(_changed(clean, again).is_empty(), "the wind is frozen: two frames are the same")

	# 2. Its hue in the middle, nothing beyond its edge.
	stains.stain(red, AT, RADIUS_M)
	var stained := await _frame("stained")
	var before := _average(clean, AT, 24)
	var after := _average(stained, AT, 24)
	_check(
		before.g > before.r and after.r > after.g * 3.0,
		"the grass turns from %s to %s" % [before.to_html(false), after.to_html(false)]
	)
	var spot := _changed(clean, stained)
	_check(_reach(spot) < RADIUS_M * 1.35, "nothing changes %.2f m away and further" % _reach(spot))
	stains.clear()

	# 3. It stretches ahead.
	stains.stain(red, AT, RADIUS_M * 0.5, 1.0, Vector3(2.0, 0.0, 0.0))
	var long := _changed(clean, await _frame("long"))
	var middle := _ground_at(Vector2(_rect_of(long).get_center()))
	_check(
		middle.x > AT.x + 0.3 and absf(middle.z - AT.z) < 0.25, "a long one lies ahead of where it hit (%s)" % middle
	)
	stains.clear()

	# 4. Another map, the same place.
	stains.stain(red, AT, RADIUS_M)
	var texel_m := stains.texel_m
	var place := stains.position
	stains.texel_m = texel_m * 1.7
	var coarser := _changed(clean, await _frame("coarser"))
	stains.position = place + Vector3(3.0, 0.0, -2.0)
	var moved := _changed(clean, await _frame("moved"))
	for other: Dictionary in [coarser, moved]:
		_check(_same_place(spot, other), "the stain stays where it is (%s, %s)" % [_rect_of(spot), _rect_of(other)])
	stains.texel_m = texel_m
	stains.position = place

	# 5. As if nothing had fallen.
	stains.clear()
	_check(_changed(clean, await _frame("")).is_empty(), "clear: the frame of before")


func _every_substance(stains: GrassStainMap3D) -> void:
	var folder := "res://addons/grass_kit/stains"
	var x := -5.0
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".tres"):
			var kind := load(folder.path_join(file)) as GrassStain
			stains.stain(kind, Vector3(x, 0.0, 3.5), 0.9)
			stains.stain(kind, Vector3(x, 0.0, 6.5), 0.5, 1.0, Vector3(1.5, 0.0, 0.5))
			x += 2.5
	await _frame("stains")


func _frame(name: String) -> Image:
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	frame.convert(Image.FORMAT_RGB8)
	if not _png.is_empty() and not name.is_empty():
		frame.save_png(_png.path_join("%s.png" % name))
	return frame


func _average(frame: Image, at: Vector3, half := 3) -> Color:
	var middle := _pixel(at)
	var sum := Color(0.0, 0.0, 0.0, 0.0)
	for dy in range(-half, half + 1):
		for dx in range(-half, half + 1):
			sum += frame.get_pixelv(middle + Vector2i(dx, dy))
	return sum / pow(half * 2.0 + 1.0, 2.0)


func _worst(a: Color, b: Color) -> float:
	return maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b)))


## The pixels that differ, one of every two each way.
func _changed(before: Image, after: Image) -> Dictionary[Vector2i, bool]:
	var out: Dictionary[Vector2i, bool] = {}
	for y in range(0, before.get_height(), 2):
		for x in range(0, before.get_width(), 2):
			if _worst(before.get_pixel(x, y), after.get_pixel(x, y)) > TOLERANCE:
				out[Vector2i(x, y)] = true
	return out


func _rect_of(pixels: Dictionary[Vector2i, bool]) -> Rect2i:
	var out := Rect2i()
	for at in pixels:
		out = Rect2i(at, Vector2i.ONE) if out.size == Vector2i.ZERO else out.expand(at)
	return out


## How far from AT (m) the furthest changed pixel is.
func _reach(pixels: Dictionary[Vector2i, bool]) -> float:
	var out := 0.0
	for at in pixels:
		out = maxf(out, _ground_at(Vector2(at)).distance_to(AT))
	return out


## Nine in ten of the pixels of each are in the other.
func _same_place(one: Dictionary[Vector2i, bool], two: Dictionary[Vector2i, bool]) -> bool:
	var both := 0
	for at in one:
		both += 1 if two.has(at) else 0
	return both > one.size() * 0.9 and both > two.size() * 0.9


func _pixel(at: Vector3) -> Vector2i:
	return Vector2i(root.get_final_transform() * _camera.unproject_position(at))


func _ground_at(pixel: Vector2) -> Vector3:
	var at := root.get_final_transform().affine_inverse() * pixel
	return Plane.PLANE_XZ.intersects_ray(_camera.project_ray_origin(at), _camera.project_ray_normal(at))
