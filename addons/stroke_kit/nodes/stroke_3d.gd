@tool
@icon("res://addons/stroke_kit/icons/stroke_3d.svg")
class_name Stroke3D
extends Path3D
## A slash, a claw, a magic circle, a trail: a line drawn in a StrokeStyle. Draw the line with the handles of its
## `curve` (it is a Path3D), or give it something to follow, or two places with `play_between()`. Then `play()`. The
## editor shows it as you draw. At rest it draws nothing and costs nothing.

## It hits: the moment for the damage, the sound, the camera's shake.
signal struck
## It closed and nothing of it is left.
signal finished

enum DrawsOn {
	## Over the finished 3D picture: it bends all of it, fire, glass and particles too, and nothing hides it.
	PICTURE,
	## In the world: walls and bodies hide it, and it bends only what is opaque (in Compatibility, nothing).
	WORLD,
}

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
## How wide it is, in metres (the node's scale does not change it). Every length of the style goes with it.
@export_range(0.001, 10.0, 0.001, "or_greater", "suffix:m") var width := 0.3:
	set(value):
		width = maxf(value, 0.0001)
		_reline()
## How much of it there is: 0 nothing. It can be tweened.
@export_range(0.0, 1.0, 0.01) var strength := 1.0:
	set(value):
		strength = clampf(value, 0.0, 1.0)
		_queue()
## Over the finished picture, or in the world with everything else.
@export var draws_on := DrawsOn.PICTURE:
	set(value):
		draws_on = value
		_drop()
		_restyle()
## The canvas layer it draws on when it goes over the picture: -1 leaves layer 0 and every HUD alone. A full-screen
## effect on a lower layer is under it; on a higher one, over it.
@export var layer := -1:
	set(value):
		layer = value
		if _layer != null:
			_layer.layer = value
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
## What draws the line as it moves (the tip of a blade, a BoneAttachment3D, a wheel), instead of `curve`.
@export var follows: Node3D:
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
## Shows it in the editor's 3D views.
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
# The game's seconds, for the trace: in slow motion what it follows is slow too.
var _now := 0.0
var _is_waiting := false
var _must_restyle := true
# Over the picture, a sheet as big as the screen on a layer of its own (in the editor, one over each 3D view); in the
# world, a mesh. Each has its paint.
var _layer: CanvasLayer
var _sheets: Array[MeshInstance2D] = []
var _body: MeshInstance3D
var _paints: Array[Paint] = []


func _init() -> void:
	run.started.connect(_on_started)
	run.struck.connect(_on_struck)
	run.finished.connect(_on_finished)
	curve_changed.connect(_reline)


func _ready() -> void:
	# It may be playing already: `play()` before it was added to the scene.
	set_process(Engine.is_editor_hint() or _is_live)
	_left_at = _transform_now()
	if Engine.is_editor_hint():
		if curve == null and follows == null:
			curve = StrokeShapes.arc()
	elif autoplay:
		play()
	elif tracing:
		_switch_trace()


func _enter_tree() -> void:
	_queue()


func _exit_tree() -> void:
	_drop()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_queue()


# In the editor always: its views' cameras move.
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


## Plays it from one place of the world to another: the line as it was drawn, turned and stretched to join them, with
## its front to the camera. It stays there, whatever the node does.
func play_between(from: Vector3, to: Vector3) -> void:
	place_between(from, to)
	run.play()


## Puts the line between two places without playing it, to drive it by hand after (`run.open()`).
func place_between(from: Vector3, to: Vector3) -> void:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	var eye := camera.global_position if camera != null else (from + to) * 0.5 + _transform_now().basis.z
	_placed = _line_drawn().between(from, to, eye)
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
	var only_bends := style != null and style.bends() and style.fill == null and style.edge == null
	if draws_on == DrawsOn.WORLD and only_bends and Paint.is_compatibility():
		out.append("In the World, Compatibility (the web) bends nothing, and this style does nothing else.")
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
	_shows = _shows and (not Engine.is_editor_hint() or _is_previewed())
	if _shows:
		_line = _line_now()
		_shows = not _line.is_empty()
	if not _shows:
		_hide()
		return
	if shown == _still:
		_wave_from = _line.at(style.hit_at)
	_show_run(shown)


