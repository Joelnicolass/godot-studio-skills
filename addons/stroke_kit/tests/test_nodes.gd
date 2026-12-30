extends "res://addons/stroke_kit/tests/stroke_test.gd"

## Stroke3D and Stroke2D as a game uses them: play, two places, something to follow, and nothing left behind.


func test_at_rest_there_is_nothing() -> void:
	var stroke := stroke_in_tree()
	await frames(2)
	check(stroke.get_child_count(true) == 0, "no node of its own until it plays")
	check(not stroke.is_processing(), "and no process")
	stroke.free()


func test_it_plays_and_goes() -> void:
	for stroke: Node in [stroke_in_tree(), stroke_2d_in_tree()]:
		var said: Array[String] = []
		stroke.connect(&"struck", func() -> void: said.append("struck"))
		stroke.connect(&"finished", func() -> void: said.append("finished"))
		stroke.call(&"play")
		await frames(1)
		var run: StrokeRun = stroke.get(&"run")
		run.step(0.15)
		await frames(2)
		check(run.is_on() and stroke.is_processing(), "it is on")
		check(shown_by(stroke, &"head") == run.head, "the shader has its head")
		check(shown_by(stroke, &"line_count") >= 2, "and its line")
		run.step(1.0)
		await frames(2)
		check(said == ["struck", "finished"], "it says so: %s" % [said])
		check(not stroke.is_processing(), "and rests")
		check(not _is_shown(stroke), "with nothing drawn")
		stroke.free()


func test_where_it_draws() -> void:
	var stroke := stroke_in_tree(func(s: Stroke3D) -> void: s.layer = -3)
	stroke.play()
	await frames(2)
	var layer := stroke.get_child(0, true) as CanvasLayer
	check(layer != null and layer.layer == -3, "over the picture: a canvas layer of its own")
	stroke.layer = 4
	check(layer.layer == 4, "that moves with `layer`")
	stroke.draws_on = Stroke3D.DrawsOn.WORLD
	await frames(2)
	var body := _child_of(stroke, "MeshInstance3D") as MeshInstance3D
	check(body != null and body.visible, "in the world: a mesh")
	check(_child_of(stroke, "CanvasLayer") == null, "and no layer")
	var box := body.global_transform * body.custom_aabb
	check(box.has_point(Vector3(-1, 0, 0)) and box.has_point(Vector3(1, 0, 0)), "Godot knows where it is: %s" % box)
	stroke.free()


func test_a_style_with_no_air_never_reads_the_picture() -> void:
	var stroke := stroke_in_tree()
	stroke.play()
	await frames(2)
	var material := ((stroke.get(&"_paints") as Array)[0] as Object).get(&"material") as ShaderMaterial
	check(material.shader.resource_path.ends_with("stroke_canvas.gdshader"), "it takes the shader that does not")
	stroke.style.air_drag = 0.3
	await frames(2)
	check(material.shader.resource_path.ends_with("stroke_canvas_air.gdshader"), "and the other when it bends")
	check(near(shown_by(stroke, &"air_drag"), 0.3), "with its new value")
	stroke.free()


func test_between_two_places() -> void:
	var stroke := stroke_in_tree(func(s: Stroke3D) -> void: s.position = Vector3(5, 5, 5))
	stroke.play_between(Vector3(-2, 1, 0), Vector3(3, 1, 0))
	await frames(2)
	var line: StrokeLine = stroke.get(&"_line")
	check(line.at(0.0).is_equal_approx(Vector3(-2, 1, 0)), "from one")
	check(line.at(1.0).is_equal_approx(Vector3(3, 1, 0)), "to the other")
	stroke.position = Vector3.ZERO
	await frames(2)
	line = stroke.get(&"_line")
	check(line.at(0.0).is_equal_approx(Vector3(-2, 1, 0)), "wherever the node goes")
	stroke.play()
	await frames(2)
	line = stroke.get(&"_line")
	check(line.at(0.0).is_equal_approx(Vector3(-1, 0, 0)), "play() takes it back to the node")
	stroke.free()
	var flat := stroke_2d_in_tree()
	flat.play_between(Vector2(10, 20), Vector2(300, 90))
	await frames(2)
	line = flat.get(&"_line")
	check(line.at(0.0).is_equal_approx(Vector3(10, 20, 0)), "2D: from one")
	check(line.at(1.0).is_equal_approx(Vector3(300, 90, 0)), "2D: to the other")
	flat.free()


