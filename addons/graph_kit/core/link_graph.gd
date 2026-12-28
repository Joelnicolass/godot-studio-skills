# gdlint: disable=max-public-methods
class_name LinkGraph
extends RefCounted

## Points joined by links: rooms and doors, cities and roads, the lines of a dialogue, a skill tree. A link goes both
## ways or only one, and it can open and close while the game runs.
##
##     var graph := LinkGraph.new()
##     var inn := graph.add_point(Vector2(0, 0))
##     var port := graph.add_point(Vector2(50, 0))
##     var road := graph.add_link(inn, port)
##     graph.find_path(inn, port)   # [inn, port]
##     graph.close(road)
##     graph.find_path(inn, port)   # []
##
## Or a whole one with a single call: `LinkGraph.organic(20, 10.0, rng)`, `LinkGraph.grid(5, 4, 10.0)`.
##
## Points and links are numbers, which are never used again after you remove one. Positions are optional: a dialogue
## does not need them. It is plain data, with no nodes: `LinkGraph2D` and `LinkGraph3D` put it in a scene.

## `link` is open now.
signal link_opened(link: int)
## `link` is closed now.
signal link_closed(link: int)
## A point or a link was added, removed or moved.
signal changed

## What `change_one` returns when nothing could change.
const NOTHING := Vector2i(-1, -1)

## Whatever your game keeps about each point, by its number.
var point_data := {}
## Whatever your game keeps about each link, by its number.
var link_data := {}
## `can_close` says no when a point would be left with fewer ways out than this.
var min_exits := 1
## Where `close_some` and `change_one` get their luck: your match's, or one with a seed of its own. `organic` leaves
## here the one you gave it. Without one, those two are an error and change nothing.
var rng: RandomNumberGenerator

var _positions: Dictionary[int, Vector2] = {}
var _links: Dictionary[int, Link] = {}
var _links_of: Dictionary[int, Array] = {}
var _next_point := 0
var _next_link := 0

# ---- Make one with a single call ----


## `count` points at random around the origin, no two closer than `spacing`, each one joined to its neighbors. The links
## never cross and every point can be reached. The luck comes from `with_rng`: the same seed gives the same graph.
static func organic(count: int, spacing: float, with_rng: RandomNumberGenerator) -> LinkGraph:
	if with_rng == null:
		push_error("LinkGraph.organic: it needs an rng")
		return LinkGraph.new()
	var graph := from_positions(LinkLayout.scatter(count, spacing, with_rng))
	graph.rng = with_rng
	return graph


## A grid with a point every `spacing`, from the origin to the right and down, each one joined to its four sides.
static func grid(columns: int, rows: int, spacing: float) -> LinkGraph:
	var graph := LinkGraph.new()
	for row in rows:
		for column in columns:
			var point := graph.add_point(Vector2(column, row) * spacing)
			if column > 0:
				graph.add_link(point - 1, point)
			if row > 0:
				graph.add_link(point - columns, point)
	return graph


## A point in each of `positions`, joined to its neighbors as in `organic`.
static func from_positions(positions: PackedVector2Array) -> LinkGraph:
	var graph := LinkGraph.new()
	for at in positions:
		graph.add_point(at)
	for pair in LinkLayout.neighbors(positions):
		graph.add_link(pair.x, pair.y)
	return graph


# ---- Add and remove ----


## Adds a point and returns its number. `data` goes to `point_data`.
func add_point(at := Vector2.ZERO, data: Variant = null) -> int:
	var point := _next_point
	_next_point += 1
	_positions[point] = at
	_links_of[point] = []
	point_data[point] = data
	changed.emit()
	return point


## Joins two points and returns the number of the link. With `one_way` it only goes from `from` to `to`. `data` goes to
## `link_data`.
func add_link(from: int, to: int, one_way := false, data: Variant = null) -> int:
	if not has_point(from) or not has_point(to):
		push_error("LinkGraph.add_link: there is no point %d or no point %d" % [from, to])
		return -1
	var link := _next_link
	_next_link += 1
	_put_link(link, Link.new(from, to, one_way))
	link_data[link] = data
	changed.emit()
	return link


