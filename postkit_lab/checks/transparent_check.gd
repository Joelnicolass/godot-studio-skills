extends Node
## Checks that PostKit keeps the transparent things (mist, particles, glass): the effects that move
## or blur the picture are drawn under them, the shade does not darken them, and the lens still
## darkens them. With a window, once per renderer:
##   godot --path postkit_lab res://checks/transparent_check.tscn -- [dir]
##   godot --path postkit_lab --rendering-method forward_plus res://checks/transparent_check.tscn -- [dir]
## (and mobile). Any window size works. A far checkered wall (blurred by the depth of field), a near
## floor and wall (the ambient occlusion darkens where they meet), and over them, nearer than both, a
## half-transparent orange quad on the left (mixed, like mist or glass) and a blue quad on the right
## (added, like particles). It saves the frames in [dir], prints a TRANSPARENT line per case and
## ends with TRANSPARENT CHECK PASS or TRANSPARENT CHECK FAIL.
##
## Each case is a frame with the quads (b) and one without (c), against the frames with every effect
## off with the quads (f0) and without (f1). Over a quad, b must be the quad over c, as the GPU
## blends it (on the screen's values in Compatibility, in linear light in Forward+ and Mobile):
## f0 + k * (c - f1), with k the share of what is under the quad that it keeps (1 - its alpha for the
## mixed one, 1 for the added one). Cases:
## - depth of field, speed blur and two shockwave rings: c must differ from f1 under the quads (the
##   effect moved or blurred what is behind them), and b must be the quad over it;
## - ambient occlusion: where it darkens the floor under the quads, b must be the quad over the
##   darkened floor (the quad itself not darkened);
## - the vignette: b must be f0 darkened as c is darker than f1 (the vignette is over the quads), and
##   with the depth of field too;
## - a full-screen pass of another kit, drawn at the highest render priority in front of the camera
##   (a sky's clouds): the vignette darkens it too (PostKit's main pass is drawn after it), also with
##   PostKit's passes a frame late (LAGGED_M off the camera), and with an orthogonal camera;
## - the same pass with a sorting_offset larger than its distance to the camera plus
##   PostStack.LAST_M (the recipe for drawing after the lens): the vignette leaves it as it is, with
##   a perspective and with an orthogonal camera.

## The quads' colours and the mixed one's alpha.
const MIXED := Color(0.9, 0.45, 0.15, 0.5)
const ADDED := Color(0.1, 0.18, 0.3)
## The pixels of a region left out at its edges (rasterization).
const MARGIN_PX := 3
## Every how many pixels a region is measured, each way.
const STRIDE := 2
## Per case and region: the 99th percentile of the error (in 1 / 255 of the screen's 8 bits), and
## its mean.
const MAX_ERROR_99 := 5.0
const MAX_ERROR_MEAN := 1.5
## Under a quad, the share of its pixels the effect must change by 3 / 255 or more (the case is
## not empty).
const MIN_CHANGED := 0.05
## How much darker than f1 the ambient occlusion must make a pixel to be measured, in 1 / 255.
const AO_DARKER := 6.0
## How many such pixels each quad needs.
const AO_MIN_PIXELS := 40
## Where the vignette's factor is read: the three channels of the frame it darkens sum to this at least.
const MIN_FACTOR_BASE := 0.45
## How far the vignette's darkening of another kit's pass may be from the scene's under it, and how far
## from 1 the share of it kept when it is drawn after the lens.
const MAX_TINT_GAP := 0.1
## How far in front of the camera the other kit's pass is sorted (its box's centre).
const TINT_M := 5.0
## How far off the camera PostKit's passes are moved to stand for a frame's lag (a fast camera).
const LAGGED_M := 50.0
## The orthogonal camera's size.
const ORTHO_SIZE := 6.0

