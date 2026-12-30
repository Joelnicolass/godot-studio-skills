class_name StrokeRun
extends RefCounted
## The beat of a stroke as plain numbers: where its head is, how closed it is, how hard the air is pulled and how far
## its wave got. `play()` runs the whole beat of its style; or drive it by hand with `open()`, `head`, `strike()` and
## `close()`. It draws nothing: a Stroke3D or a Stroke2D shows it (theirs is in `run`).

## It starts: from nothing, or again.
signal started
## It hits.
signal struck
## It closed and its wave is over.
signal finished

## How hard the air is pulled before it hits; 1 after.
const AIR_BEFORE := 0.4

## Whose beat it plays. The node sets it.
var style: StrokeStyle
## How far along the line it got, 0 to 1. `play()` moves it; after `open()` it is yours.
var head := 0.0
## How closed it is: at 1 there is no stroke.
var closed := 1.0
## How hard the air is pulled, 0 to 1.
var air := 0.0
## How much of the wave's time went by: at 1 there is no wave.
var wave := 1.0
## The clock of what flows on it, in seconds times the style's `flow`. It never goes back.
var clock := 0.0
## The line grows on its own behind something that moves, so the head is always at its end. The node sets it.
var is_trace := false

# Seconds into the beat; less than 0 when it is driven by hand.
var _beat := -1.0
# Seconds since it started to close; less than 0 while it is open.
var _closing := -1.0
var _pulled := 0.0
# Seconds into the wave: less than 0 while it waits for the stick to end.
var _wave_at := INF


## How many of its style's seconds went by in a frame of `delta`. With `real_time`, a slowed game does not slow it.
static func seconds(delta: float, of_style: StrokeStyle) -> float:
	if of_style == null or not of_style.real_time or Engine.time_scale == 1.0:
		return delta
	if Engine.time_scale > 0.0:
		return delta / Engine.time_scale
	# Frozen: the frame says nothing, so it goes by the screen's own pace.
	var rate := DisplayServer.screen_get_refresh_rate()
	return 1.0 / rate if rate > 0.0 else 1.0 / 60.0


## Whether there is anything to draw.
func is_on() -> bool:
	return closed < 1.0 or wave < 1.0


## The wave now, in widths: how far it got from where it left, and how hard it pushes (0 while there is none).
func wave_radius() -> float:
	return style.wave_reach * (1.0 - (1.0 - wave) * (1.0 - wave)) if style != null else 0.0


func wave_now() -> float:
	if style == null or wave >= 1.0 or _wave_at < 0.0:
		return 0.0
	return style.wave_push * (1.0 - wave) * (1.0 - wave)


## Whether it is on its way out: `close()` was called, by you or by the beat.
func is_closing() -> bool:
	return _closing >= 0.0


## Plays the whole beat from its start. With `stays_open` in the style it waits, open, for `close()`.
func play() -> void:
	_start()
	_beat = 0.0
	_pose(0.0)
	started.emit()


## Opens it with the head at its start and leaves the rest to you: move `head`, call `strike()` when it hits and
## `close()` at the end.
func open() -> void:
	_start()
	head = 1.0 if is_trace else 0.0
	air = 1.0 if is_trace else AIR_BEFORE
	started.emit()


## It hits, now: the air pulls all it can and the wave leaves from where the head is.
func strike() -> void:
	_hit(0.0)


## Closes it in the style's `close_time`. Nothing happens if it is closed or closing.
func close() -> void:
	if closed >= 1.0 or _closing >= 0.0:
		return
	_closing = 0.0
	_pulled = air
	_beat = -1.0


## Takes it away at once, with no `finished`.
func stop() -> void:
	closed = 1.0
	wave = 1.0
	air = 0.0
	_beat = -1.0
	_closing = -1.0
	_wave_at = INF


## Moves it `delta` seconds on. The node calls it in every frame.
func step(delta: float) -> void:
	if style == null or not is_on():
		return
	clock += delta * style.flow
	if _wave_at < INF:
		_wave_at += delta
		wave = clampf(_wave_at / style.wave_time, 0.0, 1.0)
	if _closing >= 0.0:
		_closing += delta
		_close_by(_closing)
	elif _beat >= 0.0:
		var before := _beat
		_beat += delta
		_pose(_beat)
		if before < style.hit_time() + 0.000001 and _beat >= style.hit_time() and air < 1.0:
			_hit(style.stick_time - (_beat - style.hit_time()))
		if _beat >= style.open_time() and not style.stays_open:
			var late := _beat - style.open_time()
			close()
			_closing = late
			_close_by(late)
	if not is_on():
		stop()
		finished.emit()


## Shows how it is `at` seconds into its beat, with no signal and nothing moving on (the editor's preview, a cutscene
## that is scrubbed).
func seek(at: float) -> void:
	if style == null:
		return
	_start()
	_pose(minf(at, style.open_time()))
	if at >= style.hit_time():
		air = 1.0
	var since := at - style.arrive_time - style.stick_time
	wave = clampf(since / style.wave_time, 0.0, 1.0) if style.wave_push > 0.0 and since >= 0.0 else 1.0
	if at > style.open_time():
		_pulled = air
		_close_by(at - style.open_time())


func _start() -> void:
	stop()
	closed = 0.0
	head = 0.0


# The head `at` seconds into the beat.
func _pose(at: float) -> void:
	var hit_at := 1.0 if is_trace else style.hit_at
	if at < style.arrive_time:
		head = 1.0 if is_trace else hit_at * ease(at / style.arrive_time, style.arrive_ease)
		air = AIR_BEFORE
		return
	var after := at - style.arrive_time - style.stick_time
	var share := clampf(after / style.follow_time, 0.0, 1.0) if style.follow_time > 0.0 else float(after >= 0.0)
	head = lerpf(hit_at, 1.0, 1.0 - (1.0 - share) * (1.0 - share))


func _hit(wait: float) -> void:
	air = 1.0
	if style != null and style.wave_push > 0.0:
		_wave_at = -wait
		wave = clampf(_wave_at / style.wave_time, 0.0, 1.0)
	struck.emit()


func _close_by(at: float) -> void:
	closed = clampf(at / style.close_time, 0.0, 1.0) if style.close_time > 0.0 else 1.0
	air = _pulled * (1.0 - closed) * (1.0 - closed)
