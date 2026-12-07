@tool
@icon("res://addons/sky_kit/icons/sky_aurora.svg")
class_name SkyAurora
extends SkyLayer
## A body: an aurora, curtains of light that drift high in the night sky, green at their foot and
## another colour at the top, with fine vertical rays. It gathers toward one side of the sky and
## shows at night. [member steps] sets the cost.

## The colour at the curtains' foot.
@export var low_color := Color(0.25, 1.0, 0.55):
	set(value):
		low_color = value
		emit_changed()
## The colour at their top.
@export var high_color := Color(0.55, 0.25, 1.0):
	set(value):
		high_color = value
		emit_changed()
## How bright it is.
@export_range(0.0, 32.0, 0.01, "or_greater") var energy := 3.0:
	set(value):
		energy = value
		emit_changed()
## How high its foot is: small is low and big.
@export_range(0.1, 8.0, 0.01) var height := 1.0:
	set(value):
		height = value
		emit_changed()
## How tall the curtains are.
@export_range(0.05, 8.0, 0.01) var thickness := 1.2:
	set(value):
		thickness = value
		emit_changed()
## How fine the curtains are: more is more and closer.
@export_range(0.05, 8.0, 0.01) var scale := 0.6:
	set(value):
		scale = value
		emit_changed()
## How fast it drifts.
@export_range(0.0, 4.0, 0.01) var speed := 0.15:
	set(value):
		speed = value
		emit_changed()
## How much the curtains bend.
@export_range(0.0, 4.0, 0.01) var waviness := 1.0:
	set(value):
		waviness = value
		emit_changed()
## How thin the curtains are: more is thinner.
@export_range(1.0, 64.0, 0.1) var sharpness := 12.0:
	set(value):
		sharpness = value
		emit_changed()
## How much of its side of the sky it fills.
@export_range(0.0, 1.0, 0.01) var coverage := 0.7:
	set(value):
		coverage = value
		emit_changed()
## Which side of the sky it gathers toward, in degrees from -Z toward +X.
@export_range(-180.0, 180.0, 0.1, "suffix:°") var azimuth := 0.0:
	set(value):
		azimuth = value
		emit_changed()
## How far around from that side it reaches, in degrees (180: everywhere).
@export_range(5.0, 180.0, 0.1, "suffix:°") var spread := 100.0:
	set(value):
		spread = value
		emit_changed()
## Planes through the curtains: more is smoother and costs more.
@export_range(4, 64, 1) var steps := 24:
	set(value):
		steps = value
		emit_changed()
## How much it shows while the sun is up.
@export_range(0.0, 1.0, 0.01) var day_visibility := 0.0:
	set(value):
		day_visibility = value
		emit_changed()


func _sky_include() -> String:
	return "res://addons/sky_kit/shaders/layers/sky_aurora.gdshaderinc"


func _sky_uniforms() -> PackedStringArray:
	return PackedStringArray(
		[
			"low_color",
			"high_color",
			"energy",
			"height",
			"thickness",
			"scale",
			"speed",
			"waviness",
			"sharpness",
			"coverage",
			"azimuth",
			"spread",
			"steps",
			"day_visibility",
		]
	)


func _sky_code(p: String) -> String:
	var args := PackedStringArray(
		[
			"skykit_rgb({p}low_color.rgb)",
			"skykit_rgb({p}high_color.rgb)",
			"{p}energy",
			"{p}height",
			"{p}thickness",
			"{p}scale",
			"{p}speed",
			"{p}waviness",
			"{p}sharpness",
			"{p}coverage",
			"{p}azimuth",
			"{p}spread",
			"{p}steps",
			"{p}day_visibility",
		]
	)
	return ("skykit_aurora_draw(sk, %s);" % ", ".join(args)).format({"p": p})
