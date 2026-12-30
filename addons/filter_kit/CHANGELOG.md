# FilterKit changes

## 0.9.0

- **`ScreenWarp3D.fray`**: how ragged the outline of what warps is. At 0 it is an even ring, as until now; from there up, swells as wide as the thing cross it, bite into one side and leave another still, and no circle can be read. Each node has its own swells: two torches do not move alike.
- **`warp_full`**, in the style's **Warp** group: a `ScreenWarp3D` that looks smaller than that on the screen, because it is little or far away, gets the push, the streaks and the whorls as much smaller. At 0 they are always as big, so far away the warp is bigger than the thing and reads as a disc.
- `seen_by()` takes a third parameter, `frays`, where it leaves what the shader gets of each.
- `examples/warp/`: the coals have a ragged outline.
- **Tests:** 55. `filterkit_lab`: the pixel check and the editor's look at the outline too.

What to update: nothing, both come at 0. For something seen from afar, try `fray` near 0.9 and `warp_full` near 60.

## 0.8.0

- **The whole picture adrift**, on the `ScreenFilter`: `adrift` warps all of it, in swells that come and go, with nothing in the scene that does it (a dream, a blow to the head, a world that changes). It uses the push, the streaks and the colours of the style's **Warp** group, and goes over 1. With a style that does not warp it does nothing, and the filter warns.
- **`echoes`**, next to it: the picture is seen again over itself, a little bigger and with its colours apart, in patches, as two photos in one. It takes nothing from the style: it works with any, one that changes nothing too, and its colours show in black and white.
- Both only change a number in the shader, so a tween animates them, and at 0 they cost nothing. In slow motion they go on in real seconds, as what boils around the spot does, and they leave alone the place that spot keeps (`spot_keep_center`).
- `examples/warp/`: 3 is a daze, the whole picture adrift until it calms down by itself.
- **Tests:** 53. `filterkit_lab`: the pixel check and the editor's look at both too.

What to update: nothing. The 22 styles look the same.

## 0.7.0

- **`spot_reach`**, on the `ScreenFilter`: how far out from the spot the air boils, in radii (1; at 0 it does not boil). It used to come from `spot_soft` and `spot_stir`, so a wide rim always boiled far out; now it can start at the rim and grow with a charge.
- **What boils goes in tongues** that move around the spot: some fall short, and some get nearly twice as far as `spot_reach`.
- **While the spot boils, the air goes in real seconds**, as the shutter does: slow motion no longer freezes it. With `spot_stir` over 1 it boils faster too. Both go for all the air of that filter, the `ScreenWarp3D`s' too; with the spot off, theirs still goes with the game's time.
- `examples/spot/`: with Space, the air gets farther too.
- **Tests:** 50. `filterkit_lab`: the pixel check looks at the reach too.

What to update: if you used `spot_warp`, choose `spot_reach`; what it was before is `spot_soft * (0.7 + spot_stir)`. `spot_soft` now only says how wide the rim of the dark and the blur is.

## 0.6.0

- **Looking through a spot**: a scope, a torch, a camera that looks for something. Inside, the picture stays as it is; outside it gets dark, out of focus, and the air boils. Where and how much is the `ScreenFilter`'s: `spot_strength` (0 off), `spot_center`, `spot_radius` and `spot_stir` (how hard it boils, to grow with a charge). All four can move in every frame: they only change numbers in the shader. How it looks is in the **Spot** group of `FilterStyle`, off at 0: `spot_dim`, `spot_blur`, `spot_soft`, `spot_warp` (with the push, the streaks and the colours of the Warp group), and `spot_keep_center` and `spot_keep_radius`, a second place that is spared, for what is held in the hands. `spots()` says whether a style does it. If the style has only that group, the filter costs nothing while the spot is off; the filter warns when it is on and the style changes nothing outside.
- New example: `examples/spot/spot.tscn`.
- **`ScreenWarp3D.strength` goes over 1**: it pushes and smears the picture that many times farther. It used to stop at 1.
- **The warp's colours** (`warp_fringe`) open only along the streak: where the lens blurs more than the warp smears, they no longer tint the blur.
- **Tests:** 49. `filterkit_lab`: the pixel check and the editor check look at the spot too.

What to update: if a tween or a sum gave `strength` more than 1 and counted on the stop, wrap it in `minf(…, 1.0)`.

## 0.5.0

- **The picture that warps around something**: hot air over a fire, a portal, a creature that should not be there. A new node, `ScreenWarp3D` (`radius`, `strength`), in the middle of the thing; the `ScreenFilter` of that viewport draws it on its own. How it looks is in the **Warp** group of `FilterStyle`, off at 0: `warp_bend` (how far it pushes the picture), `warp_smear` (curved streaks), `warp_fringe` (the streaks open into colours, in black and white too), `warp_reach`, `warp_calm` (how much what is inside is spared), `warp_size` and `warp_speed`. Up to 8 at once, among those that reach the screen; together they make one outline.
- **In the editor**: the warp shows, still, in the 3D views; the node's size is three circles with a handle, and the node warns when no filter of the scene warps. `warps()` in `FilterStyle` says whether a style does.
- New example: `examples/warp/warp.tscn`.
- **Tests:** 46. `filterkit_lab`: the pixel check and the editor check look at the warp too.

What to update: nothing. The 22 styles look the same.

## 0.4.0

