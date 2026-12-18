extends Node
## Draws a picture under a ScreenFilter with every style of addons/filter_kit/styles/ and saves one PNG per style:
##   godot --path filterkit_lab --resolution 1152x648 res://probe/sheet.tscn -- --image=<png> --out=<dir> [--only=id,id]
##       [--set=pixel_size:0,dither_size:2]
## With no --image, the minimal example's view. --set puts numbers in the filter's overrides.

const STYLES := "res://addons/filter_kit/styles/"


func _ready() -> void:
	var args := {}
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		args[parts[0]] = parts[1] if parts.size() > 1 else ""
	var out: String = args.get("out", "user://sheet")
	DirAccess.make_dir_recursive_absolute(out)
	var only: PackedStringArray = str(args.get("only", "")).split(",", false)
	var filter: ScreenFilter
	var example: Node = null
	if args.has("image"):
		filter = ScreenFilter.new()
		var picture := TextureRect.new()
		picture.texture = ImageTexture.create_from_image(Image.load_from_file(args["image"]))
		picture.set_anchors_preset(Control.PRESET_FULL_RECT)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_SCALE
		add_child(picture)
		filter.layer = 1
	else:
		# The example's own filter draws the styles.
		example = (load("res://addons/filter_kit/examples/minimal/minimal.tscn") as PackedScene).instantiate()
		add_child(example)
		filter = example.get_node("%ScreenFilter") as ScreenFilter
	for pair in str(args.get("set", "")).split(",", false):
		var kv := pair.split(":")
		filter.set_override(StringName(kv[0]), kv[1].to_float())
	if filter.get_parent() == null:
		add_child(filter)
	var ids: Array[String] = ["none"]
	for file in ResourceLoader.list_directory(STYLES):
		if file.ends_with(".tres"):
			ids.append(file.get_basename())
	for id in ids:
		if not only.is_empty() and not only.has(id):
			continue
		filter.style = null if id == "none" else load(STYLES + id + ".tres") as FilterStyle
		if example != null:
			example.call(&"show_help")
		for i in 3:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out.path_join(id + ".png"))
		print("SHOT ", id)
	get_tree().quit()
