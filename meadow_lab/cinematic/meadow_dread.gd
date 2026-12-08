extends Node3D

## The meadow as a horror beat: meadow.tscn with HourDread playing over it as soon as the scene opens,
## then DollReveal. This script joins them, as meadow.gd joins the meadow: the day stands still at
## `start_hour`, and each strike moves it on by an hour, on the hour: the hour hand ticks to the
## next hour (drawing back, swinging, bouncing; the minute hand stays at twelve), and the sun and
## the sky go with it. The mist starts low and climbs and thickens all along, faster as the strikes
## come sooner. Every jolt of the camera comes with a jolt of the lens and a lightning strike. After
## the last strike the reveal plays, then the game (`next_scene`) begins, or it all plays again. The
## help and the settings panel are hidden. Each sound is a player with no stream yet: it plays at
## its moment once it has one.

@export var day: SkyDayCycle
@export var weather: SkyWeather
@export var dread: HourDread
@export var reveal: DollReveal
## Its kicks bring the lens jolt and the lightning.
@export var shake: CameraShake
@export var lens: LensJolt
## Its minute hand is held at twelve.
@export var clock: ClockHands
## It climbs as HourDread goes on.
@export var mist: MistField3D
## How much the mist has climbed by the last strike: its height (m) and its density, over its own.
@export var mist_rise := Vector2(1.65, 0.65)
## The mist once the picture is back, set in the dark: low as at the start, under the grass round
## the doll, which parts it as it crawls (height m, density).
@export var mist_after := Vector2(0.15, 0.7)
## Hidden while it plays.
@export var overlays: Array[CanvasLayer] = []
## The hour it begins at: with HourDread's 7 strikes, 17:00 ends at midnight.
@export_range(0.0, 24.0, 1.0, "suffix:h") var start_hour := 17.0
@export_group("Hour hand")
## Each tick of the hour hand, as an animator would draw it: it draws back a little (anticipation),
## swings to the next hour fast, slowing in and out, overshoots it and bounces back and forth until
## it settles (follow-through). The sun and the sky move with it.
## How long a whole tick takes, from the draw back to the last bounce (s).
@export_range(0.1, 3.0, 0.05, "suffix:s") var tick_s := 1.0
## How far it draws back first, and how far past the hour it swings (a share of an hour: 1 is 30°).
@export_range(0.0, 0.5, 0.01) var anticipation := 0.2
@export_range(0.0, 0.5, 0.01) var overshoot := 0.25
## The share of the tick spent drawing back, and swinging; the rest is the bounces.
@export_range(0.05, 0.5, 0.01) var draw_back_share := 0.25
@export_range(0.05, 0.5, 0.01) var swing_share := 0.2
## How many times it swings back and forth while settling.
@export_range(0.5, 6.0, 0.5) var bounces := 2.5
@export_group("")
## The volumetric fog's cells across the screen and in depth (Godot's own: 64): the backlight's
## beams through its branches need finer ones to show as shafts.
@export_range(32, 256, 8) var fog_cells := 160
## After the last black, this much later (s), it goes on to `next_scene`, or plays again from the
## start if there is none. R plays it again at once.
@export_range(0.0, 30.0, 0.5, "suffix:s") var again_after_s := 1.0
## The scene it goes on to after the last black: the doll as a character to play. Empty: it plays
## again, over and over.
@export_file("*.tscn") var next_scene := ""

@export_group("Sounds")
## Under everything, from the start.
@export var ambience: AudioStreamPlayer
## Each strike of the hour.
@export var strike: AudioStreamPlayer
## Its pitch at the first strike and at the last: lower and lower.
@export var strike_pitch := Vector2(1.0, 0.7)
## After each lightning, as late as the lightning is far.
@export var thunder: AudioStreamPlayer
## The cut to black.
@export var cut: AudioStreamPlayer
## The picture back after the black, as the doll comes at the camera until it laughs.
@export var approach: AudioStreamPlayer
## The last black.
@export var end: AudioStreamPlayer

var _hour := 0.0
var _sweep: Tween
var _mist_from := Vector2.ZERO
var _mist_climbs := true


func _ready() -> void:
	day.running = false
	clock.hours_only = true
	RenderingServer.environment_set_volumetric_fog_volume_size(fog_cells, fog_cells)
	_mist_from = Vector2(mist.height, mist.density)
	_hour = start_hour
	day.hour = start_hour
	for overlay in overlays:
		overlay.visible = false
	dread.struck.connect(_on_struck)
	dread.finished.connect(_on_finished)
	weather.struck.connect(_on_lightning)
	shake.kicked.connect(_on_kick)
	reveal.blacked_out.connect(_on_black)
	reveal.revealed.connect(_play.bind(approach))
	reveal.finished.connect(_on_end)
	_play(ambience)


func _on_struck(count: int, strikes: int) -> void:
	# From the hour it was to the next, on the hour, even if the last sweep is still going.
	var from := roundf(_hour)
	_hour = from + 1.0
	if _sweep != null:
		_sweep.kill()
	_sweep = create_tween()
	_sweep.tween_method(_tick.bind(from), 0.0, 1.0, tick_s)
	if strike != null:
		strike.pitch_scale = lerpf(strike_pitch.x, strike_pitch.y, float(count - 1) / maxf(strikes - 1, 1))
	_play(strike)


func _process(_delta: float) -> void:
	if _mist_climbs:
		var climbed := _mist_from + mist_rise * dread.progress()
		mist.height = climbed.x
		mist.density = climbed.y


# The hour at `u` (0 to 1) of a tick from `from` to the next hour.
func _tick(u: float, from: float) -> void:
	day.hour = fposmod(from + _tick_shape(u), 24.0)


# A tick's way from 0 to 1: back to -anticipation (slow in and out), a fast swing to 1 + overshoot
# (slow in, slamming at the end), then bounces about 1, each smaller, ending on it.
func _tick_shape(u: float) -> float:
	var back_end := draw_back_share
	var swing_end := draw_back_share + swing_share
	if u < back_end:
		return -anticipation * smoothstep(0.0, 1.0, u / back_end)
	if u < swing_end:
		var t := (u - back_end) / swing_share
		return lerpf(-anticipation, 1.0 + overshoot, t * t * (2.0 - t))
	var t := (u - swing_end) / maxf(1.0 - swing_end, 0.001)
	return 1.0 + overshoot * cos(t * bounces * TAU) * pow(1.0 - t, 3.0)


func _on_finished() -> void:
	reveal.play()


func _on_kick(amount: float) -> void:
	lens.kick(amount)
	weather.strike()


func _on_lightning(_toward: Vector3, _distance: float, thunder_in: float) -> void:
	if thunder != null and thunder.stream != null:
		get_tree().create_timer(thunder_in).timeout.connect(thunder.play)


func _on_black() -> void:
	dread.stop()
	_mist_climbs = false
	mist.height = mist_after.x
	mist.density = mist_after.y
	_play(cut)


func _on_end() -> void:
	_play(end)
	get_tree().create_timer(again_after_s).timeout.connect(_go_on)


func _go_on() -> void:
	if next_scene.is_empty():
		get_tree().reload_current_scene()
	else:
		get_tree().change_scene_to_file(next_scene)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and key.keycode == KEY_R:
		get_tree().reload_current_scene()


func _play(player: AudioStreamPlayer) -> void:
	if player != null and player.stream != null:
		player.play()
