extends SceneTree

## Measures what PostKit's effects cost: opens the minimal example in a window (its camera stopped) and
## times the root view's GPU work with a few sets of effects, over a few rounds. Usage (repo root):
##   godot --path postkit_lab --rendering-method forward_plus --rendering-driver vulkan \
##     --script res://probe/cost.gd -- [frames=180] [rounds=3] [size=1600x900]
## Metal and OpenGL give no GPU times on a Mac: run it with --rendering-driver vulkan. Prints one
## POST COST line a set, with its median GPU time and the difference to the main pass with only the
## lens, then POST COST DONE. The sets: nothing (no pass), the lens alone, the lens and contact shadows
## (the shade pass lit by the sun) at the look's steps and at 6, and unlit (as Compatibility draws them:
## the march without the sun's shadow), the lens and ambient occlusion, the lens with both, the lens and
## glare at 5, 8 (the look's), 12 and 16 taps, the depth of field alone and with the lens, the lens
## and the speed blur at full speed, and the preset high.

const EXAMPLE := "res://addons/post_kit/examples/minimal/minimal.tscn"
const HIGH := preload("res://addons/post_kit/presets/high.tres")


func _initialize() -> void:
	var frames := 180
	var rounds := 3
	var size := Vector2i(1600, 900)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("frames="):
			frames = int(arg.trim_prefix("frames="))
		elif arg.begins_with("rounds="):
			rounds = int(arg.trim_prefix("rounds="))
		elif arg.begins_with("size="):
			var parts := arg.trim_prefix("size=").split("x")
			size = Vector2i(int(parts[0]), int(parts[1]))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	DisplayServer.window_set_size(size)
	root.size = size
	var example := (load(EXAMPLE) as PackedScene).instantiate()
	root.add_child(example)
	example.set_process(false)
	var post := example.get_node("%PostStack") as PostStack
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var lens := [PostStack.Effect.LENS]
	var contact := [PostStack.Effect.LENS, PostStack.Effect.CONTACT_SHADOWS]
	var ao := [PostStack.Effect.LENS, PostStack.Effect.AO]
	var both := [PostStack.Effect.LENS, PostStack.Effect.AO, PostStack.Effect.CONTACT_SHADOWS]
	var glare := [PostStack.Effect.LENS, PostStack.Effect.GLARE]
	var dof := [PostStack.Effect.DOF]
	var lens_dof := [PostStack.Effect.LENS, PostStack.Effect.DOF]
	var speed := [PostStack.Effect.LENS, PostStack.Effect.SPEED_BLUR]
	var steps: int = post.material().get_shader_parameter(&"contact_steps")
	var taps: int = post.material().get_shader_parameter(&"glare_taps")
	# A set: its name, its effects, the contact steps, whether the shade pass is unlit, and the glare
	# taps.
	var sets: Array[Array] = [
		["nothing", [], steps, false, taps],
		["lens", lens, steps, false, taps],
		["lens + contact", contact, steps, false, taps],
		["lens + contact (6 steps)", contact, 6, false, taps],
		["lens + contact, unlit", contact, steps, true, taps],
		["lens + ao", ao, steps, false, taps],
		["lens + ao + contact", both, steps, false, taps],
		["lens + glare (5 taps)", glare, steps, false, 5],
		["lens + glare (%d taps)" % taps, glare, steps, false, taps],
		["lens + glare (12 taps)", glare, steps, false, 12],
		["lens + glare (16 taps)", glare, steps, false, 16],
		["dof", dof, steps, false, taps],
		["lens + dof", lens_dof, steps, false, taps],
		["lens + speed blur", speed, steps, false, taps],
		["high", PostStack.Effect.values(), steps, false, taps],
	]
	var times := {}
	for one in sets:
		times[one[0]] = [] as Array[float]
	# Every shader compiles before anything is timed.
	for one in sets:
		_use(post, one)
		for i in 20:
			await process_frame
	for round in rounds:
		for one in sets:
			_use(post, one)
			for i in 30:
				await process_frame
			var gpu := 0.0
			for i in frames:
				await RenderingServer.frame_post_draw
				gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
			(times[one[0]] as Array[float]).append(gpu / frames)
	var renderer := RenderingServer.get_current_rendering_method()
	print("POST COST %s %dx%d %s (%s), %d frames x %d rounds" % [
		renderer, size.x, size.y, RenderingServer.get_video_adapter_name(),
		RenderingServer.get_current_rendering_driver_name(), frames, rounds
	])
	var base := _median(times["lens"])
	for one in sets:
		var median := _median(times[one[0]])
		print("POST COST %s: %.3f ms (%+.3f ms over the lens alone)" % [one[0], median, median - base])
	print("POST COST DONE")
	quit()


func _use(post: PostStack, one: Array) -> void:
	post.preset = HIGH
	for effect: int in PostStack.Effect.values():
		post.set_effect(effect, (one[1] as Array).has(effect))
	post.set_look_value(&"contact_steps", one[2])
	post.set_look_value(&"glare_taps", one[4])
	post.speed_amount = 1.0 if (one[1] as Array).has(PostStack.Effect.SPEED_BLUR) else 0.0
	# Forced vertex shading leaves the shade pass unlit, as Compatibility draws it.
	post._vertex_lit = one[3]
	post._pick_shade_shader()


func _median(values: Array[float]) -> float:
	if values.is_empty():
		return 0.0
	var sorted := values.duplicate()
	sorted.sort()
	return sorted[sorted.size() / 2]
