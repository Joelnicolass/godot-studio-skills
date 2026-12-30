# <img src="icons/filter_kit.svg" width="32" height="32" alt=""> FilterKit

Screen styles for a 2D or 3D game: the finished picture drawn again with a palette (an 8-bit console's, a handheld's four greens, black ink on paper), big pixels, dithering, an outline, a colour grade, a blur band (a miniature), bloom, tube-TV lines, film grain, a vignette, what a real camera does to a picture (lens, shutter, compression), the air that boils around something, the whole picture adrift or seen double, or a round spot to look through. One `ScreenFilter` draws it in one full-screen pass under the HUD, in Compatibility (WebGL 2), Forward+ and Mobile, and in the editor's 2D and 3D views.

- **`ScreenFilter`** (Node): goes anywhere in the scene. It draws its `style` on a canvas layer of its own (`layer`, −1 by default): over the 3D picture and the canvas layers under that layer, under the rest (the HUD). `amount` mixes it with the picture. `overrides` change a value over every style: a pixel-art game keeps its own pixels with `pixel_size` 0.
- **`FilterStyle`** (Resource): what it looks like. Every stage is off at 0 and then costs nothing. `styles/` has 22.
- **`ScreenWarp3D`** (Node3D): something the picture warps around. It goes in the middle of the thing; `radius` is its size and `strength` how much.

With no style, `amount` 0 or a style that changes nothing, the filter hides. No autoload, no network, no rules.

## What Godot does and what the kit adds

| | Godot 4.8 | FilterKit |
|---|---|---|
| A screen-reading shader | A `ColorRect` with a `canvas_item` shader that reads `hint_screen_texture`: you write the shader | The shader, every stage off at 0, and 22 styles to start from |
| Palettes | — | Up to 64 colours, picked as the eye judges colours (OKLab), as a ramp from dark to light, or in rows chosen per zone of the screen; ordered dithering between the two colours around each pixel; read from a Lospec PNG, a `.hex`, a paint.net `.txt` or a `.gpl` file with **Load palette** |
| Pixelation | Render the game into a small SubViewport and scale it up (the whole game, the HUD too, at that size) | Big pixels of whole screen pixels over the finished picture, sized in pixels at 1080 lines; none for a game that has its own |
| Colour grading | `Environment` adjustments (brightness, contrast, saturation, a LUT) on the 3D picture | Exposure, contrast, saturation, gamma, temperature, tint, split toning, one colour (with a hue that stays), faded blacks, and a LUT after all of that; over 2D too |
| The lens and the sensor | — | A wide angle's curve with no black corners, fringes that grow toward the edges, a smear and late rows as the 3D camera turns, blocks and noise in the dark |
| The editor | A screen-reading shader shows in the 2D view; the 3D view draws no canvas layer | The style in the 2D view and in the four 3D views |
| HDR 2D | Forward+ and Mobile keep the 2D in linear light then | The filter reads and writes it as the screen shows it, so a style looks the same |

## Install

```bash
./install.sh --addon /path/to/godot-project filter_kit
```

Enable the **FilterKit** plugin for the **Load palette** button and a `ScreenWarp3D`'s handle (the classes and the preview work without it).

## In 3 steps

1. Add a `ScreenFilter` to the level (or to a scene that is always there) and drag a style from `addons/filter_kit/styles/` to `style`. The 2D or 3D view shows it.
2. Set `layer`. In a 3D game leave −1: a HUD on layer 0 or higher stays clean. In a 2D game the world is drawn on layer 0, so the filter goes on 1 and the HUD on 2 or higher (the filter warns).
3. From the game: `style` from a settings menu (null: none), `amount` to soften it, and in a pixel-art game `set_override(&"pixel_size", 0.0)` so the styles only change the colours.

```
Level (Node3D)
├── WorldEnvironment
├── Player
│   └── Camera3D
├── ScreenFilter              # style = styles/nes.tres; layer −1
└── Hud (CanvasLayer)         # layer 1: never filtered
```

```
Level (Node2D)
├── World …                   # layer 0
├── ScreenFilter              # style = styles/game_boy.tres; layer 1
└── Hud (CanvasLayer)         # layer 2: never filtered
```

```gdscript
const LOOKS := {
	"off": null,
	"8-bit": preload("res://addons/filter_kit/styles/nes.tres"),
	"film": preload("res://addons/filter_kit/styles/film.tres"),
}


func _ready() -> void:
	%ScreenFilter.set_override(&"pixel_size", 0.0)   # a pixel-art game: the colours, not more pixels


func _on_look_picked(id: String) -> void:
	%ScreenFilter.style = LOOKS[id]
```

## Minimal example