func test_it_goes_with_the_node_or_stays() -> void:
	var stroke := stroke_in_tree(func(s: Stroke3D) -> void: s.style.stays_open = true)
	stroke.play()
	stroke.position.x = 3.0
	await frames(2)
	check((stroke.get(&"_line") as StrokeLine).at(0.0).is_equal_approx(Vector3(2, 0, 0)), "it goes with it")
	stroke.stays_behind = true
	stroke.play()
	stroke.position.x = 7.0
	await frames(2)
	check((stroke.get(&"_line") as StrokeLine).at(0.0).is_equal_approx(Vector3(2, 0, 0)), "or stays where it started")
	stroke.scale = Vector3.ONE * 2.0
	stroke.stays_behind = false
	await frames(2)
	check(near((stroke.get(&"_line") as StrokeLine).length(), 4.0), "the line takes the node's scale")
	var seen: PackedVector4Array = shown_by(stroke, &"line")
	stroke.scale = Vector3.ONE
	await frames(2)
	check(near(seen[1].z, (shown_by(stroke, &"line") as PackedVector4Array)[1].z), "the width does not")
	stroke.free()


func test_by_hand() -> void:
	var stroke := stroke_in_tree(func(s: Stroke3D) -> void: s.style.wave_push = 0.3)
	stroke.place_between(Vector3(0, 0, 0), Vector3(4, 0, 0))
	stroke.run.open()
	stroke.run.head = 0.25
	stroke.run.strike()
	stroke.run.step(0.01)
	await frames(2)
	var from: Vector3 = stroke.get(&"_wave_from")
	check(from.is_equal_approx(Vector3(1, 0, 0)), "the wave leaves from the head: %s" % from)
	check((shown_by(stroke, &"wave") as Vector4).z > 0.0, "and is seen")
	check(near(shown_by(stroke, &"head"), 0.25), "and the head is where it was put")
	stroke.close()
	stroke.run.step(1.0)
	await frames(2)
	check(not stroke.is_processing(), "closed")
	stroke.free()


func test_it_follows() -> void:
	var tip := Marker3D.new()
	tree.root.add_child(tip)
	var stroke := stroke_in_tree(
		func(s: Stroke3D) -> void:
			s.curve = null
			s.follows = tip
			s.trace_time = 10.0
	)
	stroke.tracing = true
	for i in 8:
		tip.position = Vector3(i * 0.2, 0.0, 0.0)
		await frames(1)
	await frames(1)
	var line: StrokeLine = stroke.get(&"_line")
	check(near(line.length(), 1.4, 0.21), "the line is the way it went (%s)" % line.length())
	check(stroke.run.head == 1.0, "with its head at the end")
	stroke.tracing = false
	var end := line.at(1.0)
	tip.position.x = 50.0
	await frames(1)
	check((stroke.get(&"_line") as StrokeLine).at(1.0).distance_to(end) < 0.3, "off: it stops following")
	stroke.run.step(1.0)
	await frames(2)
	check(not stroke.is_processing() and not _is_shown(stroke), "and closes")
	stroke.play()
	check(stroke.run.is_on(), "play() follows it for a beat")
	tip.free()
	await frames(2)
	check(stroke.run.is_closing() or not stroke.run.is_on(), "what it followed is gone: it closes")
	stroke.free()


