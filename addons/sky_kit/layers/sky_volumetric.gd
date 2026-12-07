@tool
@icon("res://addons/sky_kit/icons/sky_volumetric.svg")
class_name SkyVolumetric
extends SkyLayer
## Clouds: volumetric clouds, marched through their thickness and lit by the sun (or the moon)
## through themselves: dark bases, bright silver edges toward the sun, orange tops at sunset, flat
## stratus to towering cumulonimbus with an anvil. Where they are comes from the cloud deck
## (shaders/sky_deck.gdshaderinc), so their shadows on the ground and any other clouds that follow
## the deck agree with them; the wind carries them (a SkyComposer's wind) and the camera flies
## under them (the composer writes where the camera is). Stack two for clouds at two heights: they
## are drawn in the order each ray meets them.
##
## The sky draws them over its background only: to see them in front of the world (from a plane,
## over mountains) add a SkyCloudPass, which draws the same clouds there.
##
## They cost: [member steps] and [member light_steps] per pixel. In Forward+ they draw in the sky's
## half-resolution pass ([member resolution]); in Mobile at full resolution (its pass cannot hold
## how much they cover). Compatibility (the web's) has no such pass: there they draw at full
## resolution with [member compatibility_steps] (a SkyCloudBuffer marches a sixteenth of them each
## frame), or give way to 2D clouds made from these numbers ([member on_compatibility]).

## How many pixels draw them.
enum Resolution {
	FULL,  ## Every pixel: sharpest, costs the most.
	HALF,  ## One pixel in four, blended up: the usual.
	QUARTER,  ## One in sixteen: cheapest, soft.
}

## What draws in Compatibility (the web's), which has no lower-resolution sky pass.
enum OnCompatibility {
	FALLBACK,  ## 2D clouds (a SkyClouds) with these numbers: the cheapest, flat (a weak phone).
	DRAW,  ## These, at full resolution with compatibility_steps; with a SkyCloudBuffer, a sixteenth a frame.
}

## Ready-made costs (steps, light_steps, resolution).
enum Quality {
	LOW,  ## 24 steps, 3 toward the light, a quarter of the pixels.
	MEDIUM,  ## 48, 4, half.
	HIGH,  ## 64, 6, half.
	ULTRA,  ## 96, 6, every pixel.
	CUSTOM,  ## The numbers below as they are.
}

## Where its cover comes from.
enum Cover {
	OWN,  ## cover below, whatever the weather.
	WEATHER,  ## cover below as a SkyWeather moves it: its cover 0.5 leaves it, 0 clears it, 1 overcast.
}

## Each quality's steps, light_steps and resolution.
const PRESETS := {
	Quality.LOW: [24, 3, Resolution.QUARTER],
	Quality.MEDIUM: [48, 4, Resolution.HALF],
	Quality.HIGH: [64, 6, Resolution.HALF],
	Quality.ULTRA: [96, 6, Resolution.FULL],
}

## The kit's own 3D noise (skykit_lab/tools/make_noise.gd writes it).
const NOISE := "res://addons/sky_kit/textures/cloud_noise.png"

@export_group("Shape")
## How high their bases are over the world's 0, in metres.
@export_range(0.0, 20000.0, 1.0, "or_greater", "suffix:m") var bottom := 1500.0:
	set(value):
		bottom = value
		emit_changed()
## How far up they can grow, in metres: a cumulonimbus fills it, a stratus a third of it.
@export_range(100.0, 15000.0, 1.0, "or_greater", "suffix:m") var thickness := 3000.0:
	set(value):
		thickness = value
		emit_changed()
## 0 flat stratus, 0.5 cumulus, 1 towering cumulonimbus with an anvil.
@export_range(0.0, 1.0, 0.01) var cloud_type := 0.5:
	set(value):
		cloud_type = value
		emit_changed()
## How soft their bases are: 0 a flat cut, more a base that fades in (a share of the thickness).
@export_range(0.0, 0.5, 0.001) var bottom_smooth := 0.04:
	set(value):
		bottom_smooth = value
		emit_changed()
## Their tops: 0 flat, 1 round domes.
@export_range(0.0, 1.0, 0.01) var top_smooth := 0.4:
	set(value):
		top_smooth = value
		emit_changed()
## How big a cloud is, in metres.
@export_range(100.0, 50000.0, 1.0, "or_greater", "suffix:m") var size := 6000.0:
	set(value):
		size = value
		emit_changed()
## Where its cover comes from: its own as the weather moves it (with no SkyWeather, its own), or its
## own whatever the weather.
@export var cover_from := Cover.WEATHER:
	set(value):
		cover_from = value
		emit_changed()
