extends SceneTree

## Opens JiggleKit's minimal example in a window and saves screenshots of it at a few moments, to look at the
## bend with the eye. Usage (from the repo root):
##   godot --path jigglekit_lab --script res://probe/shot.gd -- <out_dir> [seconds...]
## Prints JIGGLE SHOT <file> per screenshot and the largest offset of each Jiggle3D's lattice.

const EXAMPLE := "res://addons/jiggle_kit/examples/minimal/minimal.tscn"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := args[0] if args.size() > 0 else OS.get_user_data_dir()
	var moments: Array[float] = []
	for i in range(1, args.size()):
		moments.append(float(args[i]))
	if moments.is_empty():
		moments = [0.5, 1.0, 1.6, 2.2]
	root.size = Vector2i(960, 540)
	var scene := (load(EXAMPLE) as PackedScene).instantiate()
	root.add_child(scene)
	var start := Time.get_ticks_msec()
	var shot := 0
	while shot < moments.size():
		await process_frame
		var now := (Time.get_ticks_msec() - start) / 1000.0
		if now < moments[shot]:
			continue
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var path := out_dir.path_join("jiggle_%d.png" % shot)
		image.save_png(path)
		print("JIGGLE SHOT %s at %.2f s" % [path, now])
		for jiggle in scene.find_children("*", "Jiggle3D", true, false):
			var largest := 0.0
			for offset in (jiggle as Jiggle3D).lattice.offsets():
				largest = maxf(largest, offset.length())
			print("  %s largest offset %.4f" % [jiggle.name, largest])
		shot += 1
	quit()
