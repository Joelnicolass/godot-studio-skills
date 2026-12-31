extends SceneTree

## Plants the example's grove again, after its trees are imported:
##   godot --headless --path treekit_lab --script res://tools/make_example_scene.gd

const HERE := "res://addons/tree_kit/examples/minimal/"
const GROUND_M := 160.0


func _initialize() -> void:
	await process_frame
	var top := Node3D.new()
	top.name = "Minimal"
	_add_air(top)
	_add_ground(top)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var trees := _group(top, "Trees")
	var taken: Array[Vector2] = []
	for title: String in ["round", "small", "round", "tall", "small", "round"]:
		for i in 6:
			_plant(trees, title, _free_spot(rng, taken, 4.0, 24.0, 5.0), rng)
	var bushes := _group(top, "Bushes")
	for i in 40:
		_plant(bushes, "bush", _free_spot(rng, taken, 5.0 if i < 8 else 18.0, 30.0, 1.6), rng)
	_add_walker(top)
	top.set_script(load(HERE + "minimal.gd"))
	var materials: Array[ShaderMaterial] = []
	for file: String in ["tree_bark", "tree_leaves", "bush_bark", "bush_leaves"]:
		materials.append(load(HERE + "trees/%s.tres" % file) as ShaderMaterial)
	top.set(&"materials", materials)
	for node in top.find_children("*", "", true, false):
		if node.owner == null:
			node.owner = top
	var scene := PackedScene.new()
	scene.pack(top)
	print("SAVED ", error_string(ResourceSaver.save(scene, HERE + "minimal.tscn")))
	top.free()
	quit()


func _group(top: Node3D, title: String) -> Node3D:
	var group := Node3D.new()
	group.name = title
	top.add_child(group)
	group.owner = top
	return group


# A place in a ring, away from the others and from the path where one starts.
func _free_spot(rng: RandomNumberGenerator, taken: Array[Vector2], from: float, to: float, apart: float) -> Vector2:
	for i in 400:
		var spot := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf_range(from * from, to * to))
		if absf(spot.x) < 1.8:
			continue
		if taken.all(func(other: Vector2) -> bool: return other.distance_to(spot) > apart):
			taken.append(spot)
			return spot
	return Vector2(to, to)


func _plant(group: Node3D, title: String, spot: Vector2, rng: RandomNumberGenerator) -> void:
	var tree := (load(HERE + "trees/%s.glb" % title) as PackedScene).instantiate() as Node3D
	tree.name = "%s%d" % [title.capitalize(), group.get_child_count() + 1]
	tree.position = Vector3(spot.x, 0.0, spot.y)
	tree.rotation.y = rng.randf() * TAU
	tree.scale = Vector3.ONE * rng.randf_range(0.85, 1.15)
	group.add_child(tree)
	tree.owner = group.owner


func _add_air(top: Node3D) -> void:
	var air := WorldEnvironment.new()
	air.name = "Air"
	var around := Environment.new()
	around.background_mode = Environment.BG_SKY
	around.sky = Sky.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(0.36, 0.5, 0.7)
	sky.sky_horizon_color = Color(0.72, 0.78, 0.82)
	sky.ground_horizon_color = sky.sky_horizon_color
	sky.ground_bottom_color = Color(0.2, 0.2, 0.14)
	around.sky.sky_material = sky
	around.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	around.fog_enabled = true
	around.fog_density = 0.008
	air.environment = around
	top.add_child(air)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-42.0, 150.0, 0.0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	top.add_child(sun)


func _add_ground(top: Node3D) -> void:
	var ground := StaticBody3D.new()
	ground.name = "Ground"
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	shape.shape = WorldBoundaryShape3D.new()
	var plane := MeshInstance3D.new()
	plane.name = "Plane"
	var mesh := PlaneMesh.new()
	mesh.size = Vector2.ONE * GROUND_M
	var earth := StandardMaterial3D.new()
	earth.albedo_color = Color(0.17, 0.19, 0.09)
	earth.roughness = 1.0
	mesh.material = earth
	plane.mesh = mesh
	ground.add_child(shape)
	ground.add_child(plane)
	top.add_child(ground)


func _add_walker(top: Node3D) -> void:
	var walker := CharacterBody3D.new()
	walker.name = "Walker"
	walker.position = Vector3(0.0, 0.92, 10.0)
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	var body := CapsuleShape3D.new()
	body.radius = 0.3
	body.height = 1.8
	shape.shape = body
	var camera := Camera3D.new()
	camera.name = "Camera"
	camera.position.y = 0.75
	camera.rotation.x = 0.1
	camera.fov = 70.0
	walker.add_child(shape)
	walker.add_child(camera)
	top.add_child(walker)