var _camera: Camera3D
var _post: PostStack
var _quads: Array[MeshInstance3D] = []
var _tint: MeshInstance3D
var _linear := true
# A byte of the screen to linear light.
var _lut := PackedFloat32Array()
var _size := Vector2.ZERO
var _ok := true


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := "user://transparent_check" if args.is_empty() else args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	var renderer := RenderingServer.get_current_rendering_method()
	_linear = renderer != "gl_compatibility"
	_lut.resize(256)
	for i in 256:
		_lut[i] = _to_linear(i / 255.0) if _linear else i / 255.0
	# The size the frames have (a web canvas settles a frame or two after it starts).
	for i in 3:
		await get_tree().process_frame
	_size = Vector2(get_viewport().get_texture().get_size())
	_stage()
	_post = PostStack.new()
	_post.camera = _camera
	add_child(_post)
	_post.set_look_value(&"dof_far_start_m", 20.0)
	_post.set_look_value(&"dof_far_end_m", 40.0)
	_post.set_look_value(&"dof_max_radius_px", 6.0)
	_post.set_look_value(&"vignette_strength", 0.8)
	_post.set_look_value(&"vignette_start", 0.2)
	_post.set_look_value(&"vignette_end", 1.0)
	_post.set_look_value(&"fringe_px", 0.0)
	# The speed blur at full strength from the middle out, so it reaches the quads in a tall view too.
	_post.set_look_value(&"speed_blur_inner", 0.0)
	_post.set_look_value(&"speed_blur_outer", 0.2)
	print("TRANSPARENT renderer: %s, %dx%d" % [renderer, _size.x, _size.y])

	var frames := {}
	_only([])
	frames["f0"] = await _frame(true)
	frames["f1"] = await _frame(false)
	_tint.visible = true
	frames["f1_tint"] = await _frame(false)
	_tint.visible = false
	for case: String in ["dof", "speed", "rings", "ao", "lens", "dof_lens"]:
		_set_up(case)
		frames[case + "_b"] = await _frame(true)
		frames[case + "_c"] = await _frame(false)
		if case == "lens":
			await _tint_frames(frames, "")
		_post.clear()
		Engine.time_scale = 1.0
	# The other kit's pass with an orthogonal camera.
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = ORTHO_SIZE
	_only([])
	frames["f1_ortho"] = await _frame(false)
	_tint.visible = true
	frames["f1_tint_ortho"] = await _frame(false)
	_tint.visible = false
	_only([PostStack.Effect.LENS])
	frames["lens_c_ortho"] = await _frame(false)
	await _tint_frames(frames, "_ortho")
	for key: String in frames:
		(frames[key] as Image).save_png(out_dir.path_join("transparent_%s_%s.png" % [renderer, key]))
	for key: String in frames:
		if Vector2((frames[key] as Image).get_size()) != _size:
			print("TRANSPARENT the window changed size: %s, not %s FAIL" % [(frames[key] as Image).get_size(), _size])
			print("TRANSPARENT CHECK FAIL")
			get_tree().quit(1)
			return

	var f0 := _values(frames["f0"])
	var f1 := _values(frames["f1"])
	for case: String in ["dof", "speed", "rings"]:
		var c := _values(frames[case + "_c"])
		_check_over(case, _values(frames[case + "_b"]), f0, f1, c, true)
	var ao_c := _values(frames["ao_c"])
	_check_ao(_values(frames["ao_b"]), f0, f1, ao_c)
	# The vignette: b = f0 times the factor c / f1, and with the depth of field, the quad over the
	# blurred wall times it.
	var lens_c := _values(frames["lens_c"])
	_check_scaled("lens", _values(frames["lens_b"]), f0, f1, lens_c)
	var dof_c := _values(frames["dof_c"])
	_check_dof_lens(_values(frames["dof_lens_b"]), f0, f1, dof_c, lens_c)
	var f1_tint := _values(frames["f1_tint"])
	_check_tint("other pass", f1, f1_tint, lens_c, _values(frames["lens_tint"]), true)
	_check_tint("other pass, PostKit a frame late", f1, f1_tint, lens_c, _values(frames["lens_tint_late"]), true)
	_check_tint("after the lens", f1, f1_tint, lens_c, _values(frames["lens_tint_after"]), false)
	var f1_ortho := _values(frames["f1_ortho"])
	var f1_tint_ortho := _values(frames["f1_tint_ortho"])
	var lens_ortho := _values(frames["lens_c_ortho"])
	_check_tint("other pass, orthogonal", f1_ortho, f1_tint_ortho, lens_ortho, _values(frames["lens_tint_ortho"]), true)
	var after_ortho := _values(frames["lens_tint_after_ortho"])
	_check_tint("after the lens, orthogonal", f1_ortho, f1_tint_ortho, lens_ortho, after_ortho, false)
	print("TRANSPARENT CHECK %s" % ("PASS" if _ok else "FAIL"))
	get_tree().quit(0 if _ok else 1)


