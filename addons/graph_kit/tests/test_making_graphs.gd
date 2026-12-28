extends "res://addons/graph_kit/tests/graph_test.gd"

## Whole graphs from one call, and their curves.

const RADIUS := 13.0
const WIDTH := 3.2
const SPACING := 36.0


func test_organic() -> void:
	for graph_seed in 20:
		var graph := LinkGraph.organic(30, 10.0, seeded(graph_seed))
		var closest := INF
		for a in graph.points():
			for b in a:
				closest = minf(closest, graph.position_of(a).distance_to(graph.position_of(b)))
		check(graph.points().size() == 30 and closest >= 9.999, "seed %d: closest %.2f" % [graph_seed, closest])
		check(graph.is_whole(), "seed %d: whole" % graph_seed)


func test_tiny() -> void:
	for count in 4:
		var graph := LinkGraph.organic(count, 10.0, seeded())
		check(graph.points().size() == count and graph.is_whole(), "%d points" % count)


func test_same_seed() -> void:
	var first := LinkGraph.organic(20, 10.0, seeded(7)).to_dict()
	check(first == LinkGraph.organic(20, 10.0, seeded(7)).to_dict(), "the same")
	check(first != LinkGraph.organic(20, 10.0, seeded(8)).to_dict(), "another")
	var match_rng := seeded(7)
	var graph := LinkGraph.organic(20, 10.0, match_rng)
	check(graph.rng == match_rng and graph.to_dict() == first, "and it goes on with the one it was given")


func test_grid() -> void:
	var graph := LinkGraph.grid(4, 3, 10.0)
	check(graph.points().size() == 12 and graph.links().size() == 17, "17 sides and no diagonals")
	check(graph.position_of(5) == Vector2(10, 10), "row by row")
	check(graph.neighbors_of(5).size() == 4, "four sides")
	check(LinkGraph.grid(40, 40, 1.0).links().size() == 3120, "a big one")


func test_curves_never_touch() -> void:
	var hidden := 0
	var count := 0
	for graph_seed in 8:
		var graph := LinkGraph.organic(25, SPACING, seeded(graph_seed))
		for link in LinkCurves.bend(graph, RADIUS, WIDTH):
			graph.remove_link(link)
		for link in graph.links():
			count += 1
			hidden += int(LinkCurves.hides(graph.line_of(link), WIDTH, RADIUS))
		check(_touching(graph) == "", "seed %d: %s" % [graph_seed, _touching(graph)])
	check(hidden > count * 0.9, "most of them hide the other end: %d of %d" % [hidden, count])


func test_wide_links_do_not_touch_at_the_mouths() -> void:
	# As wide as half a point: two that leave it side by side would merge before they part.
	for graph_seed in 4:
		var graph := LinkGraph.organic(20, 42.0, seeded(graph_seed))
		for link in LinkCurves.bend(graph, RADIUS, 6.0):
			graph.remove_link(link)
		check(_touching(graph, 6.0) == "", "seed %d: %s" % [graph_seed, _touching(graph, 6.0)])


func test_curves_of_a_grid() -> void:
	var graph := LinkGraph.grid(4, 4, 40.0)
	var without_room := LinkCurves.bend(graph, RADIUS, WIDTH)
	check(without_room.size() < 6, "most of them fit: %s" % [without_room])
	check(without_room.all(func(link: int) -> bool: return graph.line_of(link).size() == 2), "the others are straight")


func test_sides_start_on_the_edge() -> void:
	var graph := LinkGraph.organic(12, SPACING, seeded(2))
	LinkCurves.bend(graph, RADIUS, WIDTH)
	for link in graph.links():
		var ends := graph.ends_of(link)
		for side in LinkCurves.sides(graph.line_of(link), WIDTH, RADIUS):
			var start := side[0].distance_to(graph.position_of(ends.x))
			var end := side[-1].distance_to(graph.position_of(ends.y))
			check(absf(start - RADIUS) < 0.01 and absf(end - RADIUS) < 0.01, "link %d: %.2f, %.2f" % [link, start, end])


