@tool
@icon("res://addons/stroke_kit/icons/stroke_2d.svg")
class_name Stroke2D
extends Path2D
## A Stroke3D for a 2D scene: a line drawn in a StrokeStyle. Draw the line with the handles of its `curve` (it is a
## Path2D), or give it something to follow, or two places with `play_between()`. Then `play()`. The editor shows it as
## you draw. It is drawn in its place among the other nodes and bends what is under it. At rest it draws nothing and
## costs nothing. To fade it use `strength`, not `modulate`.

## It hits: the moment for the damage, the sound, the camera's shake.
signal struck
## It closed and nothing of it is left.
signal finished

const Paint := preload("res://addons/stroke_kit/core/stroke_paint.gd")

## How it looks and moves (`addons/stroke_kit/styles/`).
@export var style: StrokeStyle:
	set(value):
		if style != null and style.changed.is_connected(_restyle):
			style.changed.disconnect(_restyle)
		style = value
		run.style = value
		if style != null:
			style.changed.connect(_restyle)
		_restyle()
## How wide it is, in pixels of the scene (the node's scale does not change it). Every length of the style goes with it.
@export_range(1.0, 1000.0, 0.5, "or_greater", "suffix:px") var width := 60.0:
	set(value):
		width = maxf(value, 0.0001)
		_reline()
## How much of it there is: 0 nothing. It can be tweened.
@export_range(0.0, 1.0, 0.01) var strength := 1.0:
	set(value):
		strength = clampf(value, 0.0, 1.0)
		_queue()
## It stays where it started, even if the node moves on. Off: it goes with the node.
@export var stays_behind := false
## Another number, other bites, embers and turns: the same style twice does not look copied.
@export_range(0, 100, 1, "or_greater") var pattern := 0:
	set(value):
		pattern = value
		_restyle()
@export_group("Start")
## Plays as soon as it is in the scene.
@export var autoplay := false
## Frees the node when it finishes: for one you add to the scene for a single blow.
@export var free_when_finished := false
@export_group("Follow")
## What draws the line as it moves (the tip of a blade, a hand, a ball), instead of `curve`.
@export var follows: Node2D:
	set(value):
		follows = value
		_reline()
		update_configuration_warnings()
## How much of its way the line keeps, in seconds.
@export_range(0.02, 5.0, 0.01, "or_greater", "suffix:s") var trace_time := 0.25
## Follows it while this is on, and closes when it goes off: turn it on and off from the attack's animation. `play()`
## does it on its own, for as long as the style's beat.
@export var tracing := false:
	set(value):
		var was := tracing
		tracing = value
		if is_node_ready() and was != value:
			_switch_trace()
@export_group("Preview")
## Shows it in the editor's 2D view.
@export var preview_in_editor := true:
	set(value):
		preview_in_editor = value
		_queue()
## The moment of its beat the editor shows, from its start (0) to its end (1).
@export_range(0.0, 1.0, 0.001) var preview_at := 0.5:
	set(value):
		preview_at = value
		_queue()
@export_tool_button("Play", "Play") var play_button: Callable = _try

## Its beat, to drive it by hand: `run.open()`, `run.head`, `run.strike()`, `run.close()`.
var run := StrokeRun.new()

# The beat the editor shows while nothing plays.
var _still := StrokeRun.new()
var _is_live := false
var _shows := false
# The line as it was drawn, on the node; and where it is drawn now, in the world.
var _drawn := StrokeLine.new()
var _line := StrokeLine.new()
var _trace := StrokeTrace.new()
# Where the line goes instead of on the node: between two places, or where it started with `stays_behind`.
var _placed := Transform3D.IDENTITY
var _is_placed := false
var _left_at := Transform3D.IDENTITY
var _wave_from := Vector3.ZERO
# The curve it listens to.
var _heard: Curve2D
# The game's seconds, for the trace: in slow motion what it follows is slow too.
var _now := 0.0
var _is_waiting := false
var _must_restyle := true
var _sheet: MeshInstance2D
var _paint: Paint


func _init() -> void:
	run.started.connect(_on_started)
	run.struck.connect(_on_struck)
	run.finished.connect(_on_finished)


func _ready() -> void:
	# It may be playing already: `play()` before it was added to the scene.
	set_process(Engine.is_editor_hint() or _is_live)
	_left_at = _transform_now()
	if Engine.is_editor_hint():
		if curve == null and follows == null:
			curve = StrokeShapes.flat(StrokeShapes.arc())
	elif autoplay:
		play()
	elif tracing:
		_switch_trace()


func _enter_tree() -> void:
	_queue()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_queue()


# In the editor always: its handles and its Undo change the curve.
func _process(delta: float) -> void:
	if _is_live:
		_now += delta
		run.step(StrokeRun.seconds(delta, style))
		if not run.is_on():
			_rest()
	_queue()


## Plays it, from the start of its beat to its end.
func play() -> void:
	_is_placed = false
	run.play()


## Plays it from one place of the scene to another (global): the line as it was drawn, turned and stretched to join
## them. It stays there, whatever the node does.
func play_between(from: Vector2, to: Vector2) -> void:
	place_between(from, to)
	run.play()


