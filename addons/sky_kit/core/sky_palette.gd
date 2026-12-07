@tool
@icon("res://addons/sky_kit/icons/sky_palette.svg")
class_name SkyPalette
extends Resource
## The colours and strengths of a day, by the hour: each Gradient and Curve spans the day from 0:00
## (left) to 24:00 (right), with sunrise at 6:00 and sunset at 18:00 whatever the season (the clock
## stretches its hours to fit). A SkyDayCycle reads it: the sky's colours go to layers that take the
## day's colours (SkyGradient's colors_from DAY), the rest to the lights and the Environment.
##
## Colours are as the inspector shows them; the curves multiply (the Environment's own value, the
## day cycle's sun_energy), so one palette fits scenes of any brightness. Make 0:00 and 24:00 the
## same, or the day jumps at midnight.
##
## Leave one empty and that thing is not written: the sun light's colour and energy then come from
## the air (SkyAir), the Environment's ambient light, fog and exposure keep their own, and the fog
## takes the horizon's colour when [member fog_follows_horizon] is on.

## The sky overhead.
@export var sky_top: Gradient:
	set(value):
		_watch(sky_top, value)
		sky_top = value
		emit_changed()
## The sky at the horizon.
@export var sky_horizon: Gradient:
	set(value):
		_watch(sky_horizon, value)
		sky_horizon = value
		emit_changed()
## The sky below the horizon.
@export var sky_ground: Gradient:
	set(value):
		_watch(sky_ground, value)
		sky_ground = value
		emit_changed()
## The glow toward the sun; its alpha is how strong.
@export var sky_glow: Gradient:
	set(value):
		_watch(sky_glow, value)
		sky_glow = value
		emit_changed()
## The sun light's colour. Empty: the air's (white high, orange low).
@export var sun_color: Gradient:
	set(value):
		_watch(sun_color, value)
		sun_color = value
		emit_changed()
## The sun light's strength, times the day cycle's sun_energy (it is gone below the horizon whatever
## this says). Empty: the air's.
@export var sun_energy: Curve:
	set(value):
		_watch(sun_energy, value)
		sun_energy = value
		emit_changed()
## The moon light's colour. Empty: it keeps its own.
@export var moon_color: Gradient:
	set(value):
		_watch(moon_color, value)
		moon_color = value
		emit_changed()
## The moon light's strength, times the day cycle's moon_energy and how full the moon is. Empty: 1.
@export var moon_energy: Curve:
	set(value):
		_watch(moon_energy, value)
		moon_energy = value
		emit_changed()
## The Environment's ambient light colour. Empty: it keeps its own.
@export var ambient_color: Gradient:
	set(value):
		_watch(ambient_color, value)
		ambient_color = value
		emit_changed()
## Times the Environment's ambient light energy. Empty: it keeps its own.
@export var ambient_energy: Curve:
	set(value):
		_watch(ambient_energy, value)
		ambient_energy = value
		emit_changed()
## The Environment's fog colour (its light colour). Empty: the horizon's (fog_follows_horizon) or its
## own.
@export var fog_color: Gradient:
	set(value):
		_watch(fog_color, value)
		fog_color = value
		emit_changed()
## With no fog_color: the fog takes sky_horizon's colour, so the far ground melts into a sky drawn
## with the day's colours. A sky of its own (SkyAtmosphere) has other colours: give the Environment's
## fog some aerial perspective instead.
@export var fog_follows_horizon := true:
	set(value):
		fog_follows_horizon = value
		emit_changed()
## Times the Environment's exposure (tonemap_exposure). Empty: it keeps its own.
@export var exposure: Curve:
	set(value):
		_watch(exposure, value)
		exposure = value
		emit_changed()


## A gradient's colour at an hour (null gradient: `otherwise`).
static func color_at(gradient: Gradient, hour: float, otherwise := Color.WHITE) -> Color:
	if gradient == null:
		return otherwise
	return gradient.sample(clampf(hour / 24.0, 0.0, 1.0))


## A curve's value at an hour (null curve: `otherwise`). A curve spans 0 to 1 across the day, or
## its own domain if it has one.
static func value_at(curve: Curve, hour: float, otherwise := 1.0) -> float:
	if curve == null:
		return otherwise
	var lo := curve.min_domain
	var hi := curve.max_domain
	return curve.sample_baked(lerpf(lo, hi, clampf(hour / 24.0, 0.0, 1.0)))


func _watch(before: Resource, after: Resource) -> void:
	if before != null and before.changed.is_connected(emit_changed):
		before.changed.disconnect(emit_changed)
	if after != null and not after.changed.is_connected(emit_changed):
		after.changed.connect(emit_changed)
