@tool
@icon("res://addons/sky_kit/icons/sky_weather.svg")
class_name SkyWeather
extends Node
## The weather over the sky: the cloud cover, the storm and the lightning it throws. Its [member
## cover] moves every cloud deck that follows the weather (their cover_from, WEATHER by default): 0.5
## leaves each as it is set, less clears them, more fills them, 1 covers the sky. A SkyLightning layer
## draws the bolts and the flash; [member flash_light] lights the world with them. It writes the
## global shader uniforms skykit_weather (cover, storm) and skykit_flash (toward the last strike and
## how bright it is now), so any shader can read them too; out of the tree it leaves them calm (cover
## 0.5, no storm).
##
## Its [member forecast] (the core) makes the weather a function of the seconds since a shared start
## and a seed: machines with the same [member rng_seed] that [method sync] the same seconds and make
## the same [method change_to] calls see the same strikes, with no message for each one. [signal
## struck] tells when one falls, with what a game needs for its thunder.

## A strike fell: `toward` where it fell (level, unit), `distance` metres away; its thunder is heard
## `thunder_in` seconds from now. Once for each strike, while the game runs (a strike() at once).
signal struck(toward: Vector3, distance: float, thunder_in: float)

## A clock that moves more than this between frames (a sync far away, a loaded game) starts over: the
## strikes it jumped are not told. A smaller step forward tells them; one back tells none twice.
const CATCH_UP_S := 2.0

# Hands out the seeds of weathers left at rng_seed 0: two fresh RandomNumberGenerators made in the
# same microsecond start with the same seed, so every weather takes its own number from this one.
static var _seeds := RandomNumberGenerator.new()

## The cloud cover now: 0 clear, 0.5 every cloud deck as it is set, 1 overcast. Setting it changes
## it at once (change_to takes time).
@export_range(0.0, 1.0, 0.01) var cover := 0.5:
	get:
		return forecast.cover()
	set(value):
		forecast.set_now(value, forecast.storm())
## The storm now, 0 (calm) to 1 (a full storm): darker clouds and, past lightning_from, lightning.
@export_range(0.0, 1.0, 0.01) var storm := 0.0:
	get:
		return forecast.storm()
	set(value):
		forecast.set_now(forecast.cover(), value)
## The weather's clock runs while the game runs (never in the editor, but for a Strike).
@export var running := true

@export_group("Lightning")
## Strikes a minute at a full storm (fewer as it eases).
@export_range(0.0, 120.0, 0.1, "or_greater") var strikes_per_minute := 6.0:
	get:
		return forecast.strikes_per_minute
	set(value):
		forecast.strikes_per_minute = value
## Below this storm there is no lightning.
@export_range(0.0, 1.0, 0.01) var lightning_from := 0.35:
	get:
		return forecast.lightning_from
	set(value):
		forecast.lightning_from = value
## How near a strike can fall.
@export_range(10.0, 100000.0, 10.0, "or_greater", "suffix:m") var near := 800.0:
	get:
		return forecast.near_m
	set(value):
		forecast.near_m = value
## How far a strike can fall. Most fall far.
@export_range(10.0, 100000.0, 10.0, "or_greater", "suffix:m") var far := 12000.0:
	get:
		return forecast.far_m
	set(value):
		forecast.far_m = value
## A light this node flashes with each strike, from where it fell: while the game runs it owns it
## (turns it, sets its colour and energy, hides it between flashes). In the editor a Strike flashes
## it without changing what the scene saves. Set its Sky Mode to Light Only. Empty: no light.
@export var flash_light: DirectionalLight3D:
	set(value):
		_give_light_back()
		flash_light = value
		if flash_light != null and is_inside_tree() and not Engine.is_editor_hint():
			flash_light.visible = false
		update_configuration_warnings()
## The flash light's energy at the brightest flash.
@export_range(0.0, 16.0, 0.01, "or_greater") var flash_energy := 2.0
## The flash light's colour.
@export var flash_color := Color(0.78, 0.84, 1.0)
## Throws a strike now, to see it (in the editor too).
@export_tool_button("Strike", "Play") var strike_button: Callable = _strike_in_editor

@export_group("Seed")
## The seed the strikes come from: the same seed, the same strikes. 0: a seed of its own, new each
## run. An rng assigned in [member rng] wins.
@export var rng_seed := 0:
	set(value):
		rng_seed = value
		if rng == null:
			_seed_from_settings()

## The weather (the core): the cover and the storm over time, and the lightning.
var forecast: SkyForecast:
	get:
		if _forecast == null:
			_forecast = SkyForecast.new()
			_seed_from_settings()
		return _forecast
## The match's RandomNumberGenerator: the strikes take their seed from it (one number, when
## assigned), like the rest of the game. null: [member rng_seed].
var rng: RandomNumberGenerator:
	set(value):
		rng = value
		_seed_from_settings()
## Seconds since the shared start (save it, or sync it).
var time: float:
	get:
		return forecast.time
	set(value):
		forecast.time = value

var _forecast: SkyForecast
var _written := {}
var _preview_left := 0.0
# The clock's time up to which the strikes were told.
var _heard := 0.0
# The editor's Strike flashed the light through the RenderingServer: give its values back.
var _light_lent := false


func _enter_tree() -> void:
	SkyGlobals.declare()
	_written.clear()
	_heard = forecast.time
	if flash_light != null and not Engine.is_editor_hint():
		flash_light.visible = false
	_write()


func _exit_tree() -> void:
	# The decks go back to their own cover, and the storm and the flash stop.
	_written.clear()
	SkyGlobals.write(&"skykit_weather", Vector4(0.5, 0.0, 0.0, 0.0), _written)
	SkyGlobals.write(&"skykit_flash", Vector4(0.0, 1.0, 0.0, 0.0), _written)
	_give_light_back()
	if flash_light != null and not Engine.is_editor_hint():
		flash_light.visible = false


