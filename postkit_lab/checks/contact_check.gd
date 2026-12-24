extends Node
## Checks PostKit's shade pass (contact shadows and ambient occlusion), with a window, one renderer a run:
##   godot --path postkit_lab --rendering-method forward_plus res://checks/contact_check.tscn -- <dir>
## A low sun over a grey floor with a post, a box, a ball and thin rods standing on it, and a row of
## rods that cast no shadow (as grass often does not). Frames: the sun's shadow off and on (where the
## second is much darker is the shadow map's shadow); contact shadows off and on; on again with the
## floor marked in the stencil buffer and the pass told to skip that value, then another one; a depth
## of field that blurs the whole view, without and with contact shadows; ambient occlusion alone with
## ao_light_affect 0 and 1; and at night (the sun hidden) contact shadows off and on.
## In every renderer the contact shadows darken the floor at the shadowless rods, on the side away
## from the sun, and nothing on an open sunlit patch of floor; they skip the marked floor (and not
## when told to skip another value), do not show where the blur pass blurs (it draws over the shade
## pass), and change nothing at night; ambient occlusion darkens sunlit pixels less with
## ao_light_affect 0 than with 1, by at least half of the sun's share of their light (measured on the
## open patch, day against night).
## In Forward+ and Mobile, which read the sun's shadow (the lit shade pass): inside the shadow map's
## shadow the contact shadows change nothing (99.9 % of those pixels within 1 / 255) and
## ao_light_affect changes nothing. Compatibility guesses the sun from how bright a pixel is.
## Ends with CONTACT CHECK PASS or CONTACT CHECK FAIL, and saves the frames in <dir>
## (contact_<renderer>_*.png, the differences four times as dark). Runs in a browser too (as the main
## scene of a web export): the camera keeps its width, and the pixel counts scale with it.

## A pixel this much darker (0..1, sRGB) counts as darkened.
const DARKENED := 2.0 / 255.0
## Inside the shadow map's shadow, at most this much change.
const SAME := 1.0 / 255.0
## A pixel lit at most this share of its sunlit self is deep in the shadow map's shadow.
const DEEP := 0.6

## The pixel counts below are for a view 1152 pixels wide; the camera keeps its width, so a wider or narrower
## one (a browser's canvas, of any shape) scales them by the square of its width.
const WIDTH := 1152.0
## At least this many pixels darkened around the rods that cast no shadow.
const BARE_MIN := 150.0
## At least this many pixels deep in the shadow map's shadow (Forward+ and Mobile).
const DEEP_MIN := 5000.0

## Where the rods that cast no shadow stand (x, z), and how many.
const BARE_FROM := Vector2(-4.2, 2.0)
const BARE_COUNT := 6
## An open patch of floor in the sun, nothing within a meter of it toward the sun (x, z, half a side).
const OPEN_AT := Vector2(-1.8, 3.3)
const OPEN_HALF_M := 0.3
## The stencil value the floor writes, and the pass skips.
const MARK := 128
## A pixel lit at least this share of its sunlit self is in the sun.
const SUNLIT := 0.95
## With ao_light_affect 0, sunlit pixels keep at least this share of the sun's part of their light
## out of the occlusion (the sun's part measured on the open patch, day against night).
const AO_SPARED := 0.5
## With ao_light_affect 1, the sunlit pixels' darkening adds up to at least this (0..1 a pixel).
const AO_SUNLIT_MIN := 20.0

