class_name LinkLayout
extends RefCounted

## Positions for the points of a graph, and which ones to join. `LinkGraph.organic` uses it: call it yourself only to
## change the positions or the pairs before you make the graph.

# The ground each point gets, in squares of `spacing`: near 1.3 is as tight as it goes.
const _ROOM := 1.35
# How much the disc grows when there is no space left in it, and after how many misses in a row.
const _GROWTH := 1.03
const _MISSES := 200


## `count` positions at random in a disc around the origin, no two closer than `spacing`.
static func scatter(count: int, spacing: float, rng: RandomNumberGenerator) -> PackedVector2Array:
	var positions: Array[Vector2] = []
	var radius := spacing * sqrt(_ROOM * count / PI)
	var misses := 0
	while positions.size() < count:
		var at := Vector2.from_angle(rng.randf() * TAU) * radius * sqrt(rng.randf())
		if positions.all(func(other: Vector2) -> bool: return at.distance_to(other) >= spacing):
			positions.append(at)
			misses = 0
			continue
		misses += 1
		if misses >= _MISSES:
			radius *= _GROWTH
			misses = 0
	return PackedVector2Array(positions)


## The pairs to join: two positions are neighbors when there is no other one inside the circle between them (a Gabriel
## graph). The links never cross and everything can be reached.
static func neighbors(positions: PackedVector2Array) -> Array[Vector2i]:
	var pairs: Array[Vector2i] = []
	for b in positions.size():
		for a in b:
			if _are_neighbors(positions, a, b):
				pairs.append(Vector2i(a, b))
	return pairs


static func _are_neighbors(positions: PackedVector2Array, a: int, b: int) -> bool:
	var apart := positions[a].distance_to(positions[b])
	for other in positions.size():
		if other == a or other == b:
			continue
		var to_a := positions[a] - positions[other]
		var to_b := positions[b] - positions[other]
		# Only one closer to both can be in the way: it is what keeps everything joined, even with two on the same spot.
		if to_a.length() >= apart or to_b.length() >= apart:
			continue
		# Inside the circle it sees them at more than a right angle. A right one counts too: it leaves a square without
		# its diagonals.
		if to_a.normalized().dot(to_b.normalized()) < 0.001:
			return false
	return true
