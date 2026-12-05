extends Node
## Checks that PostKit's pass adds its light in linear in every renderer: the god rays add the same
## light in Compatibility (whose screen is display colour) as in Forward+ (whose screen is linear).
## With a window, once per renderer, the same folder each time:
##   godot --path postkit_lab --rendering-method forward_plus res://checks/light_check.tscn -- <dir>
##   godot --path postkit_lab res://checks/light_check.tscn -- <dir>
## Each run saves a frame with every effect off and one with only the god rays, with the linear
## tonemapper, in <dir>. When <dir> also has Forward+'s frames, it compares the light the rays added
## (linear, where neither frame is near white) with Forward+'s and ends with LIGHT CHECK PASS (within
## 10 %) or LIGHT CHECK FAIL; otherwise with LIGHT CHECK SAVED.

const SCENE := "res://addons/post_kit/examples/minimal/minimal.tscn"
const REFERENCE := "forward_plus"
## How far the light added may be from Forward+'s, as a share.
const TOLERANCE := 0.1
## Pixels near white are left out (the screen caps them).
const NEAR_WHITE := 0.95


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := args[0] if args.size() > 0 else "user://light_check"
	DirAccess.make_dir_recursive_absolute(out_dir)
	var renderer := RenderingServer.get_current_rendering_method()
	var example := (load(SCENE) as PackedScene).instantiate()
	add_child(example)
	example.set_process(false)
	var post := example.get_node("%PostStack") as PostStack
	(example.get_node("%Camera") as Camera3D).position = Vector3(0.0, 1.7, 52.0)
	var env := (example.get_node("Environment") as WorldEnvironment).environment
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.0
	env.glow_enabled = false
	for effect in PostStack.Effect.values():
		post.set_effect(effect, false)
	var off := await _frame()
	post.set_effect(PostStack.Effect.GOD_RAYS, true)
	var rays := await _frame()
	off.save_png(out_dir.path_join("light_%s_off.png" % renderer))
	rays.save_png(out_dir.path_join("light_%s_rays.png" % renderer))
	print("LIGHT renderer: %s" % renderer)
	var ref_off := Image.load_from_file(out_dir.path_join("light_%s_off.png" % REFERENCE))
	var ref_rays := Image.load_from_file(out_dir.path_join("light_%s_rays.png" % REFERENCE))
	var ok := true
	if renderer == REFERENCE or ref_off == null or ref_rays == null:
		print("LIGHT CHECK SAVED (run it in another renderer with the same folder to compare)")
	else:
		ok = _compare(off, rays, ref_off, ref_rays)
	example.queue_free()
	get_tree().quit(0 if ok else 1)


func _frame() -> Image:
	for i in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	return image


# The light the rays added here and in Forward+, summed over the pixels where both are measurable.
func _compare(off: Image, rays: Image, ref_off: Image, ref_rays: Image) -> bool:
	var here := 0.0
	var there := 0.0
	var count := 0
	for y in range(0, mini(off.get_height(), ref_off.get_height()), 2):
		for x in range(0, mini(off.get_width(), ref_off.get_width()), 2):
			var colors: Array[Color] = [off.get_pixel(x, y), rays.get_pixel(x, y)]
			colors.append_array([ref_off.get_pixel(x, y), ref_rays.get_pixel(x, y)])
			if colors.any(_near_white):
				continue
			var added_ref := _luma(colors[3].srgb_to_linear()) - _luma(colors[2].srgb_to_linear())
			if added_ref < 0.01:
				continue
			there += added_ref
			here += _luma(colors[1].srgb_to_linear()) - _luma(colors[0].srgb_to_linear())
			count += 1
	var ratio := here / maxf(there, 0.0001)
	var ok := count > 1000 and absf(ratio - 1.0) <= TOLERANCE
	print("LIGHT added: %.3f of Forward+'s, over %d pixels" % [ratio, count])
	print("LIGHT CHECK %s" % ("PASS" if ok else "FAIL"))
	return ok


func _near_white(color: Color) -> bool:
	return maxf(color.r, maxf(color.g, color.b)) >= NEAR_WHITE


static func _luma(color: Color) -> float:
	return color.r * 0.2126 + color.g * 0.7152 + color.b * 0.0722