`examples/minimal/minimal.tscn` (the lab's main scene, F5): a camera circles a small lit scene (a house, trees, a path, a lamp). ← / → change the style, ↑ / ↓ its amount, P keeps the picture's own pixels in every style (an override), 0 draws none. The help sits on a canvas layer over the filter and is never filtered.

## Hot air, a portal (`ScreenWarp3D`)

```
Fire (Node3D)
├── …                         # the thing: its mesh, its light
└── ScreenWarp3D              # in the middle; radius, its size

ScreenFilter                  # the level's: warp_bend 20, warp_smear 60, warp_fringe 0.3
```

1. Put a `ScreenWarp3D` in the middle of the thing and drag its handle to the rim.
2. In the `ScreenFilter`'s style, raise `warp_bend` and `warp_smear` (the **Warp** group). With one of the 22 styles, set them in `overrides`. The 3D view shows it, still.
3. From the game, a tween of `strength`: 0 when it dies out, 1 when it burns.
4. If a circle can be read, raise `fray` on the node (0.5; 0.9 for something far away). If it is also seen from afar, `warp_full` 60 in the style.

`examples/warp/warp.tscn`: a pot of coals in front of some pillars. 1 is hot air, 2 something uncanny (the colours apart), Space puts it out and lights it again, and 3 is a daze.

## A daze, a dream: the whole picture (`adrift`, `echoes`)

1. In the `ScreenFilter`'s style, raise `warp_bend` and `warp_smear` (the **Warp** group). With one of the 22 styles, put them in `overrides`. `echoes` needs nothing from the style.
2. In the `ScreenFilter`, try `adrift` and `echoes` (the **Adrift** group). They show in the editor's views, still.
3. From the game, a tween of both that always comes back to 0:

```gdscript
func daze() -> void:
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_parallel()
	tween.tween_property(filter, "adrift", 2.0, 1.0)
	tween.tween_property(filter, "echoes", 0.75, 1.0)
	tween.chain().tween_property(filter, "adrift", 0.0, 3.0)
	tween.tween_property(filter, "echoes", 0.0, 3.0)
```

`examples/warp/warp.tscn`: the 3 key.

## Looking through a spot: a scope, a torch (`spot_`)

1. In the `ScreenFilter`'s style, raise `spot_dim` and `spot_blur` (the **Spot** group). With one of the 22 styles, put them in `overrides`.
2. In the `ScreenFilter`, `spot_strength` turns the spot on, and `spot_center` and `spot_radius` say where it is. It shows in the editor's views.
3. From the game, move them in every frame. To follow something in 3D:

```gdscript
func _process(_delta: float) -> void:      # after the camera has moved
	var at := target.global_position
	if camera.is_position_behind(at):
		filter.spot_strength = 0.0
		return
	var size := camera.get_viewport().get_visible_rect().size
	var middle := camera.unproject_position(at)
	var rim := camera.unproject_position(at + camera.global_basis.y * radius)   # in metres
	filter.spot_center = middle / size
	filter.spot_radius = middle.distance_to(rim) / size.y
	filter.spot_strength = 1.0
```

`examples/spot/spot.tscn`: a lens that follows a lantern in front of some pillars. 1 is a lens (dark, out of focus and with the air boiling), 2 a scope (black, with a cut rim); while Space is held it charges: the spot closes and the air boils harder and farther out.

## How it works

- **One pass.** The filter's canvas layer holds one rectangle over the whole screen with `shaders/screen_filter.gdshader`. It reads the screen as drawn so far (the 3D picture and the canvas layers under `layer`) and writes it back in the style; the canvas layers over it are drawn after, as they are. The layer and its rectangle are the node's own (internal children): nothing is added to the scene or saved with it.
- **The stages**, in this order, each off at 0: tube curve → big pixels (and colour fringes) → the camera's lens and shutter, and the warp → `pixel_smooth` → compression → blur band and bloom → the picture seen again (`echoes`) → outline → grade → LUT → palette or levels, with dithering → the outline's colour → scanlines and the tube's columns, `crt_brightness` → grain → vignette → `amount`. The tube's lines, the grain and the vignette come after the palette, so they darken or move its colours. The outline compares the picture itself, not the blur or the glow.
- **Sizes follow the screen's height.** They are in pixels at 1080 lines: `pixel_size` 4 is 4 screen pixels at 1080 lines, 2 at 540 and 8 at 2160. A big pixel and a tube line are rounded to whole screen pixels, so every one is the same size; a tube line is at least 2 (one lit, one dark). `crt_mask_size` is in screen pixels.
- **Palettes.** The style sorts its colours once on the CPU and hands them to the shader (up to 64, `MAX_COLORS`). **NEAREST** takes the colour nearest each pixel's in OKLab, where distances are what the eye sees. **BRIGHTNESS** takes the palette as a ramp from dark to light (sorted by sRGB lightness, 0.299 R + 0.587 G + 0.114 B): the picture's lightness is spread over the ramp's, falls between two of its colours, and the dither picks one of the two. **ZONES** takes the palette in rows of `palette_row_size` colours, each a ramp: each square zone of the screen (`palette_zone_size`) takes the row whose mean colour is nearest the zone's, then its pixels go along that row as in BRIGHTNESS. A last row that is not full is left out, and so are rows past 16 (`MAX_ROWS`); a palette shorter than one row draws no palette, and the filter warns. Past 64 colours, the first 64 are kept.
- **Reading the picture.** `palette_keep_light` moves each picked colour's lightness toward the picture's (OKLab): with a short palette, shapes stay apart instead of turning into flat patches. The colours are then no longer only the palette's. `levels` posterizes when there is no palette: each channel keeps that many values, black and white included (2: each channel off or full).
- **Dithering** is ordered: a Bayer 4 × 4 or 8 × 8 matrix, or noise, one cell per big pixel (pixelated) or per `dither_size` square. `dither_strength` 1 spreads it over the whole step between two colours; NEAREST moves each pixel's colour by up to a quarter of the range (at 1) before it picks, so neighbouring colours mix.
- **The editor.** In the 2D view the filter's own canvas layer shows the style, over the game's frame (the window's size from the project settings), not the whole view. The 3D views draw no canvas layer, so a filter of the edited scene puts a rectangle over each of the four (one material each, read from its own screen); they leave the mouse through and go away with the filter, its preview or the style. A filter inside a SubViewport covers that viewport, not the 3D views. In the editor the grain stands still. `preview_in_editor` turns both off.
- **Overrides.** With any, the filter draws a copy of `style` with them set; the style's file is not changed. A new style keeps them. The keys may be `String` or `StringName`, from typed or untyped code. A name that is not a `FilterStyle` value, or a value of another type, is left out and warned.
- **A linear screen.** In Forward+ and Mobile with HDR 2D on, the screen holds linear light: the filter encodes what it reads to the screen's values, works there (`amount` mixes there too, so half looks halfway), and decodes what it writes. Compatibility keeps the screen's values with HDR 2D too. It follows HDR 2D changed while the game runs.
- **Alpha.** It writes the screen's alpha back: in Compatibility a transparent SubViewport stays transparent. Forward+ and Mobile read the screen's alpha as 1, so there what it covers turns opaque.
- **Two filters** chain: the higher layer (on the same layer, the later in the tree) draws over the other's result.
- **The lens.** `lens_curve` bows straight lines out toward the edges. The corners stay in place and the middle grows, so there are never black corners; in exchange less of the world fits and the middle loses some sharpness (0.08 leaves it 78% of its pixels; 0.25, 52%). `lens_fov(fov, aspect)` gives the `fov` for the `Camera3D` that still sees the same from top to bottom (62° become some 67° with 0.08). `lens_fringe` slides red and blue apart: nothing in the middle, more the farther from it. `lens_blur` softens the picture toward the corners and leaves the middle exactly as it is, as far as `lens_sharp` says. `lens_barrel` covers the corners with the round black rim of the barrel: it is the only thing of the lens that darkens them fully.
- **The shutter** follows the `Camera3D` of the filter's viewport; the game tells it nothing. With `shutter_open` the picture smears along the turn, and with `shutter_roll` each row is read a little later than the one above, so upright things lean as it turns and wobble with a knock. They are in real seconds: the same at 30 and at 144 frames, and in slow motion. It follows the camera as it is drawn, with physics interpolation too. Only turning counts, not walking. A turn of over 45° in one frame is a cut and smears nothing; nor does an orthogonal camera. In the editor and while the game is paused it stands still.
- **The warp.** Each `ScreenWarp3D` in sight pushes the picture along whorls that flow outward (`warp_bend`), smears it into curved streaks (`warp_smear`) and opens those streaks like a prism, red at one end and blue at the other (`warp_fringe`). It is strongest at the rim of the thing, goes on for `warp_reach` radii farther out, and hardly touches the inside (`warp_calm`), so what is there still reads. With `fray`, the outline is no longer a ring: swells as wide as the thing cross it, bite into one side and leave another still, different in each node, and in some places it gets a little farther than `warp_reach`. With `warp_full`, one that looks smaller than that on the screen warps in proportion, down to an eighth: without it, something 15 metres away has whorls bigger than itself. Several together make one outline: put one in each part of something that is not round. It warps everything the camera sees there, what is in front too. Of those that reach the screen, the 8 biggest and strongest win. Every camera of the same 3D world with its own filter sees it, and it is drawn where the thing is in that frame. When the camera goes through it, it fades between the rim and the middle. In the editor's 3D views it shows still.
- **The whole picture.** `adrift` warps all of it with no `ScreenWarp3D`, along the same whorls: 1 is what the style's Warp group says, and over 1 it pushes and smears that many times farther. It goes in swells wider than the things in the picture, so it is never even; where there is a `ScreenWarp3D` too, the stronger of the two wins. `echoes` adds the picture again, a little bigger and sliding slowly, in patches that come and go: it only lightens, so it shows most over the dark. Its colours come apart, and show in black and white too. Both move at `warp_speed`, in real seconds in slow motion too (and so do that filter's `ScreenWarp3D`s meanwhile), and leave `spot_keep_center` alone while the spot is on.
- **A spot to look through.** `spot_strength` turns it on, and `spot_center` (0.5, 0.5 is the middle of the screen) and `spot_radius` (in heights of the screen) place it; to follow something in the world, `camera.unproject_position()` divided by the viewport's size. `spot_stir` multiplies how hard the air boils outside (over 1, faster too) and `spot_reach` says how far it gets: the two are what a charge animates. While it boils, the air goes in real seconds, so slow motion does not freeze it, nor that of the `ScreenWarp3D`s of that filter (with the spot off, theirs goes with the game's time). Inside the spot the picture stays as it is (with `spot_warp`, the air already boils a little just before the rim). With `spot_radius` 0 it is closed: nothing is clear. If the style has only the Spot group, the filter costs nothing while the spot is off.
- **Compression** works only in the dark: faint detail goes and blocks of nearly one tone are left, as in a saved video.
- **A hue that stays.** With `mono`, the colours near `mono_keep_color` stay as they are (`mono_keep`): blood in a black and white night. The picture's colour is judged before the colour fringes, so a red fringe does not stay for being red. Black and white takes the colour from the picture, not from the lens: the fringes of `lens_fringe` still show.
- **A film's colour.** Put `luts/neutral.png` in a corner of a screenshot of the game, change the colours of the whole image in any photo editor, cut the strip out and save it as a PNG: that is the `lut_picture`. Godot imports it right as it comes (no compression, no mipmaps).
- **Work each frame.** Only while it draws, the filter checks HDR 2D, looks at how far the camera turned (with the shutter on) and counts the grain's frames (`grain_fps`; the grain stops while the game is paused). `enabled` false, `amount` 0 or no style hide it and stop that.

