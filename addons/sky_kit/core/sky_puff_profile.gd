@tool
@icon("res://addons/sky_kit/icons/sky_puff_profile.svg")
class_name SkyPuffProfile
extends Resource
## How the clouds of a SkyCloudPuffs3D look: the shape of a cloud (how many puffs, how wide and tall,
## how lumpy, how flat its base) and how it is lit (soft, toon bands or pixel art; its colours, the
## silver edge toward the sun, how dark a storm makes it). A shape change grows the clouds again; a
## look change shows at once. The defaults are a fair-weather cumulus ([method cumulus]); [method toon],
## [method pixel] and [method storm] are the others.

## How the light falls on a puff.
enum Style {
	SOFT,  ## Smooth light, soft edges: a painted or realistic cumulus.
	TOON,  ## The light in a few flat bands, hard edges.
	PIXEL,  ## Flat bands with a dither of big screen pixels between them.
}

@export_group("Shape")
## Puffs in a cloud: more is rounder and costs more.
@export_range(1, 64, 1) var puffs := 14:
	set(value):
		puffs = value
		emit_changed()
## How wide a cloud is, in metres.
@export_range(1.0, 5000.0, 1.0, "or_greater", "suffix:m") var width := 240.0:
	set(value):
		width = value
		emit_changed()
## How tall a cloud is, in metres: its puffs pile up to here.
@export_range(1.0, 5000.0, 1.0, "or_greater", "suffix:m") var height := 110.0:
	set(value):
		height = value
		emit_changed()
## The radius of the biggest puff (the one in the middle), in metres.
@export_range(1.0, 2000.0, 1.0, "or_greater", "suffix:m") var puff_size := 80.0:
	set(value):
		puff_size = value
		emit_changed()
## How small the puffs at the edge are, next to the middle one.
@export_range(0.05, 1.0, 0.01) var edge_size := 0.45:
	set(value):
		edge_size = value
		emit_changed()
## How lumpy each puff is: 0 a smooth ball.
@export_range(0.0, 1.0, 0.01) var lumpiness := 0.35:
	set(value):
		lumpiness = value
		emit_changed()
## How flat the base of a cloud is: 1 cut straight, 0 round.
@export_range(0.0, 1.0, 0.01) var flat_base := 0.8:
	set(value):
		flat_base = value
		emit_changed()
## How much a puff takes the light of its whole cloud instead of its own: 1 the cloud is lit as one
## round shape and the puffs' seams do not show, 0 every puff is a ball.
@export_range(0.0, 1.0, 0.01) var merge := 0.65:
	set(value):
		merge = value
		emit_changed()
## Faces of the kit's puff (an icosphere): 0 is 20 faces, 1 is 80, 2 is 320, 3 is 1,280. A mesh
## given to the node replaces it.
@export_range(0, 3, 1) var detail := 2:
	set(value):
		detail = value
		emit_changed()

@export_group("Look")
## How the light falls on a puff.
@export var style := Style.SOFT:
	set(value):
		style = value
		emit_changed()
## The colour of the lit side.
@export var color := Color(1.0, 1.0, 1.0):
	set(value):
		color = value
		emit_changed()
## Tints the side in shadow, which takes the sky's colours (the day's palette).
@export var shade := Color(0.62, 0.68, 0.8):
	set(value):
		shade = value
		emit_changed()
## How much the sky lights the side in shadow.
@export_range(0.0, 4.0, 0.01) var ambient := 1.0:
	set(value):
		ambient = value
		emit_changed()
## How dark the base is next to the top: 1 the same.
@export_range(0.0, 1.0, 0.01) var base_light := 0.7:
	set(value):
		base_light = value
		emit_changed()
## Light bands, for TOON and PIXEL.
@export_range(2, 8, 1) var bands := 3:
	set(value):
		bands = value
		emit_changed()
## The bright edge a cloud gets between you and the sun.
@export_range(0.0, 4.0, 0.01) var rim := 0.8:
	set(value):
		rim = value
		emit_changed()
## How dark a storm makes it (the weather's storm, 0 to 1).
@export_range(0.0, 1.0, 0.01) var storm_darkness := 0.65:
	set(value):
		storm_darkness = value
		emit_changed()
## How big a screen pixel of the PIXEL dither is.
@export_range(1.0, 16.0, 1.0, "suffix:px") var pixel_size := 3.0:
	set(value):
		pixel_size = value
		emit_changed()


## A fair-weather cumulus: soft, round, white, with flat bases (the defaults).
static func cumulus() -> SkyPuffProfile:
	var profile := SkyPuffProfile.new()
	profile.resource_name = "cumulus"
	return profile


## A cartoon cloud: a few big round puffs, three flat light bands, a strong rim.
static func toon() -> SkyPuffProfile:
	var profile := SkyPuffProfile.new()
	profile.resource_name = "toon"
	profile.style = Style.TOON
	profile.puffs = 7
	profile.puff_size = 85.0
	profile.edge_size = 0.6
	profile.lumpiness = 0.0
	profile.flat_base = 0.9
	profile.shade = Color(0.7, 0.76, 0.95)
	profile.merge = 0.9
	profile.rim = 0.3
	return profile


## Pixel art: faceted puffs, flat bands dithered in big pixels.
static func pixel() -> SkyPuffProfile:
	var profile := SkyPuffProfile.new()
	profile.resource_name = "pixel"
	profile.style = Style.PIXEL
	profile.puffs = 8
	profile.detail = 1
	profile.lumpiness = 0.15
	profile.bands = 4
	profile.merge = 0.85
	profile.rim = 0.4
	profile.pixel_size = 4.0
	return profile


## A storm cloud: tall, many puffs, grey even before the storm comes.
static func storm() -> SkyPuffProfile:
	var profile := SkyPuffProfile.new()
	profile.resource_name = "storm"
	profile.puffs = 24
	profile.width = 420.0
	profile.height = 380.0
	profile.puff_size = 110.0
	profile.edge_size = 0.5
	profile.lumpiness = 0.45
	profile.color = Color(0.82, 0.84, 0.88)
	profile.shade = Color(0.45, 0.48, 0.56)
	profile.base_light = 0.45
	profile.rim = 0.4
	profile.storm_darkness = 0.8
	return profile
