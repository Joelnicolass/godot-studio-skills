@tool
@icon("res://addons/sky_kit/icons/sky_stars.svg")
class_name SkyStars
extends SkyLayer
## A body: stars, made in the shader (no texture), a few pixels wide on any screen, that never
## shimmer. They show at night (and by day as much as day_visibility says), fade toward the horizon,
## twinkle and turn with the sky around its pole (a SkyDayCycle turns it).

## How the stars look.
enum Shape {
	ROUND,  ## Soft dots.
	SPARKLE,  ## Soft dots, the bright ones with a cross.
	SQUARE,  ## Hard squares (pixel art).
}

## How many: 0 none, 1 a crowded sky.
@export_range(0.0, 1.0, 0.01) var amount := 0.35:
	set(value):
		amount = value
		emit_changed()
## How fine the field is: more cells, more and closer stars.
@export_range(20.0, 600.0, 1.0) var scale := 200.0:
	set(value):
		scale = value
		emit_changed()
## How wide a star is, in pixels.
@export_range(0.5, 8.0, 0.1, "suffix:px") var size := 1.8:
	set(value):
		size = value
		emit_changed()
## How bright the brightest are.
@export_range(0.0, 32.0, 0.1, "or_greater") var brightness := 3.0:
	set(value):
		brightness = value
		emit_changed()
## How much they twinkle (more near the horizon): 0 still.
@export_range(0.0, 1.0, 0.01) var twinkle := 0.35:
	set(value):
		twinkle = value
		emit_changed()
## How fast they twinkle.
@export_range(0.0, 20.0, 0.1) var twinkle_speed := 3.0:
	set(value):
		twinkle_speed = value
		emit_changed()
## How much their colours differ (blue to orange): 0 all white.
@export_range(0.0, 1.0, 0.01) var colors := 0.5:
	set(value):
		colors = value
		emit_changed()
## How they look.
@export var shape := Shape.ROUND:
	set(value):
		shape = value
		emit_changed()
## How much they turn with the sky: 1 as the sky turns, 0 still.
@export_range(0.0, 1.0, 0.01) var turn := 1.0:
	set(value):
		turn = value
		emit_changed()
## How much they show while the sun is up: 0 not at all, 1 as at night (space).
@export_range(0.0, 1.0, 0.01) var day_visibility := 0.0:
	set(value):
		day_visibility = value
		emit_changed()
## How far above the horizon they fade in, in degrees.
@export_range(0.0, 45.0, 0.1, "suffix:°") var horizon_fade := 8.0:
	set(value):
		horizon_fade = value
		emit_changed()
## Another sky of stars for each number.
@export var pattern := 0:
	set(value):
		pattern = value
		emit_changed()


func _sky_include() -> String:
	return "res://addons/sky_kit/shaders/layers/sky_stars.gdshaderinc"


func _sky_uniforms() -> PackedStringArray:
	return PackedStringArray(
		[
			"amount",
			"scale",
			"size",
			"brightness",
			"twinkle",
			"twinkle_speed",
			"colors",
			"shape",
			"turn",
			"day_visibility",
			"horizon_fade",
			"pattern"
		]
	)


func _sky_code(p: String) -> String:
	var args := PackedStringArray(
		[
			"{p}amount",
			"{p}scale",
			"{p}size",
			"{p}brightness",
			"{p}twinkle",
			"{p}twinkle_speed",
			"{p}colors",
			"{p}shape",
			"{p}turn",
			"{p}day_visibility",
			"{p}horizon_fade",
			"float({p}pattern) * 13.7",
		]
	)
	return ("skykit_stars_draw(sk, %s);" % ", ".join(args)).format({"p": p})
