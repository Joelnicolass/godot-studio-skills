@tool
@icon("res://addons/sky_kit/icons/sky_clouds.svg")
class_name SkyClouds
extends SkyLayer
## Clouds: a deck of clouds at a height over the world, drawn in the sky. Where the clouds are comes
## from the cloud deck (shaders/sky_deck.gdshaderinc), so the shadows on the ground, volumetric
## clouds and mesh clouds that follow the deck agree with it; the layer adds its own detail and
## light. The wind carries it (a SkyComposer's wind) and the camera flies under it (the composer
## writes where the camera is), so near clouds pass faster than far ones and they shrink toward the
## horizon.
##
## Stack two for a low cumulus deck under high cirrus. Each style draws another way:
## realistic (lit through its thickness: dark bases, bright edges toward the sun, orange at sunset,
## by the moon at night, flashes of lightning, darker in a storm), toon (flat bands of light and an
## outline), painted (soft, brushy, wide bands) and pixel (big screen pixels, few colours, dithered).
## Only the chosen style is compiled.
##
## Seen from below the deck: a camera that climbs over it sees its top, but in front of the ground
## and anything in the world the sky does not draw (a volumetric pass does). [member in_reflections]
## puts a cheap version in the sky's reflections, so an overcast sky lights the world grey.

## How it draws.
enum Style {
	REALISTIC,  ## Light through its thickness: dark bases, bright edges, sunsets, moonlight.
	TOON,  ## Flat bands of light, hard edges and an outline.
	PAINTED,  ## Soft and brushy, with wide bands of colour.
	PIXEL,  ## Big screen pixels, a few colours and an ordered dither.
}

## Where its cover comes from.
enum Cover {
	OWN,  ## cover below, whatever the weather.
	WEATHER,  ## cover below as a SkyWeather moves it: its cover 0.5 leaves it, 0 clears it, 1 overcast.
}

## How it draws.
@export var style := Style.REALISTIC:
	set(value):
		style = value
		emit_changed()
## How high its base is over the world's 0, in metres (cumulus about 1500, cirrus 8000).
@export_range(50.0, 20000.0, 1.0, "or_greater", "suffix:m") var height := 1500.0:
	set(value):
		height = value
		emit_changed()
## How thick it is, in metres: thicker clouds have darker bases.
@export_range(1.0, 10000.0, 1.0, "or_greater", "suffix:m") var thickness := 800.0:
	set(value):
		thickness = value
		emit_changed()
## How big a cloud is, in metres.
@export_range(10.0, 50000.0, 1.0, "or_greater", "suffix:m") var size := 1200.0:
	set(value):
		size = value
		emit_changed()
## Where its cover comes from: its own as the weather moves it (with no SkyWeather, its own), or its
## own whatever the weather.
@export var cover_from := Cover.WEATHER:
	set(value):
		cover_from = value
		emit_changed()
## How much of the sky it covers: 0 clear, 1 overcast.
@export_range(0.0, 1.0, 0.01) var cover := 0.45:
	set(value):
		cover = value
		emit_changed()
## How much the cover changes from place to place: 0 the same everywhere, more banks of clouds and
## clear spells (each about 4 clouds across).
@export_range(0.0, 1.0, 0.01) var cover_variation := 0.0:
	set(value):
		cover_variation = value
		emit_changed()
## How soft its edges are: 0 hard, 1 wisps.
@export_range(0.0, 1.0, 0.01) var softness := 0.5:
	set(value):
		softness = value
		emit_changed()
## How much small detail frays its edges: 0 smooth blobs.
@export_range(0.0, 1.0, 0.01) var detail := 0.6:
	set(value):
		detail = value
		emit_changed()
## Stretches the clouds along the wind: 1 round, more streaks (cirrus).
@export_range(1.0, 12.0, 0.01) var stretch := 1.0:
	set(value):
		stretch = value
		emit_changed()
## How fast the wind carries it: 1 as fast as the wind, 0 still.
@export_range(0.0, 4.0, 0.01) var drift := 1.0:
	set(value):
		drift = value
		emit_changed()
## Another layout of the same clouds.
@export_range(0.0, 100.0, 0.01) var pattern := 0.0:
	set(value):
		pattern = value
		emit_changed()
## How opaque a full cloud is.
@export_range(0.0, 1.0, 0.01) var opacity := 1.0:
	set(value):
		opacity = value
		emit_changed()
## How far it shows, in metres: farther clouds melt into the sky behind them.
@export_range(1000.0, 400000.0, 100.0, "or_greater", "suffix:m") var reach := 40000.0:
	set(value):
		reach = value
		emit_changed()
## The colour of its lit side (times the sun's light).
@export var lit_color := Color(1.0, 1.0, 1.0):
	set(value):
		lit_color = value
		emit_changed()
## The colour of its shaded side.
@export var shade_color := Color(0.55, 0.6, 0.7):
	set(value):
		shade_color = value
		emit_changed()
## How much the shade takes the sky's colour (a gradient's day palette, the atmosphere's blue): 0
## only shade_color.
@export_range(0.0, 1.0, 0.01) var sky_tint := 0.4:
	set(value):
		sky_tint = value
		emit_changed()
