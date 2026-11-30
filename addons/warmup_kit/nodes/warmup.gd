@tool
@icon("res://addons/warmup_kit/icons/warmup.svg")
class_name Warmup
extends Node

## Draws once, behind a loading screen, what your level will show later (effects, bullets, enemies, a material your
## code swaps in, the environments of a day cycle), so the first time it shows up in play there is no hitch while
## its shader compiles. Worst on the web and with the Compatibility renderer, which compile a shader the first time
## it is drawn.
## 1. Put it in the level and list what appears later in `scenes`, `materials` and `environments`, or leave `scan`
##    on: it finds what your scripts' exports point to, and the nodes that start hidden.
## 2. Drag `warmup_screen.tscn` (or a scene inherited from it) to `screen`: it covers the level while it warms.
## 3. Start the match on `finished`. It starts on its own after every `_ready` (`auto_start`); `progressed` says
##    how far it got. A scene change can show the screen while the level loads: `WarmupScreen.change_scene`.
## It draws copies with no code (WarmupGhost): nothing of your game runs. Without a display (a dedicated server,
## headless tests) it finishes at once.

## How far it got, 0 to 1: 0 at the start, after each batch, and 1 once at the end.
signal progressed(ratio: float)
## Everything was drawn: the level can start.
signal finished

## Scenes the level shows later: effects, bullets, enemies, a cutscene. A copy of each is drawn once.
@export var scenes: Array[PackedScene] = []:
	set(value):
		scenes = value
		update_configuration_warnings()
## Materials your code puts on something later (a material_override, a flash), each drawn on its own.
@export var materials: Array[Material] = []:
	set(value):
		materials = value
		update_configuration_warnings()
## Environments the level switches to later (a day cycle, a cave): each is put on the camera for a batch, so its
## sky and effects compile; then the camera's own comes back.
@export var environments: Array[Environment] = []:
	set(value):
		environments = value
		update_configuration_warnings()
## On: it starts after every `_ready` of the level. Off: call `start()`.
@export var auto_start := true

@export_group("Scan")
## On: it also finds what to warm in `scan_root` (see WarmupPlan.scan).
@export var scan := true:
	set(value):
		scan = value
		update_configuration_warnings()
## Where it looks. Empty: this node's parent.
@export var scan_root: Node

@export_group("Screen")
## The screen that covers the level while it warms: warmup_screen.tscn or a scene inherited from it. An open
## screen (from WarmupScreen.change_scene) is used instead. Empty and none open: the copies show for a few frames.
@export var screen: PackedScene:
	set(value):
		screen = value
		update_configuration_warnings()

@export_group("Pace")
## Copies drawn at the same time. More ends sooner; fewer keeps each frame shorter (the screen stays smooth).
@export_range(1, 64, 1) var per_batch := 8
## Frames each batch stays drawn before the next one.
@export_range(1, 10, 1, "suffix:frames") var frames_per_batch := 2
## Passes over the whole list, at most. It goes over it again while the last pass had a slow frame: a shader was
## still compiling, or the driver dropped the frame after a long one and a batch was never drawn. Once compiled, a
## pass costs a few frames. 1: one pass, no check.
@export_range(1, 5, 1) var max_passes := 3

@export_group("Where")
## How far in front of the camera the 3D copies are drawn (kept between its near and far planes).
@export_range(0.1, 50.0, 0.1, "suffix:m") var distance_m := 3.0
## The camera the 3D copies are drawn in front of. Empty: the viewport's camera, or, when the level has none yet
## (the player's spawns later), one of its own while it warms.
@export var camera: Camera3D

## In the editor: prints to Output what it would warm (what `scan` finds in the scene as it is saved now).
@export_tool_button("List what it warms", "Search") var list_what_it_warms := _print_list

## The list of what it warms and how far it got (WarmupPlan).
var plan := WarmupPlan.new()