func _process(delta: float) -> void:
	var runs := running and not Engine.is_editor_hint()
	if _preview_left > 0.0:
		_preview_left -= delta
		runs = true
	if not runs:
		_heard = forecast.time
		_write()
		return
	var before := forecast.time
	forecast.advance(delta)
	if not Engine.is_editor_hint():
		_tell_strikes(before)
	_write()


## Takes the cover and the storm to new values over `seconds` (a storm coming in, a sky clearing).
## For players to share it, call it with the same `start` (seconds of the shared clock) on every
## machine; negative: now.
func change_to(cover_to: float, storm_to: float, seconds: float, start := -1.0) -> void:
	forecast.change_to(cover_to, storm_to, seconds, start)


## Sets the weather's clock to the seconds since a shared start: machines with the same seed and
## seconds see the same strikes (send the seconds, not each strike).
func sync(seconds: float) -> void:
	forecast.set_elapsed(seconds)


## A strike now, of the game's own: toward `toward` (zero: anywhere) at `distance` metres (negative:
## anywhere). Only this machine sees it unless every machine makes the call. [signal struck] tells,
## at once.
func strike(toward := Vector3.ZERO, distance := -1.0) -> void:
	var made := forecast.strike(toward, distance)
	var far: float = made["distance"]
	struck.emit(_ground(made["toward"] as Vector3), far, SkyForecast.thunder_delay(far))


func _get_configuration_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if flash_light != null and flash_light.sky_mode != DirectionalLight3D.SKY_MODE_LIGHT_ONLY:
		out.append("flash_light shows in the sky: set its Sky Mode to Light Only, or a sky may take it for the sun.")
	if is_inside_tree():
		var root := get_tree().edited_scene_root if Engine.is_editor_hint() else get_tree().current_scene
		if root != null:
			for node in root.find_children("*", "SkyWeather", true, false):
				if node != self:
					out.append("Another SkyWeather (%s) writes the same weather: keep one." % node.name)
					break
	return out


# Tells the strikes the clock passed since it last did (the natural ones: strike() told its own).
func _tell_strikes(before: float) -> void:
	if before - _heard > CATCH_UP_S or before < _heard - CATCH_UP_S:
		_heard = before
	if forecast.time <= _heard:
		return
	for strike in forecast.strikes_between(_heard, forecast.time):
		if int(strike["key"]) < 0:
			continue
		var distance: float = strike["distance"]
		struck.emit(_ground(strike["toward"] as Vector3), distance, SkyForecast.thunder_delay(distance))
	_heard = forecast.time


func _write() -> void:
	SkyGlobals.write(&"skykit_weather", Vector4(forecast.cover(), forecast.storm(), 0.0, 0.0), _written)
	var flash := forecast.flash()
	if Engine.is_editor_hint() and _preview_left <= 0.0:
		# The editor's clock stands still: it shows a flash only while a Strike plays.
		flash = Vector4(0.0, 1.0, 0.0, 0.0)
	SkyGlobals.write(&"skykit_flash", flash, _written)
	if flash_light == null:
		return
	var bright := flash.w
	var toward := Vector3(flash.x, flash.y, flash.z).normalized()
	var up := Vector3.UP if absf(toward.y) < 0.999 else Vector3.FORWARD
	var basis := Basis.looking_at(-toward, up)
	if Engine.is_editor_hint():
		_flash_in_editor(bright, basis)
		return
	flash_light.visible = bright > 0.001
	if not flash_light.visible or not flash_light.is_inside_tree():
		return
	flash_light.global_basis = basis
	flash_light.light_color = flash_color
	flash_light.light_energy = flash_energy * bright


# In the editor the flash goes through the RenderingServer, so the light's values (what the scene
# saves) never change; they are given back when it ends.
func _flash_in_editor(bright: float, basis: Basis) -> void:
	if bright <= 0.001:
		_give_light_back()
		return
	if not flash_light.is_inside_tree():
		return
	var instance := flash_light.get_instance()
	var light := flash_light.get_base()
	RenderingServer.instance_set_visible(instance, true)
	RenderingServer.instance_set_transform(instance, Transform3D(basis, flash_light.global_position))
	RenderingServer.light_set_color(light, flash_color)
	RenderingServer.light_set_param(light, RenderingServer.LIGHT_PARAM_ENERGY, flash_energy * bright)
	_light_lent = true


func _give_light_back() -> void:
	if not _light_lent or not is_instance_valid(flash_light) or not flash_light.is_inside_tree():
		_light_lent = false
		return
	_light_lent = false
	var instance := flash_light.get_instance()
	RenderingServer.instance_set_visible(instance, flash_light.is_visible_in_tree())
	RenderingServer.instance_set_transform(instance, flash_light.global_transform)
	# Its own setters send its values again (its energy with physical light units too).
	flash_light.light_color = flash_light.light_color
	flash_light.light_energy = flash_light.light_energy


func _strike_in_editor() -> void:
	strike()
	_preview_left = 1.5


func _seed_from_settings() -> void:
	if _forecast == null:
		return
	if rng != null:
		_forecast.strike_seed = rng.randi()
	elif rng_seed != 0:
		_forecast.strike_seed = rng_seed
	else:
		_forecast.strike_seed = _seeds.randi()


# Toward where a strike meets the ground, for its sound.
static func _ground(toward: Vector3) -> Vector3:
	var flat := Vector3(toward.x, 0.0, toward.z)
	return flat.normalized() if flat.length_squared() > 1e-8 else Vector3.FORWARD
