@tool
@icon("res://addons/graph_kit/icons/link_graph_map.svg")
class_name LinkGraphMap
extends Control

## Draws a `LinkGraph` to fit its size: the points, the open links, the closed ones dashed, an arrow on the one-way
## ones, a path and a marker. Assign `graph` and it keeps up with it. In the editor it draws a sample.

## Draw the closed links too, dashed. Off: only the open ones show.
@export var show_closed := true:
	set(value):
		show_closed = value
		queue_redraw()

@export_group("Look")
## The radius of each point.
@export_range(1.0, 40.0, 0.5, "suffix:px") var point_radius := 6.0:
	set(value):
		point_radius = value
		queue_redraw()
## The width of an open link. A closed one is half as wide.
@export_range(1.0, 20.0, 0.5, "suffix:px") var link_width := 3.0:
	set(value):
		link_width = value
		queue_redraw()
## The free space around the map.
@export_range(0.0, 100.0, 1.0, "suffix:px") var margin := 16.0:
	set(value):
		margin = value
		queue_redraw()
## Each point without a color in `point_colors`.
@export var point_color := Color(0.45, 0.45, 0.47):
	set(value):
		point_color = value
		queue_redraw()
## An open link.
@export var open_color := Color(0.75, 0.73, 0.7):
	set(value):
		open_color = value
		queue_redraw()
## A closed link, dashed.
@export var closed_color := Color(0.6, 0.25, 0.12):
	set(value):
		closed_color = value
		queue_redraw()
## The links of `path`.
@export var path_color := Color(1.0, 0.75, 0.3):
	set(value):
		path_color = value
		queue_redraw()
## The marker of `set_marker`.
@export var marker_color := Color.WHITE:
	set(value):
		marker_color = value
		queue_redraw()

## The graph to draw.
var graph: LinkGraph:
	set(value):
		_watch(false)
		graph = value
		_watch(true)
		queue_redraw()
## A way to stand out, as `LinkGraph.find_path` returns it. Empty: none.
var path: Array[int] = []:
	set(value):
		if value != path:
			path = value
			queue_redraw()
## The points with a color of their own.
var point_colors: Dictionary[int, Color] = {}:
	set(value):
		point_colors = value
		queue_redraw()

var _marker := Vector2.INF
var _marker_angle := 0.0


func _draw() -> void:
	var shown := graph
	if shown == null and Engine.is_editor_hint():
		shown = LinkGraph.organic(12, 10.0, _sample_rng())
		shown.close_some(3)
	if shown == null or shown.points().is_empty():
		return
	var fit := _fit(shown)
	for link in shown.links():
		var line := fit * shown.line_of(link)
		if shown.is_open(link):
			draw_polyline(line, open_color, link_width, true)
		elif show_closed:
			_draw_dashed(line)
		if shown.is_one_way(link) and (shown.is_open(link) or show_closed):
			_draw_arrow(line, open_color if shown.is_open(link) else closed_color)
	for step in range(1, path.size()):
		var link := shown.link_between(path[step - 1], path[step]) if shown.has_point(path[step - 1]) else -1
		if link != -1:
			draw_polyline(fit * shown.line_of(link), path_color, link_width, true)
	for point in shown.points():
		var color: Color = point_colors.get(point, point_color)
		draw_circle(fit * shown.position_of(point), point_radius, color, true, -1.0, true)
	if _marker.is_finite():
		_draw_triangle(fit * _marker, _marker_angle, point_radius * 1.4, marker_color)


## Puts the marker at `at`, in the coordinates of the graph, looking towards `angle` in radians (0 is +X, a quarter
## turn is +Y). `Vector2.INF` takes it away.
func set_marker(at: Vector2, angle := 0.0) -> void:
	if at == _marker and angle == _marker_angle:
		return
	_marker = at
	_marker_angle = angle
	queue_redraw()


## Where a position of the graph is drawn in this control, in pixels.
func to_map(at: Vector2) -> Vector2:
	return _fit(graph) * at if graph != null else Vector2.ZERO


# For the sample of the editor, always the same one.
func _sample_rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	return rng


func _draw_dashed(line: PackedVector2Array) -> void:
	for i in range(1, line.size()):
		draw_dashed_line(line[i - 1], line[i], closed_color, link_width * 0.5, link_width * 2.0)


func _draw_arrow(line: PackedVector2Array, color: Color) -> void:
	var half := line.size() / 2
	_draw_triangle(
		line[half - 1].lerp(line[half], 0.5), line[half - 1].angle_to_point(line[half]), link_width * 2.5, color
	)


func _draw_triangle(at: Vector2, angle: float, length: float, color: Color) -> void:
	var ahead := Vector2.from_angle(angle) * length
	var side := ahead.orthogonal() * 0.6
	draw_colored_polygon([at + ahead, at - ahead * 0.7 + side, at - ahead * 0.7 - side], color)


# From the coordinates of `shown` to pixels: the whole graph, centered, with the same scale both ways.
func _fit(shown: LinkGraph) -> Transform2D:
	var all := PackedVector2Array(shown.points().map(shown.position_of))
	for link in shown.links():
		all.append_array(shown.line_of(link))
	if all.is_empty():
		return Transform2D.IDENTITY
	var bounds := Rect2(all[0], Vector2.ZERO)
	for at in all:
		bounds = bounds.expand(at)
	var room := (size - Vector2.ONE * 2.0 * (margin + point_radius)).max(Vector2.ONE)
	var fit := minf(room.x / maxf(bounds.size.x, 0.001), room.y / maxf(bounds.size.y, 0.001))
	if bounds.size == Vector2.ZERO:
		fit = 1.0
	return Transform2D(0.0, Vector2.ONE * fit, 0.0, size * 0.5 - bounds.get_center() * fit)


func _watch(on: bool) -> void:
	if graph == null:
		return
	var calls: Dictionary[Signal, Callable] = {
		graph.changed: queue_redraw,
		graph.link_opened: _on_link_changed,
		graph.link_closed: _on_link_changed,
	}
	for sent in calls:
		if on:
			sent.connect(calls[sent])
		else:
			sent.disconnect(calls[sent])


func _on_link_changed(_link: int) -> void:
	queue_redraw()
