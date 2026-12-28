extends RefCounted

## What `LinkGraph2D` and `LinkGraph3D` do alike. Only they use it.

# Hands out the seeds of the nodes left at rng_seed 0. Two fresh RandomNumberGenerators made in the same microsecond
# start with the same seed, so every node takes its own number from this one.
static var _seeds := RandomNumberGenerator.new()


## A generator for a node, from its `rng_seed`.
static func make_rng(rng_seed: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed if rng_seed != 0 else (_seeds.randi() << 32) | _seeds.randi()
	return rng


## The graph of their inspector.
static func make_graph(
	points: int, spacing: float, rng: RandomNumberGenerator, closed: int, radius: float, width: float
) -> LinkGraph:
	var graph := LinkGraph.organic(points, spacing, rng)
	if width > 0.0:
		LinkCurves.bend(graph, radius, width)
	graph.close_some(closed)
	return graph


## Where the copy of a link goes: in the middle of `line`, with its X along it.
static func middle_of(line: PackedVector2Array) -> Transform2D:
	var left := 0.0
	for i in range(1, line.size()):
		left += line[i - 1].distance_to(line[i]) * 0.5
	for i in range(1, line.size()):
		var step := line[i - 1].distance_to(line[i])
		if step > 0.0 and left <= step:
			return Transform2D(line[i - 1].angle_to_point(line[i]), line[i - 1].lerp(line[i], left / step))
		left -= step
	return Transform2D(0.0, line[0])


## Tells a new copy which point or link it is. In the editor only the scripts marked `@tool` can run.
static func build(copy: Node, map: Node, number: int) -> void:
	if not copy.has_method(&"build"):
		return
	var script := copy.get_script() as Script
	if not Engine.is_editor_hint() or script.is_tool():
		copy.call(&"build", map, number)
