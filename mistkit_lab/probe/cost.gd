extends SceneTree

## Measures what MistKit costs: opens an example in a window and times its frames with the field shown
## and hidden, over a few rounds. Usage (from the repo root):
##   godot --path mistkit_lab --script res://probe/cost.gd -- [scene=roaming] [frames=180] [rounds=3]
##     [size=1280x720] [<property>=<value> of the field, e.g. steps=4]
## Prints MIST COST with the medians of the rounds: the root view's GPU time shown and hidden (the
## draw is the difference; 0 where the driver gives no GPU times, as Metal and OpenGL on a Mac: run
## with --rendering-driver vulkan), and the frame's wall time shown and hidden with vsync off (what it
## costs whole, the simulation and the CPU's part too, on any renderer).

const EXAMPLES := "res://addons/mist_kit/examples/%s/%s.tscn"


func _initialize() -> void:
	var example := "roaming"
	var frames := 180
	var rounds := 3
	var size := Vector2i(1280, 720)
	var settings := {}
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("scene="):
			example = arg.trim_prefix("scene=")
		elif arg.begins_with("frames="):
			frames = int(arg.trim_prefix("frames="))
		elif arg.begins_with("rounds="):
			rounds = int(arg.trim_prefix("rounds="))
		elif arg.begins_with("size="):
			var parts := arg.trim_prefix("size=").split("x")
			size = Vector2i(int(parts[0]), int(parts[1]))
		elif arg.contains("="):
			settings[arg.get_slice("=", 0)] = str_to_var(arg.get_slice("=", 1))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	DisplayServer.window_set_size(size)
	root.size = size
	var scene := (load(EXAMPLES % [example, example]) as PackedScene).instantiate()
	root.add_child(scene)
	var fields: Array[MistField3D] = []
	for found in scene.find_children("*", "MistField3D", true, false):
		fields.append(found as MistField3D)
		for property in settings:
			found.set(property, settings[property])
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	# Let the shaders compile and the ground be read.
	for i in 90:
		await process_frame
	var shown_gpu: Array[float] = []
	var hidden_gpu: Array[float] = []
	var shown_wall: Array[float] = []
	var hidden_wall: Array[float] = []
	for round in rounds:
		for showing in [true, false]:
			for field in fields:
				field.visible = showing
			for i in 30:
				await process_frame
			var gpu := 0.0
			var started := Time.get_ticks_usec()
			for i in frames:
				await RenderingServer.frame_post_draw
				gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
			var wall := (Time.get_ticks_usec() - started) / 1000.0 / frames
			if showing:
				shown_gpu.append(gpu / frames)
				shown_wall.append(wall)
			else:
				hidden_gpu.append(gpu / frames)
				hidden_wall.append(wall)
	var renderer := RenderingServer.get_current_rendering_method()
	print("MIST COST %s%s %s %dx%d %s (%s): root view GPU shown %.3f ms hidden %.3f ms (draw %.3f ms), frame shown %.3f ms hidden %.3f ms (mist %.3f ms; rounds %s / %s)" % [
		example, " %s" % settings if not settings.is_empty() else "", renderer, root.get_visible_rect().size.x, root.get_visible_rect().size.y, RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_driver_name(),
		_median(shown_gpu), _median(hidden_gpu), _median(shown_gpu) - _median(hidden_gpu),
		_median(shown_wall), _median(hidden_wall), _median(shown_wall) - _median(hidden_wall), _rounded(shown_wall), _rounded(hidden_wall)])
	quit()


func _median(values: Array[float]) -> float:
	if values.is_empty():
		return 0.0
	var sorted := values.duplicate()
	sorted.sort()
	return sorted[sorted.size() / 2]


func _rounded(values: Array[float]) -> String:
	return ", ".join(values.map(func(v: float) -> String: return "%.2f" % v))
