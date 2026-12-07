extends SceneTree

## Saves frames of an example scene at some hours (its SkyDayCycle stopped at each), to look at:
##   godot --path skykit_lab --script res://probe/example.gd -- <out_dir> [res://...tscn] [--hours=7,12,18.3,22]
## Add --rendering-method forward_plus (or mobile). Prints EXAMPLE SHOT <file> for each, then EXAMPLE SHOTS PASS.

const SIZE := Vector2i(960, 540)

var _out := ""
var _scene := "res://addons/sky_kit/examples/minimal/minimal.tscn"
var _hours: PackedFloat32Array = [7.0, 12.0, 17.9, 18.4, 23.0]


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--hours="):
			_hours.clear()
			for h in arg.get_slice("=", 1).split(","):
				_hours.append(h.to_float())
		elif arg.begins_with("res://"):
			_scene = arg
		elif _out.is_empty():
			_out = arg
	if _out.is_empty():
		print("usage: -- <out_dir> [scene] [--hours=...]")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	root.size = SIZE
	_run.call_deferred()


func _run() -> void:
	var renderer := RenderingServer.get_current_rendering_method()
	var packed := load(_scene) as PackedScene
	if packed == null:
		print("EXAMPLE SHOTS FAIL: %s does not load" % _scene)
		quit(1)
		return
	var level := packed.instantiate()
	root.add_child(level)
	current_scene = level
	var cycles := level.find_children("*", "SkyDayCycle", true, false)
	var cycle := cycles[0] as SkyDayCycle if not cycles.is_empty() else null
	if cycle != null:
		cycle.running = false
	for i in 60:
		await process_frame
	for hour in _hours:
		if cycle != null:
			cycle.hour = hour
		for composer in level.find_children("*", "SkyComposer", true, false):
			(composer as SkyComposer).refresh_reflections()
		for i in 20:
			await process_frame
		await RenderingServer.frame_post_draw
		var file := _out.path_join("%s_%05.2f_%s.png" % [_scene.get_file().get_basename(), hour, renderer])
		root.get_texture().get_image().save_png(file)
		print("EXAMPLE SHOT %s" % file)
	print("EXAMPLE SHOTS PASS")
	quit()
