extends Node3D

## The meadow: a grandfather clock in a field of grass under a fir wood, with a volumetric sky, its
## day and weather (SkyKit), the grass, the trees' wind, pollen, blown blades and rain (GrassKit),
## god rays, glare and a lens (PostKit), and low mist (MistKit). The kits do not know each other;
## this script is the only place that joins them: the clock reads the day's hour, the candles the
## grass's wind, and the rain key moves the weather, the wind and the rain together. The low mist
## keeps a slow wind of its own (set on the MistField3D), so it does not move to the grass's beat.
## Every node is set up in the inspector; this only joins them and reacts to keys.
##
## The day runs from the start, an hour every 10 s, and the clouds with it (SkyDayCycle.day_length,
## SkyComposer.time_scale).
##
## Space: calm, breeze, gale. R: rain on and off. F: a lightning strike. T: the next hour; Y: the
## day stops or runs again. C: the firs' crowns on and off. 1 to 4: views. H: hide this help.

## The tree and grass sways, so their numbers reach their materials (each writes its own on load).
@export var sways: Array[GrassSway] = []
## The firs' leaf materials: C takes their crowns away and gives them back (fitted with «Fit crown»).
@export var crown_materials: Array[ShaderMaterial] = []
## Space steps the wind through these, times the wind's own strength and speed.
@export var wind_steps := PackedFloat32Array([0.35, 1.0, 1.4])
## It rains from the start (R stops it).
@export var raining_at_start := true
## The wind step while it rains.
@export var rain_wind_step := 1
## The weather while it rains, and how long it takes to come and go (s).
@export_range(0.0, 1.0, 0.01) var rain_cover := 0.86
@export_range(0.0, 1.0, 0.01) var rain_storm := 0.6
@export var rain_in_s := 12.0
## T steps the day through these hours.
@export var hours := PackedFloat32Array([8.5, 12.5, 16.5, 18.4])
## The candles light the ground fully with the sun below x degrees, and not at all above y.
@export var candles_dark_below_deg := Vector2(-2.0, 10.0)
## The views of keys 1 to 4: yaw (°), pitch (°), distance (m), field of view (°).
@export var views: Array[Vector4] = [
	Vector4(0.0, 5.0, 10.0, 36.0),
	Vector4(0.0, 3.0, 3.4, 35.0),
	Vector4(-28.0, 8.0, 9.0, 50.0),
	Vector4(0.0, 20.0, 22.0, 50.0),
]

var _wind_step := 1
var _raining := false
var _clear_cover := 0.5
var _crowns: Dictionary[ShaderMaterial, AABB] = {}
var _rain_tween: Tween
var _candles: Array[CandleHolder] = []

@onready var _field: GrassField3D = %GrassField3D
@onready var _day: SkyDayCycle = %SkyDayCycle
@onready var _weather: SkyWeather = %SkyWeather
@onready var _clock: ClockHands = %GrandfatherClock
@onready var _camera: OrbitCamera = %Camera
@onready var _rain: GrassWindParticles = %RainParticles
@onready var _wind_particles: GrassWindParticles = %WindParticles
@onready var _near_blades: GrassWindParticles = %NearBlades
@onready var _help: Label = %Help
@onready var _sun: DirectionalLight3D = $Sun
@onready var _base_strength := _field.wind.strength
@onready var _base_speed := _field.wind.speed


func _ready() -> void:
	_clear_cover = _weather.cover
	_rain.amount_ratio = 0.0
	_rain_emitting(false)
	if raining_at_start:
		_set_rain(true, 0.0)
	for material in crown_materials:
		_crowns[material] = GrassCrown.box_of(material)
	_candles.assign($Candles.get_children())
	# The clock casts the candles' shadows too (CandleHolder.shadow_layer).
	for shape in _clock.find_children("*", "GeometryInstance3D", true, false):
		(shape as GeometryInstance3D).layers |= 1 << (_candles[0].shadow_layer - 1)


func _process(_delta: float) -> void:
	_clock.hour = _day.hour
	# A candle's light is lost in daylight: the candles light the ground as the sun goes down.
	var sun_height := rad_to_deg(asin(clampf(_sun.global_basis.z.y, -1.0, 1.0)))
	var dark := 1.0 - smoothstep(candles_dark_below_deg.x, candles_dark_below_deg.y, sun_height)
	# The flames, their light and their sparks lean with the grass's wind.
	var wind := _field.wind.current_direction * maxf(_field.wind.current_strength, 0.0)
	for holder in _candles:
		holder.light_scale = dark
		holder.wind = wind
	_help.text = _help_text()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_SPACE:
			_set_wind((_wind_step + 1) % wind_steps.size())
		KEY_R:
			_set_rain(not _raining)
		KEY_F:
			_weather.strike()
		KEY_T:
			_day.hour = _next_hour()
		KEY_Y:
			_day.running = not _day.running
		KEY_C:
			_toggle_crowns()
		KEY_H:
			_help.visible = not _help.visible
		KEY_1, KEY_2, KEY_3, KEY_4:
			var view := views[key.keycode - KEY_1]
			_camera.set_view(view.x, view.y, view.z, view.w)


func _set_wind(step: int) -> void:
	_wind_step = step
	_field.wind.strength = _base_strength * wind_steps[step]
	_field.wind.speed = _base_speed * wind_steps[step]
	_wind_particles.amount_ratio = clampf(wind_steps[step], 0.25, 1.0)
	_near_blades.amount_ratio = clampf(wind_steps[step], 0.15, 1.0)


## Brings the rain in (or out) over `seconds` (-1: rain_in_s), with its weather and wind.
func _set_rain(on: bool, seconds := -1.0) -> void:
	_raining = on
	var over := rain_in_s if seconds < 0.0 else seconds
	if on:
		_weather.change_to(rain_cover, rain_storm, over)
		_set_wind(rain_wind_step)
	else:
		_weather.change_to(_clear_cover, 0.0, over)
		_set_wind(1)
	if _rain_tween != null:
		_rain_tween.kill()
	if on:
		_rain_emitting(true)
	_rain_tween = create_tween()
	_rain_tween.tween_property(_rain, ^"amount_ratio", 1.0 if on else 0.0, maxf(over * 0.6, 0.01))
	if not on:
		_rain_tween.tween_callback(_rain_emitting.bind(false))


func _rain_emitting(on: bool) -> void:
	for emitter in _rain.emitters():
		emitter.emitting = on


func _next_hour() -> float:
	for hour in hours:
		if hour > _day.hour + 0.01:
			return hour
	return hours[0]


func _toggle_crowns() -> void:
	var on := false
	for material in _crowns:
		on = GrassCrown.box_of(material).has_volume()
		break
	for material in _crowns:
		GrassCrown.write(material, AABB() if on else _crowns[material])


func _help_text() -> String:
	var names := ["calm", "breeze", "gale"]
	return (
		"%d fps   %02d:%02d %s   wind: %s   %s\n" % [
			Engine.get_frames_per_second(),
			int(_day.hour),
			int(fposmod(_day.hour, 1.0) * 60.0),
			"(running)" if _day.running else "",
			names[_wind_step] if _wind_step < names.size() else str(_wind_step),
			"rain" if _raining else "",
		]
		+ "Drag: turn   Wheel: closer   1-4: views   Space: wind   R: rain   F: lightning\n"
		+ "T: next hour   Y: stop / run the day   C: crowns   P: settings   H: hide"
	)
