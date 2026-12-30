extends SceneTree

## Looks at the billows of a MistField3D and at `shadow_depth`, with a window. Usage (from the repo root), about 10 s,
## once per renderer:
##   godot --path mistkit_lab --script res://probe/billows_check.gd [--rendering-method forward_plus] [-- <folder>]
## It prints one PASS or FAIL line per check, then MIST BILLOWS CHECK PASS (exit 0) or FAIL (exit 1). With a folder, it
## saves the pictures there.
##   off       with `billows` and `hollow` at 0, their size, length and turn change nothing.
##   crests    seen from the side, the mist's top stands higher on a crest.
##   heaped    mist that something heaps up on a crest is not cut: the box it is drawn in reaches it.
##   hollow    it leaves less mist between two billows.
##   shadow    `shadow_depth` 0 lets the sun into a post's shadow; what is out of it stays as it was.

const SIDE := 20.0
const PIXELS := 320
const TALL := 8.0

var _fails := 0
var _folder := ""
var _view: SubViewport
var _camera: Camera3D
var _sun: DirectionalLight3D


func _initialize() -> void:
	await process_frame
	if not OS.get_cmdline_user_args().is_empty():
		_folder = OS.get_cmdline_user_args()[0]
	_view = SubViewport.new()
	_view.size = Vector2i(PIXELS, PIXELS)
	_view.own_world_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	_build()
	var field := _new_field()
	_look_from_the_side()
	await _frames(60)
	var flat := await _picture("flat")
	field.billow_size = 2.0
	field.billow_stretch = 1.0
	field.billow_turn = 1.0
	_check("off: nothing changes", (await _picture("")).get_data() == flat.get_data())
	field.billow_size = 6.0
	field.billows = 0.8
	var level := _tops(flat)
	var tops := _tops(await _picture("billows"))
	_check("crests: up to %.2f m, %.2f flat" % [tops.y, level.y], tops.y > level.y + 0.2)
	field.billows = 1.0
	var heap := MistPush.new()
	heap.radius = 20.0
	heap.thicken = 10.0
	for i in 60:
		field.stir(Vector3.ZERO, Vector3.ZERO, heap)
		await _frames(1)
	var heaped := _tops(_read())
	# Twice the height, and a little: where the box ends without billows.
	_check("heaped: up to %.2f m" % heaped.y, heaped.y > 2.5)
	field.free()

	field = _new_field()
	field.density = 1.0
	_look_from_above()
	await _frames(60)
	var full := _mean(await _picture("full"), Rect2i(0, 0, PIXELS, PIXELS))
	field.hollow = 1.0
	var thin := _mean(await _picture("hollow"), Rect2i(0, 0, PIXELS, PIXELS))
	_check("hollow: less mist, %.3f and %.3f" % [thin, full], thin < full * 0.95)
	field.hollow = 0.0

	field.density = 4.0
	_sun.visible = true
	var deep := await _picture("shadow")
	field.shadow_depth = 0.0
	var soft := await _picture("no_shadow")
	# The post stands on the left and the sun comes low from there: its shadow lies to its right.
	var shade := _around(Vector3(-1.0, 1.0, 0.0))
	var lit := _around(Vector3(0.0, 1.0, 7.0))
	_check(
		"shadow: %.3f, %.3f deep" % [_mean(soft, shade), _mean(deep, shade)],
		_mean(soft, shade) > _mean(deep, shade) + 0.05
	)
	_check("and out of it, as it was", absf(_mean(soft, lit) - _mean(deep, lit)) < 0.01)
	var method := RenderingServer.get_current_rendering_method()
	print("MIST BILLOWS CHECK %s (%s)" % ["PASS" if _fails == 0 else "FAIL", method])
	quit(0 if _fails == 0 else 1)


func _new_field() -> MistField3D:
	var field := MistField3D.new()
	field.size = Vector2(SIDE, SIDE)
	field.ground_from = MistField3D.GroundFrom.FLAT
	field.edge_fade = 0.5
	field.breakup = 0.0
	field.evolve = 0.0
	field.density = 4.0
	field.height = 1.0
	field.lift_height = 0.0
	_view.add_child(field)
	return field


# A dark ground, some white ambient light, a post, and a low sun that waits.
func _build() -> void:
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color.BLACK
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.4, 0.4, 0.4)
	_view.add_child(world)
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-35.0, -90.0, 0.0)
	_sun.shadow_enabled = true
	_sun.visible = false
	_view.add_child(_sun)
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.albedo_color = Color.BLACK
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	(ground.mesh as PlaneMesh).size = Vector2(60.0, 60.0)
	ground.material_override = dark
	_view.add_child(ground)
	var post := MeshInstance3D.new()
	post.mesh = BoxMesh.new()
	(post.mesh as BoxMesh).size = Vector3(1.0, 6.0, 4.0)
	post.position = Vector3(-4.0, 3.0, 0.0)
	post.material_override = dark
	_view.add_child(post)
	_camera = Camera3D.new()
	_view.add_child(_camera)
	_camera.make_current()


func _look_from_the_side() -> void:
	_camera.set_orthogonal(TALL, 0.1, 80.0)
	_camera.look_at_from_position(Vector3(0.0, TALL * 0.5, 30.0), Vector3(0.0, TALL * 0.5, 0.0))


func _look_from_above() -> void:
	_camera.set_orthogonal(SIDE, 0.1, 80.0)
	_camera.look_at_from_position(Vector3(0.0, 30.0, 0.0), Vector3.ZERO, Vector3.FORWARD)


func _picture(name: String) -> Image:
	await _frames(6)
	var image := _read()
	if _folder != "" and name != "":
		image.save_png(_folder.path_join("%s.png" % name))
	return image


func _read() -> Image:
	return _view.get_texture().get_image()


# How high the mist stands, in metres, in the column where it is lowest (x) and in the one where it is highest (y).
func _tops(image: Image) -> Vector2:
	var out := Vector2(INF, 0.0)
	for x in range(PIXELS / 2, PIXELS, 4):
		var y := 0
		while y < PIXELS and image.get_pixel(x, y).get_luminance() < 0.1:
			y += 1
		var high := (1.0 - float(y) / PIXELS) * TALL
		out = Vector2(minf(out.x, high), maxf(out.y, high))
	return out


func _around(place: Vector3) -> Rect2i:
	return Rect2i(Vector2i(_camera.unproject_position(place)) - Vector2i(6, 6), Vector2i(12, 12))


func _mean(image: Image, area: Rect2i) -> float:
	var sum := 0.0
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			sum += image.get_pixel(x, y).get_luminance()
	return sum / area.get_area()


# Drawn by hand: macOS stops drawing a window that another one covers.
func _frames(count: int) -> void:
	for i in count:
		await process_frame
		RenderingServer.force_draw(false, 0.016)


func _check(what: String, ok: bool) -> void:
	if not ok:
		_fails += 1
	print("%s %s" % ["PASS" if ok else "FAIL", what])
