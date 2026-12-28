extends RefCounted

## Base of every GraphKit test file: `check(cond, what)` records one result. The runner calls each `test_*` method.

var fails: int = 0
var passes: int = 0
var tree: SceneTree


func check(ok: bool, what: String) -> void:
	if ok:
		passes += 1
	else:
		fails += 1
		print("  FAIL %s" % what)


## A generator that starts from `start`.
func seeded(start := 0) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = start
	return rng


## A square 0-1-2-3 of side 10. Links: 0 (0-1), 1 (1-2), 2 (2-3), 3 (3-0).
func square() -> LinkGraph:
	var graph := LinkGraph.new()
	graph.rng = seeded()
	for at: Vector2 in [Vector2(0, 0), Vector2(10, 0), Vector2(10, 10), Vector2(0, 10)]:
		graph.add_point(at)
	for point in 4:
		graph.add_link(point, (point + 1) % 4)
	return graph