var _sun: DirectionalLight3D
var _post: PostStack
var _camera: Camera3D
var _floor: StandardMaterial3D


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := args[0] if args.size() > 0 else "user://contact_check"
	DirAccess.make_dir_recursive_absolute(out_dir)
	var renderer := RenderingServer.get_current_rendering_method()
	_build()
	_post.set_effect(PostStack.Effect.CONTACT_SHADOWS, false)
	_sun.shadow_enabled = false
	var unshadowed := await _frame()
	_sun.shadow_enabled = true
	var off := await _frame()
	_post.set_effect(PostStack.Effect.CONTACT_SHADOWS, true)
	var on := await _frame()
	var lit := _post.shade_material().shader == PostStack.SHADE_LIT_SHADER
	_post.shade_skip_stencil = MARK
	var skipped := await _frame()
	_post.shade_skip_stencil = MARK + 1
	var other_value := await _frame()
	_post.shade_skip_stencil = 0
	# The depth of field blurring the whole view: the blur pass replaces every pixel there with the
	# screen copy, taken before the shade pass, so contact shadows drawn under it do not show.
	_post.set_effect(PostStack.Effect.CONTACT_SHADOWS, false)
	_post.set_effect(PostStack.Effect.DOF, true)
	_post.set_look_value(&"dof_far_start_m", 0.0)
	_post.set_look_value(&"dof_far_end_m", 0.01)
	var blurred := await _frame()
	_post.set_effect(PostStack.Effect.CONTACT_SHADOWS, true)
	var blurred_on := await _frame()
	_post.set_effect(PostStack.Effect.DOF, false)
	_post.set_effect(PostStack.Effect.CONTACT_SHADOWS, false)
	_post.set_effect(PostStack.Effect.AO, true)
	var ao_0 := await _frame()
	_post.set_look_value(&"ao_light_affect", 1.0)
	var ao_1 := await _frame()
	_post.set_look_value(&"ao_light_affect", 0.0)
	_post.set_effect(PostStack.Effect.AO, false)
	_post.set_effect(PostStack.Effect.CONTACT_SHADOWS, true)
	_sun.visible = false
	var night_on := await _frame()
	_post.set_effect(PostStack.Effect.CONTACT_SHADOWS, false)
	var night_off := await _frame()
	var scale := pow(float(off.get_width()) / WIDTH, 2.0)
	print("CONTACT renderer: %s, %s shade pass, %d x %d" % [
		renderer, "lit" if lit else "unlit", off.get_width(), off.get_height()
	])
	var saved := [
		["off", off], ["on", on], ["unshadowed", unshadowed], ["diff", _difference(off, on)],
		["skipped", _difference(off, skipped)], ["ao_0", _difference(off, ao_0)], ["ao_1", _difference(off, ao_1)],
	]
	for pair in saved:
		(pair[1] as Image).save_png(out_dir.path_join("contact_%s_%s.png" % [renderer, pair[0]]))

	var bare := _rect_around(Vector3(BARE_FROM.x, 0.0, BARE_FROM.y), Vector3(float(BARE_COUNT - 1) * 0.3, 0.0, 0.0), 0.5)
	var open := _rect_around(Vector3(OPEN_AT.x, 0.0, OPEN_AT.y), Vector3.ZERO, OPEN_HALF_M)
	var darkened := 0
	var at_bare := 0
	var at_bare_skipped := 0
	var at_bare_other := 0
	var at_bare_blurred := 0
	var bare_center := Vector2.ZERO
	var at_open := 0
	var open_pixels := 0
	var open_sunlit := 0
	var open_day := 0.0
	var open_night := 0.0
	var deep := 0
	var deep_changed := 0
	var deep_most := 0.0
	var deep_ao_most := 0.0
	var deep_ao_changed := 0
	var ao_sunlit_0 := 0.0
	var ao_sunlit_1 := 0.0
	var night_most := 0.0
	for y in off.get_height():
		for x in off.get_width():
			var at := Vector2(x, y)
			var before := off.get_pixel(x, y).get_luminance()
			var change := before - on.get_pixel(x, y).get_luminance()
			if change > DARKENED:
				darkened += 1
				if bare.has_point(at):
					at_bare += 1
					bare_center += at
				if open.has_point(at):
					at_open += 1
			if bare.has_point(at) and before - skipped.get_pixel(x, y).get_luminance() > DARKENED:
				at_bare_skipped += 1
			if bare.has_point(at) and before - other_value.get_pixel(x, y).get_luminance() > DARKENED:
				at_bare_other += 1
			var blur_change := blurred.get_pixel(x, y).get_luminance() - blurred_on.get_pixel(x, y).get_luminance()
			if bare.has_point(at) and blur_change > DARKENED:
				at_bare_blurred += 1
			var full := unshadowed.get_pixel(x, y).get_luminance()
			if open.has_point(at):
				open_pixels += 1
				if before >= full * SUNLIT:
					open_sunlit += 1
				open_day += _linear(off.get_pixel(x, y))
				open_night += _linear(night_off.get_pixel(x, y))
			var ao_0_change := before - ao_0.get_pixel(x, y).get_luminance()
			var ao_1_change := before - ao_1.get_pixel(x, y).get_luminance()
			if full > 0.05 and before >= full * SUNLIT:
				ao_sunlit_0 += maxf(ao_0_change, 0.0)
				ao_sunlit_1 += maxf(ao_1_change, 0.0)
			if full > 0.05 and before < full * DEEP:
				deep += 1
				deep_most = maxf(deep_most, absf(change))
				if absf(change) > SAME:
					deep_changed += 1
				var ao_gap := absf(ao_0_change - ao_1_change)
				deep_ao_most = maxf(deep_ao_most, ao_gap)
				if ao_gap > SAME:
					deep_ao_changed += 1
			var night := night_off.get_pixel(x, y).get_luminance() - night_on.get_pixel(x, y).get_luminance()
			night_most = maxf(night_most, absf(night))
	var deep_share := float(deep_changed) / maxf(deep, 1.0)
	var deep_ao_share := float(deep_ao_changed) / maxf(deep, 1.0)
	# Where the shadows fall from the row's middle: away from the sun, as the screen shows it.
	var row_middle := Vector3(BARE_FROM.x + float(BARE_COUNT - 1) * 0.15, 0.0, BARE_FROM.y)
	var away := -_sun.global_basis.z
	away = Vector3(away.x, 0.0, away.z).normalized() * 0.3
	var away_px := _camera.unproject_position(row_middle + away) - _camera.unproject_position(row_middle)
	var shadow_px := bare_center / maxf(at_bare, 1.0) - _camera.unproject_position(row_middle)
	var away_side := shadow_px.dot(away_px.normalized())
	var sun_share := 1.0 - open_night / maxf(open_day, 0.0001)
	print("CONTACT darkened %d pixels, %d at the rods that cast no shadow, %.1f pixels away from the sun" % [
		darkened, at_bare, away_side
	])
	print("CONTACT open patch: %d of %d pixels sunlit, %d darkened" % [open_sunlit, open_pixels, at_open])
	print("CONTACT with the floor's stencil value skipped: %d at the rods; another value skipped: %d" % [
		at_bare_skipped, at_bare_other
	])
	print("CONTACT under a depth of field that blurs everything: %d at the rods" % at_bare_blurred)
	print("CONTACT in the shadow map's shadow: %d pixels, %d changed (%.3f %%), at most %.1f / 255" % [
		deep, deep_changed, deep_share * 100.0, deep_most * 255.0
	])
	print("CONTACT the sun's share of the open patch's light: %.2f" % sun_share)
	print("CONTACT ambient occlusion on sunlit pixels: %.1f with ao_light_affect 0, %.1f with 1 (%.2f)" % [
		ao_sunlit_0, ao_sunlit_1, ao_sunlit_0 / maxf(ao_sunlit_1, 0.0001)
	])
	print("CONTACT ambient occlusion in the shadow map's shadow: %.3f %% differ, at most %.1f / 255" % [
		deep_ao_share * 100.0, deep_ao_most * 255.0
	])
	print("CONTACT at night: at most %.1f / 255" % [night_most * 255.0])
	var ok := true
	ok = _expect(at_bare > BARE_MIN * scale, "they darken the floor at the rods that cast no shadow") and ok
	ok = _expect(away_side > 0.0, "on the side away from the sun") and ok
	ok = _expect(open_sunlit >= open_pixels * 0.99 and open_pixels > 0, "the open patch is in the sun") and ok
	ok = _expect(at_open == 0, "and they darken none of it") and ok
	ok = _expect(at_bare_skipped * 10 < at_bare, "they skip the floor's stencil value") and ok
	ok = _expect(at_bare_other * 10 > at_bare * 9, "and not another value") and ok
	ok = _expect(at_bare_blurred * 10 < at_bare, "the shade pass draws under the blur pass") and ok
	ok = _expect(night_most <= SAME, "and change nothing at night") and ok
	ok = _expect(ao_sunlit_1 > AO_SUNLIT_MIN * scale, "ambient occlusion, ao_light_affect 1, darkens sunlit pixels") and ok
	ok = _expect(sun_share > 0.2, "the sun gives the open patch a good part of its light") and ok
	ok = _expect(ao_sunlit_0 < ao_sunlit_1 * (1.0 - sun_share * AO_SPARED), "much less with 0") and ok
	if lit:
		ok = _expect(deep > DEEP_MIN * scale, "the view has the shadow map's shadow") and ok
		ok = _expect(deep_share <= 0.001, "contact shadows change nothing in it") and ok
		ok = _expect(deep_ao_share <= 0.001, "nor does ao_light_affect") and ok
	elif renderer != "gl_compatibility":
		ok = _expect(false, "the shade pass is lit in %s" % renderer) and ok
	print("CONTACT CHECK %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _expect(ok: bool, what: String) -> bool:
	if not ok:
		print("CONTACT expected: %s" % what)
	return ok


func _build() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.65, 0.8)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.62, 0.75)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	world.environment = env
	add_child(world)

	_sun = DirectionalLight3D.new()
	_sun.light_color = Color(1.0, 0.95, 0.85)
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 30.0
	add_child(_sun)
	# Low (25 degrees), from the back left: the shadows fall toward the camera's right.
	_sun.global_basis = Basis.from_euler(Vector3(deg_to_rad(-25.0), deg_to_rad(-140.0), 0.0))

	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(40.0, 40.0)
	# The floor marks itself in the stencil buffer (as a game marks its grass): a pass told to skip
	# that value leaves it alone.
	_floor = _place(floor_mesh, Vector3.ZERO).material_override as StandardMaterial3D
	_floor.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
	_floor.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE
	_floor.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_ALWAYS
	_floor.stencil_reference = MARK
	var post := CylinderMesh.new()
	post.top_radius = 0.15
	post.bottom_radius = 0.15
	post.height = 2.0
	_place(post, Vector3(0.0, 1.0, -1.0))
	var box := BoxMesh.new()
	_place(box, Vector3(2.2, 0.5, -1.5))
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	_place(ball, Vector3(-2.2, 0.5, -1.0))
	var rod := CylinderMesh.new()
	rod.top_radius = 0.02
	rod.bottom_radius = 0.03
	rod.height = 0.5
	for i in 12:
		_place(rod, Vector3(-1.5 + float(i % 6) * 0.6, 0.25, 1.0 + float(i / 6) * 0.5))
	for i in BARE_COUNT:
		var bare := _place(rod, Vector3(BARE_FROM.x + float(i) * 0.3, 0.25, BARE_FROM.y))
		bare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_camera = Camera3D.new()
	# 60 degrees high at 16:9, kept across: the same view in a canvas of another shape.
	_camera.keep_aspect = Camera3D.KEEP_WIDTH
	_camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(30.0)) * 16.0 / 9.0))
	add_child(_camera)
	_camera.look_at_from_position(Vector3(0.0, 2.6, 5.5), Vector3(0.0, 0.3, -0.5))
	_camera.make_current()

	_post = PostStack.new()
	_post.camera = _camera
	_post.sun = _sun
	add_child(_post)
	for effect in PostStack.Effect.values():
		_post.set_effect(effect, effect == PostStack.Effect.CONTACT_SHADOWS)


