extends SceneTree

## Opens RotoKit's example in a 960 × 540 window and watches the picture, frame by frame, for about two seconds: how
## often the puppet's part of the image changes (on its steps only) and how often the windmill's does (every frame).
##   godot --path rotokit_lab --script res://probe/steps.gd -- <out_dir>
## Add `--rendering-method forward_plus` (or `mobile`) for Forward+ (or Mobile). It saves the first two frames it
## watches, prints `ROTO STEPS puppet <changes> windmill <changes> frames <n> seconds <s> poses <expected>` and
## ROTO PROBE PASS or FAIL. Keep the window in front: a covered window draws nothing on macOS.

const EXAMPLE := "res://addons/roto_kit/examples/minimal/minimal.tscn"
const WATCH_S := 2.0
## Half the side of the square watched around each thing, in pixels.
const HALF := 70
## A frame counts as changed when this many of the square's pixels moved.
const MOVED_PIXELS := 12


func _initialize() -> void:
	var out_dir := "user://roto_probe"
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(960, 540)
	var scene := (load(EXAMPLE) as PackedScene).instantiate() as Node3D
	root.add_child(scene)
	await _run(scene, out_dir)


func _run(scene: Node3D, out_dir: String) -> void:
	for i in 30:
		await process_frame
	var camera := scene.find_child("Camera3D", true, false) as Camera3D
	var rotoscope := scene.find_child("Rotoscope", true, false) as Rotoscope
	var puppet := Vector2i(camera.unproject_position(Vector3(-1.1, 0.75, 0.0)))
	var windmill := Vector2i(camera.unproject_position(Vector3(1.3, 1.4, 0.08)))
	var last: Image = null
	var puppet_changes := 0
	var windmill_changes := 0
	var frames := 0
	var start_steps := rotoscope.clock.steps_taken
	var start := Time.get_ticks_usec()
	while Time.get_ticks_usec() - start < int(WATCH_S * 1000000.0):
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		if last != null:
			frames += 1
			puppet_changes += 1 if _moved(last, image, puppet) else 0
			windmill_changes += 1 if _moved(last, image, windmill) else 0
		if frames < 2:
			image.save_png(out_dir.path_join("roto_%d.png" % frames))
		last = image
	var seconds := (Time.get_ticks_usec() - start) / 1000000.0
	var steps := rotoscope.clock.steps_taken - start_steps
	print(
		(
			"ROTO STEPS puppet %d windmill %d frames %d seconds %.2f poses %d (%s)"
			% [puppet_changes, windmill_changes, frames, seconds, steps, RenderingServer.get_current_rendering_method()]
		)
	)
	# The picture shows the step a frame later than the clock takes it: one change either way.
	var ok := absi(puppet_changes - steps) <= 2 and windmill_changes >= frames * 0.8 and puppet_changes < frames * 0.5
	print("ROTO PROBE %s" % ("PASS" if ok else "FAIL"))
	quit(0 if ok else 1)


# Whether enough pixels of the square around `at` differ between the two frames.
func _moved(a: Image, b: Image, at: Vector2i) -> bool:
	var moved := 0
	for y in range(maxi(at.y - HALF, 0), mini(at.y + HALF, a.get_height())):
		for x in range(maxi(at.x - HALF, 0), mini(at.x + HALF, a.get_width())):
			var c1 := a.get_pixel(x, y)
			var c2 := b.get_pixel(x, y)
			if absf(c1.r - c2.r) + absf(c1.g - c2.g) + absf(c1.b - c2.b) > 0.06:
				moved += 1
				if moved >= MOVED_PIXELS:
					return true
	return false
