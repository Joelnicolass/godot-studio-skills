@tool
@icon("res://addons/graph_kit/icons/link_graph_3d.svg")
class_name LinkGraph3D
extends Node3D

## A graph in a 3D scene: a copy of your point scene in each point and of your link scene in the middle of each link,
## with its X towards the second point. Add this node, assign your two scenes and choose how many points. Without
## scenes it draws lines, so you see the graph while you work. The Y of the graph is the Z of the scene.
##
## Your scenes need no script. If the root of one has any of these, it is used:
## - `func build(map: LinkGraph3D, number: int)`: to know which point or link it is. `map.graph` knows the rest.
## - `var is_open: bool`, in the one of the links: it follows the link.
##
## Mark their scripts `@tool` to see them work in the editor.

## The copies are up again. If the graph is a new one, `graph` is another object.
signal rebuilt

const LinkGraphCopies := preload("res://addons/graph_kit/nodes/link_graph_copies.gd")
const OPEN_COLOR := Color(0.9, 0.88, 0.84)
const CLOSED_COLOR := Color(0.85, 0.33, 0.14)

## Your scene for each point.
@export var point_scene: PackedScene:
	set(value):
		point_scene = value
		_queue_rebuild()
## Your scene for each link.
@export var link_scene: PackedScene:
	set(value):
		link_scene = value
		_queue_rebuild()

@export_group("Graph")
## How many points. 0: none, your code assigns `graph`.
@export_range(0, 200) var points := 20:
	set(value):
		points = value
		_queue_new_graph()
## The seed of the node's own `rng`: the same one gives the same graph, and another one another graph. 0: a seed of its
## own, new each time. An `rng` you assigned is never touched.
@export var rng_seed := 1:
	set(value):
		rng_seed = value
		if _assigned_rng == null:
			_queue_new_graph()
## The least distance between two points.
@export_range(0.1, 1000.0, 0.1, "or_greater", "suffix:m") var spacing := 10.0:
	set(value):
		spacing = value
		_queue_new_graph()
## How many links start closed.
@export_range(0, 100) var closed_links := 0:
	set(value):
		closed_links = value
		_queue_new_graph()

@export_group("Curves")
## How wide the links are, to curve them without touching each other. 0: straight lines.
@export_range(0.0, 100.0, 0.1, "or_greater", "suffix:m") var link_width := 0.0:
	set(value):
		link_width = value
		_queue_new_graph()
## The radius of the points, where the curves start.
@export_range(0.0, 1000.0, 0.1, "or_greater", "suffix:m") var point_radius := 3.0:
	set(value):
		point_radius = value
		_queue_new_graph()

## Where the graph of the inspector gets its luck, and its changes later: your match's when you assign one, otherwise
## the node's own, made from `rng_seed`. Assigning another one puts up another graph. Null goes back to the own one.
var rng: RandomNumberGenerator:
	get:
		if _assigned_rng != null:
			return _assigned_rng
		if _own_rng == null:
			_own_rng = LinkGraphCopies.make_rng(rng_seed)
		return _own_rng
	set(value):
		_assigned_rng = value
		_queue_new_graph()
## The graph that is up. Assign one of your own to show it instead of the one of the inspector, which stops counting.
var graph: LinkGraph:
	set(value):
		_is_from_inspector = false
		_is_graph_old = false
		_listen(false)
		graph = value
		_listen(true)
		_queue_rebuild()

var _copies: Node3D
var _lines: MeshInstance3D
var _links: Dictionary[int, Node] = {}
var _own_rng: RandomNumberGenerator
var _assigned_rng: RandomNumberGenerator
var _is_from_inspector := true
var _is_graph_old := true
var _is_queued := false


func _enter_tree() -> void:
	# Something changed while it was out of the tree.
	if _is_queued:
		_rebuild_if_queued.call_deferred()


func _ready() -> void:
	_copies = Node3D.new()
	_lines = MeshInstance3D.new()
	_lines.material_override = _line_material()
	add_child(_copies, false, INTERNAL_MODE_BACK)
	add_child(_lines, false, INTERNAL_MODE_BACK)
	rebuild()


## Puts everything up again now, with new copies. It already does it by itself, at the end of the frame, when a point
## or a link is added, removed or moved. Opening and closing links does not need it.
func rebuild() -> void:
	if _is_graph_old:
		graph = null
		if points > 0:
			# From its seed again, so the same numbers of the inspector always give the same graph.
			_own_rng = null
			graph = LinkGraphCopies.make_graph(points, spacing, rng, closed_links, point_radius, link_width)
		_is_from_inspector = true
	_is_queued = false
	_links.clear()
	for old in _copies.get_children():
		old.free()
	_draw_lines()
	for point in graph.points() if graph != null and point_scene != null else []:
		_add_copy(point_scene, point, Transform2D(0.0, graph.position_of(point)))
	for link in graph.links() if graph != null and link_scene != null else []:
		_links[link] = _add_copy(link_scene, link, LinkGraphCopies.middle_of(graph.line_of(link)))
		_on_link_changed(link)
	rebuilt.emit()


## A position of the world in the coordinates of the graph: `graph.nearest_point(to_graph(player.global_position))`.
func to_graph(world_position: Vector3) -> Vector2:
	var at := to_local(world_position)
	return Vector2(at.x, at.z)


## The points `link` goes through, seen from its copy.
func line_of(link: int) -> PackedVector2Array:
	return graph.line_of(link) * LinkGraphCopies.middle_of(graph.line_of(link))


## The left and the right side of `link`, seen from its copy: where its walls go.
func sides_of(link: int) -> Array[PackedVector2Array]:
	return LinkCurves.sides(line_of(link), link_width, point_radius)


func _add_copy(scene: PackedScene, number: int, at: Transform2D) -> Node:
	var copy := scene.instantiate()
	if copy is Node3D:
		var place := Transform3D(Basis(Vector3.UP, -at.get_rotation()), Vector3(at.origin.x, 0.0, at.origin.y))
		(copy as Node3D).transform = place * (copy as Node3D).transform
	_copies.add_child(copy)
	LinkGraphCopies.build(copy, self, number)
	return copy


func _on_link_changed(link: int) -> void:
	if _links.has(link):
		_links[link].set(&"is_open", graph.is_open(link))
	_draw_lines()


func _draw_lines() -> void:
	_lines.mesh = null
	if graph == null or graph.links().is_empty() or point_scene != null or link_scene != null:
		return
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for link in graph.links():
		var line := graph.line_of(link)
		mesh.surface_set_color(OPEN_COLOR if graph.is_open(link) else CLOSED_COLOR)
		for i in range(1, line.size()):
			mesh.surface_add_vertex(Vector3(line[i - 1].x, 0.0, line[i - 1].y))
			mesh.surface_add_vertex(Vector3(line[i].x, 0.0, line[i].y))
	mesh.surface_end()
	_lines.mesh = mesh


func _line_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	return material


func _listen(on: bool) -> void:
	if graph == null:
		return
	var calls: Dictionary[Signal, Callable] = {
		graph.changed: _queue_rebuild, graph.link_opened: _on_link_changed, graph.link_closed: _on_link_changed
	}
	for sent in calls:
		if on:
			sent.connect(calls[sent])
		else:
			sent.disconnect(calls[sent])


func _queue_new_graph() -> void:
	_is_graph_old = _is_from_inspector
	_queue_rebuild()


func _queue_rebuild() -> void:
	if is_node_ready() and not _is_queued:
		_is_queued = true
		_rebuild_if_queued.call_deferred()


func _rebuild_if_queued() -> void:
	if _is_queued and is_inside_tree():
		rebuild()