## Casts the shadows on the ground: it becomes the cloud deck (skykit_deck) shadows and other
## clouds follow. The composer takes the first layer that casts.
@export var casts_shadows := true:
	set(value):
		casts_shadows = value
		emit_changed()
## Draws a cheaper version into the sky's reflections: an overcast sky lights the world grey, a
## clear one blue. Off: the reflections see the sky without it.
@export var in_reflections := true:
	set(value):
		in_reflections = value
		emit_changed()

@export_group("Realistic")
## Steps through its thickness toward the sun (self-shadowing): more is darker bases and costs
## more.
@export_range(0, 8, 1) var light_steps := 4:
	set(value):
		light_steps = value
		emit_changed()
## How bright thin edges glow toward the sun (the silver lining).
@export_range(0.0, 4.0, 0.01) var silver := 1.0:
	set(value):
		silver = value
		emit_changed()
## How much light the thick parts let through: small is dark bases.
@export_range(0.0, 1.0, 0.01) var translucency := 0.35:
	set(value):
		translucency = value
		emit_changed()

@export_group("Toon")
## How many flat bands of light (toon, painted and pixel).
@export_range(2, 6, 1) var bands := 3:
	set(value):
		bands = value
		emit_changed()
## How wide the outline is, in pixels: 0 none (toon).
@export_range(0.0, 6.0, 0.1, "suffix:px") var outline := 1.5:
	set(value):
		outline = value
		emit_changed()
## The outline's colour (toon).
@export var outline_color := Color(0.32, 0.36, 0.5):
	set(value):
		outline_color = value
		emit_changed()

@export_group("Painted")
## How brushy it is: streaks along the wind (painted).
@export_range(0.0, 1.0, 0.01) var brush := 0.5:
	set(value):
		brush = value
		emit_changed()

@export_group("Pixel")
## How big a pixel is, in screen pixels (pixel).
@export_range(1.0, 16.0, 1.0, "suffix:px") var pixel_size := 4.0:
	set(value):
		pixel_size = value
		emit_changed()
## How strong the ordered dither is between bands and at the edges (pixel): 0 none.
@export_range(0.0, 1.0, 0.01) var dither := 0.6:
	set(value):
		dither = value
		emit_changed()


func _sky_kind() -> Kind:
	return Kind.CLOUDS


func _sky_include() -> String:
	return "res://addons/sky_kit/shaders/layers/sky_clouds.gdshaderinc"


func _sky_uniforms() -> PackedStringArray:
	var out := PackedStringArray(
		[
			"height",
			"thickness",
			"size",
			"cover_variation",
			"softness",
			"detail",
			"stretch",
			"drift",
			"pattern",
			"opacity",
			"reach",
			"lit_color",
			"shade_color",
			"sky_tint",
		]
	)
	out.append("cover")
	match style:
		Style.REALISTIC:
			out.append_array(["light_steps", "silver", "translucency"])
		Style.TOON:
			out.append_array(["bands", "outline", "outline_color"])
		Style.PAINTED:
			out.append_array(["bands", "brush"])
		Style.PIXEL:
			out.append_array(["bands", "pixel_size", "dither"])
	return out


func _sky_code(p: String) -> String:
	var shape := (
		"SkyCloudShape({p}height, {p}thickness, {p}size, {cover}, {p}softness, {p}detail, {p}stretch, {p}drift, "
		+ "{p}pattern, {p}cover_variation, {p}opacity, {p}reach)"
	)
	var tint := "skykit_rgb({p}lit_color.rgb), skykit_rgb({p}shade_color.rgb), {p}sky_tint"
	var call := ""
	match style:
		Style.REALISTIC:
			call = (
				"skykit_clouds_realistic(sk, skykit_camera.xyz, %s, %s, {p}light_steps, {p}silver, {p}translucency);"
				% [shape, tint]
			)
		Style.TOON:
			call = (
				"skykit_clouds_toon(sk, skykit_camera.xyz, %s, %s, {p}bands, {p}outline, skykit_rgb({p}outline_color.rgb));"
				% [shape, tint]
			)
		Style.PAINTED:
			call = "skykit_clouds_painted(sk, skykit_camera.xyz, %s, %s, {p}bands, {p}brush);" % [shape, tint]
		Style.PIXEL:
			call = (
				"skykit_clouds_pixel(sk, skykit_camera.xyz, SCREEN_UV, %s, %s, {p}bands, {p}pixel_size, {p}dither);"
				% [shape, tint]
			)
	var cover_code := "(-1.0 - %scover)" % p if cover_from == Cover.WEATHER else p + "cover"
	return call.format({"p": p, "cover": cover_code}).format({"p": p})


func _sky_in_radiance() -> bool:
	return in_reflections


func _sky_deck() -> Array[Vector4]:
	if not casts_shadows:
		return []
	return [
		Vector4(height, size, deck_cover(cover, cover_from == Cover.WEATHER), softness),
		Vector4(drift, pattern, stretch, cover_variation),
	]
