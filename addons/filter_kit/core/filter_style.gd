@tool
@icon("res://addons/filter_kit/icons/filter_style.svg")
class_name FilterStyle
extends Resource
## How a ScreenFilter draws the picture: one `.tres` per style (`styles/` has 22). Each stage is off at 0 (an empty
## palette, a size of 0, a strength of 0) and then costs nothing. The stages run in this order: tube curve, big
## pixels (and the tube's colour fringes), the camera's lens and shutter, the warp, the spot's blur,
## `pixel_smooth`, compression, blur band and bloom, outline, grade, LUT, palette or levels with dithering, the
## outline's colour, tube lines and `crt_brightness`, grain, vignette, the spot's dark and the lens's barrel; then
## `amount` mixes the result with the picture as it is (so grain, vignette and tube lines darken or move the palette's
## colours). A value changed here (in the inspector too) emits `changed`: the filters using the style follow at once.
## To change a style for one game, duplicate its file and change the copy; to change one value over every style (no
## pixels in a pixel-art game), use ScreenFilter.overrides.

## How the palette's colours are picked.
enum PaletteMode {
	## The colour nearest each pixel's, as the eye sees colours (OKLab). For palettes of many hues.
	NEAREST,
	## The palette as a ramp from dark to light, by each pixel's lightness (a handheld's 4 greens, ink and paper).
	BRIGHTNESS,
	## The palette in rows of `palette_row_size` colours (each a ramp): each zone of the screen takes the row nearest
	## its hue, and its pixels go along that row by lightness (an 8-bit handheld's colour palettes).
	ZONES,
}

## The dithering pattern.
enum DitherPattern {
	## Bayer 4 × 4: the classic cross-hatch of old consoles.
	BAYER_4,
	## Bayer 8 × 8: finer steps between two colours.
	BAYER_8,
	## Noise with no visible pattern.
	NOISE,
}

## Most colours a palette takes; more are left out.
const MAX_COLORS := 64
## Most rows a ZONES palette takes.
const MAX_ROWS := 16

## The name a menu shows (a translation key works). Changing it does not redraw.
@export var title := ""
## How much of the style is drawn over the picture: 0 the picture as it is, 1 the style in full. Lower it when a
## style hides too much of the picture.
@export_range(0.0, 1.0, 0.01) var amount := 1.0:
	set(value):
		amount = clampf(value, 0.0, 1.0)
		emit_changed()

@export_group("Pixels", "pixel_")
## Size of a big pixel, in pixels at 1080 lines (it follows the screen's height; 4 gives 270 rows). Rounded to whole
## screen pixels, so every big pixel is the same size. 0: no pixelation (a pixel-art game keeps its own pixels).
@export_range(0.0, 32.0, 0.5, "suffix:px") var pixel_size := 0.0:
	set(value):
		pixel_size = value
		emit_changed()
## 0: each big pixel takes the colour at its centre (crisp, it shimmers as the picture moves); 1: the mean of four
## taps in it (steadier, softer).
@export_range(0.0, 1.0, 0.01) var pixel_smooth := 0.0:
	set(value):
		pixel_smooth = value
		emit_changed()

@export_group("Lens", "lens_")
## How much a wide lens bends the picture: straight lines bow out toward the edges, more the farther from the middle
## (0.08 a small camera's, 0.25 a fisheye). The corners stay where they are and the middle grows, so there are never
## black corners by itself (`lens_barrel` puts them), but less of the world fits: `lens_fov()` says how wide to open
## the camera. 0: none.
@export_range(0.0, 0.5, 0.005) var lens_curve := 0.0:
	set(value):
		lens_curve = value
		emit_changed()
## How far red and blue slide apart in the corners, in pixels at 1080 lines: nothing in the middle, more toward the
## edges, as in a real lens (`crt_fringe` moves the whole picture alike). `mono` does not take them away. 0: none.
## 2 taps a pixel.
@export_range(0.0, 32.0, 0.1, "suffix:px") var lens_fringe := 0.0:
	set(value):
		lens_fringe = value
		emit_changed()
## How soft the picture gets toward the corners, where a small lens does not focus: the radius of the disc a point
## becomes there, in pixels at 1080 lines (6 a phone, 16 a cheap wide lens). With `lens_fringe` its rim gets the
## fringes' colours. 0: none. 14 taps a pixel where it blurs.
@export_range(0.0, 40.0, 0.5, "suffix:px") var lens_blur := 0.0:
	set(value):
		lens_blur = value
		emit_changed()