# With the lens on: the other kit's pass, then with PostKit's passes LAGGED_M off the camera (a frame
# late), then sorted after the lens (its sorting_offset over its distance plus LAST_M).
func _tint_frames(frames: Dictionary, suffix: String) -> void:
	_tint.visible = true
	frames["lens_tint" + suffix] = await _frame(false)
	if suffix.is_empty():
		for instance: RID in [_post._instance, _post._shade_instance, _post._blur_instance]:
			var late := Transform3D(Basis.IDENTITY, _camera.global_position + Vector3(0.0, 0.0, LAGGED_M))
			RenderingServer.instance_set_transform(instance, late)
		frames["lens_tint_late"] = await _frame(false)
		# Back on the camera at the next frame.
		_post._at = Vector3.INF
	_tint.sorting_offset = TINT_M + PostStack.LAST_M + 1.0
	frames["lens_tint_after" + suffix] = await _frame(false)
	_tint.sorting_offset = 0.0
	_tint.visible = false


# Every effect off but the case's (and its numbers).
func _set_up(case: String) -> void:
	match case:
		"dof":
			_only([PostStack.Effect.DOF])
		"speed":
			_only([PostStack.Effect.SPEED_BLUR])
			_post.speed_amount = 1.0
		"rings":
			_only([PostStack.Effect.SHOCKWAVES])
			var kick := PostKick.new()
			kick.ring_radius = 0.7
			kick.ring_bend = 0.04
			kick.ring_s = 1.0
			kick.lens_pulse = 0.0
			kick.fringe_px = 0.0
			# One ring over each quad, a quarter of their life on, held there (the frames take no time).
			_post.fire_on_screen(Vector2(0.22, 0.5) * _size, 1.0, kick)
			_post.fire_on_screen(Vector2(0.78, 0.5) * _size, 1.0, kick)
			_post.waves.step(0.25)
			Engine.time_scale = 0.0
		"ao":
			_only([PostStack.Effect.AO])
		"lens":
			_only([PostStack.Effect.LENS])
		"dof_lens":
			_only([PostStack.Effect.DOF, PostStack.Effect.LENS])


func _only(effects: Array) -> void:
	for effect: int in PostStack.Effect.values():
		_post.set_effect(effect, effects.has(effect))
	_post.speed_amount = 0.0


# Over each quad: b = f0 + k * (c - f1), and c differs from f1 (when changed is true).
func _check_over(
	case: String,
	b: PackedFloat32Array,
	f0: PackedFloat32Array,
	f1: PackedFloat32Array,
	c: PackedFloat32Array,
	changed: bool
) -> void:
	var parts: Array[String] = []
	for side in 2:
		var keep := 1.0 - MIXED.a if side == 0 else 1.0
		var errors: Array[float] = []
		var moved := 0
		var count := 0
		for i: int in _region(side):
			var e := 0.0
			var d := 0.0
			for ch in 3:
				var at := i * 3 + ch
				e = maxf(e, absf(_encode(f0[at] + keep * (c[at] - f1[at])) - _encode(b[at])))
				d = maxf(d, absf(_encode(c[at]) - _encode(f1[at])))
			errors.append(e)
			count += 1
			if d >= 3.0:
				moved += 1
		var stats := _stats(errors)
		var share := float(moved) / maxf(count, 1.0)
		var ok := stats.x <= MAX_ERROR_99 and stats.y <= MAX_ERROR_MEAN and (not changed or share >= MIN_CHANGED)
		_ok = _ok and ok
		parts.append(
			(
				"%s error 99%% %.1f mean %.2f, changed %.0f%%%s"
				% ["mixed" if side == 0 else "added", stats.x, stats.y, share * 100.0, "" if ok else " FAIL"]
			)
		)
	print("TRANSPARENT %s: %s" % [case, ", ".join(parts)])


