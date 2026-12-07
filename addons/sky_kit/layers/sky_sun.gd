@tool
@icon("res://addons/sky_kit/icons/sky_sun.svg")
class_name SkySun
extends SkyLayer
## A body: the sun's disc where the sun's light comes from (the composer's sun), darker toward its
## rim, with a halo. It follows the light, takes its colour and hides when the light is off or below
## the horizon. A bright disc blooms with the Environment's glow; energy 1 and edge 0 make a toon sun.

## Where its colour comes from.
enum Colors {
	LIGHT,  ## The sun light's colour.
	OWN,  ## The colour below.
}

## Where its colour comes from: the light's or its own.
@export var colors_from := Colors.LIGHT:
	set(value):
		colors_from = value
		emit_changed()
## Its colour when it is its own.
@export var color := Color(1.0, 0.92, 0.8):
	set(value):
		color = value
		emit_changed()
## How wide the disc looks, in degrees (the real sun: 0.53).
@export_range(0.1, 40.0, 0.01, "suffix:°") var size := 2.0:
	set(value):
		size = value
		emit_changed()
## How bright the disc is: well over 1 blooms (with the Environment's glow), 1 is a flat colour.
@export_range(0.0, 64.0, 0.1, "or_greater") var energy := 20.0:
	set(value):
		energy = value
		emit_changed()
## How soft its edge is: 0 sharp (toon), 1 a blur as wide as the disc.
@export_range(0.0, 1.0, 0.01) var edge := 0.08:
	set(value):
		edge = value
		emit_changed()
## How much darker its rim is than its middle (the real sun: about 0.4).
@export_range(0.0, 1.0, 0.01) var rim := 0.35:
	set(value):
		rim = value
		emit_changed()
## How bright the halo around it is.
@export_range(0.0, 8.0, 0.01, "or_greater") var halo := 0.6:
	set(value):
		halo = value
		emit_changed()
## How far the halo reaches, in degrees.
@export_range(0.1, 90.0, 0.1, "suffix:°") var halo_size := 6.0:
	set(value):
		halo_size = value
		emit_changed()
## Shown below the horizon too (space, a sky with no ground).
@export var below_horizon := false:
	set(value):
		below_horizon = value
		emit_changed()


func _sky_include() -> String:
	return "res://addons/sky_kit/shaders/layers/sky_sun.gdshaderinc"


func _sky_uniforms() -> PackedStringArray:
	var out := PackedStringArray(["size", "energy", "edge", "rim", "halo", "halo_size", "below_horizon"])
	if colors_from == Colors.OWN:
		out.append("color")
	return out


func _sky_code(p: String) -> String:
	var tint := "sk.sun_color" if colors_from == Colors.LIGHT else "skykit_rgb({p}color.rgb)"
	return (
		(
			"skykit_sun_draw(sk, %s, {p}size, {p}energy, {p}edge, {p}rim, {p}halo, {p}halo_size, {p}below_horizon);"
			% tint
		)
		. format({"p": p})
	)


func _sky_in_radiance() -> bool:
	return true