## How far from the middle the picture stays sharp with `lens_blur`: 0 only the middle, 1 up to the corners.
@export_range(0.0, 0.95, 0.01) var lens_sharp := 0.45:
	set(value):
		lens_sharp = value
		emit_changed()
## How much of the corners the inside of the lens covers, black and round (0.4 an action camera, 1 a peephole). 0:
## none.
@export_range(0.0, 1.0, 0.01) var lens_barrel := 0.0:
	set(value):
		lens_barrel = value
		emit_changed()

@export_group("Shutter", "shutter_")
## How long the shutter stays open: the picture smears along the turn of the viewport's 3D camera, the longer the
## faster it turns (0.02 a film camera, 0.008 a sharp one). Only turning smears it, not walking. 0: none. 8 taps a
## pixel while the camera turns, none while it does not.
@export_range(0.0, 0.05, 0.001, "suffix:s") var shutter_open := 0.0:
	set(value):
		shutter_open = value
		emit_changed()
## How long the sensor takes to read the picture from top to bottom: as the camera turns, upright things lean, and
## with a shake they wobble (0.015 a phone). 0: all at once.
@export_range(0.0, 0.05, 0.001, "suffix:s") var shutter_roll := 0.0:
	set(value):
		shutter_roll = value
		emit_changed()

@export_group("Warp", "warp_")
## How far the air around a ScreenWarp3D pushes the picture, as a hot thing or a heavy lens would, in pixels at 1080
## lines. 0: none. It costs nothing with no ScreenWarp3D in sight, and next to nothing where none of them reaches. A
## ScreenFilter's `adrift` takes it, the smear and the colours to the whole picture.
@export_range(0.0, 120.0, 1.0, "suffix:px") var warp_bend := 0.0:
	set(value):
		warp_bend = value
		emit_changed()
## How long the streaks are that the picture smears into there, along the same whorls, in pixels at 1080 lines. 0:
## none. 18 taps a pixel where it smears.
@export_range(0.0, 240.0, 1.0, "suffix:px") var warp_smear := 0.0:
	set(value):
		warp_smear = value
		emit_changed()
## How much the streaks open into colours, as in a prism: red at one end and blue at the other. `mono` does not take
## them away. It needs `warp_smear`.
@export_range(0.0, 1.0, 0.01) var warp_fringe := 0.0:
	set(value):
		warp_fringe = value
		emit_changed()
## How far from the rim of each ScreenWarp3D it goes on, in radii.
@export_range(0.1, 6.0, 0.05) var warp_reach := 1.0:
	set(value):
		warp_reach = value
		emit_changed()
## How much of it the inside of each ScreenWarp3D is spared, so what is there can be read. 0: as warped as its rim.
@export_range(0.0, 1.0, 0.01) var warp_calm := 0.8:
	set(value):
		warp_calm = value
		emit_changed()
## The size of a whorl, in pixels at 1080 lines.
@export_range(10.0, 600.0, 1.0, "suffix:px") var warp_size := 160.0:
	set(value):
		warp_size = value
		emit_changed()
## How big a ScreenWarp3D has to look for the push, the streaks and the whorls to be as big as they say here: its radius
## on the screen, in pixels at 1080 lines. A smaller one, because it is little or far away, gets them smaller to match.
## 0: always as big, so far away the warp is bigger than the thing and reads as a disc.
@export_range(0.0, 400.0, 1.0, "suffix:px") var warp_full := 0.0:
	set(value):
		warp_full = value
		emit_changed()
## How fast the whorls flow, in whorls a second.
@export_range(0.0, 4.0, 0.01) var warp_speed := 0.4:
	set(value):
		warp_speed = value
		emit_changed()

@export_group("Spot", "spot_")
## How dark the picture gets outside the round spot a ScreenFilter leaves clear (its own `spot_center`, `spot_radius`
## and `spot_strength`): 1 is black. 0: none.
@export_range(0.0, 1.0, 0.01) var spot_dim := 0.0:
	set(value):
		spot_dim = value
		emit_changed()
## How far out of focus it gets there: the radius of the disc a point becomes, in pixels at 1080 lines. 0: none. 14
## taps a pixel where it blurs, the ones `lens_blur` takes.
@export_range(0.0, 40.0, 0.5, "suffix:px") var spot_blur := 0.0:
	set(value):
		spot_blur = value
		emit_changed()
## How wide the rim is, from clear to all of it, a share of the spot's radius: 0 is a cut.
@export_range(0.0, 4.0, 0.01) var spot_soft := 0.5:
	set(value):
		spot_soft = value
		emit_changed()
