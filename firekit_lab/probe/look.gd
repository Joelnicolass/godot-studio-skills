extends SceneTree

## Pictures of fires in a row, to look at them with the eye. Needs a window:
##   godot --path firekit_lab --script res://probe/look.gd [--rendering-method forward_plus] -- <folder> [seconds]
## It saves look_3d.png and look_2d.png, and prints how tall the flames are (in `flame_height`).

const STYLES: Array[String] = ["campfire", "crimson", "blue_gas", "witch", "shadow", "cartoon"]

var _folder := "user://"


func _initialize() -> void:
	var arguments := OS.get_cmdline_user_args()
	if not arguments.is_empty():
		_folder = arguments[0]
	var seconds := float(arguments[1]) if arguments.size() > 1 else 2.5
	root.size = Vector2i(1600, 900)
	await process_frame
	var world := Node3D.new()
	root.add_child(world)
	_build_world(world)
	for i in STYLES.size():
		var line := _fire(STYLES[i])
		line.position = Vector3(-3.75 + i * 1.5, 0.0, 0.0)
		world.add_child(line)
		var ring := _fire(STYLES[i])
		ring.shape = FlameFluid.Shape.RING
		ring.faces = Flames3D.Faces.FIXED
		ring.width = 0.8
		ring.thickness = 0.06
		ring.flame_height = 0.45
		ring.lit = 0.65
		ring.unlit = 0.3
		ring.unlit_gaps = 0.5
		ring.position = Vector3(-3.75 + i * 1.5, 2.1, 0.0)
		world.add_child(ring)
	await _play(seconds)
	var picture := root.get_texture().get_image()
	picture.save_png(_folder.path_join("look_3d.png"))
	world.free()

	var flat := Node2D.new()
	root.add_child(flat)
	var back := ColorRect.new()
	back.color = Color(0.09, 0.1, 0.13)
	back.size = Vector2(1600, 900)
	flat.add_child(back)
	var label := _word()
	flat.add_child(label)
	for i in STYLES.size():
		var line := Flames2D.new()
		line.style = load("res://addons/fire_kit/styles/%s.tres" % STYLES[i])
		line.position = Vector2(110 + i * 185, 250)
		flat.add_child(line)
		var ring := Flames2D.new()
		ring.style = line.style
		ring.shape = FlameFluid.Shape.RING
		ring.width = 100.0
		ring.thickness = 8.0
		ring.flame_height = 50.0
		ring.lit = 0.65
		ring.unlit = 0.3
		ring.unlit_gaps = 0.5
		ring.position = Vector2(110 + i * 185, 400)
		flat.add_child(ring)
	for i in 2:
		var word := Flames2D.new()
		word.style = load("res://addons/fire_kit/styles/%s.tres" % ["campfire", "crimson"][i])
		word.shape = FlameFluid.Shape.IMAGE
		word.image = label.get_texture()
		word.width = 420.0
		word.flame_height = 70.0
		word.position = Vector2(300 + i * 530, 570)
		flat.add_child(word)
	await _play(seconds)
	root.get_texture().get_image().save_png(_folder.path_join("look_2d.png"))
	print("LOOK DONE (%s)" % RenderingServer.get_current_rendering_method())
	quit()


func _fire(name: String) -> Flames3D:
	var fire := Flames3D.new()
	fire.style = load("res://addons/fire_kit/styles/%s.tres" % name)
	return fire


# "FIRE" in white on nothing.
func _word() -> SubViewport:
	var view := SubViewport.new()
	view.size = Vector2i(420, 120)
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var text := Label.new()
	text.text = "FIRE"
	text.add_theme_font_size_override(&"font_size", 110)
	text.size = view.size
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	view.add_child(text)
	return view


func _build_world(world: Node3D) -> void:
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(0.16, 0.19, 0.24)
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color(0.4, 0.44, 0.55)
	environment.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.environment.glow_enabled = true
	world.add_child(environment)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	(ground.mesh as PlaneMesh).size = Vector2(30.0, 30.0)
	world.add_child(ground)
	for i in 3:
		var body := MeshInstance3D.new()
		body.mesh = CapsuleMesh.new()
		body.position = Vector3(-2.5 + i * 2.5, 1.0, -2.4)
		world.add_child(body)
		var fire := _fire(["campfire", "crimson", "shadow"][i])
		fire.shape = FlameFluid.Shape.BODIES
		fire.lit = [1.0, 1.0, 0.5][i]
		body.add_child(fire)
	var camera := Camera3D.new()
	camera.fov = 45.0
	world.add_child(camera)
	camera.look_at_from_position(Vector3(0.0, 2.2, 6.6), Vector3(0.0, 1.55, 0.0))


# Drawn by hand: macOS stops drawing a window that another one covers.
func _play(seconds: float) -> void:
	var spent := 0.0
	while spent < seconds:
		await process_frame
		RenderingServer.force_draw(false, 1.0 / 60.0)
		spent += minf(root.get_process_delta_time(), 0.034)