## How much of the sky they cover: 0 clear, 1 overcast.
@export_range(0.0, 1.0, 0.01) var cover := 0.4:
	set(value):
		cover = value
		emit_changed()
## How much the cover changes from place to place: 0 the same everywhere, more banks of clouds and
## clear spells (each about 4 clouds across).
@export_range(0.0, 1.0, 0.01) var cover_variation := 0.3:
	set(value):
		cover_variation = value
		emit_changed()
## How soft the edges of the cover are: 0 hard, 1 thin wisps around them.
@export_range(0.0, 1.0, 0.01) var softness := 0.4:
	set(value):
		softness = value
		emit_changed()
## How fast the wind carries them: 1 as fast as it blows.
@export_range(0.0, 4.0, 0.01) var drift := 1.0:
	set(value):
		drift = value
		emit_changed()
## Another layout of the same kind of clouds.
@export_range(0.0, 100.0, 0.01) var pattern := 0.0:
	set(value):
		pattern = value
		emit_changed()

@export_group("Detail")
## How big the billows are, in metres.
@export_range(10.0, 20000.0, 1.0, "or_greater", "suffix:m") var shape_size := 2600.0:
	set(value):
		shape_size = value
		emit_changed()
## How much the billows carve the clouds: 0 smooth blobs.
@export_range(0.0, 1.0, 0.01) var billow := 0.8:
	set(value):
		billow = value
		emit_changed()
## How little the billows carve their bases: 1 flat bases, 0 as carved as their tops.
@export_range(0.0, 1.0, 0.01) var flat_base := 0.7:
	set(value):
		flat_base = value
		emit_changed()
## How big the detail on their surface is, in metres.
@export_range(10.0, 5000.0, 1.0, "or_greater", "suffix:m") var detail_size := 700.0:
	set(value):
		detail_size = value
		emit_changed()
## How much the detail frays them: 0 none.
@export_range(0.0, 1.0, 0.01) var erosion := 0.35:
	set(value):
		erosion = value
		emit_changed()
## The detail at their bases: 1 wisps, 0 cauliflower.
@export_range(0.0, 1.0, 0.01) var wispy_bottom := 1.0:
	set(value):
		wispy_bottom = value
		emit_changed()
## The detail at their tops: 1 wisps, 0 cauliflower.
@export_range(0.0, 1.0, 0.01) var wispy_top := 0.0:
	set(value):
		wispy_top = value
		emit_changed()
## The 3D noise the billows and the detail come from, a texture that tiles every way, with mipmaps
## (a Texture3D imported from slices): r the billows, g the cauliflower (cells), b the wisps; a grey
## one serves all three. Empty: the kit's own (textures/cloud_noise.png, 64 x 64 x 64).
@export var noise: Texture3D:
	set(value):
		_watch(noise, value)
		noise = value
		emit_changed()

@export_group("Light")
## How thick they are where they are thickest: light fades by this much per metre.
@export_range(0.0005, 0.5, 0.0001, "or_greater") var density := 0.012:
	set(value):
		density = value
		emit_changed()
## How thick they are at their bases, a share of [member density]: thin bases, dense tops.
@export_range(0.0, 1.0, 0.01) var density_at_base := 0.45:
	set(value):
		density_at_base = value
		emit_changed()
## How bright the sun's (or the moon's) light makes them: 1 as bright as white paper in the same
## sun.
@export_range(0.0, 16.0, 0.01, "or_greater") var brightness := 1.0:
	set(value):
		brightness = value
		emit_changed()
## How much of the sky's light reaches their shaded sides: white all of it, a colour tints it. The
## sky's light itself follows the sun (a SkyComposer works it out from the sky's background).
@export var sky_light := Color.WHITE:
	set(value):
		sky_light = value
		emit_changed()
## Their colour at the base: darker is darker bases.
@export var base_color := Color(0.58, 0.58, 0.6):
	set(value):
		base_color = value
		emit_changed()
## Their colour at the top.
@export var top_color := Color.WHITE:
	set(value):
		top_color = value
		emit_changed()
## Where the top's colour is reached, a share of each cloud's height.
@export_range(0.01, 1.0, 0.01) var color_height := 0.4:
	set(value):
		color_height = value
		emit_changed()
## How much light the ground sends back up into their bases.
@export_range(0.0, 1.0, 0.01) var ground_light := 0.12:
	set(value):
		ground_light = value
		emit_changed()
