extends SceneTree

## Looks at what MistBanks3D draws, from above, with a window. Forward+ is where it draws; in the other renderers it
## has to leave the picture alone. Usage (from the repo root), about 10 s:
##   godot --path mistkit_lab --rendering-method forward_plus --script res://probe/banks_check.gd
## It prints one PASS or FAIL line per check, then MIST BANKS CHECK PASS (exit 0) or FAIL (exit 1).
##   mask      half of the ground masked off: no tall mist over it, at any height, and there is over the other half.
##   furrow    where something opens the carpet, mist lower than the waist opens too.
##   hidden    with the banks hidden, or freed, nothing is left.
##   direct    `direct_light` 0 darkens the carpet.

const SIDE := 20.0

var _fails := 0
var _view: SubViewport


func _initialize() -> void:
	await process_frame
	var method := RenderingServer.get_current_rendering_method()
	_view = SubViewport.new()
	_view.size = Vector2i(320, 320)
	_view.own_world_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	_build()
	var field := MistField3D.new()
	field.size = Vector2(SIDE, SIDE)
	field.ground_from = MistField3D.GroundFrom.FLAT
	field.edge_fade = 0.5
	field.breakup = 0.0
	field.density = 0.0
	field.mask = MistMap.new(Rect2(-SIDE / 2.0, -SIDE / 2.0, SIDE, SIDE), 0.25, 1.0)
	var half := field.mask.image.get_width() / 2
	field.mask.image.fill_rect(Rect2i(0, 0, half, field.mask.image.get_height()), Color.BLACK)
	_view.add_child(field)
	var none := await _light()
	var banks := MistBanks3D.new()
	banks.coverage = 1.0
	banks.torn = 0.0
	banks.density = 1.0
	banks.clear_near = 0.0
	field.add_child(banks)
	var seen := await _light()
	if method != "forward_plus":
		_check("%s: the picture stays as it was" % method, absf(seen.y - none.y) < 0.01)
		_check("and there is no fog volume", banks.get_child_count(true) == 0)
		_finish(method)
		return
	_check("mask: tall mist where it is white: %.3f, %.3f without" % [seen.y, none.y], seen.y > none.y + 0.1)
	_check("mask: none where it is black: %.3f, %.3f without" % [seen.x, none.x], seen.x < none.x + 0.02)

	banks.height = 0.5
	var low := await _light()
	var opening := MistPush.new()
	opening.radius = 6.0
	opening.clear = 40.0
	# By the clock, not by frames: a fast machine draws many in no time. And enough of them for the fog to settle.
	var spent := 0.0
	var drawn := 0
	while spent < 1.0 or drawn < 45:
		field.stir(Vector3(4.5, 0.0, 0.0), Vector3.ZERO, opening)
		await _frames(1)
		spent += root.get_process_delta_time()
		drawn += 1
	var opened := _read()
	_check("furrow: %.3f, %.3f before" % [opened.y, low.y], opened.y < none.y + (low.y - none.y) * 0.6)

	banks.height = 2.6
	banks.visible = false
	_check("hidden: nothing", absf((await _light()).y - none.y) < 0.01)
	banks.visible = true
	_check("and back", (await _light()).y > none.y + 0.1)
	banks.free()
	_check("freed: nothing", absf((await _light()).y - none.y) < 0.01)

	field.density = 4.0
	var lit := await _light()
	field.direct_light = 0.0
	var unlit := await _light()
	_check("direct_light: %.3f at 1, %.3f at 0" % [lit.y, unlit.y], unlit.y < lit.y - 0.05 and unlit.y > none.y)
	_finish(method)


# A dark ground, white ambient light and a sun, seen from above.
func _build() -> void:
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color.BLACK
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.5, 0.5, 0.5)
	world.environment.volumetric_fog_enabled = true
	world.environment.volumetric_fog_density = 0.0
	world.environment.volumetric_fog_ambient_inject = 1.0
	_view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees.x = -90.0
	sun.light_energy = 0.4
	_view.add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60.0, 60.0)
	ground.mesh = plane
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.albedo_color = Color(0.02, 0.02, 0.02)
	ground.material_override = dark
	_view.add_child(ground)
	var camera := Camera3D.new()
	camera.fov = 60.0
	_view.add_child(camera)
	camera.look_at_from_position(Vector3(0.0, 16.0, 0.0), Vector3.ZERO, Vector3.FORWARD)
	camera.make_current()


# How light the masked half (x) and the other one (y) are, once the fog has settled.
func _light() -> Vector2:
	await _frames(45)
	return _read()


func _read() -> Vector2:
	var image := _view.get_texture().get_image()
	return Vector2(_mean(image, Rect2i(55, 130, 60, 60)), _mean(image, Rect2i(205, 130, 60, 60)))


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


func _finish(method: String) -> void:
	print("MIST BANKS CHECK %s (%s)" % ["PASS" if _fails == 0 else "FAIL", method])
	quit(0 if _fails == 0 else 1)
