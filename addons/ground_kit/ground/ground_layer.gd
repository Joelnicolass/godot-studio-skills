@tool
@icon("res://addons/ground_kit/icons/ground_layer.svg")
class_name GroundLayer
extends Resource

## What a `SoftGround3D` is made of somewhere: mud, snow, sand, leaves, rock. It says how it looks and what happens
## to it under a weight. Its textures repeat, and everything is in real sizes, as a scan gives them.
## `tools/pack_layer.gd` makes the three textures from the maps of a scan, and `layers/` has a few to start with.

## What it looks like from above, without light. Null: plain, only the `tint`.
@export var color: Texture2D:
	set(value):
		color = value
		emit_changed()
## A normal map, green upwards (OpenGL).
@export var normal: Texture2D:
	set(value):
		normal = value
		emit_changed()
## Red is the height, green the roughness and blue the occlusion.
@export var detail: Texture2D:
	set(value):
		detail = value
		emit_changed()
## Multiplies the color.
@export var tint := Color.WHITE:
	set(value):
		tint = value
		emit_changed()
## How much ground the textures cover before they repeat.
@export_range(0.1, 20.0, 0.05, "suffix:m") var tile_m := 2.0:
	set(value):
		tile_m = value
		emit_changed()
## From the lowest point of the relief to the highest.
@export_range(0.0, 0.3, 0.001, "suffix:m") var relief_m := 0.05:
	set(value):
		relief_m = value
		emit_changed()
## The height of its clods and hollows, from a hand to a meter wide. They also twist the edges and the slopes, so the
## more there are, the less straight anything looks.
@export_range(0.0, 0.6, 0.01, "suffix:m") var lumps_m := 0.06:
	set(value):
		lumps_m = value
		emit_changed()
## How wet it is. What is wet is darker and shines, and from a half on it holds water in its low spots and in the marks.
@export_range(0.0, 1.0, 0.05) var wetness := 0.0:
	set(value):
		wetness = value
		emit_changed()

@export_group("Under a weight")
## How far down a mark goes, against its own depth: 0 is rock, 1 mud and 3 deep snow.
@export_range(0.0, 6.0, 0.05) var softness := 1.0
## How much of it is pushed up around a mark, against the rim of the mark: a lot in mud, little in fresh snow.
@export_range(0.0, 3.0, 0.05) var rim := 1.0
## How well it keeps the shape of what pressed it: 1 is clay, with every detail, and 0 dry sand, which crumbles in.
@export_range(0.0, 1.0, 0.05) var holds_shape := 1.0
## Multiplies the color where it was pressed.
@export var pressed_tint := Color(0.65, 0.65, 0.65):
	set(value):
		pressed_tint = value
		emit_changed()
