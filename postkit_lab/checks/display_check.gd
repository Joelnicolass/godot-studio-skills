extends Node
## Checks that PostKit's passes write back exactly what they read, whatever the Environment does to
## the picture (Compatibility tonemaps what a shader writes; post_display.gdshaderinc undoes it).
## With a window:
##   godot --path postkit_lab res://checks/display_check.tscn [--rendering-method forward_plus]
## On the web: as the main scene of a Web export (the lab's README).
## For each tonemapper, with glow off and on, and a few exposures, whites, a 3D scale, HDR 2D and
## MSAA, it takes a frame with every effect off and one where the speed blur (the blur pass)
## replaces every pixel with itself (length 0), and compares them. Then colour fringes over a
## transparent quad that fills the view: a kick's must split the edges, and the lens's steady ones
## must leave the quad showing about as much as without them, in the middle and toward the edges
## (where they split the channels by pixels: they add their difference over what is there, in the
## main pass). Ends with DISPLAY CHECK PASS or DISPLAY CHECK FAIL: n and quits (not on the web,
## where it emits finished).
## DISPLAY_PNG=<dir> saves the frames.

signal finished(fails: int)

const SCENE := "res://addons/post_kit/examples/minimal/minimal.tscn"
## Largest difference allowed on a channel, and on average, out of 255.
const MAX_DIFF := 3.0
const MEAN_DIFF := 0.25
const CASES: Array[Dictionary] = [
	{"tonemap": Environment.TONE_MAPPER_LINEAR},
	{"tonemap": Environment.TONE_MAPPER_REINHARDT},
	{"tonemap": Environment.TONE_MAPPER_FILMIC},
	{"tonemap": Environment.TONE_MAPPER_ACES},
	{"tonemap": Environment.TONE_MAPPER_AGX},
	{"tonemap": Environment.TONE_MAPPER_FILMIC, "exposure": 1.6},
	{"tonemap": Environment.TONE_MAPPER_REINHARDT, "white": 6.0},
	{"tonemap": Environment.TONE_MAPPER_ACES, "white": 4.0, "exposure": 0.7},
	{"tonemap": Environment.TONE_MAPPER_AGX, "agx_white": 8.0, "agx_contrast": 1.6},
	{"tonemap": Environment.TONE_MAPPER_LINEAR, "glow": true},
	{"tonemap": Environment.TONE_MAPPER_FILMIC, "glow": true},
	{"tonemap": Environment.TONE_MAPPER_AGX, "glow": true, "exposure": 1.4},
	{"tonemap": Environment.TONE_MAPPER_ACES, "adjustments": true},
	{"tonemap": Environment.TONE_MAPPER_FILMIC, "scale_3d": 0.75},
	{"tonemap": Environment.TONE_MAPPER_ACES, "glow": true, "scale_3d": 0.75},
	{"tonemap": Environment.TONE_MAPPER_FILMIC, "hdr_2d": true},
	{"tonemap": Environment.TONE_MAPPER_LINEAR, "hdr_2d": true, "glow": true},
	{"tonemap": Environment.TONE_MAPPER_AGX, "msaa_3d": true},
]
## The part of the screen around its middle, a share of its size each way.
const MIDDLE := 0.03
## With the lens's fringes at this fringe_px, the transparent quad shows at least this share of what it
## shows without them.
const LENS_FRINGE_PX := 4.0
const FRINGES_KEEP := 0.9

var _fails := 0


func _ready() -> void:
	var out_dir := OS.get_environment("DISPLAY_PNG")
	if not out_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(out_dir)
	var example := (load(SCENE) as PackedScene).instantiate()
	add_child(example)
	example.set_process(false)
	var post := example.get_node("%PostStack") as PostStack
	(example.get_node("%Camera") as Camera3D).position = Vector3(0.0, 1.7, 52.0)
	var env := (example.get_node("Environment") as WorldEnvironment).environment
	post.set_look_value(&"speed_blur_length", 0.0)
	post.set_look_value(&"speed_blur_inner", 0.0)
	post.set_look_value(&"speed_blur_outer", 0.0001)
	print("DISPLAY renderer: %s" % RenderingServer.get_current_rendering_method())
	for i in CASES.size():
		var setup := CASES[i]
		env.tonemap_mode = setup.get("tonemap", Environment.TONE_MAPPER_LINEAR)
		env.tonemap_exposure = setup.get("exposure", 1.0)
		env.tonemap_white = setup.get("white", 1.0)
		env.tonemap_agx_white = setup.get("agx_white", 16.29)
		env.tonemap_agx_contrast = setup.get("agx_contrast", 1.25)
		env.glow_enabled = setup.get("glow", false)
		env.adjustment_enabled = setup.get("adjustments", false)
		get_viewport().scaling_3d_scale = setup.get("scale_3d", 1.0)
		get_viewport().use_hdr_2d = setup.get("hdr_2d", false)
		get_viewport().msaa_3d = Viewport.MSAA_4X if setup.get("msaa_3d", false) else Viewport.MSAA_DISABLED
		for effect in PostStack.Effect.values():
			post.set_effect(effect, false)
		post.speed_amount = 0.0
		var off := await _frame()
		post.set_effect(PostStack.Effect.SPEED_BLUR, true)
		post.speed_amount = 1.0
		var copied := await _frame()
		if not out_dir.is_empty():
			off.save_png(out_dir.path_join("display_%02d_off.png" % i))
			copied.save_png(out_dir.path_join("display_%02d_copy.png" % i))
		_compare(off, copied, "%d %s" % [i, setup])
	get_viewport().scaling_3d_scale = 1.0
	get_viewport().use_hdr_2d = false
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	await _check_fringes_keep_transparent_things(example, post, env, out_dir)
	print("DISPLAY CHECK %s" % ("PASS" if _fails == 0 else "FAIL: %d" % _fails))
	example.queue_free()
	finished.emit(_fails)
	if get_tree().current_scene == self and not OS.has_feature("web"):
		get_tree().quit(0 if _fails == 0 else 1)


