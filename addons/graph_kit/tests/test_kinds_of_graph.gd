extends "res://addons/graph_kit/tests/graph_test.gd"

## Graphs of very different games, to be sure that nothing is made for only one of them.


func test_dialogue() -> void:
	# No positions, one way, a line that repeats and one that only opens when the player knows something.
	var talk := LinkGraph.new()
	var hello := talk.add_point(Vector2.ZERO, "Hello.")
	var trade := talk.add_point(Vector2.ZERO, "Look at this.")
	var secret := talk.add_point(Vector2.ZERO, "Not so loud!")
	var bye := talk.add_point(Vector2.ZERO, "Bye.")
	talk.add_link(hello, trade, true, "What do you sell?")
	talk.add_link(trade, trade, true, "Show me again.")
	talk.add_link(trade, bye, true, "Thanks.")
	var ask := talk.add_link(hello, secret, true, "I know who you are.")
	talk.close(ask)
	check(talk.neighbors_of(hello) == ([trade] as Array[int]), "one answer: %s" % [talk.neighbors_of(hello)])
	talk.open(ask)
	check(talk.neighbors_of(hello).size() == 2, "and two later")
	check(trade in talk.neighbors_of(trade), "it can repeat")
	check(talk.can_reach(hello, bye) and not talk.can_reach(bye, hello), "there is no way back")
	var answers := talk.exits_of(hello).map(func(link: int) -> String: return talk.link_data[link])
	check(answers == ["What do you sell?", "I know who you are."], "with their words: %s" % [answers])
	talk.add_link(hello, trade, true, "Show me what you have.")
	check(talk.exits_of(hello).size() == 3, "two answers can lead to the same line")
	check(talk.exits_of(bye).is_empty(), "and the end has none")


func test_tree() -> void:
	var family := LinkGraph.new()
	var root := family.add_point()
	for child in 3:
		var son := family.add_point()
		family.add_link(root, son, true)
		for grandchild in 2:
			family.add_link(son, family.add_point(), true)
	check(family.distances_from(root).values().count(2.0) == 6, "six grandchildren")
	check(
		family.links().all(func(link: int) -> bool: return not family.can_close(link)), "every link of a tree matters"
	)


func test_roads_that_cost() -> void:
	var roads := LinkGraph.new()
	for city in 3:
		roads.add_point(Vector2(city * 10, 0))
	roads.add_link(0, 2, false, {"toll": 9.0})
	roads.add_link(0, 1, false, {"toll": 1.0})
	roads.add_link(1, 2, false, {"toll": 2.0})
	var toll := func(link: int) -> float: return roads.link_data[link]["toll"]
	check(roads.find_path(0, 2) == ([0, 2] as Array[int]), "the fewest links")
	check(roads.find_path(0, 2, toll) == ([0, 1, 2] as Array[int]), "the cheapest: %s" % [roads.find_path(0, 2, toll)])
	check(roads.distances_from(0, toll)[2] == 3.0, "and what it costs")
	roads.set_line(0, [Vector2(0, 0), Vector2(10, 30), Vector2(20, 0)])
	check(roads.find_path(0, 2, roads.length_of) == ([0, 1, 2] as Array[int]), "the shortest")


func test_two_links_between_the_same_points() -> void:
	var river := LinkGraph.new()
	river.add_point()
	river.add_point(Vector2(10, 0))
	var bridge := river.add_link(0, 1)
	var ferry := river.add_link(0, 1)
	check(river.neighbors_of(0) == ([1] as Array[int]), "one neighbor")
	check(river.can_close(bridge), "the ferry is left")
	river.close(bridge)
	check(river.can_reach(0, 1) and river.links_of(0) == ([bridge, ferry] as Array[int]), "still joined")
	river.close(ferry)
	check(not river.can_reach(0, 1), "now they are not")
	check(river.link_between(0, 1) != -1, "but something joins them")


func test_the_link_you_would_take() -> void:
	var river := LinkGraph.new()
	river.add_point()
	river.add_point(Vector2(10, 0))
	var bridge := river.add_link(0, 1, false, 5.0)
	var ferry := river.add_link(0, 1, false, 2.0)
	var price := func(link: int) -> float: return river.link_data[link]
	check(river.link_between(0, 1, price) == ferry, "the cheapest")
	river.close(ferry)
	check(river.link_between(0, 1, price) == bridge, "the open one")
	var streets := LinkGraph.new()
	streets.add_point()
	streets.add_point()
	var back := streets.add_link(1, 0, true)
	var there := streets.add_link(0, 1, true)
	check(streets.link_between(0, 1) == there and streets.link_between(1, 0) == back, "the one that goes that way")


func test_a_loop() -> void:
	var graph := LinkGraph.new()
	graph.add_point()
	var loop := graph.add_link(0, 0, true)
	graph.set_line(loop, [Vector2(0, 0), Vector2(5, 5), Vector2(-5, 5), Vector2(0, 0)])
	check(graph.line_of(loop, 0)[1] == Vector2(5, 5), "it is not turned around")


func test_one_way_streets() -> void:
	var ring := LinkGraph.new()
	for corner in 4:
		ring.add_point()
	for corner in 4:
		ring.add_link(corner, (corner + 1) % 4, true)
	check(ring.is_whole() and ring.find_path(0, 3).size() == 4, "the long way around")
	var back := ring.add_link(3, 0)
	check(ring.find_path(0, 3).size() == 2, "two ways: straight there")
	check(ring.can_close(back), "it can close: the long way is left")
	ring.close(2)
	check(ring.can_reach(0, 3), "there is still the other one")
	check(not ring.can_close(back), "and now it is the only one")


func test_not_whole() -> void:
	var islands := LinkGraph.new()
	for point in 4:
		islands.add_point()
	islands.add_link(0, 1)
	islands.add_link(2, 3)
	check(not islands.is_whole() and islands.can_reach(2, 3) and not islands.can_reach(0, 2), "two pieces")
