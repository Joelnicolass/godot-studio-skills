extends "res://addons/graph_kit/tests/graph_test.gd"

## The three nodes and the minimal example.

const MINIMAL := preload("res://addons/graph_kit/examples/minimal/minimal.tscn")


func test_minimal_plays() -> void:
	var scene := MINIMAL.instantiate()
	tree.root.add_child(scene)
	var world := scene.get_node(^"%World") as LinkGraph3D
	var map := scene.get_node(^"%Map") as LinkGraphMap
	var first := world.graph
	check(first.points().size() == 20 and first.closed_links().size() == 4, "the graph of the inspector")
	check(map.graph == first and map.path.size() > 1, "and the corner shows it")
	var closed := first.closed_links()
	(scene.get_node(^"%Change") as Button).pressed.emit()
	check(first.closed_links() != closed, "Change moves one")
	(scene.get_node(^"%New") as Button).pressed.emit()
	await tree.process_frame
	check(world.graph != first and map.graph == world.graph, "New makes another")
	scene.queue_free()
	await tree.process_frame


func test_copies_in_3d() -> void:
	var world := LinkGraph3D.new()
	world.points = 0
	world.point_scene = _scene(Node3D.new(), "")
	world.link_scene = _scene(Node3D.new(), "")
	tree.root.add_child(world)
	check(world.graph == null, "points 0: it waits for the code")
	world.graph = square()
	await tree.process_frame
	var copies := world.get_child(0, true).get_children()
	check(copies.size() == 8, "one per point and one per link, with no script: %d" % copies.size())
	check((copies[2] as Node3D).position == Vector3(10, 0, 10), "a point in its position")
	var link := copies[5] as Node3D
	check(link.position.is_equal_approx(Vector3(10, 0, 5)), "a link in its middle: %s" % link.position)
	check(link.basis.x.is_equal_approx(Vector3(0, 0, 1)), "along it: %s" % link.basis.x)
	check(world.line_of(1)[1].is_equal_approx(Vector2(5, 0)), "seen from its copy: %s" % [world.line_of(1)])
	var ahead := link.transform * Vector3(5, 0, 0)
	check(ahead.is_equal_approx(Vector3(10, 0, 10)), "which is the end of the link: %s" % ahead)
	world.queue_free()
	await tree.process_frame


func test_copies_in_2d() -> void:
	var world := LinkGraph2D.new()
	world.points = 0
	world.point_scene = _scene(Node2D.new(), "")
	world.link_scene = _scene(Node2D.new(), "")
	tree.root.add_child(world)
	world.graph = square()
	await tree.process_frame
	var copies := world.get_child(0, true).get_children()
	var link := copies[5] as Node2D
	check(copies.size() == 8 and (copies[2] as Node2D).position == Vector2(10, 10), "a point in its position")
	check(link.position.is_equal_approx(Vector2(10, 5)) and is_equal_approx(link.rotation, PI / 2.0), "a link along it")
	world.queue_free()
	await tree.process_frame


func test_copies_follow_the_graph() -> void:
	var world := LinkGraph3D.new()
	var code := "var is_open := false\nvar seen := -1\n"
	code += "func build(_map: LinkGraph3D, number: int) -> void:\n\tseen = number"
	world.link_scene = _scene(Node3D.new(), code)
	var graph := square()
	graph.close(2)
	world.graph = graph
	tree.root.add_child(world)
	check(world.graph == graph, "yours stays, whatever the inspector says")
	var copies := world.get_child(0, true).get_children()
	check(copies[3].get(&"seen") == 3, "it knows its number")
	check(copies[0].get(&"is_open") and not copies[2].get(&"is_open"), "each one starts as its link")
	graph.open(2)
	check(copies[2].get(&"is_open"), "and follows it")
	graph.remove_link(0)
	await tree.process_frame
	check(world.get_child(0, true).get_child_count() == 3, "one less")
	world.graph = square()
	check(graph.changed.get_connections().is_empty(), "it leaves the graph before")
	world.queue_free()
	await tree.process_frame


