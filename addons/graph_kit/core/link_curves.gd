class_name LinkCurves
extends RefCounted

## Turns the straight links of a graph into curved ones with a width: trails, corridors, rivers. One call does it:
##
##     LinkCurves.bend(graph, 5.0, 2.0)   # points 5 in radius, links 2 wide
##
## Each link leaves its two points through a mouth moved to one side, and a smooth curve joins the mouths. It takes the
## gentlest curve that hides one point from the other, without coming close to another point or link. If none hides it,
## it takes the gentlest one with room. Links that leave the same point only touch next to it, if it is small.

# How far a mouth can move around its point, away from the straight line.
const _TURNS_DEG: Array[int] = [-65, -55, -45, -35, -25, -15, 0, 15, 25, 35, 45, 55, 65]
const _STEPS := 14
# From this many widths of radius on, a point has room for its links to leave it without touching.
const _ROOMY := 1.5
# How many positions across each mouth are tried to see through.
const _EYES := 5


## Bends every link of `graph`, for points of `radius` and links of `width`. Returns the links that had no room for any
## curve: they are left straight, whatever they touch, and it is up to you to keep them or remove them.
static func bend(graph: LinkGraph, radius: float, width: float) -> Array[int]:
	var without_room: Array[int] = []
	var turns := _turns()
	# What the next ones cannot touch: away from the points, and from their very edge if they are big.
	var made: Array[PackedVector2Array] = []
	var mouths: Array[PackedVector2Array] = []
	for link in graph.links():
		var ends := graph.ends_of(link)
		if graph.position_of(ends.x) == graph.position_of(ends.y):
			continue
		var line := _find_curve(graph, link, turns, made, mouths, radius, width)
		graph.set_line(link, line)
		made.append(_between_points(graph.line_of(link), radius, width))
		if _is_roomy(radius, width):
			mouths.append(_between_edges(graph.line_of(link), radius, width))
		if line.is_empty():
			without_room.append(link)
	return without_room


## The left and the right side of a line of `width`: where the walls of a corridor or the banks of a river go. With the
## `radius` of its two points, the sides start and end on their edge instead of in their center.
static func sides(line: PackedVector2Array, width: float, radius := 0.0) -> Array[PackedVector2Array]:
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var edge := _edge(radius, width)
	var trail := _cut(line, edge)
	trail.reverse()
	trail = _cut(trail, edge)
	trail.reverse()
	for i in trail.size():
		var along := trail[maxi(i - 1, 0)].direction_to(trail[mini(i + 1, trail.size() - 1)])
		# On the edge of a point it looks straight at its center, so both corners are on the edge.
		if edge > 0.0 and i == 0:
			along = line[0].direction_to(trail[0])
		elif edge > 0.0 and i == trail.size() - 1:
			along = trail[-1].direction_to(line[-1])
		left.append(trail[i] + along.orthogonal() * width * 0.5)
		right.append(trail[i] - along.orthogonal() * width * 0.5)
	return [left, right]


## True when a line of `width` hides one point from the other, both of `radius`: no straight look goes through it.
static func hides(line: PackedVector2Array, width: float, radius := 0.0) -> bool:
	var walls := sides(line, width, radius)
	var left := walls[0]
	var right := walls[1]
	for i in _EYES:
		for j in _EYES:
			var eye := left[0].lerp(right[0], float(i) / (_EYES - 1))
			var seen := left[-1].lerp(right[-1], float(j) / (_EYES - 1))
			if not _crosses(eye, seen, left) and not _crosses(eye, seen, right):
				return false
	return true


static func _find_curve(
	graph: LinkGraph,
	link: int,
	turns: Array[Vector2i],
	made: Array[PackedVector2Array],
	mouths: Array[PackedVector2Array],
	radius: float,
	width: float
) -> PackedVector2Array:
	var ends := graph.ends_of(link)
	var from := graph.position_of(ends.x)
	var to := graph.position_of(ends.y)
	# Only what is around can be in the way.
	var middle := (from + to) * 0.5
	var around := from.distance_to(to) + radius * 2.0
	var points := PackedVector2Array()
	for point in graph.points():
		if point != ends.x and point != ends.y and graph.position_of(point).distance_to(middle) < around:
			points.append(graph.position_of(point))
	var is_around := func(line: PackedVector2Array) -> bool: return _box(line).grow(around).has_point(middle)
	var others := made.filter(is_around)
	var other_mouths := mouths.filter(is_around)
	# Which side goes first depends on the link, so they do not all bend alike.
	var side := 1 if (ends.x + ends.y) % 2 == 0 else -1
	var gentlest := PackedVector2Array()
	for turn in turns:
		var curve := _curve(from, to, turn * side, radius, width)
		if not _is_smooth(curve, width) or not _is_clear(curve, points, radius, width):
			continue
		if not _is_apart(_between_points(curve, radius, width), others, width * 1.4):
			continue
		if not other_mouths.is_empty() and not _is_apart(_between_edges(curve, radius, width), other_mouths, width):
			continue
		if hides(curve, width, radius):
			return curve
		if gentlest.is_empty():
			gentlest = curve
	return gentlest


