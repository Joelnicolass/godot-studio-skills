extends RefCounted

## The work of GrassCrown.bake(): finds the cards of leaves of a mesh and the clumps they make, and
## writes to each vertex the normal of its clump and the light that gets in there. Use it through
## GrassCrown.
## 1. A card is the triangles joined by a corner in the same place. Leaves all joined in one piece
##    wider than a clump are taken corner by corner.
## 2. The clumps start where the leaves are densest, no two closer than SPACING of a clump, and move to
##    the middle of the leaves nearest to them. A clump with hardly any leaves joins the next one.
## 3. A leaf's normal goes out of its clump, leaning out of the crown around it (the leaves within a
##    few clumps, so a long hedge or two crowns in one mesh work too) and up a little.
## 4. The light gets darker with the clumps that stand above a point and outward from it.
## The same mesh gives the same crown every time: nothing here is random. It reads only where the
## triangles are, so baking a baked mesh again is baking the first one (its tangents, a rounding apart).

## Clumps across the crown's middle side when no size is asked for.
const CLUMPS_ACROSS := 4.0
## Two clumps are no closer than this (of a clump's size).
const SPACING := 0.7
## A clump with less than this of the average clump's leaves is not one.
const SMALLEST := 0.2
## What the leaves are gathered in to look for clumps (of a clump's size).
const LUMP := 0.25
## Half a clump against the spread of its leaves (their standard deviation), for leaves around a ball.
const WIDTH := 2.4
## A leaf's normal: out of its clump, out of the crown, and up.
const OUT_OF_CLUMP := 0.72
const OUT_OF_CROWN := 0.38
const UP := 0.22
## How far around a clump the crown reaches for it (clumps).
const CROWN_REACH := 2.0
## The clumps that take light from a point: how far from it (clump radii), and how much each one takes.
const SHADE: Array[Vector2] = [Vector2(0.55, 0.55), Vector2(1.2, 0.55), Vector2(2.2, 0.4), Vector2(3.6, 0.25)]
## The least light a leaf gets.
const DARKEST := 0.14
## The light is worked out at points this far apart (of a clump's size), and blended between them.
const LIGHT_STEP := 0.33

var clump_m := 0.0
## The clumps: their middle, their half size, the crown's middle around them, how much light they stop.
var centers := PackedVector3Array()

var _halves := PackedVector3Array()
var _around := PackedVector3Array()
var _solid := PackedFloat32Array()
var _near_clumps: Grid
## The light at the points it was asked at (_light_from).
var _light: Dictionary[Vector3i, float] = {}
## For each surface baked, its vertices whose card was turned (1).
var _turned: Array[PackedByteArray] = []


## Points in cells, to ask for the ones near a place without looking at them all.
class Grid:
	var cell_m: float
	var _cells: Dictionary[Vector3i, PackedInt32Array] = {}
	var _near: Dictionary[Vector3i, PackedInt32Array] = {}

	func _init(points: PackedVector3Array, size_m: float) -> void:
		cell_m = size_m
		for i in points.size():
			var cell := Vector3i((points[i] / cell_m).floor())
			if not _cells.has(cell):
				_cells[cell] = PackedInt32Array()
			_cells[cell].append(i)

	## The points in the cell of `at` and the ones around it: every one closer than cell_m is there.
	func near(at: Vector3) -> PackedInt32Array:
		var cell := Vector3i((at / cell_m).floor())
		if _near.has(cell):
			return _near[cell]
		var found := PackedInt32Array()
		for x in range(-1, 2):
			for y in range(-1, 2):
				for z in range(-1, 2):
					var next := cell + Vector3i(x, y, z)
					if _cells.has(next):
						found.append_array(_cells[next])
		_near[cell] = found
		return found


## The size of a clump for a crown that fills `box`.
static func clump_for(box: AABB) -> float:
	var sides := [box.size.x, box.size.y, box.size.z]
	sides.sort()
	return float(sides[1]) / CLUMPS_ACROSS


## `surfaces` (as Mesh.surface_get_arrays gives them, triangles) with their crown: normals, tangents
## and colours changed in place, and the triangles turned to show their front out of their clump.
## `size_m`: how wide a clump is; 0 takes clump_for(). False when there are no leaves in them.
func bake(surfaces: Array[Array], size_m: float) -> bool:
	var box := AABB()
	var first := true
	for arrays in surfaces:
		for vertex in arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array:
			box = AABB(vertex, Vector3.ZERO) if first else box.expand(vertex)
			first = false
	clump_m = size_m if size_m > 0.0 else clump_for(box)
	if first or clump_m <= 0.0:
		return false
	var all: Array[Cards] = []
	for arrays in surfaces:
		all.append(Cards.new(arrays, clump_m))
	_find_clumps(all)
	if centers.is_empty():
		return false
	for i in surfaces.size():
		_write(surfaces[i], all[i])
	return true