## How much the air boils outside the rim, as around a ScreenWarp3D, smeared outward: with the bend, the smear and the
## colours of the **Warp** group. 0: none. A ScreenFilter's `spot_stir` and `spot_reach` move it.
@export_range(0.0, 1.0, 0.01) var spot_warp := 0.0:
	set(value):
		spot_warp = value
		emit_changed()
## A second round place that stays as it is, with no warp either, for what is in the hands of whoever looks: where its
## middle is on the screen (0.5, 0.5 is the middle) and its radius, a share of the screen's height. Radius 0: none.
@export var spot_keep_center := Vector2(0.5, 0.8):
	set(value):
		spot_keep_center = value
		emit_changed()
@export_range(0.0, 1.0, 0.01) var spot_keep_radius := 0.0:
	set(value):
		spot_keep_radius = value
		emit_changed()

@export_group("Compression", "compression_")
## How much a saved video lost in its dark parts: faint detail goes, and square blocks of nearly one tone are left.
## The light parts keep theirs. 0: none. 4 taps a pixel.
@export_range(0.0, 1.0, 0.01) var compression_strength := 0.0:
	set(value):
		compression_strength = value
		emit_changed()
## The side of a block, in pixels at 1080 lines.
@export_range(4.0, 32.0, 1.0, "suffix:px") var compression_size := 8.0:
	set(value):
		compression_size = value
		emit_changed()

@export_group("Blur band", "blur_")
## How far the picture blurs away from a sharp band across the screen (a miniature, tilt-shift look), in pixels at
## 1080 lines. 0: none. 12 taps a pixel where it blurs.
@export_range(0.0, 24.0, 0.1, "suffix:px") var blur_size := 0.0:
	set(value):
		blur_size = value
		emit_changed()
## Where the sharp band is: 0 the top of the screen, 1 the bottom.
@export_range(0.0, 1.0, 0.01) var blur_center := 0.55:
	set(value):
		blur_center = value
		emit_changed()
## Half the height of the sharp band, a share of the screen.
@export_range(0.0, 0.5, 0.01) var blur_band := 0.15:
	set(value):
		blur_band = value
		emit_changed()
## How far from the band the blur reaches its full size, a share of the screen.
@export_range(0.01, 0.6, 0.01) var blur_falloff := 0.3:
	set(value):
		blur_falloff = value
		emit_changed()

@export_group("Bloom", "bloom_")
## How much the bright parts glow over what is around them (lamps, fire, spells). 0: none. 12 taps a pixel.
@export_range(0.0, 3.0, 0.01) var bloom_strength := 0.0:
	set(value):
		bloom_strength = value
		emit_changed()
## How light a pixel must be to glow (0 to 1).
@export_range(0.0, 1.0, 0.01) var bloom_threshold := 0.6:
	set(value):
		bloom_threshold = value
		emit_changed()
## How far the glow reaches, in pixels at 1080 lines.
@export_range(1.0, 64.0, 0.5, "suffix:px") var bloom_size := 16.0:
	set(value):
		bloom_size = value
		emit_changed()
## The glow's colour (white: the light's own).
@export var bloom_tint := Color.WHITE:
	set(value):
		bloom_tint = value
		emit_changed()

@export_group("Outline", "outline_")
## A line where the picture changes (figures against the ground), in pixels at 1080 lines (at least a big pixel).
## 0: none. 4 taps a pixel.
@export_range(0.0, 6.0, 0.1, "suffix:px") var outline_width := 0.0:
	set(value):
		outline_width = value
		emit_changed()
## How big a change makes a line: lower, more lines.
@export_range(0.01, 1.0, 0.01) var outline_threshold := 0.2:
	set(value):
		outline_threshold = value
		emit_changed()
## How much a change of colour counts besides a change of lightness.
@export_range(0.0, 2.0, 0.01) var outline_color_weight := 0.5:
	set(value):
		outline_color_weight = value
		emit_changed()
## The line's colour.
@export var outline_color := Color(0.05, 0.04, 0.04):
	set(value):
		outline_color = value
		emit_changed()

@export_group("Grade")
## Multiplies the light (1: as it is).
@export_range(0.25, 4.0, 0.01) var exposure := 1.0:
	set(value):
		exposure = value
		emit_changed()
@export_range(0.5, 2.0, 0.01) var contrast := 1.0:
	set(value):
		contrast = value
		emit_changed()
## 0: grey; 1: as it is; more: stronger colours.
@export_range(0.0, 2.0, 0.01) var saturation := 1.0:
	set(value):
		saturation = value
		emit_changed()