# One inside a SubViewport of the scene is not in the editor's 3D views.
func _is_previewed() -> bool:
	var root := get_tree().edited_scene_root
	return preview_in_editor and root != null and get_viewport() == root.get_viewport()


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
	_trace.add(follows.get_global_transform_interpolated().origin, _now)


func _line_drawn() -> StrokeLine:
	if _drawn.is_empty():
		_drawn = StrokeLine.of_curve_3d(curve)
	return _drawn


func _line_now() -> StrokeLine:
	if _is_live and run.is_trace:
		return _trace.line()
	if _is_live and _is_placed:
		return _line_drawn().moved(_placed)
	return _line_drawn().moved(_left_at if _is_live and stays_behind else _transform_now())


func _transform_now() -> Transform3D:
	return get_global_transform_interpolated() if is_inside_tree() else transform


func _show_run(shown: StrokeRun) -> void:
	if _paints.is_empty():
		_build()
	for paint in _paints:
		if _must_restyle:
			paint.write_style(style, pattern)
		paint.write_run(shown, strength)
	_must_restyle = false
	var wave := Vector4(
		_wave_from.x, _wave_from.y, _wave_from.z, shown.wave_radius() if shown.wave_now() > 0.0 else 0.0
	)
	if _body != null:
		_paints[0].write_line(_line, width)
		_paints[0].write(&"wave", wave)
		_place_body(shown)
	for i in _sheets.size():
		var sheet := _sheets[i]
		if not is_instance_valid(sheet):
			continue
		var camera := sheet.get_viewport().get_camera_3d()
		sheet.visible = camera != null
		if camera != null:
			var size := sheet.get_viewport().get_visible_rect().size
			sheet.transform = Transform2D(0.0, Vector2.ONE * size.y, 0.0, size * 0.5)
			_paints[i].write_seen(_line, width, wave, style.reach(), camera)


# The mesh is drawn where the shader says: this only tells Godot whether it is in sight and how far away.
func _place_body(shown: StrokeRun) -> void:
	var box := _line.bounds()
	var around := style.reach() * width
	if shown.wave_now() > 0.0:
		box = box.expand(_wave_from)
		around = maxf(around, (shown.wave_radius() * 1.3 + 1.0) * width)
	box = box.grow(around)
	var middle := box.get_center()
	_body.global_transform = Transform3D(Basis.IDENTITY, middle)
	_body.custom_aabb = AABB(box.position - middle, box.size)
	_body.visible = true


func _build() -> void:
	_must_restyle = true
	if draws_on == DrawsOn.WORLD:
		var paint := Paint.new(true)
		paint.write(&"linear_screen", not Paint.is_compatibility())
		_body = MeshInstance3D.new()
		_body.mesh = Paint.grid()
		_body.material_override = paint.material
		_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_body.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		_body.top_level = true
		_body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(_body, false, INTERNAL_MODE_FRONT)
		_paints.append(paint)
	elif not Engine.is_editor_hint():
		_layer = CanvasLayer.new()
		_layer.layer = layer
		add_child(_layer, false, INTERNAL_MODE_FRONT)
		_layer.add_child(_new_sheet())
	else:
		# Looked up by name: EditorInterface is not in an exported game.
		var editor := Engine.get_singleton(&"EditorInterface")
		for index in 4:
			var view: SubViewport = editor.call(&"get_editor_viewport_3d", index)
			if view != null:
				view.add_child(_new_sheet(), true, INTERNAL_MODE_BACK)


func _new_sheet() -> MeshInstance2D:
	var paint := Paint.new()
	var sheet := MeshInstance2D.new()
	sheet.name = "StrokePreview"
	sheet.mesh = Paint.grid()
	sheet.material = paint.material
	# The shader puts it anywhere on the screen: it is never out of sight.
	RenderingServer.canvas_item_set_custom_rect(sheet.get_canvas_item(), true, Rect2(-8.0, -8.0, 16.0, 16.0))
	_sheets.append(sheet)
	_paints.append(paint)
	return sheet


func _hide() -> void:
	for sheet in _sheets:
		if is_instance_valid(sheet):
			sheet.visible = false
	if _body != null:
		_body.visible = false


func _drop() -> void:
	for sheet in _sheets:
		if is_instance_valid(sheet):
			sheet.queue_free()
	for node: Node in [_layer, _body]:
		if node != null:
			node.queue_free()
	_sheets.clear()
	_paints.clear()
	_layer = null
	_body = null