func test_yours_and_the_inspector() -> void:
	for world: Node in [LinkGraph2D.new(), LinkGraph3D.new()]:
		tree.root.add_child(world)
		var mine := square()
		world.set(&"link_width", 2.0)
		world.set(&"graph", mine)
		await tree.process_frame
		check(world.get(&"graph") == mine, "yours stays when the inspector changed in the same frame")
		var walls: Array[PackedVector2Array] = world.call(&"sides_of", 0)
		check(is_equal_approx(walls[0][0].distance_to(walls[1][0]), 2.0), "and uses the width of the inspector")
		world.set(&"spacing", 50.0)
		await tree.process_frame
		check(world.get(&"graph") == mine, "and when it changes later")
		world.queue_free()
		await tree.process_frame


func test_the_luck_of_the_node() -> void:
	for world: Node in [LinkGraph2D.new(), LinkGraph3D.new()]:
		tree.root.add_child(world)
		var first: Dictionary = world.get(&"graph").to_dict()
		world.call(&"rebuild")
		check(world.get(&"graph").to_dict() == first, "the same graph until something changes")
		world.set(&"points", 21)
		await tree.process_frame
		world.set(&"points", 20)
		await tree.process_frame
		check(world.get(&"graph").to_dict() == first, "the same seed, the same graph")
		check(world.get(&"graph").rng == world.get(&"rng"), "and its changes come from the same place")
		world.set(&"rng_seed", 0)
		await tree.process_frame
		var one: Dictionary = world.get(&"graph").to_dict()
		world.set(&"rng_seed", 0)
		await tree.process_frame
		check(world.get(&"graph").to_dict() != one, "0: another one each time")
		var match_rng := seeded(5)
		world.set(&"rng", match_rng)
		await tree.process_frame
		var graph: LinkGraph = world.get(&"graph")
		check(graph.rng == match_rng and world.get(&"rng") == match_rng, "yours when you assign it")
		world.set(&"rng_seed", 9)
		await tree.process_frame
		check(world.get(&"graph") == graph and world.get(&"rng") == match_rng, "and the seed leaves it alone")
		world.queue_free()
		await tree.process_frame


func test_no_points() -> void:
	var world := LinkGraph3D.new()
	world.link_scene = _scene(Node3D.new(), "")
	tree.root.add_child(world)
	# Not a number: a lambda would count in its own copy of it.
	var heard: Array[bool] = []
	world.rebuilt.connect(func() -> void: heard.append(true))
	world.points = 0
	await tree.process_frame
	check(world.graph == null and world.get_child(0, true).get_child_count() == 0, "points 0 takes it down")
	check(heard.size() == 1, "and says so")
	world.graph = square()
	world.graph = null
	await tree.process_frame
	check(world.get_child(0, true).get_child_count() == 0 and heard.size() == 2, "and null too")
	world.queue_free()
	await tree.process_frame


func test_changes_out_of_the_tree() -> void:
	var world := LinkGraph3D.new()
	var code := "@onready var root := get_tree().root\nvar had := false\n"
	code += "func build(_map: LinkGraph3D, _number: int) -> void:\n\thad = root != null"
	world.link_scene = _scene(Node3D.new(), code)
	tree.root.add_child(world)
	tree.root.remove_child(world)
	world.graph = square()
	await tree.process_frame
	tree.root.add_child(world)
	await tree.process_frame
	var copies := world.get_child(0, true).get_children()
	check(copies.size() == 4 and copies[0].get(&"had"), "build runs when the copy is ready")
	world.queue_free()
	await tree.process_frame


func test_map_fits() -> void:
	var map := LinkGraphMap.new()
	map.size = Vector2(300, 200)
	map.graph = LinkGraph.organic(25, 10.0, seeded(2))
	var inside := true
	for point in map.graph.points():
		inside = inside and Rect2(Vector2.ZERO, map.size).has_point(map.to_map(map.graph.position_of(point)))
	check(inside, "every point is inside the control")
	var old := map.graph
	map.graph = null
	check(old.changed.get_connections().is_empty(), "it leaves the graph before")
	map.free()


# A scene with only `root` and a script with this code; none: no script.
func _scene(root: Node, code: String) -> PackedScene:
	if code != "":
		var script := GDScript.new()
		script.source_code = "extends %s\n%s" % [root.get_class(), code]
		script.reload()
		root.set_script(script)
	var scene := PackedScene.new()
	scene.pack(root)
	root.free()
	return scene