func test_sides_of_a_straight_line() -> void:
	var sides := LinkCurves.sides([Vector2(0, 0), Vector2(10, 0)], 2.0)
	check(sides[0].size() == 2 and absf(sides[0][0].y - sides[1][0].y) == 2.0, "two walls: %s" % [sides])
	check(not LinkCurves.hides([Vector2(0, 0), Vector2(10, 0)], 2.0), "and nothing hidden")


func test_sides_of_a_line_of_yours() -> void:
	var line := PackedVector2Array([Vector2(0, 0), Vector2(5, 0), Vector2(10, 5), Vector2(15, 5), Vector2(20, 0)])
	var sides := LinkCurves.sides(line, 2.0)
	check(sides[0].size() == 5 and sides[1].size() == 5, "whole, however many points it has: %d" % sides[0].size())
	check(sides[0][0].distance_to(sides[1][0]) == 2.0, "and as wide as you say")


func test_small_points() -> void:
	# Points smaller than the links are wide: the curves still fit, and no link is lost.
	for radius: float in [0.0, 0.5, 1.0]:
		var graph := LinkGraph.organic(20, 10.0, seeded(1))
		var count := graph.links().size()
		var without_room := LinkCurves.bend(graph, radius, 1.0)
		check(without_room.size() < count * 0.2, "radius %.1f: %d of %d" % [radius, without_room.size(), count])
		check(graph.links().size() == count, "and nobody removes them")


func test_links_that_cross() -> void:
	# In a cross there is no way without touching: one is curved, or both, and the other is told.
	var graph := LinkGraph.new()
	for at: Vector2 in [Vector2(0, 0), Vector2(100, 100), Vector2(100, 0), Vector2(0, 100)]:
		graph.add_point(at)
	graph.add_link(0, 1)
	graph.add_link(2, 3)
	check(LinkCurves.bend(graph, 5.0, 1.0).size() == 1, "one has no room")
	# Long links, much longer than wide.
	for graph_seed in 6:
		var wide := LinkGraph.organic(25, 100.0, seeded(graph_seed))
		var without_room := LinkCurves.bend(wide, 5.0, 2.0)
		for link in wide.links():
			for other in link:
				if link in without_room or other in without_room:
					continue
				check(not _lines_cross(wide, link, other), "seed %d: %d crosses %d" % [graph_seed, link, other])


func test_positions_together() -> void:
	var apart: PackedVector2Array = [Vector2(0, 0), Vector2(0, 1), Vector2(100, 0.5)]
	check(LinkGraph.from_positions(apart).is_whole(), "two next to each other")
	var same: PackedVector2Array = [Vector2(0, 0), Vector2(0, 0), Vector2(0, 0), Vector2(50, 0)]
	check(LinkGraph.from_positions(same).is_whole(), "and even on the same spot")


# The lines of two links cross away from the points where they meet.
func _lines_cross(graph: LinkGraph, link: int, other: int) -> bool:
	var a := graph.line_of(link).slice(1, -1)
	var b := graph.line_of(other).slice(1, -1)
	for i in range(1, a.size()):
		for j in range(1, b.size()):
			if Geometry2D.segment_intersects_segment(a[i - 1], a[i], b[j - 1], b[j]) != null:
				return true
	return false


# What touches what, in words. Empty: nothing.
func _touching(graph: LinkGraph, width := WIDTH) -> String:
	for link in graph.links():
		var ends := graph.ends_of(link)
		for at in graph.line_of(link).slice(1, -1):
			for point in graph.points():
				var least := RADIUS - 0.4 if point == ends.x or point == ends.y else RADIUS + width * 0.5
				if at.distance_to(graph.position_of(point)) < least:
					return "link %d touches point %d" % [link, point]
		for other in graph.links():
			if other < link and _cross(graph, link, other, width):
				return "link %d touches link %d" % [link, other]
	return ""


func _cross(graph: LinkGraph, link: int, other: int, width: float) -> bool:
	for a in LinkCurves.sides(graph.line_of(link), width, RADIUS):
		for b in LinkCurves.sides(graph.line_of(other), width, RADIUS):
			for i in range(1, a.size()):
				for j in range(1, b.size()):
					if Geometry2D.segment_intersects_segment(a[i - 1], a[i], b[j - 1], b[j]) != null:
						return true
	return false