- **A LUT**, in `FilterStyle`: `lut_picture` (a 1024 × 32 PNG strip, or another size as wide as its height squared) and `lut_strength`. It goes after the grade and before the palette. `luts/neutral.png` is the one that changes nothing, to start from. `lut_size()` says how many steps it has, and the node warns when the picture does not have that shape.
- **`lens_fringe` shows in black and white too.** `mono` took the colour from the fringes along with the picture's; now each colour is graded in its own place. In the soft edges, red and blue are as far apart as where the picture is sharp.
- `lens_fringe` reaches 32 px in the inspector.
- **Tests:** 37. `filterkit_lab`: the pixel check looks at the LUT and at the colour fringes in black and white too.

What to update: a style with `lens_fringe` and `mono` now shows the colour fringes; lower `lens_fringe` if they are too much.

## 0.3.0

- **The edges of a small lens**, in `FilterStyle`, off at 0: `lens_blur` (the picture softens toward the corners, as what a cheap lens cannot bring into focus) and `lens_sharp` (how far it stays sharp); with `lens_fringe`, what is soft takes the colours of the fringes. `lens_barrel`: the round black corners of the lens's barrel.
- The shutter and the soft edges are read in one go: with both on, the reads do not add up.
- **Fix:** a `grain_size` that was not a whole number of screen pixels (1.5 at 1080 lines) drew a grid over the grain. It is rounded now.
- **Fix:** with `pixel_size`, the shutter's smear dirtied the big pixels; each one is a single colour again.
- `filterkit_lab`: the pixel check looks at the soft edges, the barrel and the big pixels under the lens and the shutter too.

What to update: nothing. A `grain_size` with decimals may look a little finer or coarser.

## 0.2.0

- **What a real camera does to a picture**, in `FilterStyle`, each stage off at 0 like the rest: `lens_curve` (a wide lens with no black corners) and `lens_fringe` (fringes that are zero in the middle); `shutter_open` (the picture smears as the camera turns) and `shutter_roll` (the sensor reads from top to bottom: upright things lean), in seconds; `compression_strength` and `compression_size` (blocks and lost detail in the dark).
- `grain_shadows`: the grain strongest in the dark, as a camera's sensor at night. At 0, the same film grain as before.
- `mono_keep`, `mono_keep_color`, `mono_keep_range`: with `mono`, a hue that keeps its colour.
- `FilterStyle.lens_fov(fov, aspect)`: how wide to open the camera to see the same through the lens.
- `ScreenFilter` follows the turn of its viewport's `Camera3D` by itself when the shutter is on (`picture_turn()`, static, is the sum). Still in the editor and while the game is paused.
- The cost measured on a GPU, in the README.
- **Tests:** 36. `filterkit_lab`: the pixel check looks at the lens, the shutter, the compression and the hue that stays too.

What to update: nothing. The 22 styles look the same.

## 0.1.1

- Loading a `.gpl` palette uses `Color.from_rgba8` in place of `Color8`, which Godot deprecates. Same colours.

What to update: nothing.

## 0.1.0

- **`ScreenFilter`** (Node): draws the finished picture again in a style, in one full-screen pass on a canvas layer of its own (`layer`, −1: over the 3D picture and the layers under it, under the HUD), in Compatibility (WebGL 2), Forward+ and Mobile. `amount` mixes it with the picture on the screen's values (a tween changes only that number), `enabled` hides it; `overrides` (and `set_override()`, `clear_override()`) set values over every style without changing its file, from typed or untyped code. It shows in the editor's 2D view and in the four 3D views (`preview_in_editor`), hides and does no work each frame when there is nothing to draw, reads and writes a linear screen (HDR 2D in Forward+ and Mobile) as the screen shows it, keeps the screen's alpha (Compatibility), and chains with a second filter. Warnings: no style, an override that is not a style value or has the wrong type, a ZONES palette shorter than one row, 2D nodes on layer 0 with `layer` 0 or less.
- **`FilterStyle`** (Resource): every stage off at 0, sizes in pixels at 1080 lines. Big pixels of whole screen pixels, a blur band, bloom, an outline, a grade (exposure, contrast, saturation, gamma, temperature, tint, split toning, one colour, faded blacks), a palette of up to 64 colours (NEAREST in OKLab, BRIGHTNESS as a dithered ramp, ZONES in rows chosen per zone) or levels, ordered dithering (Bayer 4, Bayer 8, noise), `palette_keep_light`, tube-TV lines of whole screen pixels (curve, scanlines, the tube's columns, fringes), film grain and a vignette. The outline compares the picture, not the blur or the glow. The shader reads no `TIME`. Palettes read from an image, a `.hex`, a paint.net `.txt` or a `.gpl` file.
- 22 styles in `styles/`: fine and chunky pixels, 8-bit (NES), Game Boy, Game Boy Pocket, Game Boy Color, PICO-8, Sweetie 16, Endesga 32, 1 bit classic and ink, warm, cold, teal and orange, sepia, noir, film, tube TV, diorama, polished diorama, soft bloom, inked.
- The plugin adds **Load palette** to a style's colours (undone with Ctrl+Z).
- `examples/minimal/`: a small lit scene under every style, the help over it unfiltered.
- `filterkit_lab`: 30 tests; a pixel check in each renderer (no style and a style that changes nothing give the picture back, also with HDR 2D; palette styles draw only palette colours; big pixels are one colour; half the amount is halfway, also with HDR 2D; levels; tube lines of 2 pixels on a small screen; the outline the same under bloom; a transparent SubViewport; two filters chained; the HUD over it and the 2D layer under −1 are untouched); an editor check (37); a sheet of every style.

Asked for by a game that had these looks of its own and found most of them hid the picture: the palette styles keep some of its lightness, and a pixel-art game keeps its own pixels with `pixel_size` 0.