## Removes `point` and all its links.
func remove_point(point: int) -> void:
	if not has_point(point):
		push_error("LinkGraph.remove_point: there is no point %d" % point)
		return
	for link in links_of(point):
		remove_link(link)
	_positions.erase(point)
	_links_of.erase(point)
	point_data.erase(point)
	changed.emit()


## Removes `link`. To bring it back later, `close` it instead.
func remove_link(link: int) -> void:
	if not _links.has(link):
		push_error("LinkGraph.remove_link: there is no link %d" % link)
		return
	_links_of[_links[link].from].erase(link)
	_links_of[_links[link].to].erase(link)
	_links.erase(link)
	link_data.erase(link)
	changed.emit()


## Moves `point`. Its links are straight again.
func move_point(point: int, to: Vector2) -> void:
	_positions[point] = to
	for link in links_of(point):
		_links[link].line = PackedVector2Array()
	changed.emit()


## Makes `link` go through the points of `line`, both ends included; empty, straight again. `LinkCurves.bend` does it
## for the whole graph.
func set_line(link: int, line: PackedVector2Array) -> void:
	_links[link].line = line
	changed.emit()


# ---- Open and close ----


## Opens `link`.
func open(link: int) -> void:
	if not is_open(link):
		_links[link].is_open = true
		link_opened.emit(link)


## Closes `link`, whatever it cuts: ask `can_close` first if that matters.
func close(link: int) -> void:
	if is_open(link):
		_links[link].is_open = false
		link_closed.emit(link)


## True when `link` can close without cutting anything off: there is another way between its ends, and they keep
## `min_exits` ways out.
func can_close(link: int) -> bool:
	var ends := ends_of(link)
	if not is_open(link):
		return false
	if exits_of(ends.x).size() <= min_exits:
		return false
	if not is_one_way(link) and exits_of(ends.y).size() <= min_exits:
		return false
	_links[link].is_open = false
	var can := can_reach(ends.x, ends.y) and (is_one_way(link) or can_reach(ends.y, ends.x))
	_links[link].is_open = true
	return can


## Closes up to `count` links at random, only the ones that `can_close`, and returns how many it closed. `weight` says
## how likely each one is, as a `func(link: int) -> float`: 2 is twice as likely as 1, and 0 is never. It needs `rng`.
func close_some(count: int, weight := Callable()) -> int:
	var closed := 0
	if not _has_rng("close_some"):
		return closed
	while closed < count:
		var found := NOTHING.x
		for link in _shuffled(open_links(), weight):
			if can_close(link):
				found = link
				break
		if found == NOTHING.x:
			break
		close(found)
		closed += 1
	return closed


## Closes a link and opens another, at random and without cutting anything off. Returns the one that closed (x) and the
## one that opened (y), or `NOTHING`. `weight` is as in `close_some`. It needs `rng`.
func change_one(weight := Callable()) -> Vector2i:
	if not _has_rng("change_one"):
		return NOTHING
	var to_close := _shuffled(open_links(), weight)
	for opening in _shuffled(closed_links(), weight):
		# It opens first: that can let another one close that could not before.
		_links[opening].is_open = true
		for closing in to_close:
			if can_close(closing):
				link_opened.emit(opening)
				close(closing)
				return Vector2i(closing, opening)
		_links[opening].is_open = false
	return NOTHING


# ---- Look at it ----


## Every point.
func points() -> Array[int]:
	return _positions.keys()


## Every link, open or closed.
func links() -> Array[int]:
	return _links.keys()


## Every open link.
func open_links() -> Array[int]:
	return links().filter(is_open)


## Every closed link.
func closed_links() -> Array[int]:
	return links().filter(func(link: int) -> bool: return not is_open(link))


## True when `point` is in the graph.
func has_point(point: int) -> bool:
	return _positions.has(point)


## Where `point` is.
func position_of(point: int) -> Vector2:
	return _positions[point]


## Every link that starts or ends in `point`, open or closed.
func links_of(point: int) -> Array[int]:
	return Array(_links_of[point], TYPE_INT, &"", null)


## The open links you can leave `point` by: the doors of a room, the answers of a dialogue.
func exits_of(point: int) -> Array[int]:
	var exits: Array[int] = []
	for link in links_of(point):
		if is_open(link) and (not is_one_way(link) or _links[link].from == point):
			exits.append(link)
	return exits


