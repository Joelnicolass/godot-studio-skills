@tool
@icon("res://addons/sky_kit/icons/sky_haze.svg")
class_name SkyHaze
extends SkyLayer
## The horizon: a band of haze that melts the horizon, in the horizon's own colour (what the
## background says it is there) or one of its own, brighter toward the sun. Below the horizon it can
## fill everything, so a depth fog of the same colour joins the ground to the sky.

## Where its colour comes from.
enum Colors {
	HORIZON,  ## The horizon's colour (what the background and the hills left there).
	OWN,  ## The colour below.
}

## Where its colour comes from.
@export var colors_from := Colors.HORIZON:
	set(value):
		colors_from = value
		emit_changed()
## Its colour when it is its own.
@export var color := Color(0.75, 0.8, 0.85):
	set(value):
		color = value
		emit_changed()
## How high it reaches, in degrees.
@export_range(0.1, 90.0, 0.1, "suffix:°") var height := 10.0:
	set(value):
		height = value
		emit_changed()
## How thick it is at the horizon: 1 hides it.
@export_range(0.0, 1.0, 0.01) var density := 0.6:
	set(value):
		density = value
		emit_changed()
## How it thins going up: small fades at once, more keeps it thick and then stops.
@export_range(0.05, 8.0, 0.01) var softness := 2.0:
	set(value):
		softness = value
		emit_changed()
## How much brighter it is toward the sun.
@export_range(0.0, 4.0, 0.01) var sun_glow := 0.3:
	set(value):
		sun_glow = value
		emit_changed()
## How much it fills below the horizon: 1 all of it.
@export_range(0.0, 1.0, 0.01) var below := 1.0:
	set(value):
		below = value
		emit_changed()


func _sky_kind() -> Kind:
	return Kind.HORIZON


func _sky_include() -> String:
	return "res://addons/sky_kit/shaders/layers/sky_horizon.gdshaderinc"


func _sky_uniforms() -> PackedStringArray:
	var out := PackedStringArray(["height", "density", "softness", "sun_glow", "below"])
	if colors_from == Colors.OWN:
		out.append("color")
	return out


func _sky_code(p: String) -> String:
	var tint := "sk.horizon" if colors_from == Colors.HORIZON else "skykit_rgb({p}color.rgb)"
	return ("skykit_haze_draw(sk, %s, {p}height, {p}density, {p}softness, {p}sun_glow, {p}below);" % tint).format(
		{"p": p}
	)


func _sky_in_radiance() -> bool:
	return true
