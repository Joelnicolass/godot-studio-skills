extends "res://addons/jiggle_kit/tests/jiggle_test.gd"

## The minimal example runs as a person would see it: the walker's hat and ears bend their own copies as it walks,
## the hat stays out of the head, each landing and a click shake the jelly.

const EXAMPLE := "res://addons/jiggle_kit/examples/minimal/minimal.tscn"


func test_minimal_runs() -> void:
	var scene := (load(EXAMPLE) as PackedScene).instantiate() as Node3D
	tree.root.add_child(scene)
	var jiggles: Array[Jiggle3D] = []
	for node in scene.find_children("*", "Jiggle3D", true, false):
		jiggles.append(node as Jiggle3D)
	check(jiggles.size() == 4, "four Jiggle3D: hat, two ears, jelly (%d)" % jiggles.size())
	for jiggle in jiggles:
		check(
			jiggle._get_configuration_warnings().is_empty(),
			"%s has no warning: %s" % [jiggle.name, jiggle._get_configuration_warnings()]
		)
		check(jiggle.is_processing(), "%s runs" % jiggle.name)
	var hat := scene.find_child("Hat", true, false) as Jiggle3D
	var ear := scene.find_child("EarLeft", true, false) as Jiggle3D
	var jelly := scene.find_child("Jelly", true, false) as Jiggle3D
	var head_ball := scene.find_child("HeadBall", true, false) as JiggleSphere3D
	check(ear.held_side == Jiggle3D.HeldSide.TOP, "the ears hang: held at the top")
	check(hat.colliders.size() == 1 and hat.colliders[0] == head_ball, "the hat keeps out of the head ball")
	var crown := hat.mesh_list()[0].get_surface_override_material(0) as ShaderMaterial
	var stem := hat.mesh_list()[1].get_surface_override_material(0) as ShaderMaterial
	check(crown != null and stem != null and crown != stem, "the hat's two meshes bend copies of their own")
	var ear_copy := ear.mesh_list()[0].get_surface_override_material(0)
	var other_ear := (
		(scene.find_child("EarRight", true, false) as Jiggle3D).mesh_list()[0].get_surface_override_material(0)
	)
	check(ear_copy != other_ear, "the ears share a mesh and a material in the file, not a copy")
	var hat_peak := 0.0
	var jelly_peak := 0.0
	var deepest := INF
	for i in 150:
		await tree.process_frame
		hat_peak = maxf(hat_peak, written_offset(crown))
		jelly_peak = maxf(
			jelly_peak, written_offset(jelly.mesh_list()[0].get_surface_override_material(0) as ShaderMaterial)
		)
		var center := head_ball.world_center()
		var to_world := hat.lattice_to_world()
		for p in hat.lattice.count():
			# A part that rests inside the ball may stay as deep as it rests: how much deeper did it go?
			var allowed := minf((to_world * hat.lattice.rest_of(p)).distance_to(center), head_ball.world_radius())
			deepest = minf(deepest, hat.lattice.position_of(p).distance_to(center) - allowed)
	check(hat_peak > 0.02, "walking, the hat bends: %f" % hat_peak)
	check(hat_peak < hat.profile.max_offset_m, "within its cap: %f" % hat_peak)
	check(deepest >= -0.001, "no part of the hat goes deeper into the head ball than it rests: %f" % deepest)
	check(jelly_peak > 0.001, "a landing shakes the jelly: %f" % jelly_peak)
	# A click on the jelly, where the camera sees it.
	var camera := scene.find_child("Camera3D", true, false) as Camera3D
	var cube := jelly.mesh_list()[0]
	var before := jelly.lattice.max_speed()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = camera.unproject_position(cube.global_transform * cube.get_aabb().get_center())
	scene._unhandled_input(click)
	check(
		jelly.lattice.max_speed() > before + 0.5,
		"a click pokes the jelly: %f -> %f m/s" % [before, jelly.lattice.max_speed()]
	)
	scene.queue_free()
	await tree.process_frame