## The points you can go to from `point` over one open link.
func neighbors_of(point: int) -> Array[int]:
	var neighbors: Array[int] = []
	for link in exits_of(point):
		if other_end(link, point) not in neighbors:
			neighbors.append(other_end(link, point))
	return neighbors


## The two points of `link`: from (x) and to (y).
func ends_of(link: int) -> Vector2i:
	return Vector2i(_links[link].from, _links[link].to)


## The point at the other end of `link`, seen from `point`.
func other_end(link: int, point: int) -> int:
	return _links[link].to if _links[link].from == point else _links[link].from


## The link to go from `from` to `to`: an open one if there is, and among several the one that costs least, as in
## `find_path`. If you cannot go that way, any link that joins them; -1 when there is none.
func link_between(from: int, to: int, cost := Callable()) -> int:
	var best := -1
	var least := INF
	for link in exits_of(from):
		var costs: float = cost.call(link) if cost.is_valid() else 1.0
		if other_end(link, from) == to and costs < least:
			best = link
			least = costs
	if best == -1:
		for link in links_of(from):
			if other_end(link, from) == to:
				return link
	return best


## True when `link` is open.
func is_open(link: int) -> bool:
	return _links[link].is_open


## True when `link` only goes from its first point to its second one.
func is_one_way(link: int) -> bool:
	return _links[link].one_way


## The positions `link` goes through: its two ends, and what is between them if it is not straight. It starts at the
## point `from`, or at its first one if you do not say.
func line_of(link: int, from := -1) -> PackedVector2Array:
	var line := _links[link].line.duplicate()
	if line.is_empty():
		line = [_positions[_links[link].from], _positions[_links[link].to]]
	if from == _links[link].to and from != _links[link].from:
		line.reverse()
	return line


## How long `link` is.
func length_of(link: int) -> float:
	var line := line_of(link)
	var length := 0.0
	for i in range(1, line.size()):
		length += line[i - 1].distance_to(line[i])
	return length


## The point closest to `at`; -1 when there are none.
func nearest_point(at: Vector2) -> int:
	var nearest := -1
	for point in _positions:
		if nearest == -1 or at.distance_to(_positions[point]) < at.distance_to(_positions[nearest]):
			nearest = point
	return nearest


## The link closest to `at`, open or closed; -1 when there are none.
func nearest_link(at: Vector2) -> int:
	var nearest := -1
	var least := INF
	for link in _links:
		var line := line_of(link)
		for i in range(1, line.size()):
			var away := at.distance_to(Geometry2D.get_closest_point_to_segment(at, line[i - 1], line[i]))
			if away < least:
				least = away
				nearest = link
	return nearest


# ---- Find the way ----


## The points of the best way from `from` to `to` over open links, both included. Empty when there is none. The best is
## the one with the fewest links, or the one that costs least if you say what each link costs, with a
## `func(link: int) -> float`: `graph.find_path(a, b, graph.length_of)` is the shortest one.
func find_path(from: int, to: int, cost := Callable()) -> Array[int]:
	var came_from: Dictionary[int, int] = {}
	if not _search(from, cost, came_from).has(to):
		return []
	var path: Array[int] = [to]
	while path[-1] != from:
		path.append(came_from[path[-1]])
	path.reverse()
	return path


## How far each point is from `from`: how many links, or how much they cost, as in `find_path`. The points that cannot
## be reached are not in it.
func distances_from(from: int, cost := Callable()) -> Dictionary[int, float]:
	return _search(from, cost, {})


## True when there is some way from `from` to `to`.
func can_reach(from: int, to: int) -> bool:
	return to in _reached_from(from, false)


## True when every point can be reached from every other one.
func is_whole() -> bool:
	if _positions.is_empty():
		return true
	var first := points()[0]
	var count := _positions.size()
	return _reached_from(first, false).size() == count and _reached_from(first, true).size() == count


# ---- Save it ----


