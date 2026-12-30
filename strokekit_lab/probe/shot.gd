extends Node3D
## The styles over a scene, open, in one picture of two columns (or each one at four moments of its beat, with --beat):
##   godot --path strokekit_lab --resolution 960x540 res://probe/shot.tscn -- --out=<folder> [--only=claw,ink]
##       [--world] [--beat]

var names: Array[String] = ["claw", "blade", "crescent", "fire_whip", "magic_circle", "ink", "ice_crack", "gust"]

var _in_world := false


func _ready() -> void:
	var out := "user://"
	var is_beat := false
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			out = argument.trim_prefix("--out=")
		elif argument.begins_with("--only="):
			names.assign(argument.trim_prefix("--only=").split(","))
		elif argument == "--world":
			_in_world = true
		elif argument == "--beat":
			is_beat = true
	build_scene()
	var shots: Array[Image] = []
	for name in names:
		var stroke := stroke_of(name)
		add_child(stroke)
		var style := stroke.style
		var open := style.open_time() - 0.001
		var moments: Array[float] = [open]
		if is_beat:
			var close := style.close_time
			moments = [style.arrive_time * 0.6, open, open + close * 0.35, open + close * 0.7]
		for moment in moments:
			await _hold(stroke, moment)
			shots.append(_grab())
		stroke.free()
	var columns := 4 if is_beat else 2
	var size := shots[0].get_size()
	var sheet := Image.create_empty(
		size.x * columns, size.y * ceili(shots.size() / float(columns)), false, Image.FORMAT_RGB8
	)
	for i in shots.size():
		sheet.blit_rect(shots[i], Rect2i(Vector2i.ZERO, size), Vector2i(i % columns * size.x, i / columns * size.y))
	print("shot ", error_string(sheet.save_png(out.path_join("strokes.png"))))
	get_tree().quit()


## A stroke of each style on a line that suits it.
func stroke_of(name: String) -> Stroke3D:
	var widths := {"claw": 0.32, "magic_circle": 0.3, "ink": 0.36, "gust": 0.6, "fire_whip": 0.4, "ice_crack": 0.4}
	var bends := {"ice_crack": 0.03, "ink": 0.08, "crescent": 0.42}
	var stroke := Stroke3D.new()
	stroke.style = load("res://addons/stroke_kit/styles/%s.tres" % name)
	stroke.width = widths.get(name, 0.5)
	stroke.curve = StrokeShapes.arc(2.4, bends.get(name, 0.24))
	stroke.position = Vector3(0.0, 1.0, 0.6)
	stroke.rotation.z = -0.35
	if name == "magic_circle":
		stroke.curve = StrokeShapes.circle(0.8)
	elif name == "fire_whip":
		stroke.curve = StrokeShapes.ess(2.6, 0.2)
	if _in_world:
		stroke.draws_on = Stroke3D.DrawsOn.WORLD
	return stroke


## A checked room with solids, a post in front of the strokes and a pane of coloured glass behind them.
func build_scene() -> void:
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(0.32, 0.4, 0.5)
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color(0.36, 0.39, 0.48)
	add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.6, 0.0)
	add_child(sun)
	var camera := Camera3D.new()
	camera.fov = 55.0
	add_child(camera)
	camera.look_at_from_position(Vector3(0.0, 1.3, 3.2), Vector3(0.0, 0.95, 0.0))
	var room := StandardMaterial3D.new()
	room.albedo_texture = _checks()
	room.uv1_triplanar = true
	room.uv1_scale = Vector3.ONE * 0.5
	_solid(Vector3(14.0, 0.2, 14.0), Vector3(0.0, -0.1, 0.0), room)
	_solid(Vector3(14.0, 5.0, 0.2), Vector3(0.0, 2.0, -3.0), room)
	var colors: Array[Color] = [Color("c8553d"), Color("3d8cc8"), Color("d8b13d"), Color("5aa860")]
	for i in colors.size():
		_solid(Vector3(0.6, 1.2, 0.6), Vector3(-1.5 + i, 0.5, -0.6 + 0.5 * (i % 2)), _colored(colors[i]))
	_solid(Vector3(0.08, 3.0, 0.08), Vector3(-0.75, 1.0, 1.2), _colored(Color(0.8, 0.82, 0.9)))
	var glass := _colored(Color(1.0, 0.6, 0.15, 0.7))
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_solid(Vector3(0.5, 0.9, 0.01), Vector3(0.75, 1.0, 0.1), glass)


func _solid(size: Vector3, place: Vector3, material: Material) -> void:
	var solid := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	solid.mesh = box
	solid.position = place
	solid.material_override = material
	add_child(solid)


func _colored(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	return material


func _checks() -> ImageTexture:
	var image := Image.create_empty(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var is_light := (x / 8 + y / 8) % 2 == 0
			image.set_pixel(x, y, Color(0.55, 0.5, 0.42) if is_light else Color(0.3, 0.28, 0.27))
	return ImageTexture.create_from_image(image)


# The stroke `moment` seconds into its beat, and still.
func _hold(stroke: Stroke3D, moment: float) -> void:
	stroke.play()
	var at := 0.0
	while at < moment:
		var step := minf(1.0 / 240.0, moment - at)
		stroke.run.step(step)
		at += step
		if stroke.style.stays_open and at >= stroke.style.open_time():
			stroke.close()
	stroke.set_process(false)
	for i in 2:
		await get_tree().process_frame


func _grab() -> Image:
	RenderingServer.force_draw(false, 0.016)
	var image := get_viewport().get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	return image