# Where the clumps are, how big, and how much light each one stops.
func _find_clumps(all: Array[Cards]) -> void:
	var lumps := _lumps_of(all)
	var middles: PackedVector3Array = lumps[0]
	var areas: PackedFloat32Array = lumps[1]
	_start(middles, areas)
	for _round in 3:
		_settle(middles, areas)
	_drop_small()
	_settle(middles, areas)
	if centers.is_empty():
		return
	var total := 0.0
	for area in _solid:
		total += area
	var wide := Grid.new(centers, clump_m * CROWN_REACH * 2.0)
	_around.resize(centers.size())
	for i in centers.size():
		var sum := Vector3.ZERO
		var weight := 0.0
		for other in wide.near(centers[i]):
			var far := centers[i].distance_to(centers[other]) / (clump_m * CROWN_REACH)
			var share := _solid[other] * exp(-0.5 * far * far)
			sum += centers[other] * share
			weight += share
		_around[i] = sum / weight
	for i in centers.size():
		_solid[i] = clampf(_solid[i] / (total / centers.size()), 0.0, 1.0)
	_near_clumps = Grid.new(centers, clump_m)


# The leaves gathered in cells: the middle and the area of the leaves of each one that has any.
func _lumps_of(all: Array[Cards]) -> Array:
	var index: Dictionary[Vector3i, int] = {}
	var middles := PackedVector3Array()
	var areas := PackedFloat32Array()
	for cards in all:
		for i in cards.middles.size():
			var area := cards.areas[i]
			if area <= 0.0:
				continue
			var cell := Vector3i((cards.middles[i] / (clump_m * LUMP)).floor())
			if not index.has(cell):
				index[cell] = middles.size()
				middles.append(Vector3.ZERO)
				areas.append(0.0)
			middles[index[cell]] += cards.middles[i] * area
			areas[index[cell]] += area
	for i in middles.size():
		middles[i] /= areas[i]
	return [middles, areas]


# The first clumps: the densest place, then the next one that is not in a clump already, and so on.
func _start(middles: PackedVector3Array, areas: PackedFloat32Array) -> void:
	var radius := clump_m * 0.5
	var grid := Grid.new(middles, radius)
	var order: Array[Vector2] = []
	for i in middles.size():
		var dense := 0.0
		for other in grid.near(middles[i]):
			var share := 1.0 - middles[i].distance_squared_to(middles[other]) / (radius * radius)
			if share > 0.0:
				dense += areas[other] * share * share
		order.append(Vector2(-dense, i))
	order.sort()
	var spacing := clump_m * SPACING
	var taken: Dictionary[Vector3i, PackedVector3Array] = {}
	for item in order:
		var at := middles[int(item.y)]
		var cell := Vector3i((at / spacing).floor())
		if _is_free(taken, cell, at, spacing):
			taken.get_or_add(cell, PackedVector3Array()).append(at)
			centers.append(at)


static func _is_free(
	taken: Dictionary[Vector3i, PackedVector3Array], cell: Vector3i, at: Vector3, spacing: float
) -> bool:
	for x in range(-1, 2):
		for y in range(-1, 2):
			for z in range(-1, 2):
				for center: Vector3 in taken.get(cell + Vector3i(x, y, z), PackedVector3Array()):
					if center.distance_squared_to(at) < spacing * spacing:
						return false
	return true


# Each clump goes to the middle of the leaves nearest to it, and takes their size and their area.
func _settle(middles: PackedVector3Array, areas: PackedFloat32Array) -> void:
	_near_clumps = Grid.new(centers, clump_m)
	var count := centers.size()
	var sums := PackedVector3Array()
	var squares := PackedVector3Array()
	sums.resize(count)
	squares.resize(count)
	_solid.resize(count)
	_solid.fill(0.0)
	for i in middles.size():
		var clump := nearest(middles[i])
		sums[clump] += middles[i] * areas[i]
		squares[clump] += middles[i] * middles[i] * areas[i]
		_solid[clump] += areas[i]
	_halves.resize(count)
	for i in count:
		if _solid[i] <= 0.0:
			continue
		centers[i] = sums[i] / _solid[i]
		var spread := (squares[i] / _solid[i] - centers[i] * centers[i]).max(Vector3.ZERO)
		var half := Vector3(sqrt(spread.x), sqrt(spread.y), sqrt(spread.z)) * WIDTH
		_halves[i] = half.clampf(clump_m * 0.3, clump_m * 0.9)