# Where the ambient occlusion darkens the floor under a quad: b = f0 + k * (c - f1).
func _check_ao(b: PackedFloat32Array, f0: PackedFloat32Array, f1: PackedFloat32Array, c: PackedFloat32Array) -> void:
	var parts: Array[String] = []
	for side in 2:
		var keep := 1.0 - MIXED.a if side == 0 else 1.0
		var errors: Array[float] = []
		for i: int in _region(side):
			var darker := 0.0
			for ch in 3:
				darker = maxf(darker, _encode(f1[i * 3 + ch]) - _encode(c[i * 3 + ch]))
			if darker < AO_DARKER:
				continue
			var e := 0.0
			for ch in 3:
				var at := i * 3 + ch
				e = maxf(e, absf(_encode(f0[at] + keep * (c[at] - f1[at])) - _encode(b[at])))
			errors.append(e)
		var stats := _stats(errors)
		var ok := errors.size() >= AO_MIN_PIXELS and stats.x <= MAX_ERROR_99 and stats.y <= MAX_ERROR_MEAN
		_ok = _ok and ok
		parts.append(
			(
				"%s %d px darkened, error 99%% %.1f mean %.2f%s"
				% ["mixed" if side == 0 else "added", errors.size(), stats.x, stats.y, "" if ok else " FAIL"]
			)
		)
	print("TRANSPARENT ao: %s" % ", ".join(parts))


# Over each quad: b = f0 * (c / f1), the vignette's factor read where f1 is bright enough.
func _check_scaled(
	case: String, b: PackedFloat32Array, f0: PackedFloat32Array, f1: PackedFloat32Array, c: PackedFloat32Array
) -> void:
	_check_factor(case, b, f0, f1, f1, f1, c)


# The depth of field and the vignette: b = (f0 + k * (dof_c - f1)) * (lens_c / f1).
func _check_dof_lens(
	b: PackedFloat32Array,
	f0: PackedFloat32Array,
	f1: PackedFloat32Array,
	dof_c: PackedFloat32Array,
	lens_c: PackedFloat32Array
) -> void:
	_check_factor("dof_lens", b, f0, f1, dof_c, f1, lens_c)


# Over each quad: b = (f0 + k * (c - f1)) * factor, the factor read as scaled / base (summed over
# the channels, where base is bright enough that 8 bits read it closely).
func _check_factor(
	case: String,
	b: PackedFloat32Array,
	f0: PackedFloat32Array,
	f1: PackedFloat32Array,
	c: PackedFloat32Array,
	base: PackedFloat32Array,
	scaled: PackedFloat32Array
) -> void:
	var parts: Array[String] = []
	for side in 2:
		var keep := 1.0 - MIXED.a if side == 0 else 1.0
		var errors: Array[float] = []
		for i: int in _region(side):
			var at := i * 3
			var sum := base[at] + base[at + 1] + base[at + 2]
			if sum < MIN_FACTOR_BASE:
				continue
			var factor := (scaled[at] + scaled[at + 1] + scaled[at + 2]) / sum
			var e := 0.0
			for ch in 3:
				var under := f0[at + ch] + keep * (c[at + ch] - f1[at + ch])
				e = maxf(e, absf(_encode(under * factor) - _encode(b[at + ch])))
			errors.append(e)
		var stats := _stats(errors)
		var ok := errors.size() >= AO_MIN_PIXELS and stats.x <= MAX_ERROR_99 and stats.y <= MAX_ERROR_MEAN
		_ok = _ok and ok
		parts.append(
			(
				"%s %d px, error 99%% %.1f mean %.2f%s"
				% ["mixed" if side == 0 else "added", errors.size(), stats.x, stats.y, "" if ok else " FAIL"]
			)
		)
	print("TRANSPARENT %s: %s" % [case, ", ".join(parts)])


