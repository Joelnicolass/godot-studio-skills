extends Node3D

## The meadow as a horror beat: meadow.tscn with HourDread playing over it as soon as the scene opens,
## then DollReveal. This script joins them, as meadow.gd joins the meadow: the day stands still at
## `start_hour`, and each strike moves it on by an hour, on the hour: the hour hand glides to the
## next hour (the minute hand stays at twelve), and the sun and the sky go with it. The mist starts
## as the meadow's and climbs and thickens all along, faster as the strikes come sooner. Every jolt
## of the camera comes with a jolt of the lens and a lightning strike. After the last strike the
## reveal plays, then it all plays again. The help and the settings panel are hidden. Each sound is
## a player with no stream yet: it plays at its moment once it has one.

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
## The mist once the picture is back, set in the dark: low round the doll, which parts it as it
## crawls (height m, density).
@export var mist_after := Vector2(0.35, 0.75)
## Hidden while it plays.
@export var overlays: Array[CanvasLayer] = []
## The hour it begins at: with HourDread's 7 strikes, 17:00 ends at midnight.
@export_range(0.0, 24.0, 1.0, "suffix:h") var start_hour := 17.0
## How long the hour hand takes to reach the next hour (s).
@export_range(0.0, 3.0, 0.05, "suffix:s") var sweep_s := 0.8
## After the last black it plays again from the start, this much later (s). R plays it again at once.
@export_range(0.0, 30.0, 0.5, "suffix:s") var again_after_s := 4.0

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
## The last black.
@export var end: AudioStreamPlayer

var _hour := 0.0
var _sweep: Tween
var _mist_from := Vector2.ZERO
var _mist_climbs := true


func _ready() -> void:
	day.running = false
	clock.hours_only = true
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
	reveal.finished.connect(_on_end)
	_play(ambience)


func _on_struck(count: int, strikes: int) -> void:
	# From the hour it was to the next, on the hour, even if the last sweep is still going.
	var from := roundf(_hour)
	_hour = from + 1.0
	if _sweep != null:
		_sweep.kill()
	_sweep = create_tween()
	_sweep.tween_method(_set_hour, from, _hour, sweep_s).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if strike != null:
		strike.pitch_scale = lerpf(strike_pitch.x, strike_pitch.y, float(count - 1) / maxf(strikes - 1, 1))
	_play(strike)


func _process(_delta: float) -> void:
	if _mist_climbs:
		var climbed := _mist_from + mist_rise * dread.progress()
		mist.height = climbed.x
		mist.density = climbed.y


func _set_hour(hour: float) -> void:
	day.hour = fposmod(hour, 24.0)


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
	get_tree().create_timer(again_after_s).timeout.connect(get_tree().reload_current_scene)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and key.keycode == KEY_R:
		get_tree().reload_current_scene()


func _play(player: AudioStreamPlayer) -> void:
	if player != null and player.stream != null:
		player.play()