func _drop_small() -> void:
	var total := 0.0
	for area in _solid:
		total += area
	var kept := PackedVector3Array()
	for i in centers.size():
		if _solid[i] >= SMALLEST * total / centers.size():
			kept.append(centers[i])
	centers = kept


## The clump nearest to `at`.
func nearest(at: Vector3) -> int:
	var best := -1
	var best_d := INF
	for i in _near_clumps.near(at):
		var d := at.distance_squared_to(centers[i])
		if d < best_d:
			best_d = d
			best = i
	if best >= 0 and best_d <= clump_m * clump_m:
		return best
	# Leaves on their own, farther than a clump from any: whichever is nearest.
	for i in centers.size():
		var d := at.distance_squared_to(centers[i])
		if d < best_d:
			best_d = d
			best = i
	return best


# The crown of a surface: each vertex, by the clump of its card.
func _write(arrays: Array, cards: Cards) -> void:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var clump_of := PackedInt32Array()
	for middle in cards.middles:
		clump_of.append(nearest(middle))
	var normals := PackedVector3Array()
	normals.resize(vertices.size())
	var light := PackedFloat32Array()
	light.resize(vertices.size())
	for i in vertices.size():
		normals[i] = _normal(vertices[i], clump_of[cards.of_vertex[i]])
		light[i] = light_at(vertices[i])
	arrays[Mesh.ARRAY_NORMAL] = normals
	_write_tangents(arrays, normals)
	_write_colors(arrays, light)
	# A card shows its front out of its clump, so a material that turns the normal on the back of a
	# card (Godot's own) shows the clump's light on the side that is seen the most.
	var turned := PackedByteArray()
	for i in vertices.size():
		var card := cards.of_vertex[i]
		turned.append(1 if cards.fronts[card].dot(_normal(cards.middles[card], clump_of[card])) < 0.0 else 0)
	_turned.append(turned)
	arrays[Mesh.ARRAY_INDEX] = turn(_turned.size() - 1, Cards.corners_of(arrays))


## `corners` (triangles of the surface `surface` of the ones baked: its own, or a level of detail's)
## with the cards that showed their back out of their clump turned.
func turn(surface: int, corners: PackedInt32Array) -> PackedInt32Array:
	var turned := _turned[surface]
	for i in range(0, corners.size(), 3):
		if turned[corners[i]] == 1:
			var second := corners[i + 1]
			corners[i + 1] = corners[i + 2]
			corners[i + 2] = second
	return corners


func _normal(at: Vector3, clump: int) -> Vector3:
	var half := _halves[clump]
	var inside := (at - centers[clump]) / half
	# Out of a ball that fills the clump; in its very middle there is no such side.
	var out_of_clump := (inside / half).normalized() * minf(inside.length() * 2.0, 1.0)
	var out_of_crown := ((at - _around[clump]) / clump_m).limit_length(1.0)
	var normal := out_of_clump * OUT_OF_CLUMP + out_of_crown * OUT_OF_CROWN + Vector3.UP * UP
	return normal.normalized() if normal.length_squared() > 0.0001 else Vector3.UP


## The light that gets to `at`, 0..1.
func light_at(at: Vector3) -> float:
	var place := at / (clump_m * LIGHT_STEP)
	var low := place.floor()
	var part := place - low
	var cell := Vector3i(low)
	var sum := 0.0
	for x in 2:
		for y in 2:
			for z in 2:
				var corner := cell + Vector3i(x, y, z)
				if not _light.has(corner):
					_light[corner] = _light_from(Vector3(corner) * clump_m * LIGHT_STEP)
				var share := (
					(part.x if x == 1 else 1.0 - part.x)
					* (part.y if y == 1 else 1.0 - part.y)
					* (part.z if z == 1 else 1.0 - part.z)
				)
				sum += _light[corner] * share
	return sum


func _light_from(at: Vector3) -> float:
	var outward := (at - _around[nearest(at)]) * Vector3(1.0, 0.6, 1.0)
	var toward := (outward.normalized() * 0.55 + Vector3.UP * 0.85).normalized()
	var dark := 0.0
	for step in SHADE:
		var from := at + toward * step.x * clump_m * 0.5
		var cover := 0.0
		for i in _near_clumps.near(from):
			cover += _solid[i] * exp(-1.1 * ((from - centers[i]) / _halves[i]).length_squared())
		dark += step.y * minf(cover, 1.3)
	return clampf(exp(-dark), DARKEST, 1.0)