func test_it_starts_and_goes_alone() -> void:
	var stroke := stroke_in_tree(
		func(s: Stroke3D) -> void:
			s.autoplay = true
			s.free_when_finished = true
	)
	check(stroke.run.is_on(), "autoplay")
	stroke.run.step(2.0)
	await frames(2)
	check(not is_instance_valid(stroke), "and it frees itself")


func test_played_before_it_is_in_the_scene() -> void:
	for stroke: Node in [Stroke3D.new(), Stroke2D.new()]:
		stroke.set(&"style", style_with())
		var is_flat := stroke is Stroke2D
		stroke.set(&"curve", StrokeShapes.flat(StrokeShapes.arc()) if is_flat else StrokeShapes.arc())
		stroke.call(&"play")
		see()
		tree.root.add_child(stroke)
		await frames(2)
		check(stroke.is_processing() and _is_shown(stroke), "%s goes on once it is" % stroke.get_class())
		stroke.free()


func test_hidden_or_with_no_strength() -> void:
	var stroke := stroke_in_tree(func(s: Stroke3D) -> void: s.style.stays_open = true)
	stroke.play()
	await frames(2)
	check(_is_shown(stroke), "it shows")
	stroke.visible = false
	await frames(2)
	check(not _is_shown(stroke), "not with its node hidden, though a canvas layer would")
	stroke.visible = true
	stroke.strength = 0.0
	await frames(2)
	check(not _is_shown(stroke), "nor with no strength")
	stroke.free()


func test_out_of_the_tree_and_back() -> void:
	var stroke := stroke_in_tree(func(s: Stroke3D) -> void: s.style.stays_open = true)
	stroke.play()
	await frames(2)
	tree.root.remove_child(stroke)
	await frames(1)
	tree.root.add_child(stroke)
	await frames(2)
	check(_is_shown(stroke), "it goes on")
	stroke.free()


func test_a_curve_changed_in_the_game() -> void:
	for stroke: Node in [stroke_in_tree(), stroke_2d_in_tree()]:
		(stroke.get(&"style") as StrokeStyle).stays_open = true
		stroke.call(&"play")
		await frames(2)
		var before := (stroke.get(&"_line") as StrokeLine).length()
		stroke.get(&"curve").call(&"set_point_position", 1, stroke.get(&"curve").call(&"get_point_position", 1) * 3.0)
		await frames(2)
		check((stroke.get(&"_line") as StrokeLine).length() > before * 1.5, "%s draws the new one" % stroke.get_class())
		stroke.free()


func test_warnings() -> void:
	var stroke := stroke_in_tree()
	check(stroke._get_configuration_warnings().is_empty(), "none when it is ready to play")
	stroke.style = null
	check(stroke._get_configuration_warnings().size() == 1, "no style")
	stroke.style = StrokeStyle.new()
	check(stroke._get_configuration_warnings().size() == 1, "a style that draws nothing")
	stroke.style = style_with()
	stroke.curve = null
	check(stroke._get_configuration_warnings().size() == 1, "no line")
	stroke.follows = stroke
	check(stroke._get_configuration_warnings().is_empty(), "something to follow is enough")
	stroke.style = StrokeStyle.new()
	stroke.style.air_drag = 0.4
	stroke.draws_on = Stroke3D.DrawsOn.WORLD
	var is_web := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	check(stroke._get_configuration_warnings().is_empty() != is_web, "air alone, in the World, on the web: nothing")
	stroke.free()


func _child_of(stroke: Node, type: String) -> Node:
	for child in stroke.get_children(true):
		if child.is_class(type) and not child.is_queued_for_deletion():
			return child
	return null


func _is_shown(stroke: Node) -> bool:
	if stroke is Stroke2D:
		var own := _child_of(stroke, "MeshInstance2D") as CanvasItem
		return own != null and own.visible
	var layer := _child_of(stroke, "CanvasLayer")
	return layer != null and (layer.get_child(0) as CanvasItem).visible