## The middle tones: over 1 lighter, under 1 darker (the blacks and whites stay).
@export_range(0.3, 3.0, 0.01) var gamma := 1.0:
	set(value):
		gamma = value
		emit_changed()
## -1 cold (blue), 1 warm (amber).
@export_range(-1.0, 1.0, 0.01) var temperature := 0.0:
	set(value):
		temperature = value
		emit_changed()
## -1 green, 1 magenta.
@export_range(-1.0, 1.0, 0.01) var tint := 0.0:
	set(value):
		tint = value
		emit_changed()
## How much the shadows take `shadow_tint` and the lights `highlight_tint` (split toning). 0: none.
@export_range(0.0, 1.0, 0.01) var split_strength := 0.0:
	set(value):
		split_strength = value
		emit_changed()
## Where the shadows end and the lights start, 0 to 1.
@export_range(0.0, 1.0, 0.01) var split_balance := 0.5:
	set(value):
		split_balance = value
		emit_changed()
## The colour the shadows lean to (mid grey: none).
@export var shadow_tint := Color(0.5, 0.5, 0.5):
	set(value):
		shadow_tint = value
		emit_changed()
## The colour the lights lean to (mid grey: none).
@export var highlight_tint := Color(0.5, 0.5, 0.5):
	set(value):
		highlight_tint = value
		emit_changed()
## How much the picture turns to one colour, `mono_tint` (white: black and white; ochre: sepia). 0: none.
@export_range(0.0, 1.0, 0.01) var mono := 0.0:
	set(value):
		mono = value
		emit_changed()
@export var mono_tint := Color.WHITE:
	set(value):
		mono_tint = value
		emit_changed()
## With `mono`: how much the colours near `mono_keep_color` stay as they are (blood in a black and white night). 0:
## every colour turns.
@export_range(0.0, 1.0, 0.01) var mono_keep := 0.0:
	set(value):
		mono_keep = value
		emit_changed()
## The colour that stays. Only its hue counts, not how light or strong it is.
@export var mono_keep_color := Color(1.0, 0.2, 0.0):
	set(value):
		mono_keep_color = value
		emit_changed()
## How far from that hue a colour may be and still stay, around the colour wheel (it fades from half of it on).
@export_range(5.0, 90.0, 1.0, "suffix:°") var mono_keep_range := 45.0:
	set(value):
		mono_keep_range = value
		emit_changed()
## How far the blacks rise toward `fade_color` (washed-out film). 0: none.
@export_range(0.0, 1.0, 0.01) var fade := 0.0:
	set(value):
		fade = value
		emit_changed()
@export var fade_color := Color(0.5, 0.45, 0.4):
	set(value):
		fade_color = value
		emit_changed()

@export_group("LUT", "lut_")
## A colour look made outside (a film's, a colourist's): a strip of 32 squares, 1024 × 32, that says what each colour
## turns into, after the grade. To make one, put `luts/neutral.png` in a corner of a screenshot, change the colours of
## the whole image in any photo editor, and cut the strip out again as a PNG. Other sizes work while it is as wide as
## its height squared (256 × 16). Empty: none. 2 taps a pixel.
@export var lut_picture: Texture2D:
	set(value):
		lut_picture = value
		emit_changed()
## How much of it shows: 0 none, 1 in full.
@export_range(0.0, 1.0, 0.01) var lut_strength := 1.0:
	set(value):
		lut_strength = value
		emit_changed()

@export_group("Palette", "palette_")
## The colours the picture is drawn with (up to 64). Empty: no palette. The inspector's **Load palette** button
## reads them from an image (a Lospec PNG), a `.hex` or a `.gpl` file. From code, assign a new array: a colour
## appended in place reaches the filters only at their next change.
@export var palette_colors := PackedColorArray():
	set(value):
		palette_colors = value
		_prepared.clear()
		emit_changed()
## How each pixel's colour is picked (NEAREST, BRIGHTNESS or ZONES). The order of the colours does not matter: the
## ramps are sorted by lightness.
@export var palette_mode := PaletteMode.NEAREST:
	set(value):
		palette_mode = value
		_prepared.clear()
		emit_changed()
## ZONES: how many colours each palette row has. A palette with fewer colours than one row draws none.
@export_range(2, 16) var palette_row_size := 4:
	set(value):
		palette_row_size = value
		_prepared.clear()
		emit_changed()