# The tangents leaned to stay square to the normals (a mesh that has none stays without).
static func _write_tangents(arrays: Array, normals: PackedVector3Array) -> void:
	if arrays[Mesh.ARRAY_TANGENT] == null:
		return
	var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
	for i in normals.size():
		var tangent := Vector3(tangents[i * 4], tangents[i * 4 + 1], tangents[i * 4 + 2])
		var leaned := tangent - normals[i] * normals[i].dot(tangent)
		if leaned.length_squared() < 0.0001:
			leaned = normals[i].cross(Vector3.RIGHT if absf(normals[i].x) < 0.9 else Vector3.BACK)
		leaned = leaned.normalized()
		tangents[i * 4] = leaned.x
		tangents[i * 4 + 1] = leaned.y
		tangents[i * 4 + 2] = leaned.z
	arrays[Mesh.ARRAY_TANGENT] = tangents


# The light in the red of the vertex colour. A mesh with no colours, or grey ones (an occlusion it
# came with, or an earlier bake), gets it in the three; one that keeps other things in green, blue or
# alpha keeps them.
static func _write_colors(arrays: Array, light: PackedFloat32Array) -> void:
	var colors := PackedColorArray()
	var grey := true
	if arrays[Mesh.ARRAY_COLOR] != null:
		colors = arrays[Mesh.ARRAY_COLOR]
		for color in colors:
			if absf(color.r - color.g) > 0.01 or absf(color.r - color.b) > 0.01:
				grey = false
				break
	else:
		colors.resize(light.size())
		colors.fill(Color.WHITE)
	for i in light.size():
		var before := colors[i]
		colors[i] = Color(light[i], light[i] if grey else before.g, light[i] if grey else before.b, before.a)
	arrays[Mesh.ARRAY_COLOR] = colors


## The cards of one surface: their middle, their area, where their front looks, and the card of
## each vertex.
class Cards:
	var middles := PackedVector3Array()
	var areas := PackedFloat32Array()
	var fronts := PackedVector3Array()
	var of_vertex := PackedInt32Array()

	func _init(arrays: Array, widest_m: float) -> void:
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var corners := corners_of(arrays)
		# The first vertex in each place stands for all of them, and the first of each card for it.
		var at := {}
		var joined := PackedInt32Array()
		joined.resize(vertices.size())
		for i in vertices.size():
			joined[i] = at.get_or_add(vertices[i], i)
		for i in range(0, corners.size(), 3):
			_join(joined, corners[i], corners[i + 1])
			_join(joined, corners[i], corners[i + 2])
		var boxes: Dictionary[int, AABB] = {}
		for i in vertices.size():
			var card := _root(joined, i)
			joined[i] = card
			boxes[card] = boxes[card].expand(vertices[i]) if boxes.has(card) else AABB(vertices[i], Vector3.ZERO)
		var index: Dictionary[int, int] = {}
		of_vertex.resize(vertices.size())
		for i in vertices.size():
			var card := joined[i]
			if boxes[card].get_longest_axis_size() > widest_m:
				card = at[vertices[i]]
			if not index.has(card):
				index[card] = index.size()
				middles.append(vertices[i])
			of_vertex[i] = index[card]
		areas.resize(index.size())
		fronts.resize(index.size())
		_measure(vertices, corners)

	## The triangles of `arrays`, three vertices each: its indices, or its vertices in order.
	static func corners_of(arrays: Array) -> PackedInt32Array:
		if arrays[Mesh.ARRAY_INDEX] != null:
			return arrays[Mesh.ARRAY_INDEX]
		return PackedInt32Array(range((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()))

	func _measure(vertices: PackedVector3Array, corners: PackedInt32Array) -> void:
		var sums := PackedVector3Array()
		sums.resize(middles.size())
		for i in range(0, corners.size(), 3):
			var a := vertices[corners[i]]
			var b := vertices[corners[i + 1]]
			var c := vertices[corners[i + 2]]
			# Godot's front is clockwise.
			var front := (c - a).cross(b - a) * 0.5
			var area := front.length() / 3.0
			for corner in 3:
				var card := of_vertex[corners[i + corner]]
				sums[card] += (a + b + c) / 3.0 * area
				areas[card] += area
				fronts[card] += front
		for card in middles.size():
			if areas[card] > 0.0:
				middles[card] = sums[card] / areas[card]

	static func _root(joined: PackedInt32Array, i: int) -> int:
		while joined[i] != i:
			joined[i] = joined[joined[i]]
			i = joined[i]
		return i

	static func _join(joined: PackedInt32Array, a: int, b: int) -> void:
		var one := _root(joined, a)
		var other := _root(joined, b)
		joined[maxi(one, other)] = mini(one, other)
