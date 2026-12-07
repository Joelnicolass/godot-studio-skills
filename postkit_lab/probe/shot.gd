extends SceneTree

## Looks at PostKit with a window:
##   godot --path postkit_lab --script res://probe/shot.gd -- <out_dir> [--rendering-method forward_plus]
## Plays the example with its camera stopped and saves a frame with every effect off, one per effect
## alone (the speed blur fed, a kick fired) and one with all on. For each it prints POST SHOT
## <file> and how many pixels differ from the frame with all off (by more than 6 / 255 on a
## channel): an effect that draws nothing reads 0. Ends with POST SHOTS PASS (every effect changed
## the picture) or POST SHOTS FAIL: n.
## After <out_dir>, any of --glow (the Environment's glow on), --scale-3d=<s> (scaling_3d_scale),
## --hdr-2d and --msaa-3d look at the other ways Compatibility stores and shows the scene.

const SCENE := "res://addons/post_kit/examples/minimal/minimal.tscn"
const BOOM := preload("res://addons/post_kit/kicks/boom.tres")
const NAMES: Array[String] = ["dof", "speed_blur", "glare", "shockwaves", "god_rays", "ao", "lens", "contact_shadows"]
## Pixels an effect must change, at least (every second pixel is read).
const MIN_CHANGED := 40
const STEP := 2

var _fails := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := args[0] if args.size() > 0 else "user://post_shots"
	DirAccess.make_dir_recursive_absolute(out_dir)
	var example := (load(SCENE) as PackedScene).instantiate()
	root.add_child(example)
	# _initialize runs before the root is in the tree: the example gets its _ready (which turns its
	# processing on) on the first frame, so it is stopped after it.
	await process_frame
	example.set_process(false)
	var post := example.get_node("%PostStack") as PostStack
	var camera := example.get_node("%Camera") as Camera3D
	camera.position = Vector3(0.0, 1.7, 52.0)
	_set_up_the_view(args, camera)
	print("POST SHOT renderer: %s" % RenderingServer.get_current_rendering_method())
	for i in 30:
		await process_frame

	_all(post, false)
	var off := await _frame(out_dir, "all_off")
	for effect in NAMES.size():
		_all(post, false)
		post.set_effect(effect as PostStack.Effect, true)
		if effect == PostStack.Effect.SPEED_BLUR:
			post.speed_amount = 1.0
		if effect == PostStack.Effect.SHOCKWAVES:
			post.fire_on_screen(root.get_visible_rect().size * Vector2(0.5, 0.6), 1.0, BOOM)
		var frame := await _frame(out_dir, NAMES[effect])
		_compare(off, frame, NAMES[effect])
	_all(post, true)
	post.speed_amount = 1.0
	post.fire_on_screen(root.get_visible_rect().size * Vector2(0.5, 0.6), 1.0, BOOM)
	_compare(off, await _frame(out_dir, "all_on"), "all_on")
	print("POST SHOTS %s" % ("PASS" if _fails == 0 else "FAIL: %d" % _fails))
	quit(0 if _fails == 0 else 1)


func _set_up_the_view(args: PackedStringArray, camera: Camera3D) -> void:
	var env := PostStack._environment_of(camera)
	for arg in args:
		if arg == "--glow" and env != null:
			env.glow_enabled = true
		elif arg.begins_with("--scale-3d="):
			root.scaling_3d_scale = float(arg.get_slice("=", 1))
		elif arg == "--hdr-2d":
			root.use_hdr_2d = true
		elif arg == "--msaa-3d":
			root.msaa_3d = Viewport.MSAA_4X
	var glow := env != null and env.glow_enabled
	var view := (
		"glow %s, scale %.2f, hdr_2d %s, msaa_3d %d" % [glow, root.scaling_3d_scale, root.use_hdr_2d, root.msaa_3d]
	)
	print("POST SHOT view: %s" % view)


func _all(post: PostStack, on: bool) -> void:
	post.speed_amount = 0.0
	post.clear()
	for effect in NAMES.size():
		post.set_effect(effect as PostStack.Effect, on)


func _frame(out_dir: String, name: String) -> Image:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := out_dir.path_join("post_%s.png" % name)
	image.save_png(path)
	print("POST SHOT %s" % path)
	return image


func _compare(off: Image, frame: Image, name: String) -> void:
	var changed := 0
	for y in range(0, mini(off.get_height(), frame.get_height()), STEP):
		for x in range(0, mini(off.get_width(), frame.get_width()), STEP):
			var a := off.get_pixel(x, y)
			var b := frame.get_pixel(x, y)
			if maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b))) > 6.0 / 255.0:
				changed += 1
	var ok := changed >= MIN_CHANGED
	print("%s %s changed %d pixels" % ["PASS" if ok else "FAIL", name, changed])
	if not ok:
		_fails += 1
