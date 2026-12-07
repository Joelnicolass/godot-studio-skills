@tool
@icon("res://addons/sky_kit/icons/sky_hills.svg")
class_name SkyHills
extends SkyLayer
## The horizon: rows of hills, peaks, mesas or a treeline drawn in the sky as silhouettes, the far
## rows fading into the horizon's colour, darker at night, with a rim of sunlight on their tops.
## Far land for free: put it after the background and the bodies (it covers the sun as it sets).

## The silhouettes' shape.
enum Shape {
	HILLS,  ## Rounded hills.
	PEAKS,  ## Sharp mountains.
	MESAS,  ## Flat tops and steep sides.
	TREES,  ## A forest's edge.
}

## The nearest row's colour; the farther rows fade toward the horizon's.
@export var color := Color(0.24, 0.3, 0.33):
	set(value):
		color = value
		emit_changed()
## How many rows, near to far.
@export_range(1, 4, 1) var rows := 3:
	set(value):
		rows = value
		emit_changed()
## How high the nearest row reaches, in degrees.
@export_range(0.1, 30.0, 0.1, "suffix:°") var height := 5.0:
	set(value):
		height = value
		emit_changed()
## How bumpy they are: more is more, narrower hills.
@export_range(0.0, 1.0, 0.01) var roughness := 0.5:
	set(value):
		roughness = value
		emit_changed()
## Their shape.
@export var shape := Shape.HILLS:
	set(value):
		shape = value
		emit_changed()
## How much the far rows fade into the horizon's colour.
@export_range(0.0, 1.0, 0.01) var fade := 0.7:
	set(value):
		fade = value
		emit_changed()
## How much darker they get at night.
@export_range(0.0, 1.0, 0.01) var night_dark := 0.85:
	set(value):
		night_dark = value
		emit_changed()
## The sunlight on their tops, toward the sun.
@export_range(0.0, 4.0, 0.01) var rim := 0.4:
	set(value):
		rim = value
		emit_changed()
## Other hills for each number.
@export var pattern := 0:
	set(value):
		pattern = value
		emit_changed()


func _sky_kind() -> Kind:
	return Kind.HORIZON


func _sky_include() -> String:
	return "res://addons/sky_kit/shaders/layers/sky_horizon.gdshaderinc"


func _sky_uniforms() -> PackedStringArray:
	return PackedStringArray(["color", "rows", "height", "roughness", "shape", "fade", "night_dark", "rim", "pattern"])


func _sky_code(p: String) -> String:
	var args := PackedStringArray(
		[
			"skykit_rgb({p}color.rgb)",
			"{p}rows",
			"{p}height",
			"{p}roughness",
			"{p}shape",
			"{p}fade",
			"{p}night_dark",
			"{p}rim",
			"float({p}pattern) * 5.3",
		]
	)
	return ("skykit_hills_draw(sk, %s);" % ", ".join(args)).format({"p": p})


func _sky_in_radiance() -> bool:
	return true
