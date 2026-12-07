@tool
@icon("res://addons/sky_kit/icons/sky_moon.svg")
class_name SkyMoon
extends SkyLayer
## A body: the moon, lit from one side. Its phase comes from where the sun is (full opposite it, new
## beside it), from the day (a SkyDayCycle counts the days) or from a number. It sits where the
## composer's moon light comes from (opposite the sun without one), or at a fixed place. Its face is
## a texture of the full moon or made in the shader.

## Where it is.
enum Place {
	MOON_LIGHT,  ## Where the composer's moon light comes from (opposite the sun without one).
	FIXED,  ## At azimuth and elevation.
}

## Where its phase comes from.
enum Phase {
	SUN,  ## The lit side faces the sun: full opposite it, new beside it.
	DAY,  ## The day's (a SkyDayCycle counts the days of a month).
	OWN,  ## phase below.
}

## Where it is.
@export var place := Place.MOON_LIGHT:
	set(value):
		place = value
		emit_changed()
## Its direction from -Z toward +X, in degrees, when fixed.
@export_range(-180.0, 180.0, 0.1, "suffix:°") var azimuth := 150.0:
	set(value):
		azimuth = value
		emit_changed()
## How high over the horizon, in degrees, when fixed.
@export_range(-90.0, 90.0, 0.1, "suffix:°") var elevation := 35.0:
	set(value):
		elevation = value
		emit_changed()
## Where its phase comes from.
@export var phase_from := Phase.SUN:
	set(value):
		phase_from = value
		emit_changed()
## Its phase when it is its own: 0 new, 0.25 the first quarter, 0.5 full.
@export_range(0.0, 1.0, 0.01) var phase := 0.5:
	set(value):
		phase = value
		emit_changed()
## Its colour.
@export var color := Color(0.95, 0.94, 0.9):
	set(value):
		color = value
		emit_changed()
## How wide it looks, in degrees (the real moon: 0.52).
@export_range(0.1, 40.0, 0.01, "suffix:°") var size := 3.5:
	set(value):
		size = value
		emit_changed()
## How bright its lit side is.
@export_range(0.0, 32.0, 0.01, "or_greater") var energy := 2.5:
	set(value):
		energy = value
		emit_changed()
## Its face: a square picture of the full moon. Empty: made in the shader.
@export var face: Texture2D:
	set(value):
		face = value
		emit_changed()
## How marked its seas and craters are, when made in the shader.
@export_range(0.0, 1.0, 0.01) var detail := 0.6:
	set(value):
		detail = value
		emit_changed()
## How much of its dark side shows (light from the planet).
@export_range(0.0, 1.0, 0.01) var earthshine := 0.04:
	set(value):
		earthshine = value
		emit_changed()
## The glow around it, as bright as it is full.
@export_range(0.0, 4.0, 0.01, "or_greater") var halo := 0.15:
	set(value):
		halo = value
		emit_changed()
## How far the glow reaches, in degrees.
@export_range(0.1, 90.0, 0.1, "suffix:°") var halo_size := 8.0:
	set(value):
		halo_size = value
		emit_changed()
## How much it shows while the sun is up.
@export_range(0.0, 1.0, 0.01) var day_visibility := 0.35:
	set(value):
		day_visibility = value
		emit_changed()
## Shown below the horizon too.
@export var below_horizon := false:
	set(value):
		below_horizon = value
		emit_changed()


func _sky_include() -> String:
	return "res://addons/sky_kit/shaders/layers/sky_moon.gdshaderinc"


func _sky_uniforms() -> PackedStringArray:
	var out := PackedStringArray(
		["color", "size", "energy", "detail", "earthshine", "halo", "halo_size", "day_visibility", "below_horizon"]
	)
	if place == Place.FIXED:
		out.append_array(["azimuth", "elevation"])
	if phase_from == Phase.OWN:
		out.append("phase")
	if face != null:
		out.append("face")
	return out


func _sky_texture_hint(_property: String) -> String:
	return "source_color, filter_linear_mipmap, repeat_disable"


func _sky_code(p: String) -> String:
	var center := "sk.moon" if place == Place.MOON_LIGHT else "skykit_direction({p}azimuth, {p}elevation)"
	var lit_by := "0" if phase_from == Phase.SUN else "1"
	var phase_value := "{p}phase" if phase_from == Phase.OWN else "sk.moon_phase"
	if phase_from == Phase.SUN:
		phase_value = "0.0"
	var face_value := "vec4(0.0, 0.0, 0.0, -1.0)"
	if face != null:
		face_value = "vec4(skykit_rgb(texture({p}face, skykit_moon_uv(sk.dir, {c}, {p}size)).rgb), 1.0)"
	var args := PackedStringArray(
		[
			"{c}",
			"skykit_rgb({p}color.rgb)",
			"{p}size",
			"{p}energy",
			lit_by,
			phase_value,
			face_value,
			"{p}detail",
			"{p}earthshine",
			"{p}halo",
			"{p}halo_size",
			"{p}day_visibility",
			"{p}below_horizon",
		]
	)
	var code := "skykit_moon_draw(sk, %s);" % ", ".join(args)
	return code.format({"c": center}).format({"p": p})


func _sky_in_radiance() -> bool:
	return true
