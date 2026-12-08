@tool
extends Control

## Editor only: the poses of a beat over the next WINDOW_S seconds, drawn as a strip: each pose a
## block as long as it holds, the steps as ticks under it. It follows the beat's numbers as they
## change. For a Rotoscope it uses the node's beat and rng_seed (rng_seed 0: one possible take);
## `take` draws another take of a random beat.

## Seconds the strip shows.
const WINDOW_S := 2.0
const HEIGHT := 30.0
const POSE_COLORS: Array[Color] = [Color(0.95, 0.62, 0.25), Color(0.78, 0.45, 0.16)]
const STEP_COLOR := Color(1.0, 1.0, 1.0, 0.35)
const BACK_COLOR := Color(0.0, 0.0, 0.0, 0.25)

## What it shows: a Rotoscope (its beat and rng_seed) or a RotoBeat.
var source: Object
## Another take of a random beat: each number draws different holds.
var take := 0:
	set(value):
		take = value
		_stale = true

var _holds_s := PackedFloat32Array()
var _fps := 0.0
# What the strip was measured for, and whether the beat changed since.
var _watched: RotoBeat
var _measured_seed := 0
var _measured_take := 0
var _stale := true


func _init() -> void:
	custom_minimum_size = Vector2(0.0, HEIGHT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	if not is_instance_valid(source):
		return
	var beat := shown_beat()
	if beat != _watched:
		if _watched != null and _watched.changed.is_connected(_on_changed):
			_watched.changed.disconnect(_on_changed)
		_watched = beat
		_stale = true
		if beat != null:
			beat.changed.connect(_on_changed)
	if _stale or _seed() != _measured_seed or take != _measured_take:
		_measure()


func _exit_tree() -> void:
	if _watched != null and _watched.changed.is_connected(_on_changed):
		_watched.changed.disconnect(_on_changed)
	_watched = null


## The beat it shows.
func shown_beat() -> RotoBeat:
	if source is Rotoscope:
		return (source as Rotoscope).beat
	return source as RotoBeat


## The seconds each pose holds in the window, from the first.
func holds_s() -> PackedFloat32Array:
	return _holds_s


## Poses that start in the window.
func poses_shown() -> int:
	var count := 0
	var at := 0.0
	for hold in _holds_s:
		if at >= WINDOW_S - 0.0001:
			break
		count += 1
		at += hold
	return count


func _on_changed() -> void:
	_stale = true


func _seed() -> int:
	if source is Rotoscope:
		return (source as Rotoscope).rng_seed
	return 0


func _measure() -> void:
	_stale = false
	_measured_seed = _seed()
	_measured_take = take
	var beat := shown_beat()
	_holds_s = PackedFloat32Array()
	_fps = 0.0
	if beat != null:
		_fps = beat.fps
		var rng := RandomNumberGenerator.new()
		rng.seed = (_seed() if _seed() != 0 else 1) + take * 7919
		# The shortest hold is one step shortened by the most jitter: enough poses to fill the window.
		var count := ceili(WINDOW_S * beat.fps / (1.0 - beat.jitter)) + 1
		_holds_s = RotoClock.new(beat).upcoming_holds_s(count, rng)
	queue_redraw()


func _draw() -> void:
	var area := Rect2(Vector2.ZERO, size)
	draw_rect(area, BACK_COLOR)
	if _holds_s.is_empty():
		var font := get_theme_default_font()
		draw_string(font, Vector2(6.0, size.y * 0.65), "No beat: a step every frame", HORIZONTAL_ALIGNMENT_LEFT)
		return
	var per_s := size.x / WINDOW_S
	var pose_h := size.y - 8.0
	var at := 0.0
	var index := 0
	for hold in _holds_s:
		if at >= WINDOW_S:
			break
		var x0 := at * per_s
		var x1 := minf(at + hold, WINDOW_S) * per_s
		draw_rect(Rect2(x0 + 1.0, 1.0, maxf(x1 - x0 - 2.0, 1.0), pose_h - 2.0), POSE_COLORS[index % 2])
		at += hold
		index += 1
	if _fps > 0.0:
		var step_s := 1.0 / _fps
		var t := 0.0
		while t <= WINDOW_S:
			var x := t * per_s
			draw_line(Vector2(x, pose_h + 1.0), Vector2(x, size.y), STEP_COLOR, 1.0)
			t += step_s