## The whole graph as plain data that survives JSON, if your `point_data` and `link_data` do. The `rng` is not in it: it
## is your match's, so save its `seed` and its `state` with the rest of the match.
func to_dict() -> Dictionary:
	var saved_points: Array[Dictionary] = []
	for point in _positions:
		var at := _positions[point]
		saved_points.append({"id": point, "at": [at.x, at.y], "data": point_data.get(point)})
	var saved_links: Array[Dictionary] = []
	for id in _links:
		var link := _links[id]
		var line: Array[float] = []
		for at in link.line:
			line.append_array([at.x, at.y])
		(
			saved_links
			. append(
				{
					"id": id,
					"from": link.from,
					"to": link.to,
					"one_way": link.one_way,
					"open": link.is_open,
					"line": line,
					"data": link_data.get(id),
				}
			)
		)
	return {
		"points": saved_points,
		"links": saved_links,
		"next": [_next_point, _next_link],
		"min_exits": min_exits,
	}


## The graph saved with `to_dict`, with the `rng` it goes on with.
static func from_dict(saved: Dictionary, with_rng: RandomNumberGenerator = null) -> LinkGraph:
	var graph := LinkGraph.new()
	graph.rng = with_rng
	for point: Dictionary in saved["points"]:
		var id := int(point["id"])
		graph._positions[id] = Vector2(point["at"][0], point["at"][1])
		graph._links_of[id] = []
		graph.point_data[id] = point["data"]
	for link: Dictionary in saved["links"]:
		var id := int(link["id"])
		var made := Link.new(int(link["from"]), int(link["to"]), link["one_way"])
		made.is_open = link["open"]
		for i in range(0, link["line"].size(), 2):
			made.line.append(Vector2(link["line"][i], link["line"][i + 1]))
		graph._put_link(id, made)
		graph.link_data[id] = link["data"]
	graph._next_point = int(saved["next"][0])
	graph._next_link = int(saved["next"][1])
	graph.min_exits = int(saved["min_exits"])
	return graph


# ---- Inside ----


func _has_rng(caller: String) -> bool:
	if rng == null:
		push_error("LinkGraph.%s: give the graph an rng first (graph.rng = your match's)" % caller)
	return rng != null


func _put_link(id: int, link: Link) -> void:
	_links[id] = link
	_links_of[link.from].append(id)
	if link.to != link.from:
		_links_of[link.to].append(id)


func _reached_from(from: int, backwards: bool) -> Array[int]:
	var reached: Array[int] = [from]
	var is_reached: Dictionary[int, bool] = {from: true}
	for here in reached:
		for id: int in _links_of[here]:
			var link := _links[id]
			var start := link.to if backwards else link.from
			var next := other_end(id, here)
			if link.is_open and (start == here or not link.one_way) and not is_reached.has(next):
				is_reached[next] = true
				reached.append(next)
	return reached


# Dijkstra: how far each point is, and in `came_from` the one before it on the best way.
func _search(from: int, cost: Callable, came_from: Dictionary[int, int]) -> Dictionary[int, float]:
	var done: Dictionary[int, float] = {}
	var waiting: Dictionary[int, float] = {from: 0.0}
	while not waiting.is_empty():
		var here: int = waiting.keys()[0]
		for point in waiting:
			if waiting[point] < waiting[here]:
				here = point
		done[here] = waiting[here]
		waiting.erase(here)
		for id: int in _links_of[here]:
			var link := _links[id]
			var next := other_end(id, here)
			if not link.is_open or (link.one_way and link.from != here) or done.has(next):
				continue
			var far: float = done[here] + (cost.call(id) if cost.is_valid() else 1.0)
			if far < waiting.get(next, INF):
				waiting[next] = far
				came_from[next] = here
	return done


# `some` links at random, the ones that weigh more likely to come first. The ones that weigh 0 are left out.
func _shuffled(some: Array[int], weight: Callable) -> Array[int]:
	var order: Dictionary[int, float] = {}
	for link in some:
		var heavy: float = weight.call(link) if weight.is_valid() else 1.0
		if heavy > 0.0:
			order[link] = -log(maxf(rng.randf(), 1e-9)) / heavy
	var shuffled := order.keys()
	shuffled.sort_custom(func(a: int, b: int) -> bool: return order[a] < order[b])
	return shuffled


class Link:
	var from: int
	var to: int
	var one_way: bool
	var is_open := true
	# Empty: straight.
	var line := PackedVector2Array()

	func _init(start: int, end: int, only_one_way: bool) -> void:
		from = start
		to = end
		one_way = only_one_way
