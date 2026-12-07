# meadow_lab

- **What it is:** a photoreal scene with no game. A grandfather clock stands in a meadow ringed by a fir wood, with candles lit round it and rain falling. The day runs from late afternoon, an hour every 10 seconds, so the sun sets behind the trees and the candles take over. It puts the kits together, plus what Godot brings:
  - **GrassKit:** the grass, with photo blades and scanned tufts, painted maps for density, height, dry and tall patches, and a wind marked in waves. Each blade rises out of the ground: its root wears the ground's baked colour and fades into its own going up, and the ground between the blades lies in their shade. The same wind moves the firs, the pollen, the leaves and blades blown past the lens, and the candles' flames and sparks. **Fit crown** lights each fir's crown as one volume.
  - **SkyKit:** volumetric clouds, the day, rain and lightning, and the clouds' shadows on the ground.
  - **PostKit:** god rays, glare, a strong vignette and a slight colour fringe at the edges.
  - **Godot:** FSR 2, volumetric fog and the camera's depth of field, which starts a few metres past the clock and grows slowly. The fog near the camera is volumetric and lit by the sun, so the trees' shadows show in it as shafts.
  - **The candles** (`candles/`, the lab's own): brass candleholders with flames, sparks and light drawn by `CandleHolder`. Each holder has one warm light that fades with the square of the distance and trembles with its flames, so its shadows tremble too. A slow breath, a quicker stir and now and then a dip beat in the light and the flames together, and a draught through the clearing dips every holder at once; all of it more in the wind. The five candelabra cast shadows of the clock and the candleholders, as soft as their flames are spread, and crisp ones of each model on itself (the arms on the stem, a candle on the next). The wax glows a little in the dark.

  The models and textures are scans from Poly Haven.
- **What it is not:** a kit, a test or an example to copy whole. It asked GrassKit 0.5.0 for one thing: blades that rise out of the ground (`ground_reach`, `under_shade`, `grasskit_under_cover`). The kits never name each other: the lab joins them.
  - It needs SkyKit (v0.62.0).
  - Forward+ only, on a desktop. It is not checked on the web or on a phone.
- **Who talks to whom:** only `meadow.gd`.
  - The clock's hands follow `SkyDayCycle.hour`.
  - The candles light the ground as the sun goes down: not at all with the sun 10° up, fully once it is below the horizon. Their flames lean with GrassKit's wind.
  - The rain key moves the weather (`SkyWeather.change_to`), the wind step and the rain together.
  - The firs read GrassKit's wind through their materials (`GrassSway`), and the `SkyComposer` gets the same direction for its clouds.
  - The rain, the wind particles and the blown blades ride the camera; the wind key also sets how many blades blow.
  - The `PostStack` reads the sun that `SkyDayCycle` turns.
- **Play:** open the project and press F5. The camera looks at the clock from the front, ten metres away.
  - Drag with either mouse button to turn; the wheel brings it closer.
  - 1 to 4: views (front, close, from the side, from above and farther back).
  - Space: calm, breeze, gale. R: rain on and off. F: a lightning strike.
  - T: the next hour. Y: the day stops or runs again.
  - C: the firs' crowns on and off (with them off, each card is lit on its own). H: hides the help.
  - The help shows the frames per second.
- **Try settings:** open `tuning/tuning.tscn` and press F6. A panel over the meadow turns its parts on and off while it runs, with the frame time beside them:
  - V-Sync and FSR 2's resolution.
  - Godot's SSAO and SSIL, and PostKit's AO, each with its quality and strength.
  - The volumetric haze against the plain fog it replaced, the god rays, the vignette, the colour fringe and the clouds' shadows.
  - Ways to give the clock more weight: a closer view with a longer lens, a wider clearing, a patch of sun through a gap in the clouds, the wood's roughness.
  - What costs the most: the grass, its segments and reach, the woods, the sun's shadow and the candles' shadows.

  Nothing it changes is saved. Tab hides it.
- **Look at it:** `godot --always-on-top --path meadow_lab --script res://probe/shot.gd -- <out_dir>`. It plays the scene with the camera and the day stopped and saves one frame per view (`meadow_<hour>_<view>.png`). It prints `MEADOW SHOT <file>` with the frames per second (V-Sync off) and the triangles drawn, then `MEADOW SHOTS DONE`.
  - Options after `<out_dir>`: `--views=13` picks views, `--hour=<h>` sets the hour, `--dry` stops the rain, `--freeze` holds the wind at one moment.
  - Keep the window on top: on a Mac, a window that others cover is not drawn, and the numbers and the pictures come out wrong.
- **What it costs:** an Apple M4 with a 1600 × 900 window, FSR 2 at 1.0 (the window's own resolution, FSR 2 only as anti-aliasing: no TAA, no MSAA), raining, V-Sync off. At 17:06, view 1: 32 fps, view 2: 33, view 3: 27, view 4: 24. View 1 at night: 30. Two and a half to four million triangles.
  - **Where it goes,** turning one part off at a time: the grass 7 ms (view 1, at night) to 13 ms (view 4, by day); the sun's shadow about 7 ms in view 4, most of it the grass reading the shadow; the woods 2 to 5 ms; the candles' shadows about 4 ms at night; PostKit about 1 ms; the volumetric fog hardly anything.
  - **FSR 2 on a Mac:** Godot 4.7 brings `rendering/scaling_3d/mode.macos = 0` (bilinear), which wins over `mode`, so `project.godot` sets `mode.macos=2` too. Without it the lab has no anti-aliasing. The probe prints the upscaler it ran with.
  - **The woods:** 558 firs, 200 of them on the slopes round the valley, so the horizon is a treeline in the haze. `MeadowTrees` draws each model with MultiMeshes, one per 16 m square, so each square culls on its own. Godot makes the levels of detail when it imports a model (`generate_lods`) and picks one for a whole square from its nearest point, so a small square fits each tree's distance. Beyond 60 m from the camera a square draws the model's `_far.glb`, with a trunk of a few hundred triangles and half the cards. Nearer, the tree you see is the full model and its shadow is the `_far.glb`'s, drawn for the shadow only. Squares past 88 m from the clock cast no shadow.
  - **The sun:** two shadow splits in a 2048 atlas (4096 cost about 5 ms more), soft shadows from the sun's size (`light_angular_distance`, about 2 ms).
  - **The grass:** 40 blades a square metre to 11 m, thinning to a fifth by 40 m. The kit's own blade wearing a photo is cheap, and the bulk of the meadow is made of it. Scanned tufts are a mesh per blade at every distance (about 2 ms here), so they are kept to low weights. The grass casts no shadow, from the sun or from the candles.
  - **The candles:** only the five candelabra cast shadows, and only of the clock and the candleholders (render layer 3): the ground would cost 12 to 15 ms more, and a candle's shadow on it hardly shows. The single candles cast none.
  - **The ground:** each of its two texture sets is read only where it shows.
  - **No trunk clearings:** grass is thinned at the foot of each fir in the painted density map instead. Forty-eight clearings cost about 12 ms here.
  - **No SSAO:** Godot's costs about 6 ms here even at its lowest, because it draws the grass once more for its normals. The grass shades its own roots. The tuning scene has it, and SSIL, to compare.
- **Build it again:**
  - **Scene:** `godot --headless --path meadow_lab -s res://tools/build_meadow.gd` writes `meadow.tscn` from code: the light and the sky, the camera, the ground, the grass and its painted maps, the clock, the candles, the woods from a seed, and the forest floor's mask. It also fits the firs' crowns. The editor's changes to the scene are lost when you run it. When the woods change, import and run it again, because the ground reads the new mask after an import.
  - **The roots' colour:** `godot --always-on-top --path meadow_lab -s res://tools/bake_ground_color.gd` bakes it from the ground (GrassKit's **Bake ground colour**, which the editor's GrassKit menu also has). Run it after the scene, and after changing the ground, the woods or the look's `under_grass` or `under_shade`. The scene's builder keeps the last bake. The ground is on render layer 2 (`ground`), the only one the bake sees.
  - **Models and textures:** `tools/export_assets.py` (Blender 5.2, headless) turns the sources into `.glb`, `.obj` and WebP files. Its header has a table of jobs. It also makes the lighter near and far firs, takes the candleholders' painted flames off and marks where each flame stands, and cuts the wax out of the brass for its glow.
  - **Photo blades:** `tools/cut_blades.py` cuts them out of `Blades of Grass.png`.
- **Assets:**
  - From [Poly Haven](https://polyhaven.com) (CC0): `vintage_grandfather_clock_01`, `fir_tree_01`, `fir_sapling_medium`, `grass_bermuda_01`, `grass_medium_01`, `brass_candleholders`. The ground's textures are `leafy_grass` (the meadow's soil) and `forrest_ground_03` (the forest floor).
  - A grass pack given for the lab: `grass variations.fbx` with `Blades of Grass.png`.
