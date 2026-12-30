extends "res://probe/shot.gd"
## What a stroke costs to draw: frames drawn one after another without showing them (macOS would hold the window to the
## screen's pace), with none and with `COPIES` of each style held open. Prints the milliseconds each one adds.
##   godot --path strokekit_lab --resolution 1600x900 res://probe/cost.tscn [-- --world]

const COPIES := 6
const FRAMES := 60


func _ready() -> void:
	_in_world = OS.get_cmdline_user_args().has("--world")
	build_scene()
	for i in 10:
		await get_tree().process_frame
	_frame_ms()
	var none := _frame_ms()
	print("none: %.2f ms a frame" % none)
	for name in names:
		var strokes: Array[Stroke3D] = []
		for i in COPIES:
			var stroke := stroke_of(name)
			stroke.style = stroke.style.duplicate()
			stroke.style.stays_open = true
			add_child(stroke)
			stroke.play()
			stroke.run.step(2.0)
			strokes.append(stroke)
		for i in 3:
			await get_tree().process_frame
		_frame_ms()
		print("%s: %.2f ms each" % [name, (_frame_ms() - none) / COPIES])
		for stroke in strokes:
			stroke.free()
	get_tree().quit()


func _frame_ms() -> float:
	var start := Time.get_ticks_usec()
	for i in FRAMES:
		RenderingServer.force_draw(false, 0.0)
	# Waits for the GPU to be done with them.
	get_viewport().get_texture().get_image()
	return (Time.get_ticks_usec() - start) / 1000.0 / FRAMES
