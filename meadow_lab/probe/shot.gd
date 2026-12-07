extends SceneTree

## Looks at the meadow with a window:
##   godot --always-on-top --path meadow_lab --script res://probe/shot.gd -- <out_dir> [--hour=<h>]
##       [--dry] [--freeze] [--views=1234]
## Plays meadow.tscn, waits for the clouds and the shaders to settle, and saves one frame per view
## (meadow_<hour>_<view>.png). --dry stops the rain first; --freeze holds the wind at one moment (the
## same blades every run). Prints MEADOW SHOT <file> with the frames per second over a second of each
## view and the triangles drawn, then MEADOW SHOTS DONE. V-Sync is off while it runs, so the frames
## per second are the scene's own, not rounded to the screen's refresh. A window that other windows
## cover is not drawn (macOS): keep it on top, or the frames per second and the pictures are wrong.

const SCENE := "res://meadow.tscn"
const SETTLE_FRAMES := 150
const FREEZE_AT_S := 37.0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := args[0] if args.size() > 0 else "user://meadow_shots"
	DirAccess.make_dir_recursive_absolute(out_dir)
	var hour := -1.0
	var dry := false
	var freeze := false
	var views := "1234"
	for arg in args:
		if arg.begins_with("--hour="):
			hour = float(arg.get_slice("=", 1))
		elif arg == "--dry":
			dry = true
		elif arg == "--freeze":
			freeze = true
		elif arg.begins_with("--views="):
			views = arg.get_slice("=", 1)
	# V-Sync waits for the screen's next refresh, so it rounds every frame up to a step of it.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var meadow := (load(SCENE) as PackedScene).instantiate()
	root.add_child(meadow)
	await process_frame
	var day := meadow.get_node("%SkyDayCycle") as SkyDayCycle
	var field := meadow.get_node("%GrassField3D") as GrassField3D
	var camera := meadow.get_node("%Camera") as OrbitCamera
	if hour >= 0.0:
		day.hour = hour
	day.running = false
	camera.drift_deg_s = 0.0
	# The window stays on top: a mouse or a key over it must not move the camera or the weather.
	camera.set_process_unhandled_input(false)
	meadow.set_process_unhandled_key_input(false)
	meadow.get_node("TuningPanel").set_process_unhandled_key_input(false)
	if dry:
		meadow.call(&"_set_rain", false, 0.0)
	if freeze:
		field.wind.time_override = FREEZE_AT_S
	var upscalers := ["bilinear", "FSR 1", "FSR 2", "MetalFX spatial", "MetalFX temporal"]
	var method := RenderingServer.get_current_rendering_method()
	var upscaler: String = upscalers[root.scaling_3d_mode]
	print("MEADOW SHOT renderer: %s, %s at %.2f" % [method, upscaler, root.scaling_3d_scale])
	for view in views:
		var index := int(view) - 1
		var settings: Vector4 = (meadow.get(&"views") as Array)[index]
		camera.set_view(settings.x, settings.y, settings.z, settings.w)
		for i in SETTLE_FRAMES:
			await process_frame
		var started := Time.get_ticks_usec()
		for i in 60:
			await process_frame
		var fps := 60.0 / ((Time.get_ticks_usec() - started) / 1000000.0)
		var file := out_dir.path_join("meadow_%s%s_%s.png" % [str(day.hour).replace(".", "_"), "_dry" if dry else "", view])
		root.get_texture().get_image().save_png(file)
		var prims := root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		var shadow_prims := root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		print("MEADOW SHOT %s  %.1f fps (engine %d)  %.1fM triangles, %.1fM in shadows" % [file, fps, Engine.get_frames_per_second(), prims / 1e6, shadow_prims / 1e6])
	print("MEADOW SHOTS DONE")
	quit(0)