## How much of the light goes on forward (the silver lining toward the sun) and not back.
@export_range(0.0, 1.0, 0.01) var silver := 0.35:
	set(value):
		silver = value
		emit_changed()
## How tight the silver lining is.
@export_range(0.0, 0.99, 0.01) var forward := 0.7:
	set(value):
		forward = value
		emit_changed()
## How much light comes back toward the sun's side.
@export_range(0.0, 0.99, 0.01) var back := 0.3:
	set(value):
		back = value
		emit_changed()
## How dark their lit edges look with the sun behind you (the "powder" look of a cumulus).
@export_range(0.0, 1.0, 0.01) var powder := 0.3:
	set(value):
		powder = value
		emit_changed()

@export_group("Rain")
## How much rain falls from their thick parts: grey curtains between them and the ground, seen from
## afar (0 none). A storm (the weather's) adds to it.
@export_range(0.0, 1.0, 0.01) var rain := 0.0:
	set(value):
		rain = value
		emit_changed()

@export_group("Distance")
## Without fog in the Environment, far clouds melt into the air's colour, 63 % of the way this far,
## in metres. With an exponential fog they melt as the world does, by its density.
@export_range(1000.0, 400000.0, 100.0, "or_greater", "suffix:m") var fade := 30000.0:
	set(value):
		fade = value
		emit_changed()
## How far they are marched, in metres. Past it they go on to the horizon as a flat layer (one
## texture read a pixel, no detail) that becomes the share of the sky they cover.
@export_range(1000.0, 400000.0, 100.0, "or_greater", "suffix:m") var far := 70000.0:
	set(value):
		far = value
		emit_changed()
## Their shadows fall on the ground (they are the cloud deck: skykit_deck), if they are the first
## layer that casts.
@export var casts_shadows := true:
	set(value):
		casts_shadows = value
		emit_changed()

@export_group("Cost")
## A ready-made cost (steps, light_steps, resolution); changing one of them by hand makes it CUSTOM.
@export var quality := Quality.MEDIUM:
	set(value):
		quality = value
		_use_quality()
		emit_changed()
## Steps along each view ray inside the clouds (clear air is crossed in longer steps): more is
## smoother and costs more.
@export_range(8, 256, 1) var steps := 48:
	set(value):
		steps = value
		_leave_preset()
		emit_changed()
## Steps toward the light from each: more gives deeper shading. Every renderer marches them; in
## Compatibility without a SkyCloudBuffer they are most of the cost (2 instead of 4 saves about a
## third there, with slightly flatter undersides).
@export_range(1, 12, 1) var light_steps := 4:
	set(value):
		light_steps = value
		_leave_preset()
		emit_changed()
## How many pixels draw them in Forward+ (Mobile and Compatibility draw every pixel).
@export var resolution := Resolution.HALF:
	set(value):
		resolution = value
		_leave_preset()
		emit_changed()
## What draws in Compatibility (the web's).
@export var on_compatibility := OnCompatibility.DRAW:
	set(value):
		on_compatibility = value
		emit_changed()
## Steps along each view ray in Compatibility, when it draws them.
@export_range(8, 128, 1) var compatibility_steps := 24:
	set(value):
		compatibility_steps = value
		emit_changed()

var _fallback: SkyLayer
var _presetting := false


## The kit's own 3D noise.
static func default_noise() -> Texture3D:
	return load(NOISE) as Texture3D


func _sky_kind() -> Kind:
	return Kind.CLOUDS


func _sky_include() -> String:
	return "res://addons/sky_kit/shaders/layers/sky_volumetric_layer.gdshaderinc"


func _sky_uniforms() -> PackedStringArray:
	var out := PackedStringArray(
		[
			"bottom",
			"thickness",
			"cloud_type",
			"bottom_smooth",
			"top_smooth",
			"size",
			"cover_variation",
			"softness",
			"drift",
			"pattern",
			"shape_size",
			"billow",
			"flat_base",
			"detail_size",
			"erosion",
			"wispy_bottom",
			"wispy_top",
			"noise",
			"density",
			"density_at_base",
			"brightness",
			"sky_light",
			"base_color",
			"top_color",
			"color_height",
			"ground_light",
			"silver",
			"forward",
			"back",
			"powder",
			"rain",
			"fade",
			"far",
			"steps",
			"light_steps",
			"compatibility_steps",
		]
	)
	out.append("cover")
	return out


func _sky_code(p: String) -> String:
	return "skykit_volumetric_draw(sk, {p}noise, %s);".format({"p": p}) % volume_code(p)


func _sky_subpass() -> int:
	match resolution:
		Resolution.HALF:
			return 2
		Resolution.QUARTER:
			return 4
	return 0


