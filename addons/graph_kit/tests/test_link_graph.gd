extends "res://addons/graph_kit/tests/graph_test.gd"

## The graph as data: what joins what, what opens and closes, and the ways through it.


func test_points_and_links() -> void:
	var graph := square()
	check(graph.points() == ([0, 1, 2, 3] as Array[int]) and graph.links().size() == 4, "four of each")
	check(graph.ends_of(1) == Vector2i(1, 2), "ends in the order given")
	check(graph.other_end(1, 1) == 2 and graph.other_end(1, 2) == 1, "the other end, from both")
	check(graph.links_of(0) == ([0, 3] as Array[int]), "links of a point: %s" % [graph.links_of(0)])
	check(graph.neighbors_of(0) == ([1, 3] as Array[int]), "neighbors: %s" % [graph.neighbors_of(0)])
	check(graph.link_between(2, 1) == 1 and graph.link_between(0, 2) == -1, "link between")
	check(graph.length_of(0) == 10.0, "length")


func test_lines() -> void:
	var graph := square()
	check(graph.line_of(0) == PackedVector2Array([Vector2(0, 0), Vector2(10, 0)]), "straight")
	graph.set_line(0, [Vector2(0, 0), Vector2(5, -5), Vector2(10, 0)])
	check(graph.line_of(0, 1)[0] == Vector2(10, 0) and graph.line_of(0, 0)[0] == Vector2.ZERO, "from either end")
	check(graph.line_of(0).size() == 3 and graph.length_of(0) > 14.0, "with a corner")
	graph.move_point(1, Vector2(20, 0))
	check(graph.line_of(0) == PackedVector2Array([Vector2(0, 0), Vector2(20, 0)]), "moving a point makes it straight")


func test_remove() -> void:
	var graph := square()
	graph.remove_point(1)
	check(graph.points() == ([0, 2, 3] as Array[int]), "the point is gone")
	check(graph.links() == ([2, 3] as Array[int]), "and its links: %s" % [graph.links()])
	check(graph.add_point() == 4 and graph.add_link(0, 2) == 4, "numbers are not used again")
	graph.remove_link(4)
	check(graph.link_between(0, 2) == -1 and graph.links_of(0) == ([3] as Array[int]), "a link alone")


func test_open_and_close() -> void:
	var graph := square()
	var log: Array[String] = []
	graph.link_opened.connect(func(link: int) -> void: log.append("open %d" % link))
	graph.link_closed.connect(func(link: int) -> void: log.append("close %d" % link))
	graph.close(0)
	graph.close(0)
	check(graph.closed_links() == ([0] as Array[int]) and graph.open_links().size() == 3, "closed")
	graph.open(0)
	graph.open(0)
	check(graph.is_open(0), "open")
	check(log == (["close 0", "open 0"] as Array[String]), "one signal per change: %s" % [log])


func test_can_close() -> void:
	var graph := square()
	check(graph.can_close(0), "a square survives one")
	graph.close(0)
	check(not graph.can_close(0), "it is closed already")
	check(not graph.can_close(1) and graph.is_open(1), "the second would cut")
	graph.close(1)
	check(not graph.is_open(1) and not graph.is_whole(), "but `close` does what you say")
	var picky := square()
	picky.min_exits = 2
	check(not picky.can_close(0), "each point keeps two ways out")


func test_change_one() -> void:
	var graph := square()
	check(graph.change_one() == LinkGraph.NOTHING, "nothing closed to open")
	graph.close(0)
	var changed := graph.change_one()
	check(changed.y == 0 and changed.x > 0, "one closes because the other opens: %s" % changed)
	check(graph.closed_links() == ([changed.x] as Array[int]) and graph.is_whole(), "one closed, and whole")
	check(graph.change_one(func(_link: int) -> float: return 0.0) == LinkGraph.NOTHING, "weight 0 never changes")


func test_hundreds_of_changes() -> void:
	for graph_seed in 5:
		var graph := LinkGraph.organic(25, 10.0, seeded(graph_seed))
		check(graph.close_some(6) == 6, "seed %d: closes 6" % graph_seed)
		var good := true
		for turn in 100:
			good = good and graph.change_one() != LinkGraph.NOTHING
			good = good and graph.is_whole() and graph.closed_links().size() == 6
		check(good, "seed %d: whole after each change" % graph_seed)


func test_weight() -> void:
	var heavy := 0
	var graph := square()
	for turn in 300:
		graph.close_some(1, func(link: int) -> float: return 9.0 if link == 0 else 1.0)
		heavy += int(not graph.is_open(0))
		graph.open(graph.closed_links()[0])
	check(heavy > 190 and heavy < 260, "9 against 1, 1 and 1 is about 225 of 300: %d" % heavy)


func test_ways() -> void:
	var graph := square()
	graph.close(0)
	check(graph.find_path(0, 1) == ([0, 3, 2, 1] as Array[int]), "around: %s" % [graph.find_path(0, 1)])
	check(graph.find_path(2, 2) == ([2] as Array[int]), "to itself")
	check(graph.distances_from(0) == ({0: 0.0, 3: 1.0, 2: 2.0, 1: 3.0} as Dictionary[int, float]), "how many links")
	var alone := graph.add_point(Vector2(50, 50))
	check(graph.find_path(0, alone).is_empty() and not graph.distances_from(0).has(alone), "no way")
	check(not graph.can_reach(0, alone) and not graph.is_whole(), "not whole")


func test_nearest() -> void:
	var graph := square()
	check(graph.nearest_point(Vector2(9, 2)) == 1 and graph.nearest_link(Vector2(5, 8)) == 2, "nearest")
	check(LinkGraph.new().nearest_point(Vector2.ZERO) == -1, "of nothing")


func test_save() -> void:
	var graph := LinkGraph.organic(12, 40.0, seeded(3))
	LinkCurves.bend(graph, 10.0, 3.0)
	graph.remove_point(4)
	graph.add_link(0, 1, true, {"toll": 5.5})
	graph.point_data[2] = "inn"
	graph.close_some(2)
	var text := JSON.stringify(graph.to_dict(), "", true, true)
	var saved: Dictionary = JSON.parse_string(text)
	var match_rng := seeded()
	match_rng.seed = graph.rng.seed
	match_rng.state = graph.rng.state
	var copy := LinkGraph.from_dict(saved, match_rng)
	check(JSON.stringify(copy.to_dict(), "", true, true) == text, "the same after JSON")
	check(copy.point_data[2] == "inn" and copy.link_data[copy.links()[-1]]["toll"] == 5.5, "with its data")
	check(copy.change_one() == graph.change_one(), "and the next change is the same")
	check(copy.add_point() == graph.add_point(), "and the next number")


func test_without_luck() -> void:
	# The kit never makes a generator of its own: whoever has none is told, and nothing changes.
	var graph := LinkGraph.grid(3, 3, 10.0)
	check(graph.rng == null, "a grid needs none")
	graph.close(0)
	check(graph.close_some(2) == 0 and graph.change_one() == LinkGraph.NOTHING, "nothing changes")
	check(graph.closed_links() == ([0] as Array[int]), "only the one closed by hand")
	graph.rng = seeded(3)
	check(graph.close_some(2) == 2, "and with one it does")