## Tests turn drawing on without a display.
var _draws := DisplayServer.get_name() != "headless"
## A frame longer than this while copies are drawn means something compiled (or a frame was dropped): one pass more.
var _slow_frame_ms := 50.0
var _pass := 1
var _pass_was_slow := false
var _last_usec := 0
var _running := false
var _done := false
var _frames_left := 0
var _ghosts: Array[Node] = []
var _waiting_environments: Array[Environment] = []
var _showing_environment := false
var _last_ratio := -1.0
var _stage_3d: Node3D
var _stage_world_2d: Node2D
var _stage_layer_2d: CanvasLayer
var _own_camera: Camera3D
var _environment_camera: Camera3D
var _environment_before: Environment
var _screen: WarmupScreen


func _init() -> void:
	# A match that waits paused at its start gate keeps warming.
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	if auto_start:
		start.call_deferred()


func _exit_tree() -> void:
	_free_ghosts()
	_restore_environment()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint() or not _running:
		return
	var now := Time.get_ticks_usec()
	var drawing := not _ghosts.is_empty() or _showing_environment
	if drawing and _last_usec > 0 and (now - _last_usec) / 1000.0 > _slow_frame_ms:
		_pass_was_slow = true
	_last_usec = now
	if _frames_left > 0:
		_frames_left -= 1
		return
	var drew := drawing
	_free_ghosts()
	_showing_environment = false
	if drew:
		_report(_ratio())
	while _ghosts.is_empty() and _waiting_environments.is_empty() and not plan.is_done():
		_take(plan.next(per_batch))
	if not _waiting_environments.is_empty():
		_show_environment(_waiting_environments.pop_front())
	if _ghosts.is_empty() and not _showing_environment:
		if _pass_was_slow and _pass < max_passes and plan.size() > 0:
			_next_pass()
			return
		_finish()
		return
	_frames_left = frames_per_batch - 1


## Builds the list (scenes, materials, environments, what `scan` finds), covers the level and draws it batch by
## batch. Does nothing while it runs. Once done, it warms everything again (and shows the screen again).
## Connect `progressed` and `finished` before calling it.
func start() -> void:
	if _running or Engine.is_editor_hint() or not is_inside_tree():
		return
	_running = true
	_done = false
	_last_ratio = -1.0
	_pass = 1
	_pass_was_slow = false
	_last_usec = 0
	_build_plan(plan)
	_cover()
	_report(0.0)
	if not _draws or plan.size() == 0:
		_finish()


## True from `start()` until `finished`.
func is_running() -> bool:
	return _running


## True after `finished`.
func is_done() -> bool:
	return _done


func _get_configuration_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if scenes.is_empty() and materials.is_empty() and environments.is_empty() and not scan:
		out.append("Nothing to warm: add scenes, materials or environments, or turn on scan.")
	if screen == null:
		out.append(
			(
				"No screen: what it warms shows for a few frames unless your own loading screen covers it. "
				+ "Drag addons/warmup_kit/screen/warmup_screen.tscn (or a scene inherited from it) to screen."
			)
		)
	for i in materials.size():
		if materials[i] != null and WarmupGhost.kind_of(materials[i]) == -1:
			out.append("materials[%d] is a sky or fog material: put the Environment that uses it in environments." % i)
	return out


func _build_plan(into: WarmupPlan) -> void:
	into.clear()
	for each in scenes:
		into.add_scene(each)
	for each in materials:
		into.add_material(each)
	for each in environments:
		into.add_environment(each)
	if scan:
		into.scan(scan_root if scan_root != null else get_parent())


## The open screen (a scene change brought it), else this node's own `screen`.
func _cover() -> void:
	if not _draws:
		return
	_screen = WarmupScreen.current(get_tree())
	if _screen == null and screen != null:
		var node := screen.instantiate()
		_screen = node as WarmupScreen
		if _screen == null:
			push_error("Warmup: screen must be warmup_screen.tscn or a scene inherited from it.")
			node.free()
			return
		add_child(_screen)
	if _screen != null:
		_screen.follow(self)