## ZONES: the side of a zone, in pixels at 1080 lines (whole big pixels).
@export_range(8.0, 256.0, 1.0, "suffix:px") var palette_zone_size := 48.0:
	set(value):
		palette_zone_size = value
		emit_changed()
## How much of the picture's own lightness each pixel keeps: 0 the palette's colour as it is, 1 its hue at the
## picture's lightness. Raise it when a short palette turns shapes into flat patches.
@export_range(0.0, 1.0, 0.01) var palette_keep_light := 0.0:
	set(value):
		palette_keep_light = value
		emit_changed()
## With no palette: how many values each channel keeps, black and white included (posterize; 2: each channel off
## or full). 0: none.
@export_range(0.0, 32.0, 1.0) var levels := 0.0:
	set(value):
		levels = value
		emit_changed()

@export_group("Dither", "dither_")
## How much the steps are dithered: 0 flat bands. On a ramp (BRIGHTNESS, ZONES) and on levels, 1 spreads it over the
## whole step between two colours; NEAREST nudges each pixel's colour by up to a quarter of the range (at 1) before
## it picks, so neighbouring colours mix.
@export_range(0.0, 1.0, 0.01) var dither_strength := 0.0:
	set(value):
		dither_strength = value
		emit_changed()
@export var dither_pattern := DitherPattern.BAYER_4:
	set(value):
		dither_pattern = value
		emit_changed()
## With no pixelation: the side of a dithering cell, in pixels at 1080 lines. Pixelated: one cell per big pixel.
@export_range(1.0, 8.0, 0.5, "suffix:px") var dither_size := 1.0:
	set(value):
		dither_size = value
		emit_changed()

@export_group("CRT", "crt_")
## How much the glass bulges, as a tube TV's. 0: flat.
@export_range(0.0, 0.3, 0.005) var crt_curve := 0.0:
	set(value):
		crt_curve = value
		emit_changed()
## How dark the gap between lines is. 0: no lines. A line is at least 2 screen pixels (one lit, one dark).
@export_range(0.0, 1.0, 0.01) var crt_scanlines := 0.0:
	set(value):
		crt_scanlines = value
		emit_changed()
## With no pixelation: the height of a line, in pixels at 1080 lines, rounded to whole screen pixels. Pixelated: one
## line per big pixel row.
@export_range(1.0, 12.0, 0.5, "suffix:px") var crt_line_size := 4.5:
	set(value):
		crt_line_size = value
		emit_changed()
## How much the red, green and blue columns of a tube show. 0: none.
@export_range(0.0, 1.0, 0.01) var crt_mask := 0.0:
	set(value):
		crt_mask = value
		emit_changed()
## The width of a column, in screen pixels.
@export_range(1.0, 6.0, 1.0, "suffix:px") var crt_mask_size := 2.0:
	set(value):
		crt_mask_size = value
		emit_changed()
## How far red and blue slide apart, in big pixels (pixels at 1080 lines with no pixelation). 0: none.
@export_range(0.0, 3.0, 0.01) var crt_fringe := 0.0:
	set(value):
		crt_fringe = value
		emit_changed()
## Multiplies the light, to make up for what the lines and columns darken.
@export_range(0.5, 2.5, 0.01) var crt_brightness := 1.0:
	set(value):
		crt_brightness = value
		emit_changed()

@export_group("Grain", "grain_")
## Grain that changes every frame (`grain_shadows` says where it shows most). 0: none.
@export_range(0.0, 0.5, 0.005) var grain_strength := 0.0:
	set(value):
		grain_strength = value
		emit_changed()
## The size of a grain, in pixels at 1080 lines.
@export_range(1.0, 8.0, 0.5, "suffix:px") var grain_size := 2.0:
	set(value):
		grain_size = value
		emit_changed()
## Where the grain is strongest: 0 in the middle tones (film), 1 in the dark (a camera's sensor at night).
@export_range(0.0, 1.0, 0.01) var grain_shadows := 0.0:
	set(value):
		grain_shadows = value
		emit_changed()
## New grain per second (film: 24). ScreenFilter counts them: the grain stops while the game is paused.
@export_range(1.0, 60.0, 1.0) var grain_fps := 24.0:
	set(value):
		grain_fps = value
		emit_changed()

@export_group("Vignette", "vignette_")
## How dark the corners get. 0: none.
@export_range(0.0, 1.0, 0.01) var vignette_strength := 0.0:
	set(value):
		vignette_strength = value
		emit_changed()
## Where the darkening starts, from the middle of the screen.
@export_range(0.0, 1.0, 0.01) var vignette_radius := 0.4:
	set(value):
		vignette_radius = value
		emit_changed()

