@tool
@icon("res://addons/sky_kit/icons/sky_rays.svg")
class_name SkyRays
extends SkyLayer
## An effect: rays of sunlight in the sky (crepuscular rays), from the sun through the gaps of the
## cloud deck that casts shadows (a SkyClouds with casts_shadows). Each pixel near the sun steps
## through the air under the deck: the air under a gap is lit, the air under a cloud is in its
## shadow, so shafts of light fan out from the sun and move with the clouds. Strongest with a low
## sun that the deck half hides; nothing without a deck, at night or with the camera over the deck.
##
## It draws in the sky only: in front of the ground, mountains or buildings it does not show, and
## shafts over them need a pass over the screen (a post-process). [member steps] sets the cost.

## Where its colour comes from.
enum Colors {
	LIGHT,  ## The sun light's colour.
	OWN,  ## The colour below.
}

## How bright the rays are.
@export_range(0.0, 8.0, 0.01, "or_greater") var intensity := 1.2:
	set(value):
		intensity = value
		emit_changed()
## How far from the sun they reach, in degrees.
@export_range(5.0, 120.0, 0.1, "suffix:°") var reach := 70.0:
	set(value):
		reach = value
		emit_changed()
## How much stronger they are with the sun low: 0 the same all day.
@export_range(0.0, 4.0, 0.01) var low_sun := 1.5:
	set(value):
		low_sun = value
		emit_changed()
## How sharp the shafts are: more is a harder line between light and shadow.
@export_range(0.0, 1.0, 0.01) var contrast := 0.6:
	set(value):
		contrast = value
		emit_changed()
## Steps through the air under the deck: more is smoother shafts and costs more.
@export_range(4, 32, 1) var steps := 12:
	set(value):
		steps = value
		emit_changed()
## Where its colour comes from: the sun light's or its own.
@export var colors_from := Colors.LIGHT:
	set(value):
		colors_from = value
		emit_changed()
## Its colour when it is its own.
@export var color := Color(1.0, 0.85, 0.65):
	set(value):
		color = value
		emit_changed()


func _sky_kind() -> Kind:
	return Kind.EFFECT


func _sky_include() -> String:
	return "res://addons/sky_kit/shaders/layers/sky_rays.gdshaderinc"


func _sky_uniforms() -> PackedStringArray:
	var out := PackedStringArray(["intensity", "reach", "low_sun", "contrast", "steps"])
	if colors_from == Colors.OWN:
		out.append("color")
	return out


func _sky_code(p: String) -> String:
	var tint := "sk.sun_color" if colors_from == Colors.LIGHT else "skykit_rgb({p}color.rgb)"
	return (
		(
			"skykit_rays_draw(sk, skykit_camera.xyz, %s, {p}intensity, {p}reach, {p}low_sun, {p}contrast, {p}steps);"
			% tint
		)
		. format({"p": p})
	)
