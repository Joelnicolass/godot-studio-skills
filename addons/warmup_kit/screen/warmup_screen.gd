@icon("res://addons/warmup_kit/icons/warmup_screen.svg")
class_name WarmupScreen
extends CanvasLayer

## The screen that covers a load: a bar and what it is doing. For your game's look, make an inherited scene of
## warmup_screen.tscn and change its nodes and theme there.
## - A Warmup with this scene in `screen` shows it while it warms and closes it at the end.
## - `WarmupScreen.change_scene(get_tree(), "res://level.tscn")` covers a scene change: it loads the scene on a
##   thread (on the web without threads, at once), swaps it, and hands itself to that scene's Warmup, or closes
##   when it has none. The bar goes to half while the files load and the rest while the level warms.
## - Your own load can drive it too: `show_progress(ratio, text)` and `close()`.

## The scene at `path` did not load: the screen closes and the game stays where it was (give the player back the
## button that started it).
signal failed(path: String)

enum Phase { SHOWN, LOADING, HANDING_OVER, WARMING, CLOSING }

const GROUP := &"warmup_screen"
## The kit's own screen, used when `change_scene` gets none.
const DEFAULT_SCENE := "res://addons/warmup_kit/screen/warmup_screen.tscn"

## The screen that `change_scene` is changing with now, by id (0: none).
static var _changing_id := 0

## While the files of a scene load (a translation key works too).
@export var loading_text := "Loading"
## While a Warmup draws (a translation key works too).
@export var warming_text := "Getting ready"
## Fade out when it closes. 0: it goes at once.
@export_range(0.0, 2.0, 0.05, "suffix:s") var fade_s := 0.25
## Frames it waits after a scene change for a Warmup to take it over before it closes.
@export_range(1, 30, 1, "suffix:frames") var handover_frames := 3
## Frames it is drawn before the load starts: on the web without threads the load blocks, so the screen must already
## be on screen.
@export_range(1, 10, 1, "suffix:frames") var frames_before_load := 2

@export_group("Nodes")
## The bar (a ProgressBar, or any Range).
@export var bar: Range
## The text of what it is doing.
@export var status: Label
## What fades out when it closes (the whole cover).
@export var cover: CanvasItem

var phase := Phase.SHOWN

var _path := ""
var _requested := false
var _from_load := false
var _frames_left := 0
var _fade_left_s := 0.0
var _warmup: Warmup


## Covers a change to the scene at `path`: shows `screen_scene` (empty: the kit's), loads the scene, swaps it, and
## follows its Warmup. Returns the screen (null when `screen_scene` is not a WarmupScreen: then it only changes).
## While one change is on its way, a second call does nothing and returns that screen.
static func change_scene(tree: SceneTree, path: String, screen_scene: PackedScene = null) -> WarmupScreen:
	var changing := instance_from_id(_changing_id) as WarmupScreen if is_instance_id_valid(_changing_id) else null
	if changing != null and changing.phase in [Phase.SHOWN, Phase.LOADING, Phase.HANDING_OVER]:
		push_warning("WarmupScreen.change_scene: a change to %s is on its way; %s waits" % [changing._path, path])
		return changing
	var scene := screen_scene if screen_scene != null else load(DEFAULT_SCENE) as PackedScene
	var node := scene.instantiate() if scene != null else null
	var screen := node as WarmupScreen
	if screen == null:
		push_error("WarmupScreen.change_scene: the screen must be warmup_screen.tscn or a scene inherited from it.")
		if node != null:
			node.free()
		tree.change_scene_to_file(path)
		return null
	screen._path = path
	_changing_id = screen.get_instance_id()
	tree.root.add_child.call_deferred(screen)
	return screen


## The screen covering the game now (null: none), not one that is closing.
static func current(tree: SceneTree) -> WarmupScreen:
	for node in tree.get_nodes_in_group(GROUP):
		var screen := node as WarmupScreen
		if screen != null and screen.phase != Phase.CLOSING:
			return screen
	return null


func _init() -> void:
	# It keeps loading and fading while the game is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	if _path.is_empty():
		show_progress(0.0, "")
		return
	_from_load = true
	phase = Phase.LOADING
	_frames_left = frames_before_load
	show_progress(0.0, loading_text)


func _process(delta: float) -> void:
	match phase:
		Phase.LOADING:
			if not _requested:
				_frames_left -= 1
				if _frames_left <= 0:
					_request_load()
			else:
				_poll_load()
		Phase.HANDING_OVER:
			_frames_left -= 1
			if _frames_left <= 0:
				close()
		Phase.CLOSING:
			_fade_left_s -= delta
			if cover != null and fade_s > 0.0:
				cover.modulate.a = clampf(_fade_left_s / fade_s, 0.0, 1.0)
			if _fade_left_s <= 0.0:
				queue_free()


## Shows how far it got (0 to 1) and, when `text` is not empty, what it is doing.
func show_progress(ratio: float, text: String) -> void:
	if bar != null:
		bar.value = lerpf(bar.min_value, bar.max_value, clampf(ratio, 0.0, 1.0))
	if status != null and not text.is_empty():
		status.text = text


## Follows `warmup` (Warmup does it): its progress fills the bar and its end closes the screen.
func follow(warmup: Warmup) -> void:
	if warmup == null or phase == Phase.CLOSING or warmup == _warmup:
		return
	if _warmup != null and is_instance_valid(_warmup):
		for connection: Array in [
			[_warmup.progressed, _on_warm_progressed], [_warmup.finished, close], [_warmup.tree_exiting, close]
		]:
			var heard := connection[0] as Signal
			if heard.is_connected(connection[1]):
				heard.disconnect(connection[1])
	_warmup = warmup
	phase = Phase.WARMING
	show_progress(0.5 if _from_load else 0.0, warming_text)
	warmup.progressed.connect(_on_warm_progressed)
	warmup.finished.connect(close, CONNECT_ONE_SHOT)
	warmup.tree_exiting.connect(close, CONNECT_ONE_SHOT)


## Fades out (`fade_s`) and goes away.
func close() -> void:
	if phase == Phase.CLOSING:
		return
	phase = Phase.CLOSING
	_fade_left_s = fade_s
	if fade_s <= 0.0:
		queue_free()


## Asks for the scene once the screen has been drawn. Without a thread (refused), it loads it here.
func _request_load() -> void:
	_requested = true
	if ResourceLoader.load_threaded_request(_path) != OK:
		push_warning("WarmupScreen: cannot load %s on a thread; loading it here" % _path)
		_swap(load(_path) as PackedScene)


func _poll_load() -> void:
	var progress: Array = []
	match ResourceLoader.load_threaded_get_status(_path, progress):
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			if not progress.is_empty():
				show_progress(float(progress[0]) * 0.5, loading_text)
		ResourceLoader.THREAD_LOAD_LOADED:
			_swap(ResourceLoader.load_threaded_get(_path) as PackedScene)
		_:
			push_error("WarmupScreen: cannot load %s" % _path)
			failed.emit(_path)
			close()


func _swap(scene: PackedScene) -> void:
	if scene == null:
		push_error("WarmupScreen: %s is not a scene" % _path)
		failed.emit(_path)
		close()
		return
	show_progress(0.5, loading_text)
	phase = Phase.HANDING_OVER
	_frames_left = handover_frames
	get_tree().change_scene_to_packed(scene)


func _on_warm_progressed(ratio: float) -> void:
	var base := 0.5 if _from_load else 0.0
	show_progress(base + ratio * (1.0 - base), warming_text)