# The palette as the shader takes it, made again when the colours or the mode change.
var _prepared := {}


## Whether drawing the style changes the picture: false when `amount` is 0 or every stage is off (a ZONES palette
## shorter than one row draws nothing). `spot_on` false: while a ScreenFilter's spot is off, so the **Spot** group does
## not count.
func draws(spot_on := true) -> bool:
	if amount <= 0.0:
		return false
	var graded := (
		exposure != 1.0
		or contrast != 1.0
		or saturation != 1.0
		or gamma != 1.0
		or temperature != 0.0
		or tint != 0.0
		or split_strength > 0.0
		or mono > 0.0
		or fade > 0.0
		or (lut_size() > 0 and lut_strength > 0.0)
	)
	return (
		graded
		or pixel_size > 0.0
		or lens_curve > 0.0
		or lens_fringe > 0.0
		or lens_blur > 0.0
		or lens_barrel > 0.0
		or shutter_open > 0.0
		or shutter_roll > 0.0
		or warps()
		or (spot_on and spots())
		or compression_strength > 0.0
		or blur_size > 0.0
		or bloom_strength > 0.0
		or outline_width > 0.0
		or _palette()[&"count"] > 0
		or levels > 0.0
		or crt_curve > 0.0
		or crt_scanlines > 0.0
		or crt_mask > 0.0
		or crt_fringe > 0.0
		or crt_brightness != 1.0
		or grain_strength > 0.0
		or vignette_strength > 0.0
	)


## Whether the picture warps around the ScreenWarp3D in sight.
func warps() -> bool:
	return warp_bend > 0.0 or warp_smear > 0.0


## Whether anything changes outside a ScreenFilter's spot.
func spots() -> bool:
	return spot_dim > 0.0 or spot_blur > 0.0 or (spot_warp > 0.0 and warps())


## The shader's uniforms and their values, named as the style's (ScreenFilter writes them: `grain_fps` is how it
## counts `grain_frame`, and `warp_speed` how `warp_time` grows). The arrays are copies.
func uniforms() -> Dictionary:
	var palette := _palette()
	return {
		&"amount": amount,
		&"pixel_size": pixel_size,
		&"pixel_smooth": pixel_smooth,
		&"lens_curve": lens_curve,
		&"lens_fringe": lens_fringe,
		&"lens_blur": lens_blur,
		&"lens_sharp": lens_sharp,
		&"lens_barrel": lens_barrel,
		&"shutter_open": shutter_open,
		&"shutter_roll": shutter_roll,
		&"warp_bend": warp_bend,
		&"warp_smear": warp_smear,
		&"warp_fringe": warp_fringe,
		&"warp_reach": warp_reach,
		&"warp_calm": warp_calm,
		&"warp_size": warp_size,
		&"warp_full": warp_full,
		&"spot_dim": spot_dim,
		&"spot_blur": spot_blur,
		&"spot_soft": spot_soft,
		&"spot_warp": spot_warp if warps() else 0.0,
		&"spot_keep_center": spot_keep_center,
		&"spot_keep_radius": spot_keep_radius,
		&"compression_strength": compression_strength,
		&"compression_size": compression_size,
		&"blur_size": blur_size,
		&"blur_center": blur_center,
		&"blur_band": blur_band,
		&"blur_falloff": blur_falloff,
		&"bloom_strength": bloom_strength,
		&"bloom_threshold": bloom_threshold,
		&"bloom_size": bloom_size,
		&"bloom_tint": _rgb(bloom_tint),
		&"outline_width": outline_width,
		&"outline_threshold": outline_threshold,
		&"outline_color_weight": outline_color_weight,
		&"outline_color": _rgb(outline_color),
		&"exposure": exposure,
		&"contrast": contrast,
		&"saturation": saturation,
		&"gamma": gamma,
		&"temperature": temperature,
		&"tint": tint,
		&"split_strength": split_strength,
		&"split_balance": split_balance,
		&"shadow_tint": _rgb(shadow_tint),
		&"highlight_tint": _rgb(highlight_tint),
		&"mono": mono,
		&"mono_tint": _rgb(mono_tint),
		&"mono_keep": mono_keep,
		&"mono_keep_color": _rgb(mono_keep_color),
		&"mono_keep_range": deg_to_rad(mono_keep_range),
		&"fade": fade,
		&"fade_color": _rgb(fade_color),
		&"lut_picture": lut_picture,
		&"lut_size": float(lut_size()),
		&"lut_strength": lut_strength,
		&"palette_count": palette[&"count"],
		&"palette_mode": int(palette_mode),
		&"palette_row_size": palette[&"row"],
		&"palette_rows": palette[&"rows"],
		&"palette_zone_size": palette_zone_size,
		&"palette_keep_light": palette_keep_light,
		&"palette_rgb": (palette[&"rgb"] as PackedVector3Array).duplicate(),
		&"palette_lab": (palette[&"lab"] as PackedVector3Array).duplicate(),
		&"palette_luma": (palette[&"luma"] as PackedFloat32Array).duplicate(),
		&"palette_keys": (palette[&"keys"] as PackedVector2Array).duplicate(),
		&"levels": levels,
		&"dither_strength": dither_strength,
		&"dither_pattern": int(dither_pattern),
		&"dither_size": dither_size,
		&"crt_curve": crt_curve,
		&"crt_scanlines": crt_scanlines,
		&"crt_line_size": crt_line_size,
		&"crt_mask": crt_mask,
		&"crt_mask_size": crt_mask_size,
		&"crt_fringe": crt_fringe,
		&"crt_brightness": crt_brightness,
		&"grain_strength": grain_strength,
		&"grain_size": grain_size,
		&"grain_shadows": grain_shadows,
		&"vignette_strength": vignette_strength,
		&"vignette_radius": vignette_radius,
	}