## Places the copies of `items` (a 2D one twice: on the level's canvas, lit like the level, and just under the
## screen, like a HUD) and queues the environments.
func _take(items: Array[Object]) -> void:
	var copies: Array[Node] = []
	for item in items:
		if item is Environment:
			_waiting_environments.append(item as Environment)
			continue
		var ghost := _ghost_of(item)
		if ghost == null:
			continue
		copies.append(ghost)
		if WarmupGhost.is_2d(ghost):
			copies.append(_ghost_of(item))
	if copies.is_empty():
		return
	_make_stages(copies.any(func(ghost: Node) -> bool: return not WarmupGhost.is_2d(ghost)))
	var ghosts_3d := copies.filter(func(ghost: Node) -> bool: return not WarmupGhost.is_2d(ghost))
	var ghosts_2d := copies.filter(func(ghost: Node) -> bool: return WarmupGhost.is_2d(ghost))
	_lay_out_3d(ghosts_3d)
	_lay_out_2d(ghosts_2d)
	_ghosts.append_array(copies)


func _lay_out_3d(ghosts: Array) -> void:
	if ghosts.is_empty():
		return
	var grid := _grid(ghosts.size())
	var spacing_m := _view_size_m() / float(maxi(grid.x, grid.y) + 1)
	for i in ghosts.size():
		var ghost := ghosts[i] as Node
		_stage_3d.add_child(ghost)
		if ghost is Node3D:
			var cell := _cell(i, grid)
			(ghost as Node3D).position = Vector3(cell.x, -cell.y, 0.0) * spacing_m


## Half of them on the level's canvas, half on the layer under the screen, at the same spots on screen.
func _lay_out_2d(ghosts: Array) -> void:
	if ghosts.is_empty():
		return
	var view_size := get_viewport().get_visible_rect().size
	_stage_world_2d.transform = get_viewport().get_canvas_transform().affine_inverse()
	var grid := _grid(ceili(ghosts.size() / 2.0))
	var spacing_px := minf(view_size.x, view_size.y) / float(maxi(grid.x, grid.y) + 1)
	for i in ghosts.size():
		var ghost := ghosts[i] as Node
		var stage: Node = _stage_world_2d if i % 2 == 0 else _stage_layer_2d
		stage.add_child(ghost)
		var at := view_size * 0.5 + _cell(floori(i / 2.0), grid) * spacing_px
		if ghost is Node2D:
			(ghost as Node2D).position = at
		elif ghost is Control:
			(ghost as Control).position = at


func _ghost_of(item: Object) -> Node:
	if not is_instance_valid(item):
		return null  # a hidden node the level freed meanwhile
	if item is PackedScene:
		return WarmupGhost.of_scene(item as PackedScene)
	if item is Material:
		return WarmupGhost.of_material(item as Material)
	if item is Node:
		return WarmupGhost.of_node(item as Node)
	return null


## A 3D stage in front of the camera (with a camera of its own when the level has none), a 2D stage on the level's
## canvas and a canvas layer just under the screen.
func _make_stages(with_3d: bool) -> void:
	if _stage_3d == null:
		_stage_3d = Node3D.new()
		_stage_3d.name = "WarmupStage3D"
		add_child(_stage_3d)
		# A Node2D under this plain Node draws on the viewport's own canvas, with the level's 2D lights.
		_stage_world_2d = Node2D.new()
		_stage_world_2d.name = "WarmupStageWorld2D"
		add_child(_stage_world_2d)
		_stage_layer_2d = CanvasLayer.new()
		_stage_layer_2d.name = "WarmupStageLayer2D"
		add_child(_stage_layer_2d)
	_stage_layer_2d.layer = _screen.layer - 1 if _screen != null else 1
	var view_camera := _view_camera(with_3d)
	if view_camera != null:
		var front := view_camera.global_transform
		_stage_3d.global_transform = front.translated_local(Vector3(0.0, 0.0, -_distance(view_camera)))


