extends SceneTree

## Takes the photos of one or more ImpostorSet without opening the editor. It needs a window, so no `--headless`:
##   godot --resolution 64x64 --path <project> --script res://addons/impostor_kit/tools/take_photos.gd -- res://a.tres
## The window can be tiny: photos have their own size. It does not take the focus.
## If the editor has the project open, close it first: Godot imports the photos in another process.


func _initialize() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	await process_frame
	var fails := 0
	var paths := OS.get_cmdline_user_args()
	if paths.is_empty():
		push_error("Which sets? Write their paths after --")
		fails = 1
	for path in paths:
		var photos := load(path) as ImpostorSet if ResourceLoader.exists(path) else null
		if photos == null:
			push_error("%s is not an ImpostorSet." % path)
			fails += 1
			continue
		var started := Time.get_ticks_msec()
		var error := await photos.take_photos()
		var seconds := (Time.get_ticks_msec() - started) / 1000.0
		if error != OK:
			fails += 1
		print("%s %s: %d models in %.1f s" % ["FAIL" if error != OK else "OK", path, photos.models.size(), seconds])
	quit(mini(fails, 1))