func _sky_subpass_code(p: String) -> String:
	return "sub = skykit_volumetric_over(sub, sk, {p}noise, %s);".format({"p": p}) % volume_code(p)


func _sky_slab() -> Vector2:
	return Vector2(bottom, bottom + thickness)


func _sky_lay_code(_p: String) -> String:
	return "skykit_volumetric_lay(sk);"


func _sky_radiance_code(p: String) -> String:
	return "skykit_volumetric_radiance(sk, {p}noise, %s);".format({"p": p}) % volume_code(p)


func _sky_runs_on(renderer: String) -> bool:
	return renderer != "gl_compatibility" or on_compatibility == OnCompatibility.DRAW


func _sky_fallback() -> SkyLayer:
	if on_compatibility != OnCompatibility.FALLBACK:
		return null
	if _fallback == null:
		_fallback = SkyClouds.new()
	var flat := _fallback as SkyClouds
	flat.style = SkyClouds.Style.REALISTIC
	flat.height = bottom
	flat.thickness = thickness * lerpf(0.3, 1.0, cloud_type)
	flat.size = size
	flat.cover_from = SkyClouds.Cover.WEATHER if cover_from == Cover.WEATHER else SkyClouds.Cover.OWN
	flat.cover = cover
	flat.cover_variation = cover_variation
	flat.softness = softness
	flat.drift = drift
	flat.pattern = pattern
	flat.reach = far
	flat.casts_shadows = casts_shadows
	return flat


func _sky_deck() -> Array[Vector4]:
	if not casts_shadows:
		return []
	# Shadows fall from about a third of the way up, where most of the cloud is.
	return [
		Vector4(bottom + thickness * 0.3, size, deck_cover(cover, cover_from == Cover.WEATHER), softness),
		Vector4(drift, pattern, 1.0, cover_variation),
	]


## The shader's SkyVolume for this layer (its uniforms' prefix `p`), for a SkyCloudPass.
## [param decode]: its colours come as sRGB and are turned into linear light (a sky shader in
## Compatibility); off, they come linear already (a spatial shader, any renderer).
func volume_code(p: String, decode := true) -> String:
	var cover_code := "(-1.0 - {p}cover)" if cover_from == Cover.WEATHER else "{p}cover"
	var march_steps := "(CURRENT_RENDERER == RENDERER_COMPATIBILITY ? {p}compatibility_steps : {p}steps)"
	var rgb := "skykit_rgb({p}%s.rgb)" if decode else "{p}%s.rgb"
	var args := PackedStringArray(
		[
			"{p}bottom",
			"{p}bottom + {p}thickness",
			"{p}size",
			cover_code,
			"{p}softness",
			"{p}drift",
			"{p}pattern",
			"{p}cover_variation",
			"{p}cloud_type",
			"{p}bottom_smooth",
			"{p}top_smooth",
			"{p}shape_size",
			"{p}detail_size",
			"{p}billow",
			"{p}erosion",
			"{p}wispy_bottom",
			"{p}wispy_top",
			"{p}flat_base",
			"{p}density",
			"{p}density_at_base",
			"{p}brightness",
			rgb % "sky_light",
			rgb % "base_color",
			rgb % "top_color",
			"{p}color_height",
			"{p}ground_light",
			"{p}silver",
			"{p}forward",
			"{p}back",
			"{p}powder",
			"{p}rain",
			"{p}fade",
			"{p}far",
			march_steps,
			"{p}light_steps",
		]
	)
	return ("SkyVolume(%s)" % ", ".join(args)).format({"p": p})


## A sampler3D for the noise (the rest as any layer's).
func uniform_line(property: String, p: String) -> String:
	if property == "noise":
		return "uniform sampler3D %snoise : filter_linear_mipmap, repeat_enable;" % p
	return super(property, p)


## The noise, or the kit's own when none is set.
func uniform_value(property: String) -> Variant:
	if property == "noise":
		return noise if noise != null else default_noise()
	return super(property)


func _use_quality() -> void:
	if not PRESETS.has(quality):
		return
	var preset: Array = PRESETS[quality]
	_presetting = true
	steps = preset[0]
	light_steps = preset[1]
	resolution = preset[2]
	_presetting = false


# A cost changed by hand leaves the preset: quality says CUSTOM.
func _leave_preset() -> void:
	if _presetting or not PRESETS.has(quality):
		return
	var preset: Array = PRESETS[quality]
	if steps != preset[0] or light_steps != preset[1] or resolution != preset[2]:
		quality = Quality.CUSTOM