## The numbers (the style)

| Group | Value | Default | What it does |
|---|---|---|---|
| | `title` | "" | The name a menu shows (a translation key works) |
| | `amount` | 1 | How much of the style is drawn over the picture: 0 the picture as it is, 1 the style in full |
| Pixels | `pixel_size` | 0 | Size of a big pixel, in pixels at 1080 lines (4: 270 rows). 0: none |
| | `pixel_smooth` | 0 | 0: each big pixel takes the colour at its centre (crisp, it shimmers as the picture moves); 1: the mean of four taps in it |
| Lens | `lens_curve` | 0 | How much a wide lens bends the picture (0.08 a small camera, 0.25 a fisheye), with no black corners |
| | `lens_fringe` | 0 | How far red and blue slide apart in the corners, in pixels at 1080 lines; nothing in the middle |
| | `lens_blur` | 0 | How far out of focus the corners are: the radius of the disc a point becomes, in pixels at 1080 lines (6 a phone, 16 a cheap wide lens) |
| | `lens_sharp` | 0.45 | How far the picture stays sharp with `lens_blur`: 0 only the middle, 1 up to the corners |
| | `lens_barrel` | 0 | How much of the corners the lens's barrel covers, black and round (0.4 an action camera, 1 a peephole) |
| Shutter | `shutter_open` | 0 | Seconds the shutter stays open: how much the picture smears as the camera turns (0.02 film, 0.008 sharp) |
| | `shutter_roll` | 0 | Seconds the sensor takes to read from top to bottom: how much upright things lean as the camera turns (0.015 a phone) |
| Warp | `warp_bend` | 0 | How far the air around a `ScreenWarp3D` pushes the picture, in pixels at 1080 lines |
| | `warp_smear`, `warp_fringe` | 0, 0 | How long the streaks it smears into there are (pixels at 1080 lines), and how much they open into colours |
| | `warp_reach`, `warp_calm` | 1, 0.8 | How far from the rim it goes on, in radii, and how much the inside is spared |
| | `warp_full` | 0 | How big a radius a `ScreenWarp3D` needs on the screen (pixels at 1080 lines) to warp as it says here; a smaller one, because it is little or far away, pushes and smears in proportion. 0: always the same |
| | `warp_size`, `warp_speed` | 160, 0.4 | The size of a whorl (pixels at 1080 lines), and how many go by a second |
| Spot | `spot_dim`, `spot_blur` | 0, 0 | How dark the picture gets outside the `ScreenFilter`'s spot, and how far out of focus (the radius of the disc, in pixels at 1080 lines) |
| | `spot_soft` | 0.5 | How far from the rim it gets to all of that, in radii: 0 is a cut |
| | `spot_warp` | 0 | How hard the air boils from the rim outward, with the push, the streaks and the colours of the Warp group (with `warp_bend` and `warp_smear` at 0, nothing) |
| | `spot_keep_center`, `spot_keep_radius` | (0.5, 0.8), 0 | Another round place that stays as it is, with no warp either: its middle on the screen and its radius, in heights of the screen |
| Compression | `compression_strength`, `compression_size` | 0, 8 | How much a saved video lost in the dark, and the side of a block in pixels at 1080 lines |
| Blur band | `blur_size` | 0 | How far the picture blurs away from a sharp band (a miniature, tilt-shift), in pixels at 1080 lines |
| | `blur_center`, `blur_band`, `blur_falloff` | 0.55, 0.15, 0.3 | Where the band is (0 top, 1 bottom), half its height, and how far from it the blur is full (shares of the screen) |
| Bloom | `bloom_strength` | 0 | How much the bright parts glow over what is around them |
| | `bloom_threshold`, `bloom_size`, `bloom_tint` | 0.6, 16, white | How light a pixel must be to glow (0 to 1), how far the glow reaches (pixels at 1080 lines), its colour |
| Outline | `outline_width` | 0 | A line where the picture changes, in pixels at 1080 lines (at least a big pixel) |
| | `outline_threshold`, `outline_color_weight`, `outline_color` | 0.2, 0.5, near black | How big a change makes a line (lower: more lines), how much a change of colour counts besides lightness, the line's colour |
| Grade | `exposure`, `contrast`, `saturation`, `gamma` | 1, 1, 1, 1 | Multiplies the light; contrast around mid grey; 0 grey, over 1 stronger colours; middle tones lighter over 1 |
| | `temperature`, `tint` | 0, 0 | −1 cold, 1 warm; −1 green, 1 magenta |
| | `split_strength`, `split_balance`, `shadow_tint`, `highlight_tint` | 0, 0.5, grey, grey | Split toning: the shadows lean to one colour, the lights to another (mid grey: none) |
| | `mono`, `mono_tint` | 0, white | The picture in one colour (white: black and white; ochre: sepia) |
| | `mono_keep`, `mono_keep_color`, `mono_keep_range` | 0, red, 45° | With `mono`: how much the colours of that hue stay, which one it is, and how far from it a colour may be around the colour wheel |
| | `fade`, `fade_color` | 0, warm grey | The blacks rise toward a colour (washed-out film) |
| LUT | `lut_picture`, `lut_strength` | none, 1 | A film's colour made outside: a 1024 × 32 PNG strip that says what each colour turns into, after the grade above; and how much of it shows |
| Palette | `palette_colors` | empty | The colours (up to 64); empty: no palette. **Load palette** reads them from a file |
| | `palette_mode` | NEAREST | NEAREST, BRIGHTNESS or ZONES (above) |
| | `palette_row_size`, `palette_zone_size` | 4, 48 | ZONES: colours per row, and the side of a zone in pixels at 1080 lines |
| | `palette_keep_light` | 0 | How much of the picture's own lightness each pixel keeps (0 to 1) |
| | `levels` | 0 | With no palette: values each channel keeps, black and white included (posterize; 2: off or full). 0: none |
| Dither | `dither_strength`, `dither_pattern`, `dither_size` | 0, Bayer 4, 1 | How much the steps are dithered (0 flat bands), the pattern, the cell with no pixelation (pixels at 1080 lines) |
| CRT | `crt_curve` | 0 | How much the glass bulges (0 to 0.3) |
| | `crt_scanlines`, `crt_line_size` | 0, 4.5 | How dark the gap between lines is, and a line's height with no pixelation, rounded to whole screen pixels and at least 2 (pixelated: one line per row of big pixels) |
| | `crt_mask`, `crt_mask_size` | 0, 2 | How much the tube's red, green and blue columns show, and a column's width in screen pixels |
| | `crt_fringe` | 0 | How far red and blue slide apart, in big pixels (pixels at 1080 lines with no pixelation) |
| | `crt_brightness` | 1 | Multiplies the light, to make up for what the lines darken |
| Grain | `grain_strength`, `grain_size`, `grain_fps` | 0, 2, 24 | Grain: how much, how big, new grain per second (still in the editor) |
| | `grain_shadows` | 0 | Where it shows most: 0 in the middle tones (film), 1 in the dark (a camera's sensor at night) |
| Vignette | `vignette_strength`, `vignette_radius` | 0, 0.4 | How dark the corners get, and where it starts from the middle |

## The 22 styles

| File | Title | What it is |
|---|---|---|
| `pixel_fine.tres`, `pixel_chunky.tres` | Fine pixels, Chunky pixels | Big pixels (3 and 6), the second with 24 levels |
| `nes.tres` | 8-bit (NES) | The NES's 55 colours (NEAREST), 4.5 px pixels, light dithering |
| `game_boy.tres`, `game_boy_pocket.tres` | Game Boy, Game Boy Pocket | Four greens, or four olive greys, as a ramp (BRIGHTNESS), dithered |
| `game_boy_color.tres` | Game Boy Color | Rows of four colours chosen per zone (ZONES) |
| `pico_8.tres`, `sweetie_16.tres`, `endesga_32.tres` | PICO-8, Sweetie 16, Endesga 32 | Those palettes (NEAREST), keeping some of the picture's lightness |
| `one_bit_classic.tres`, `one_bit_ink.tres` | 1 bit, classic; 1 bit, ink | Two colours as a ramp, fully dithered; the second ink on paper with an outline |
| `warm.tres`, `cold.tres`, `teal_orange.tres` | Warm, Cold, Teal and orange | Grades |
| `sepia.tres`, `noir.tres` | Sepia, Noir | One colour, with a vignette |
| `film.tres` | Film | Grain, faded blacks, warmer |
| `crt.tres` | Tube TV | Big pixels, a curved screen, scanlines, the tube's columns, fringes |
| `diorama.tres`, `diorama_polished.tres` | Diorama, Polished diorama | A blur band (a miniature); the second with bloom, a grade and grain |
| `bloom.tres` | Soft bloom | Bloom alone |
| `ink.tres` | Inked | An outline over 10 levels |

## What each stage costs

Screen reads per pixel, where the stage is on: the picture and its cell 2, colour fringes 2 (the tube's and the lens's are the same ones), the shutter's smear 8 (only while the camera turns), the lens's soft edges 14 (only where they blur, and there they include the shutter's), the warp's streaks 18 (only where it warps, and there they include the shutter's, the lens's and the spot's; with `adrift`, over the whole screen), the picture seen again 3 (only where it shows), what is out of focus outside the spot 14 (the same ones as the lens's), compression 4, `pixel_smooth` 4, the blur band 12 (where it blurs), bloom 12, the outline 4, ZONES 5. The LUT reads its own picture twice. The palette compares each pixel with every colour (NEAREST, up to 64) or walks the ramp (BRIGHTNESS and ZONES), with no reads. The grade, the lens's curve, the late rows, dithering, screen lines, grain and vignette are arithmetic. Every stage that is off is skipped. The heaviest style, `diorama_polished` (blur band and bloom), reads the screen 26 times a pixel; it is not measured.

Measured on an M4, Forward+, 1600 × 900 (median of 40 frames, two rounds the same to 0.02 ms): the pass with a single arithmetic stage **0.38 ms**, and on top of it the lens's curve 0.00, `lens_fringe` 0.08, compression 0.06, `mono` with a hue that stays 0.02, grain 0.01, the shutter 0.00 still and 0.10 turning. All together, 0.55 ms still and 0.65 turning. `lens_blur`, measured later inside a game (14 px, `lens_sharp` 0.5): about 0.4 ms, with a lot of noise in the measurement; `lens_barrel` is arithmetic. A LUT, measured the same way: about 0.1 ms. The warp, measured in a game at 1920 × 1080 with eight `ScreenWarp3D` in the middle of the screen: 0.5 ms while they show, nothing when they do not; `fray` and `warp_full` on all eight, measured in the example at 1600 × 900, up to 0.3 ms more. The spot, measured in a game at 1920 × 1080 with version 0.6.0 (blur 7, `spot_warp` 1, `spot_stir` 2): 0.5 ms while it shows, together with the warp of what was inside it. The whole picture, measured in the example at 1600 × 900 in Forward+: `adrift` about 1.5 ms, the same at 1 as at 3 (streaks of 120), `echoes` alone 0.3, and both together 1.5; in a game at 1920 × 1080, both together, around 1 ms. They are the most expensive thing in the kit: for a moment, not for a whole game on a small machine.

## API

### `ScreenFilter` (Node)

| | |
|---|---|
| `style: FilterStyle` | What it looks like (empty: nothing is drawn). A value changed in it reaches the filter at once |
| `enabled` | Off: nothing is drawn, `amount` kept (true) |
| `amount` | Multiplies the style's `amount` (1). Only that number changes in the shader: tween it |
| `spot_strength`, `spot_center`, `spot_radius` | The spot to look through: how much of it, 0 to 1 (0), where it is on the screen (0.5, 0.5) and its radius in heights of the screen (0.3; 0 is closed). How the outside looks is the style's, group Spot |
| `spot_stir` | How hard the air boils outside the spot, times the style's `spot_warp` (1): over 1 it pushes the picture that many times farther and boils faster |
| `spot_reach` | How far out from the rim it boils, in radii of the spot (1; at 0, nothing). It goes in tongues: some fall short and some get nearly twice as far |
| `adrift` | How much the whole picture warps (0): 1 is what the style's Warp group says, and over 1 it pushes that many times farther. A tween can animate it |
| `echoes` | How much of the picture is seen again over itself, 0 to 1 (0). It works with any style |
| `layer` | The canvas layer it draws on (−1): it covers the 3D picture and the layers under it |
| `overrides: Dictionary` | Values over every style, by name (`String` or `StringName` keys). Assign a new dictionary: a value changed inside it is not seen |
| `set_override(name, value)`, `clear_override(name)` | One override, set or given back to the style. A name that is not a value, or a value of the wrong type, is warned |
| `preview_in_editor` | Shows the style in the editor's 2D and 3D views (true) |
| `drawn_style() -> FilterStyle` | What it draws: with no overrides the style itself (shared: a change to it changes every filter using it), or a copy with them |
| `material() -> ShaderMaterial` | The filter's material, to read. What you write to it is lost at the next change and never reaches the editor's 3D views |
| `picture_turn(before, after, delta, projection) -> Vector3` (static) | How a camera that turned from one `Basis` to another moves the picture: what the shutter uses |
| `linear_screen(viewport) -> bool` (static) | Whether that viewport's 2D is in linear light (HDR 2D in Forward+ or Mobile) |
| `SHADER` | `shaders/screen_filter.gdshader` |
| Warnings | No style; an override that is not a style value or has the wrong type; a ZONES palette shorter than one row; a `lut_picture` that is not a strip as wide as its height squared; the spot on with a style that changes nothing outside it; `adrift` on with a style that does not warp; 2D nodes on layer 0 with `layer` 0 or less |

### `ScreenWarp3D` (Node3D)

| | |
|---|---|
| `radius` | The size of the thing, in metres (0.5; the node's scale does not change it): the picture warps from there outward |
| `strength` | How much (1): 1 is what the style says, and over 1 it pushes and smears that many times farther. At 0 it costs nothing; it can be tweened |
| `fray` | How ragged its outline is, 0 to 1 (0): at 0 it is a ring, near 1 it is lost in the picture and no circle can be read. Each node has its own swells |
| `seen_by(camera, reach = 1.0, frays = []) -> PackedVector4Array` (static) | The ones that camera sees, as the shader gets them; `reach` is the style's `warp_reach`, and in `frays` (a `PackedVector2Array`) it leaves, in the same order, the `fray` of each and where its swells are. `MOST` (8) is the most; `FRAY_REACH` (1.6), how many times `reach` a ragged one gets |
| Warning | The scene's filters do not warp: `warp_bend` and `warp_smear` at 0 (with no filter in the scene it says nothing) |

### `FilterStyle` (Resource)

The values above; each change emits `changed` (but `title`'s, which draws nothing). `amount` stays between 0 and 1. `draws(spot_on = true)` (false when `amount` is 0, every stage is off or a ZONES palette is shorter than one row; with `spot_on` false the Spot group does not count), `warps()` (whether it warps around a `ScreenWarp3D`), `spots()` (whether it changes anything outside the spot), `uniforms() -> Dictionary` (the shader's uniforms; the arrays are copies), `palette_order()` (the colours as the shader gets them), `lens_fov(fov, aspect) -> float` (how wide to open the camera to see the same through the lens), `lut_size() -> int` (the LUT's steps: 32 in a 1024 × 32 strip; 0 with none or with another shape). Assign `palette_colors` a new array: a colour appended in place reaches the filters at their next change. Static: `read_palette(path, limit = 64)` (an image, a `.hex`, a paint.net `.txt` or a `.gpl`; empty when it cannot be read), `palette_from_image(image, limit = 64)`, `palette_from_text(text)`, `palette_from_gpl(text)`, `to_oklab(color)`, `lightness(color)`. `PaletteMode` (`NEAREST`, `BRIGHTNESS`, `ZONES`), `DitherPattern` (`BAYER_4`, `BAYER_8`, `NOISE`), `MAX_COLORS` (64), `MAX_ROWS` (16).

### Shader

`shaders/screen_filter.gdshader` includes `filter_color.gdshaderinc` (lightness, sRGB to linear and back, OKLab, the dithering patterns, a hash). Its uniforms are the style's values with the same names (but `title`, `grain_fps` and `warp_speed`), plus `amount`, `linear_screen`, `grain_frame`, `turn`, `warps`, `warp_frays`, `warp_count`, `warp_time`, `spot`, `spot_stir`, `spot_reach`, `adrift` and `echoes`, which the filter writes. It reads no `TIME`: a still filter costs the editor nothing.

## You want → you write

| You want | You write |
|---|---|
| A retro look over a 3D game | A `ScreenFilter` with `styles/nes.tres` (or another), `layer` −1 |
| The same in a 2D game | `layer` 1, the HUD's canvas layer on 2 or more |
| A pixel-art game recoloured, no more pixels | `set_override(&"pixel_size", 0.0)` |
| A palette style that hides the picture | Raise `palette_keep_light` (0.3 to 0.6), lower `pixel_size`, or `amount` under 1 |
| Coarser dithering on a pixel-art game | `set_override(&"dither_size", 2.0)` (its own pixels' size) |
| A palette from Lospec | A new `FilterStyle`, **Load palette** with the PNG (any scale), `.hex`, paint.net `.txt` or `.gpl` |
| A handheld's four shades | `palette_mode` BRIGHTNESS, four colours, `dither_strength` 0.6 |
| A style per level or mood | One `.tres` each (a copy of a kit style), set `style` on entering |
| Styles in a settings menu | A list of the game's styles; `style = picked`; `title` for the label |
| Fade a style in | Tween `amount` from 0 to 1 |
| Hide it for a while (a photo mode) | `enabled = false` |
| The HUD never filtered | Its canvas layer over the filter's `layer` |
| A HUD filtered too | The filter's `layer` over the HUD's |
| A tube TV | `styles/crt.tres`; `crt_curve` 0 for a flat screen |
| A miniature | `styles/diorama.tres`; `blur_center` where the action is |
| A film's colour, or one a colourist made | A LUT in `lut_picture`, made from `luts/neutral.png`; `lut_strength` to soften it |
| Black and white | `styles/noir.tres`, or `mono` 1 in any style |
| Black and white where blood shows | `mono` 1, `mono_keep` 1 and the hue in `mono_keep_color` |
| A body camera or a phone's | `lens_curve` 0.08, `lens_fringe` 2.5, `lens_blur` 10, `lens_barrel` 0.3, `shutter_open` 0.012, `shutter_roll` 0.014, `compression_strength` 0.45, grain with `grain_shadows` 1 and a vignette; `camera.fov = style.lens_fov(62.0, aspect)` |
| Hot air around a fire | A `ScreenWarp3D` in the fire; in the style `warp_bend` 20, `warp_smear` 60, `warp_fringe` 0.3 (`examples/warp/heat.tres`) |
| No circle to be read around the thing | `fray` 0.5 to 0.9 on its `ScreenWarp3D` |
| What is seen from afar not to look like a disc | The same, and `warp_full` 60 in the style |
| Something uncanny, the picture broken into colours | The same with `warp_smear` 120 and `warp_fringe` 1; a tween of `strength` when it appears |
| A daze, a dream, a blow, a place that changes | `warp_bend` 30, `warp_smear` 120 and `warp_fringe` 1 in the style; a tween of `adrift` to 2 and of `echoes` to 0.75, and both back to 0 |
| Seeing double, with nothing warped | A tween of `echoes`, with any style |
| A lens that charges, or a torch that burns | `spot_dim` 0.5, `spot_blur` 7, `spot_soft` 1.3, `spot_warp` 1; in every frame, `spot_center` over the thing, and `spot_stir` and `spot_reach` with the charge (`examples/spot/lens.tres`) |
| A rifle scope, a spyglass | `spot_dim` 1 and `spot_soft` 0 (`examples/spot/scope.tres`); `spot_strength` 1 while aiming and 0 after |
| No smear as the camera turns (an option for people who get motion sick) | `set_override(&"shutter_open", 0.0)`, and the same with `shutter_roll` and `lens_curve`; and the game does not move `adrift` nor `echoes`, or moves them less |

## Tips

- **Pixel art.** A game drawn in pixel art already has its pixels: more pixelation on top blurs its edges into a second grid. Keep the palette and the dithering, drop the pixels: `set_override(&"pixel_size", 0.0)`, and `dither_size` the size of the game's own pixel.
- **A short palette hides shapes.** Two shapes of different colours but the same lightness turn into one colour. `palette_keep_light` brings their lightness back, or a palette with more steps; NEAREST with many colours keeps them apart best.
- **The HUD's place.** The filter covers what is under its `layer`. A Control right under a 3D scene is on layer 0: over the filter at −1, never filtered.
- **One filter per view.** It covers its viewport. A SubViewport that should be filtered on its own gets a filter inside it. Two filters on one view chain (above).
- **Big pixels follow the screen's height**: a style keeps its look as the window grows or shrinks, rounded to whole screen pixels (in a small window a big pixel or a line may be a pixel off, and tube lines are never under 2 pixels). For a fixed count of rows, set `pixel_size` to 1080 / rows.
- **A pixel-art game with the stretch mode `viewport`** draws at its own size and is scaled up after: the filter works at that size, so `dither_size` 1 and `pixel_size` 0 follow the game's own pixels. With `canvas_items` it works at the window's size.
- **A style changed at runtime** changes every filter using it, and its file in the editor. To tweak one filter, use `overrides`, or a copy of the style (`style.duplicate()`).
- **The lens moves the picture, not the world.** The middle of the screen does not move, so a crosshair works the same; a label drawn on the HUD with `unproject_position()`, or a mouse click, lands a little off near the edges.
- **The lens stretches the middle**: with the 3D already drawn at half resolution, a high `lens_curve` looks soft.
- **A `ScreenWarp3D` behind a wall** warps the wall too: the filter reads only the picture. If it shows, lower its `strength` when the game knows the thing is out of sight.
- **A photo mode with the game paused**: a paused filter does not follow the camera, so the warp stays where it was on the screen. Set its `process_mode` to Always.
- **A dedicated server** draws nothing: there is no screen to read.

## Credits

The palettes are common knowledge, kept as colour values only: the NES palette is the usual emulator approximation; the Game Boy's and the Pocket's four shades and the Game Boy Color's rows are approximations; PICO-8's 16 colours are those of Lexaloffle's PICO-8; Sweetie 16 is by GrafxKid and Endesga 32 by ENDESGA (both from Lospec).

## Tests

```bash
godot --headless --path filterkit_lab --import
godot --headless --path filterkit_lab --script res://addons/filter_kit/tests/filter_test_runner.gd
```

`FILTERKIT TESTS PASS (n)`. With a window: `godot --path filterkit_lab res://checks/filter_check.tscn` checks the pixels in each renderer (add `--rendering-method forward_plus` or `mobile`); `godot --editor --path filterkit_lab -- --filterkit-editor-check` checks it in the real editor; `godot --path filterkit_lab res://probe/sheet.tscn -- --out=<dir>` saves one picture per style.