func _place(mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.5, 0.5, 0.5)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	add_child(instance)
	return instance


# The floor on the screen around a row from a point to the point plus span, half_m meters around it.
func _rect_around(from: Vector3, span: Vector3, half_m: float) -> Rect2:
	var rect := Rect2(_camera.unproject_position(from), Vector2.ZERO)
	for corner in [Vector3(-1.0, 0.0, -1.0), Vector3(-1.0, 0.0, 1.0), Vector3(1.0, 0.0, -1.0), Vector3(1.0, 0.0, 1.0)]:
		for end in [Vector3.ZERO, span]:
			rect = rect.expand(_camera.unproject_position(from + (end as Vector3) + (corner as Vector3) * half_m))
	return rect


# A pixel's luminance in linear light (the screen is sRGB).
func _linear(color: Color) -> float:
	return color.srgb_to_linear().get_luminance()


func _frame() -> Image:
	for i in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	return image


# White where nothing changed, darker by four times the change.
func _difference(before: Image, after: Image) -> Image:
	var out := Image.create_empty(before.get_width(), before.get_height(), false, Image.FORMAT_RGB8)
	for y in before.get_height():
		for x in before.get_width():
			var change := before.get_pixel(x, y).get_luminance() - after.get_pixel(x, y).get_luminance()
			var v := clampf(1.0 - absf(change) * 4.0, 0.0, 1.0)
			out.set_pixel(x, y, Color(v, v, v) if change >= 0.0 else Color(1.0, v, v))
	return out