## How many steps a side `lut_picture` has (32 for one of 1024 × 32). 0 with none, or with a picture of another shape.
func lut_size() -> int:
	if lut_picture == null:
		return 0
	var steps := lut_picture.get_height()
	return steps if steps > 1 and lut_picture.get_width() == steps * steps else 0


## How wide to open a camera (degrees, from top to bottom: Camera3D.fov) so that through `lens_curve` it still sees
## `fov` from the top of the screen to the bottom, on a screen `aspect` times as wide as it is tall. With no curve,
## `fov` itself.
func lens_fov(fov: float, aspect: float) -> float:
	if lens_curve <= 0.0:
		return fov
	var top := _lens_bend(0.25) / _lens_bend((aspect * aspect + 1.0) * 0.25)
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(fov) * 0.5) / top))


## The colours the shader draws with, in its order: as they are for NEAREST, sorted from dark to light for
## BRIGHTNESS, and row by row (each sorted) for ZONES, where a last row that is not full is left out.
func palette_order() -> PackedColorArray:
	var out := PackedColorArray()
	for color: Color in _palette()[&"colors"]:
		out.append(color)
	return out


## The colours of a palette file: an image (every colour once, in reading order: a Lospec PNG at any scale), a
## `.hex` file (one RRGGBB a line), a paint.net `.txt` (AARRGGBB) or a GIMP `.gpl` file, up to `limit`. Empty when it
## cannot be read.
static func read_palette(path: String, limit := MAX_COLORS) -> PackedColorArray:
	match path.get_extension().to_lower():
		"hex", "txt":
			return palette_from_text(FileAccess.get_file_as_string(path)).slice(0, limit)
		"gpl":
			return palette_from_gpl(FileAccess.get_file_as_string(path)).slice(0, limit)
	var image: Image = null
	if ResourceLoader.exists(path, "Texture2D"):
		var texture := load(path) as Texture2D
		if texture != null:
			image = texture.get_image()
	# The file itself only where it is (an exported game has the imported texture, not the PNG).
	if image == null and FileAccess.file_exists(path):
		image = Image.load_from_file(path)
	return palette_from_image(image, limit) if image != null else PackedColorArray()


## Every colour of `image` once, in reading order (transparent pixels left out), up to `limit`.
static func palette_from_image(image: Image, limit := MAX_COLORS) -> PackedColorArray:
	var out := PackedColorArray()
	if image == null or image.is_empty():
		return out
	var copy := image.duplicate() as Image
	if copy.is_compressed():
		copy.decompress()
	copy.convert(Image.FORMAT_RGBA8)
	var seen := {}
	for y in copy.get_height():
		for x in copy.get_width():
			var color := copy.get_pixel(x, y)
			if color.a < 0.5:
				continue
			var key := color.to_rgba32()
			if seen.has(key):
				continue
			seen[key] = true
			out.append(Color(color.r, color.g, color.b))
			if out.size() >= limit:
				return out
	return out