## `camera`, else the viewport's; with `make` and none, a camera of its own, current until the end.
func _view_camera(make: bool) -> Camera3D:
	if camera != null:
		return camera
	var current := get_viewport().get_camera_3d()
	if current != null:
		return current
	if not make:
		return null
	_own_camera = Camera3D.new()
	_own_camera.name = "WarmupCamera"
	add_child(_own_camera)
	_own_camera.make_current()
	return _own_camera


func _distance(view_camera: Camera3D) -> float:
	return clampf(distance_m, view_camera.near * 2.0, maxf(view_camera.near * 2.0, view_camera.far * 0.5))


## How much the camera sees across, at the distance of the stage (the smaller of width and height).
func _view_size_m() -> float:
	var view_camera := _view_camera(false)
	if view_camera == null:
		return distance_m
	var view := get_viewport().get_visible_rect().size
	var aspect := view.x / maxf(view.y, 1.0)
	var across := view_camera.size
	if view_camera.projection != Camera3D.PROJECTION_ORTHOGONAL:
		across = 2.0 * _distance(view_camera) * tan(deg_to_rad(view_camera.fov) * 0.5)
	var height := across if view_camera.keep_aspect == Camera3D.KEEP_HEIGHT else across / aspect
	return minf(height, height * aspect)


func _show_environment(environment: Environment) -> void:
	var view_camera := _view_camera(true)
	if _environment_camera == null:
		_environment_camera = view_camera
		_environment_before = view_camera.environment
	view_camera.environment = environment
	_showing_environment = true


func _restore_environment() -> void:
	if _environment_camera != null and is_instance_valid(_environment_camera):
		_environment_camera.environment = _environment_before
	_environment_camera = null
	_environment_before = null


## The first pass fills 90 %; each pass after it, the rest of the way (never back).
func _ratio() -> float:
	if plan.size() == 0:
		return 1.0
	var done := float(plan.taken() - _waiting_environments.size()) / float(plan.size())
	if _pass == 1:
		return done * 0.9
	return maxf(_last_ratio, 0.9 + 0.1 * done * (float(_pass - 1) / float(max_passes - 1)))


## The last pass had a slow frame: the list again, from the start.
func _next_pass() -> void:
	_pass += 1
	_pass_was_slow = false
	plan.rewind()


func _report(ratio: float) -> void:
	if ratio == _last_ratio:
		return
	_last_ratio = ratio
	progressed.emit(ratio)


func _free_ghosts() -> void:
	for ghost in _ghosts:
		if is_instance_valid(ghost):
			ghost.queue_free()
	_ghosts.clear()


func _finish() -> void:
	_running = false
	_done = true
	_free_ghosts()
	_waiting_environments.clear()
	_restore_environment()
	for stage: Node in [_stage_3d, _stage_world_2d, _stage_layer_2d, _own_camera]:
		if stage != null and is_instance_valid(stage):
			stage.queue_free()
	_stage_3d = null
	_stage_world_2d = null
	_stage_layer_2d = null
	_own_camera = null
	_report(1.0)
	finished.emit()


static func _grid(count: int) -> Vector2i:
	var columns := maxi(1, ceili(sqrt(float(count))))
	return Vector2i(columns, maxi(1, ceili(float(count) / float(columns))))


static func _cell(index: int, grid: Vector2i) -> Vector2:
	return Vector2(index % grid.x - (grid.x - 1) * 0.5, floorf(float(index) / grid.x) - (grid.y - 1) * 0.5)


func _print_list() -> void:
	var preview := WarmupPlan.new()
	_build_plan(preview)
	print("Warmup %s: %d to warm" % [name, preview.size()])
	for item in preview.items():
		var what := ""
		if item is Resource:
			var resource := item as Resource
			what = resource.resource_path if not resource.resource_path.is_empty() else resource.get_class()
		elif item is Node:
			what = "hidden node %s" % (item as Node).name
		print("  %s %s" % [item.get_class(), what])
