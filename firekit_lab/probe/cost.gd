extends SceneTree

## What a fire costs: frames drawn one after another without showing them (macOS would hold the window to the screen's
## pace), with none and with `COPIES` of each kind, each one drawing a step in every frame. Prints the milliseconds that
## each one adds. The big one fills half the height of the picture.
##   godot --path firekit_lab --resolution 1600x900 --script res://probe/cost.gd [--rendering-method forward_plus]

const COPIES := 4
const FRAMES := 60

var _none := 0.0


func _initialize() -> void:
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	root.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.5, 0.0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var camera := Camera3D.new()
	camera.position = Vector3(0.0, 1.0, 6.0)
	root.add_child(camera)
	for i in COPIES:
		var body := MeshInstance3D.new()
		body.mesh = CapsuleMesh.new()
		body.position = Vector3(-3.0 + i * 2.0, 0.0, -1.0)
		body.add_to_group(&"bodies")
		root.add_child(body)
	for i in 20:
		await process_frame
	_frame_ms([])
	_none = _frame_ms([])
	print("none: %.2f ms a frame, %d x %d" % [_none, root.size.x, root.size.y])
	var small := {"width": 0.6, "flame_height": 0.8}
	await _measure("campfire, 256", small)
	await _measure("campfire, 128", small.merged({"resolution": 128}))
	await _measure("ring, 512", {"shape": FlameFluid.Shape.RING, "width": 1.6, "flame_height": 0.6, "resolution": 512})
	await _measure("big, 256", {"width": 2.0, "flame_height": 2.0})
	await _measure("bodies, 256", {"shape": FlameFluid.Shape.BODIES, "flame_height": 0.8})
	quit()


func _measure(what: String, values: Dictionary) -> void:
	var fires: Array[Node] = []
	var bodies := get_nodes_in_group(&"bodies")
	for i in COPIES:
		var fire := Flames3D.new()
		for key: String in values:
			fire.set(key, values[key])
		if fire.shape == FlameFluid.Shape.BODIES:
			bodies[i].add_child(fire)
		else:
			fire.position = Vector3(-3.0 + i * 2.0, 0.0, 0.0)
			root.add_child(fire)
		fires.append(fire)
	for i in 10:
		await process_frame
	_frame_ms(fires)
	print("%s: %.2f ms each" % [what, (_frame_ms(fires) - _none) / COPIES])
	for fire in fires:
		fire.free()


func _frame_ms(fires: Array[Node]) -> float:
	var start := Time.get_ticks_usec()
	for i in FRAMES:
		for fire in fires:
			fire.call(&"_process", 1.0 / 60.0)
		RenderingServer.force_draw(false, 0.0)
	# Waits for the GPU to be done with them.
	root.get_texture().get_image()
	return (Time.get_ticks_usec() - start) / 1000.0 / FRAMES
