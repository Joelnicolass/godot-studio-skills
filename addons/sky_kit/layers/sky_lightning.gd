@tool
@icon("res://addons/sky_kit/icons/sky_lightning.svg")
class_name SkyLightning
extends SkyLayer
## An effect: lightning. The bolt of each strike a SkyWeather throws (skykit_flash), crooked and
## branching, from the clouds to the ground where it fell, and the flash that lights the sky around
## it; a storm also darkens the sky behind it ([member darken]). Without a SkyWeather it draws
## nothing.
##
## Put it right after the background and the bodies, before the clouds: the clouds then cover the
## bolt's top, and a clouds layer lights up with the flash by itself. The bolt reaches down from the
## cloud deck's height (skykit_deck, written by a SkyComposer from its cloud layer) or from
## [member height] with no deck.

## The bolt's colour.
@export var color := Color(0.82, 0.87, 1.0):
	set(value):
		color = value
		emit_changed()
## How bright the bolt is: well over 1 blooms (with the Environment's glow).
@export_range(0.0, 64.0, 0.1, "or_greater") var energy := 14.0:
	set(value):
		energy = value
		emit_changed()
## How wide its core is, in pixels.
@export_range(0.5, 8.0, 0.1) var width := 1.6:
	set(value):
		width = value
		emit_changed()
## How much it glows around its core.
@export_range(0.0, 4.0, 0.01) var glow := 0.5:
	set(value):
		glow = value
		emit_changed()
## How far the glow reaches, in degrees.
@export_range(0.05, 10.0, 0.01, "suffix:°") var glow_size := 0.6:
	set(value):
		glow_size = value
		emit_changed()
## How crooked it is.
@export_range(0.0, 3.0, 0.01) var jag := 1.0:
	set(value):
		jag = value
		emit_changed()
## Its branches.
@export_range(0, 6, 1) var branches := 3:
	set(value):
		branches = value
		emit_changed()
## How much the flash lights the sky around the bolt (and a little all over).
@export_range(0.0, 8.0, 0.01, "or_greater") var flash := 0.8:
	set(value):
		flash = value
		emit_changed()
## How far the flash's light reaches across the sky, in degrees.
@export_range(1.0, 180.0, 0.1, "suffix:°") var flash_size := 35.0:
	set(value):
		flash_size = value
		emit_changed()
## How dark a full storm makes the sky behind this layer (the weather's storm times this).
@export_range(0.0, 1.0, 0.01) var darken := 0.5:
	set(value):
		darken = value
		emit_changed()
## Where a bolt starts with no cloud deck, in metres over the ground.
@export_range(100.0, 10000.0, 10.0, "suffix:m") var height := 1500.0:
	set(value):
		height = value
		emit_changed()


func _sky_kind() -> Kind:
	return Kind.EFFECT


func _sky_include() -> String:
	return "res://addons/sky_kit/shaders/layers/sky_lightning.gdshaderinc"


func _sky_uniforms() -> PackedStringArray:
	return PackedStringArray(
		[
			"color",
			"energy",
			"width",
			"glow",
			"glow_size",
			"jag",
			"branches",
			"flash",
			"flash_size",
			"darken",
			"height",
		]
	)


func _sky_code(p: String) -> String:
	var args := PackedStringArray(
		[
			"skykit_rgb({p}color.rgb)",
			"{p}energy",
			"{p}width",
			"{p}glow",
			"{p}glow_size",
			"{p}jag",
			"{p}branches",
			"{p}flash",
			"{p}flash_size",
			"{p}darken",
			"{p}height",
		]
	)
	return ("skykit_lightning_draw(sk, %s);" % ", ".join(args)).format({"p": p})