## Puts the line between two places without playing it, to drive it by hand after (`run.open()`).
func place_between(from: Vector2, to: Vector2) -> void:
	var start := Vector3(from.x, from.y, 0.0)
	var end := Vector3(to.x, to.y, 0.0)
	_placed = _line_drawn().between(start, end, (start + end) * 0.5 + Vector3.BACK)
	_is_placed = true


## Closes it: the end of one that `stays_open`, or a blow cut short.
func close() -> void:
	run.close()


func _get_configuration_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if style == null:
		out.append("No style: nothing is drawn. Drag one from addons/stroke_kit/styles/ to style.")
	elif not style.draws():
		out.append("The style draws nothing: give it a fill or an edge, or raise a value of its Air.")
	if follows == null and (curve == null or curve.point_count < 2):
		out.append("No line: add two points to curve, or put what draws it in follows.")
	return out


func _on_started() -> void:
	run.is_trace = follows != null
	_trace.clear()
	_left_at = _transform_now()
	_is_live = true
	set_process(true)
	_queue()


func _on_struck() -> void:
	_wave_from = _line_now().at(run.head)
	struck.emit()


func _on_finished() -> void:
	_rest()
	finished.emit()
	if free_when_finished and not Engine.is_editor_hint():
		queue_free()


func _rest() -> void:
	_is_live = false
	tracing = false
	set_process(Engine.is_editor_hint())
	_queue()


func _switch_trace() -> void:
	if tracing and follows != null:
		run.is_trace = true
		run.open()
	elif not tracing:
		run.close()


# A value of the style or what it is drawn on changed: every value again.
func _restyle() -> void:
	_must_restyle = true
	_queue()
	update_configuration_warnings()


func _reline() -> void:
	_drawn = StrokeLine.new()
	_queue()
	update_configuration_warnings()


# Once per frame, after every node has moved.
func _queue() -> void:
	if not _is_waiting and is_inside_tree():
		_is_waiting = true
		_refresh.call_deferred()


func _refresh() -> void:
	_is_waiting = false
	if not is_inside_tree():
		return
	var shown := run
	if _is_live:
		_follow()
	elif Engine.is_editor_hint() and style != null:
		shown = _still
		_still.style = style
		_still.seek(preview_at * style.beat_time())
	_shows = style != null and shown.is_on() and strength > 0.0 and is_visible_in_tree()
	_shows = _shows and (preview_in_editor or not Engine.is_editor_hint())
	if _shows:
		_line = _line_now()
		_shows = not _line.is_empty()
	if not _shows:
		_hide()
		return
	if shown == _still:
		_wave_from = _line.at(style.hit_at)
	_show_run(shown)


# The Play button: one that stays open is closed by a second press.
func _try() -> void:
	if style != null and style.stays_open and run.is_on() and not run.is_closing():
		close()
	else:
		play()


# One more place of the way of what it follows.
func _follow() -> void:
	if not run.is_trace or run.is_closing():
		return
	if not is_instance_valid(follows) or not follows.is_inside_tree():
		run.close()
		return
	_trace.seconds = trace_time
	_trace.least_step = width * 0.02
	var at := follows.global_position
	_trace.add(Vector3(at.x, at.y, 0.0), _now)


func _line_drawn() -> StrokeLine:
	# A Path2D does not say when its curve changes: the curve does.
	if curve != _heard:
		if _heard != null:
			_heard.changed.disconnect(_reline)
		_heard = curve
		if _heard != null:
			_heard.changed.connect(_reline)
		_drawn = StrokeLine.new()
	if _drawn.is_empty():
		_drawn = StrokeLine.of_curve_2d(curve)
	return _drawn


func _line_now() -> StrokeLine:
	if _is_live and run.is_trace:
		return _trace.line()
	if _is_live and _is_placed:
		return _line_drawn().moved(_placed)
	return _line_drawn().moved(_left_at if _is_live and stays_behind else _transform_now())


func _transform_now() -> Transform3D:
	return StrokeLine.flat_transform(global_transform if is_inside_tree() else transform)


func _show_run(shown: StrokeRun) -> void:
	if _sheet == null:
		_build()
	if _must_restyle:
		_must_restyle = false
		_paint.write_style(style, pattern)
	_paint.write_run(shown, strength)
	_paint.write(&"linear_screen", Paint.is_linear(get_viewport()))
	var radius := shown.wave_radius() if shown.wave_now() > 0.0 else 0.0
	var wave := Vector4(_wave_from.x, _wave_from.y, width, radius)
	var box := _paint.write_flat(_line, width, wave, style.reach())
	# The shader puts it in the canvas' own places, whatever the node's transform is.
	_sheet.transform = global_transform.affine_inverse()
	_sheet.visible = true
	var item := _sheet.get_canvas_item()
	RenderingServer.canvas_item_set_custom_rect(item, true, box)
	# What was drawn since the last stroke read the screen, another stroke too.
	RenderingServer.canvas_item_set_copy_to_backbuffer(item, style.bends(), box)


func _build() -> void:
	_must_restyle = true
	_paint = Paint.new()
	_sheet = MeshInstance2D.new()
	_sheet.mesh = Paint.grid()
	_sheet.material = _paint.material
	add_child(_sheet, false, INTERNAL_MODE_FRONT)


func _hide() -> void:
	if _sheet != null:
		_sheet.visible = false