## The colours of a `.hex` text, one RRGGBB (or #RRGGBB) a line, or of a paint.net `.txt`, one AARRGGBB a line (the
## alpha left out). Other lines (comments) are left out.
static func palette_from_text(text: String) -> PackedColorArray:
	var out := PackedColorArray()
	for raw in text.split("\n"):
		var line := raw.strip_edges().trim_prefix("#")
		if line.length() == 8 and line.is_valid_hex_number():
			line = line.substr(2)
		if line.length() == 6 and line.is_valid_hex_number():
			out.append(Color.html(line))
	return out


## The colours of a GIMP palette (`.gpl`): the lines that start with three numbers.
static func palette_from_gpl(text: String) -> PackedColorArray:
	var out := PackedColorArray()
	for raw in text.split("\n"):
		var words := raw.replace("\t", " ").strip_edges().split(" ", false)
		if words.size() < 3 or not (words[0].is_valid_int() and words[1].is_valid_int() and words[2].is_valid_int()):
			continue
		out.append(Color.from_rgba8(words[0].to_int(), words[1].to_int(), words[2].to_int()))
	return out


## An sRGB colour in OKLab (x lightness 0 to 1, y green-red, z blue-yellow), as the shader does.
static func to_oklab(color: Color) -> Vector3:
	var c := color.srgb_to_linear()
	var l := 0.4122214708 * c.r + 0.5363325363 * c.g + 0.0514459929 * c.b
	var m := 0.2119034982 * c.r + 0.6806995451 * c.g + 0.1073969566 * c.b
	var s := 0.0883024619 * c.r + 0.2817188376 * c.g + 0.6299787005 * c.b
	l = pow(maxf(l, 0.0), 1.0 / 3.0)
	m = pow(maxf(m, 0.0), 1.0 / 3.0)
	s = pow(maxf(s, 0.0), 1.0 / 3.0)
	return Vector3(
		0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
		1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
		0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
	)


# How far out the lens reads at a squared distance from the middle (in screen heights), as the shader does.
func _lens_bend(r2: float) -> float:
	return 1.0 + lens_curve * r2 + lens_curve * 0.6 * r2 * r2


# Made again when the colours, the mode or the row size changed (a colour appended in place too).
func _palette() -> Dictionary:
	if (
		not _prepared.is_empty()
		and _prepared[&"source"] == palette_colors
		and _prepared[&"mode"] == palette_mode
		and _prepared[&"size"] == palette_row_size
	):
		return _prepared
	var colors: Array[Color] = []
	for color in palette_colors.slice(0, MAX_COLORS):
		colors.append(Color(color.r, color.g, color.b))
	var row := colors.size()
	var rows := 1
	if palette_mode == PaletteMode.BRIGHTNESS:
		colors.sort_custom(_darker)
	elif palette_mode == PaletteMode.ZONES:
		row = clampi(palette_row_size, 2, 16)
		rows = mini(colors.size() / row, MAX_ROWS)
		var sorted: Array[Color] = []
		for r in rows:
			var part := colors.slice(r * row, (r + 1) * row)
			part.sort_custom(_darker)
			sorted.append_array(part)
		colors = sorted
		if rows == 0:
			row = 0
	var rgb := PackedVector3Array()
	var lab := PackedVector3Array()
	var luma := PackedFloat32Array()
	rgb.resize(MAX_COLORS)
	lab.resize(MAX_COLORS)
	luma.resize(MAX_COLORS)
	for i in colors.size():
		rgb[i] = _rgb(colors[i])
		lab[i] = to_oklab(colors[i])
		luma[i] = lightness(colors[i])
	var keys := PackedVector2Array()
	keys.resize(MAX_ROWS)
	if palette_mode == PaletteMode.ZONES:
		for r in rows:
			var mean := Vector3.ZERO
			for i in row:
				mean += lab[r * row + i]
			mean /= float(row)
			keys[r] = Vector2(mean.y, mean.z)
	_prepared = {
		&"source": palette_colors.duplicate(),
		&"mode": palette_mode,
		&"size": palette_row_size,
		&"colors": colors,
		&"count": colors.size(),
		&"row": maxi(row, 1),
		&"rows": maxi(rows, 1),
		&"rgb": rgb,
		&"lab": lab,
		&"luma": luma,
		&"keys": keys,
	}
	return _prepared


## How light a colour is on the screen (its sRGB values weighed 0.299, 0.587, 0.114), as the ramps sort and dither.
static func lightness(color: Color) -> float:
	return color.r * 0.299 + color.g * 0.587 + color.b * 0.114


static func _darker(a: Color, b: Color) -> bool:
	return lightness(a) < lightness(b)


static func _rgb(color: Color) -> Vector3:
	return Vector3(color.r, color.g, color.b)