# Colour fringes read the opaque copy of the screen and add their difference over what is there: a
# transparent quad that fills the view keeps showing under them.
func _check_fringes_keep_transparent_things(example: Node, post: PostStack, env: Environment, out_dir: String) -> void:
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.glow_enabled = false
	env.adjustment_enabled = false
	var glass := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(20.0, 20.0)
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1.0, 0.1, 0.6, 0.6)
	quad.material = material
	glass.mesh = quad
	var camera := example.get_node("%Camera") as Camera3D
	camera.add_child(glass)
	glass.position = Vector3(0.0, 0.0, -2.0)
	for effect in PostStack.Effect.values():
		post.set_effect(effect, false)
	post.speed_amount = 0.0
	var off := await _frame()
	post.set_effect(PostStack.Effect.SHOCKWAVES, true)
	var fringes := PostKick.new()
	fringes.ring_bend = 0.0
	fringes.fringe_px = 4.0
	fringes.fringe_s = 3.0
	post.waves.fire(Vector2.INF, 1.0, fringes)
	var kicked := await _frame()
	if not out_dir.is_empty():
		off.save_png(out_dir.path_join("display_fringes_off.png"))
		kicked.save_png(out_dir.path_join("display_fringes_on.png"))
	var size := Vector2(off.get_size())
	var edge := Rect2i(Vector2i(0, 0), Vector2i(size * Vector2(0.15, 1.0)))
	var moved := not _same(off.get_region(edge), kicked.get_region(edge))
	print("%s a kick's fringes split the edges" % ("PASS" if moved else "FAIL"))
	if not moved:
		_fails += 1
	post.clear()
	var middle := Rect2i(Vector2i(size * (0.5 - MIDDLE)), Vector2i(size * MIDDLE * 2.0))
	await _check_lens_fringes_keep(post, glass, {"in the middle": middle, "at the edges": edge}, out_dir)
	glass.queue_free()


# The lens's steady fringes, against none: how much the transparent quad changes the frame in each part.
func _check_lens_fringes_keep(post: PostStack, glass: MeshInstance3D, parts: Dictionary, out_dir: String) -> void:
	var fringe: float = post.material().get_shader_parameter(&"fringe_px")
	post.set_effect(PostStack.Effect.LENS, true)
	var frames := {}
	for px in [LENS_FRINGE_PX, 0.0]:
		post.set_look_value(&"fringe_px", px)
		for shown in [true, false]:
			glass.visible = shown
			frames[[px, shown]] = await _frame()
	post.set_look_value(&"fringe_px", fringe)
	post.set_effect(PostStack.Effect.LENS, false)
	glass.visible = true
	if not out_dir.is_empty():
		(frames[[LENS_FRINGE_PX, true]] as Image).save_png(out_dir.path_join("display_lens_fringes_glass.png"))
	for name: String in parts:
		var part: Rect2i = parts[name]
		var with_fringes := _mean_difference(frames[[LENS_FRINGE_PX, true]], frames[[LENS_FRINGE_PX, false]], part)
		var without := _mean_difference(frames[[0.0, true]], frames[[0.0, false]], part)
		var kept := with_fringes / maxf(without, 0.0001)
		var ok := kept >= FRINGES_KEEP
		print("%s the lens's fringes keep a transparent quad %s: %.2f of it" % ["PASS" if ok else "FAIL", name, kept])
		if not ok:
			_fails += 1


# The mean difference of two frames in a part of them, 0..1 a channel.
func _mean_difference(a: Image, b: Image, part: Rect2i) -> float:
	var total := 0.0
	var count := 0
	for y in range(part.position.y, part.end.y, 2):
		for x in range(part.position.x, part.end.x, 2):
			var p := a.get_pixel(x, y)
			var q := b.get_pixel(x, y)
			total += (absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b)) / 3.0
			count += 1
	return total / maxf(count, 1.0)


func _same(a: Image, b: Image) -> bool:
	for y in range(0, a.get_height(), 2):
		for x in range(0, a.get_width(), 2):
			var p := a.get_pixel(x, y)
			var q := b.get_pixel(x, y)
			if maxf(absf(p.r - q.r), maxf(absf(p.g - q.g), absf(p.b - q.b))) * 255.0 > MAX_DIFF:
				return false
	return true


# The frame as an SDR screen shows it, 8 bits a channel (with HDR 2D the viewport's image is float and
# keeps light over 1 that no SDR screen shows).
func _frame() -> Image:
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	return image


func _compare(a: Image, b: Image, name: String) -> void:
	var worst := 0.0
	var total := 0.0
	var count := 0
	for y in range(0, a.get_height(), 2):
		for x in range(0, a.get_width(), 2):
			var p := a.get_pixel(x, y)
			var q := b.get_pixel(x, y)
			var d := maxf(absf(p.r - q.r), maxf(absf(p.g - q.g), absf(p.b - q.b))) * 255.0
			worst = maxf(worst, d)
			total += d
			count += 1
	var mean := total / maxf(count, 1.0)
	var ok := worst <= MAX_DIFF and mean <= MEAN_DIFF
	print("%s %s: max %.1f / 255, mean %.3f" % ["PASS" if ok else "FAIL", name, worst, mean])
	if not ok:
		_fails += 1
