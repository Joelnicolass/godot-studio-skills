extends SceneTree

## Opens the example in a window and saves how it looks by day and by night, ahead and upwards:
##   godot --path treekit_lab --script res://probe/look.gd -- <file.jpg>

const SIZE := Vector2i(960, 540)


func _initialize() -> void:
	await process_frame
	DisplayServer.window_set_size(SIZE)
	var world := (load("res://addons/tree_kit/examples/minimal/minimal.tscn") as PackedScene).instantiate()
	root.add_child(world)
	var camera: Camera3D = world.get_node("Walker/Camera")
	var sheet := Image.create(SIZE.x * 2, SIZE.y * 2, false, Image.FORMAT_RGB8)
	for hour in 2:
		world.set(&"night", float(hour))
		for view in 2:
			camera.rotation.x = [0.1, 0.75][view]
			for i in 12:
				await process_frame
				# macOS does not draw a window that is covered.
				RenderingServer.force_draw(true, 1.0 / 60.0)
			var picture := root.get_texture().get_image()
			picture.convert(Image.FORMAT_RGB8)
			picture.resize(SIZE.x, SIZE.y)
			sheet.blit_rect(picture, Rect2i(Vector2i.ZERO, SIZE), Vector2i(view, hour) * SIZE)
	sheet.save_jpg(OS.get_cmdline_user_args()[0], 0.92)
	quit()