# Every pair of turns, one per mouth, the gentlest first.
static func _turns() -> Array[Vector2i]:
	var turns: Array[Vector2i] = []
	for a in _TURNS_DEG:
		for b in _TURNS_DEG:
			turns.append(Vector2i(a, b))
	turns.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.length_squared() < b.length_squared())
	return turns


static func _curve(from: Vector2, to: Vector2, turn: Vector2i, radius: float, width: float) -> PackedVector2Array:
	var out := from.direction_to(to).rotated(deg_to_rad(turn.x))
	var back := to.direction_to(from).rotated(deg_to_rad(turn.y))
	var edge := _edge(radius, width)
	var start := from + out * edge
	var end := to + back * edge
	var reach := start.distance_to(end) * 0.45
	var points := PackedVector2Array([from])
	for i in _STEPS + 1:
		points.append(start.bezier_interpolate(start + out * reach, end + back * reach, end, float(i) / _STEPS))
	points.append(to)
	return points


# A corner too sharp would fold the inner side.
static func _is_smooth(curve: PackedVector2Array, width: float) -> bool:
	for i in range(2, curve.size() - 2):
		var turned := absf((curve[i] - curve[i - 1]).angle_to(curve[i + 1] - curve[i]))
		if curve[i].distance_to(curve[i + 1]) < turned * width * 0.8:
			return false
	return true


# True when the curve does not come close to any of `points`, nor back to its own two.
static func _is_clear(curve: PackedVector2Array, points: PackedVector2Array, radius: float, width: float) -> bool:
	for i in range(2, curve.size() - 1):
		for point in points:
			var nearest := Geometry2D.get_closest_point_to_segment(point, curve[i - 1], curve[i])
			if nearest.distance_to(point) < radius + width:
				return false
	# From its own two it has to move away little by little.
	var edge := _edge(radius, width) - width * 0.1
	for i in range(1, curve.size() - 1):
		if curve[i].distance_to(curve[0]) < edge + minf(width, curve[1].distance_to(curve[i]) * 0.4):
			return false
		if curve[i].distance_to(curve[-1]) < edge + minf(width, curve[-2].distance_to(curve[i]) * 0.4):
			return false
	return true


# True when `line` is at least at `least` from all of `others`.
static func _is_apart(line: PackedVector2Array, others: Array[PackedVector2Array], least: float) -> bool:
	var box := _box(line).grow(least)
	for other in others:
		if not box.intersects(_box(other), true):
			continue
		for i in range(1, line.size()):
			var bit := _box(line.slice(i - 1, i + 1)).grow(least)
			for j in range(1, other.size()):
				if not bit.intersects(_box(other.slice(j - 1, j + 1)), true):
					continue
				var nearest := Geometry2D.get_closest_points_between_segments(
					line[i - 1], line[i], other[j - 1], other[j]
				)
				if nearest[0].distance_to(nearest[1]) < least:
					return false
	return true


# The rectangle around a line.
static func _box(line: PackedVector2Array) -> Rect2:
	var box := Rect2(line[0], Vector2.ZERO)
	for at in line:
		box = box.expand(at)
	return box


# `line` without the ends where it cannot help touching the other links of the same point.
static func _between_points(line: PackedVector2Array, radius: float, width: float) -> PackedVector2Array:
	return _cut_both(line, maxf(_edge(radius, width), width * 3.0))


# `line` from the edge of one of its points to the edge of the other.
static func _between_edges(line: PackedVector2Array, radius: float, width: float) -> PackedVector2Array:
	return _cut_both(line, _edge(radius, width))


static func _is_roomy(radius: float, width: float) -> bool:
	return _edge(radius, width) >= width * _ROOMY


static func _cut_both(line: PackedVector2Array, away: float) -> PackedVector2Array:
	var cut := _cut(line, away)
	cut.reverse()
	return _cut(cut, away)


# `line` from where it gets `away` from its start.
static func _cut(line: PackedVector2Array, away: float) -> PackedVector2Array:
	for i in range(1, line.size()):
		var before := line[0].distance_to(line[i - 1])
		var after := line[0].distance_to(line[i])
		if after >= away - 0.001:
			var start := line[i]
			if after > before:
				start = line[i - 1].lerp(line[i], clampf((away - before) / (after - before), 0.0, 1.0))
			var rest := PackedVector2Array([start])
			for at in line.slice(i):
				if at.distance_to(rest[-1]) > 0.001:
					rest.append(at)
			return rest
	return PackedVector2Array([line[-1]])


# How far from the center of a point the middle of a mouth is: its corners are the ones on the edge.
static func _edge(radius: float, width: float) -> float:
	return sqrt(maxf(0.0, radius * radius - width * width * 0.25))


# The first and last bits of a wall do not count: a look along the mouth itself would always touch them.
static func _crosses(from: Vector2, to: Vector2, wall: PackedVector2Array) -> bool:
	for i in range(2, wall.size() - 1):
		if Geometry2D.segment_intersects_segment(from, to, wall[i - 1], wall[i]) != null:
			return true
	return false