# In the corners, the vignette darkens the other kit's pass (what it adds) as it darkens the scene
# (under is true), or leaves it as it is (drawn after the lens).
func _check_tint(
	case: String,
	f1: PackedFloat32Array,
	f1_tint: PackedFloat32Array,
	lens_c: PackedFloat32Array,
	lens_tint: PackedFloat32Array,
	under: bool
) -> void:
	var w := int(_size.x)
	var h := int(_size.y)
	var patch := maxi(int(h * 0.06), 4)
	var gaps: Array[float] = []
	var factors: Array[float] = []
	for corner: Vector2i in [
		Vector2i(0, 0), Vector2i(w - patch, 0), Vector2i(0, h - patch), Vector2i(w - patch, h - patch)
	]:
		var added_off := 0.0
		var added_lens := 0.0
		var scene_off := 0.0
		var scene_lens := 0.0
		for y in range(corner.y, corner.y + patch):
			for x in range(corner.x, corner.x + patch):
				var at := (y * w + x) * 3 + 1
				added_off += f1_tint[at] - f1[at]
				added_lens += lens_tint[at] - lens_c[at]
				scene_off += f1[at]
				scene_lens += lens_c[at]
		var tint_factor := added_lens / maxf(added_off, 0.0001)
		var scene_factor := scene_lens / maxf(scene_off, 0.0001)
		factors.append(tint_factor)
		gaps.append(absf(tint_factor - (scene_factor if under else 1.0)))
	var gap: float = gaps.max()
	var ok := gap <= MAX_TINT_GAP and (not under or (factors.max() as float) < 0.9)
	_ok = _ok and ok
	print(
		(
			"TRANSPARENT %s: keeps %.2f to %.2f of it in the corners, %.2f from %s%s"
			% [case, factors.min(), factors.max(), gap, "the scene's" if under else "1", "" if ok else " FAIL"]
		)
	)


# The pixel indices inside a quad (side 0 the mixed one, 1 the added one), off its edges.
func _region(side: int) -> PackedInt32Array:
	var rect := _quad_rect(side)
	var out := PackedInt32Array()
	var w := int(_size.x)
	for y in range(int(rect.position.y) + MARGIN_PX, int(rect.end.y) - MARGIN_PX, STRIDE):
		for x in range(int(rect.position.x) + MARGIN_PX, int(rect.end.x) - MARGIN_PX, STRIDE):
			out.append(y * w + x)
	return out


# A quad's rectangle on the screen, in pixels.
func _quad_rect(side: int) -> Rect2:
	var x0 := 0.05 if side == 0 else 0.6
	return Rect2(Vector2(x0, 0.05) * _size, Vector2(0.35, 0.9) * _size)


# The 99th percentile and the mean.
static func _stats(values: Array[float]) -> Vector2:
	if values.is_empty():
		return Vector2(INF, INF)
	values.sort()
	var total := 0.0
	for v in values:
		total += v
	return Vector2(values[mini(int(values.size() * 0.99), values.size() - 1)], total / values.size())


# A frame's pixels as the GPU blends them: the screen's values in Compatibility, linear light in
# Forward+ and Mobile (the linear tonemapper, nothing over 1).
func _values(image: Image) -> PackedFloat32Array:
	var data := image.get_data()
	var out := PackedFloat32Array()
	out.resize(data.size())
	for i in data.size():
		out[i] = _lut[data[i]]
	return out


# A blended value back to the screen's 8 bits.
func _encode(v: float) -> float:
	var s := clampf(v, 0.0, 1.0)
	if _linear:
		s = s * 12.92 if s < 0.0031308 else 1.055 * pow(s, 1.0 / 2.4) - 0.055
	return s * 255.0


static func _to_linear(s: float) -> float:
	return s / 12.92 if s < 0.04045 else pow((s + 0.055) / 1.055, 2.4)


# A dark sky, a far checkered wall, a near floor and wall, the two quads nearer than all, and the
# other kit's pass (hidden).
func _stage() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.08, 0.08, 0.1)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	_camera = Camera3D.new()
	_camera.fov = 60.0
	_camera.near = 0.05
	_camera.far = 500.0
	add_child(_camera)
	_camera.make_current()

	var checker := ShaderMaterial.new()
	checker.shader = Shader.new()
	checker.shader.code = """
shader_type spatial;
render_mode unshaded;
uniform float cell_px = 12.0;
void fragment() {
	vec2 cell = floor(FRAGCOORD.xy / cell_px);
	ALBEDO = mod(cell.x + cell.y, 2.0) < 1.0 ? vec3(0.06, 0.07, 0.08) : vec3(0.55, 0.5, 0.45);
}
"""
	checker.set_shader_parameter(&"cell_px", maxf(roundf(_size.y / 54.0), 3.0))
	_box(Vector3(0.0, 0.0, -100.0), Vector3(600.0, 400.0, 1.0), checker)
	var gray := StandardMaterial3D.new()
	gray.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gray.albedo_color = Color(0.45, 0.45, 0.45)
	# The floor's top at y -1.5 up to 9.5 m ahead, where a wall 2 m high stands on it.
	_box(Vector3(0.0, -1.6, -5.5), Vector3(40.0, 0.2, 8.0), gray)
	_box(Vector3(0.0, -0.5, -10.0), Vector3(40.0, 2.0, 1.0), gray)

	var mixed := StandardMaterial3D.new()
	mixed.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mixed.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mixed.albedo_color = MIXED
	mixed.cull_mode = BaseMaterial3D.CULL_DISABLED
	var added := StandardMaterial3D.new()
	added.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	added.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	added.albedo_color = ADDED
	added.cull_mode = BaseMaterial3D.CULL_DISABLED
	for side in 2:
		var rect := _quad_rect(side)
		var a := _camera.project_position(rect.position, 1.0)
		var b := _camera.project_position(rect.end, 1.0)
		var quad := QuadMesh.new()
		quad.size = Vector2(absf(b.x - a.x), absf(b.y - a.y))
		var instance := MeshInstance3D.new()
		instance.mesh = quad
		instance.material_override = mixed if side == 0 else added
		instance.position = (a + b) * 0.5
		add_child(instance)
		_quads.append(instance)

	var tint := ShaderMaterial.new()
	tint.shader = Shader.new()
	tint.shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled,
		shadows_disabled;
void vertex() {
	POSITION = vec4(VERTEX.xy, 0.5, 1.0);
}
void fragment() {
	ALBEDO = vec3(0.12);
}
"""
	tint.render_priority = Material.RENDER_PRIORITY_MAX
	var screen := QuadMesh.new()
	screen.size = Vector2(2.0, 2.0)
	_tint = MeshInstance3D.new()
	_tint.mesh = screen
	_tint.material_override = tint
	# Sorted by a box in front of the camera; drawn over the whole screen wherever it is.
	_tint.position = Vector3(0.0, 0.0, -TINT_M)
	_tint.custom_aabb = AABB(Vector3.ONE * -0.5, Vector3.ONE)
	_tint.visible = false
	add_child(_tint)


func _box(at: Vector3, size: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	add_child(instance)


func _frame(with_quads: bool) -> Image:
	for quad in _quads:
		quad.visible = with_quads
	for i in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	return image
