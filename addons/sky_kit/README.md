# <img src="icons/sky_kit.svg" width="32" height="32" alt=""> SkyKit

Skies for a 3D game, of any kind: a realistic day with an atmosphere and volumetric clouds, a toon sky with flat bands, a painted dusk, pixel art, deep space, a storm with lightning. SkyKit is a box of interchangeable pieces. The sky is a stack of **layers** (a background, bodies like the sun, the moon and stars, clouds, the horizon, effects), written into **one** sky shader that compiles only what the stack uses. Around the sky there are nodes for what a sky shader cannot do alone: the day's cycle, the weather, the clouds' shadows on the ground, mesh clouds and volumetric clouds in front of the world. Each piece says which renderers it runs on; every look ships as a recipe.

- **`SkyComposer`** (Node): draws the `WorldEnvironment`'s sky from a `SkyRecipe` and follows the sun, the moon, the camera and the wind. Shown in the editor; **Bake to files** keeps the shader to edit by hand.
- **`SkyRecipe`** (Resource): the layers, back to front. `recipes/` has 14 looks.
- **Layers** (`SkyLayer` resources): `SkyGradient`, `SkyAtmosphere`, `SkyPanorama`, `SkySpace`, `SkySun`, `SkyMoon`, `SkyStars`, `SkyAurora`, `SkyPlanet`, `SkyClouds`, `SkyVolumetric`, `SkyHills`, `SkyHaze`, `SkyRays`, `SkyLightning`. A game adds its own by extending `SkyLayer`.
- **`SkyDayCycle`** (Node): the day. It turns the sun and the moon (latitude, season, moon phases, stars around the pole), colours them, and sets the Environment's light, fog and exposure from a `SkyPalette` (`palettes/` has earth and toon). The same seconds give the same sky on every machine.
- **`SkyWeather`** (Node): cloud cover, storm and lightning, the same on every machine from a seed, with a signal for the thunder. Its cover moves every cloud deck: 0.5 leaves each as it is set, 0 clears the sky, 1 covers it.
- **`SkyCloudShadows`** (Node): the clouds' shadows on the ground, drifting with them, on every material with no change (one pass over the screen), or exact in a game's own shaders.
- **`SkyCloudPuffs3D`** (Node3D): stylised 3D clouds made of puffs, carried by the wind, growing where the sky has cloud (`puffs/` has cumulus, toon, pixel and storm).
- **`SkyCloudPass`** (Node): volumetric clouds in front of the world, to fly through them or see mountain tops go into them.
- **`SkyCloudBuffer`** (Node): the volumetric clouds of the whole view marched a little each frame and kept, for the sky and the pass to read: no grain, and far fewer rays.

Everything runs in Compatibility (WebGL 2), Forward+ and Mobile, the volumetric clouds included; `on_compatibility = FALLBACK` turns them into 2D clouds of the same shape there, for a weak phone. No autoload, no network.

## What Godot does and what the kit adds

| | Godot 4.7 | SkyKit |
|---|---|---|
| A day | A `DirectionalLight3D` you rotate yourself | `SkyDayCycle`: the sun's real path for a latitude and a season, sunrise and sunset hours, the moon by its phase, the stars turning around the pole, the light's colour from the air, the Environment's ambient light, fog and exposure by the hour, `sunrise`, `sunset` and `new_day` signals, `sync(seconds)` for multiplayer |
| Clouds | None (a panorama texture that does not move) | 2D cloud decks in four styles (realistic, toon, painted, pixel), volumetric clouds (cumulus to cumulonimbus with an anvil), mesh clouds, all from one cloud shape, carried by one wind, forming and melting as they go |
| Cloud shadows | None | Shadows that fall under their clouds and drift with them, on every material, in every renderer |
| Flying through clouds | Volumetric fog (Forward+ only, not clouds) | `SkyCloudPass`: the sky's volumetric clouds drawn in front of the world |
| Weather | None | Cover and storm that change over time, an overcast sky that dims and greys the sun, a storm that thickens the fog, lightning bolts in the sky with a flash light and the thunder's delay, the same on every machine |
| Rays in the sky | Volumetric fog (Forward+ only) | `SkyRays`: shafts of sunlight through the gaps of the clouds, in the sky, in every renderer |
| `ProceduralSkyMaterial`, `PhysicalSkyMaterial` | One gradient, or one physical sky, with a sun disc | The same, plus the moon with phases, stars, aurora, planets, nebulae, horizon hills and haze, in one shader you can stack and bake |
| A sky shader of your own | One shader per Environment, written by hand; any `TIME` or uniform change re-renders the reflections | A stack of layers in the inspector, each a `.gdshaderinc` you can read; time, sun and wind reach it as global uniforms, so the sky moves every frame and the reflections follow at a pace you set |
| Compatibility's sky colour | The sky shader's colour goes through an sRGB round trip, so the same shader looks different on the web | Every layer writes the same light in every renderer (`skykit_rgb`, `skykit_out`) |

## Install

```bash
./install.sh --addon /path/to/godot-project sky_kit
```

Enable the **SkyKit** plugin. It adds the kit's global shader uniforms to Project Settings > Shader Globals (each time the editor starts, only the missing ones), gives a new composer or day cycle its own copy of the default recipe or palette and a new mesh clouds node a cumulus profile, and refreshes their warnings when you select them, save the scene or open another. The classes work without it.

## In 3 steps

1. Add a `WorldEnvironment` (its Environment needs no sky: the composer sets it), a `DirectionalLight3D` for the sun and a `SkyComposer`. Drag a recipe from `addons/sky_kit/recipes/` to its `recipe` and, in its menu, **Make Unique (Recursive)**: the scene's own copy, to change (the kit's file is shared by every game). Or build one: in the recipe, add layers to `layers` (background first). The 3D view shows the sky as you change it.
2. Add a `SkyDayCycle`: it gets its own copy of `palettes/earth.tres` (for another palette, drag one from `palettes/` and make it unique the same way). Scrub its `hour` in the inspector to see the day; `running` makes it go by itself in the game, a whole day in `day_length` seconds. Give it a second `DirectionalLight3D` as `moon` for moonlight.
3. For clouds' shadows add a `SkyCloudShadows`; for weather a `SkyWeather` (`change_to()` brings a storm in); for mesh clouds a `SkyCloudPuffs3D`; to fly through volumetric clouds a `SkyCloudPass`; to make volumetric clouds smooth and cheaper a `SkyCloudBuffer`.

```
Level (Node3D)
├── WorldEnvironment
├── Sun (DirectionalLight3D)
├── Moon (DirectionalLight3D)       # hidden by day, the day cycle owns it
├── SkyComposer                     # recipe = a copy of recipes/cumulus.tres (Make Unique (Recursive))
├── SkyDayCycle                     # palette = its own copy of earth; moon = Moon; hour = 9
├── SkyWeather                      # rng_seed = 7 (the same on every machine)
└── SkyCloudShadows
```

```gdscript
func _on_storm_warning() -> void:
	%SkyWeather.change_to(0.95, 1.0, 20.0)   # cover, storm, over 20 s


func _on_level_loaded(seconds_since_match_start: float) -> void:
	%SkyDayCycle.sync(seconds_since_match_start)   # every player sees the same hour
	%SkyComposer.sync(seconds_since_match_start)   # the same clouds
	%SkyWeather.sync(seconds_since_match_start)     # and the same lightning (the same rng_seed)


func _on_struck(toward: Vector3, distance: float, thunder_in: float) -> void:
	get_tree().create_timer(thunder_in).timeout.connect(%Thunder.play)
```

## Examples

- **`examples/minimal/minimal.tscn`** (the lab's main scene, F5): a field with pillars under `clear_day`, the day running in two minutes. It has only the nodes of steps 1 and 2. A scene started from it and saved into the game still uses the kit's recipe and palette: make both unique, as the warnings say.
- **`examples/showcase/showcase.tscn`** (F6): every recipe and every piece on one scene, each turned on and off from a panel (F1 hides it). Pick the recipe; turn each of its layers on and off and set each volumetric deck's quality (in Compatibility, "march them here" off draws 2D clouds instead); run the day or drag its hour; set the wind (speed and heading), how fast the clouds change shape and the sky's pace (to watch them change); drag the weather's cover (0.5: the recipe as it is) and storm and throw a strike; turn on and off the clouds' shadows, the `SkyCloudPass`, the `SkyCloudBuffer` and the mesh clouds. Fly with the right mouse button and WASD (E and Q up and down, Shift faster, the wheel changes the speed); Ground, In the clouds and Over them take the camera there. `showcase.gd` only builds the panel and writes what it changes: every node is set up in the inspector. The lab runs Compatibility; to see it in Forward+: `godot --path skykit_lab --rendering-method forward_plus res://addons/sky_kit/examples/showcase/showcase.tscn`.

## The recipes

| Recipe | What it is | Layers |
|---|---|---|
| `clear_day` (the default) | The air's sky following the sun, the moon with its phase, stars | Atmosphere, stars, moon, sun |
| `cumulus` | Fair-weather cumulus, casting shadows | + realistic clouds |
| `cirrus_and_cumulus` | High streaky cirrus over low cumulus | + two cloud decks |
| `overcast` | A grey, nearly closed sky | + a thick low deck |
| `sunbeams` | Broken clouds and rays of sunlight through them | + clouds, rays |
| `storm` | A dark sky, a low, thick deck, lightning under it (add a `SkyWeather`) | Gradient, lightning, clouds |
| `volumetric_day` | Volumetric cumulus: dark bases, silver edges, haze far away | Atmosphere, stars, moon, sun, volumetric, haze |
| `volumetric_sunset` | A higher field of small clouds lit from under at dusk | + volumetric (altocumulus) |
| `cumulonimbus` | Towering storm clouds with anvils, lit from inside by lightning | Atmosphere, moon, sun, lightning, volumetric |
| `toon` | The day palette's flat colours, a hard sun, sparkling stars, toon clouds with an outline, round hills | Gradient (day), stars, moon, sun, toon clouds, hills |
| `painted` | The day palette's colours with a rose band, brushy clouds, mesas in haze | Gradient (day), stars, moon, sun, painted clouds, hills, haze |
| `pixel` | Few colours, square stars, dithered clouds, a treeline | Gradient (day), stars, moon, sun, pixel clouds, hills |
| `space` | Always night: a galaxy band, nebulae, a ringed planet | Gradient (black), space, stars, planet, sun |
| `aurora_night` | A clear night with an aurora over dark peaks | Atmosphere, stars, aurora, moon, sun, hills |

The skies that take the day palette's colours (`toon`, `painted`, `pixel`) need a `SkyDayCycle`; the others follow the sun light alone. To change a recipe for one level, duplicate it and change the copy: in the inspector, the recipe's menu, **Make Unique (Recursive)** (its layers too), or a file of the game's to share between scenes: in the FileSystem dock, the recipe's **Duplicate...** (a new file, with a uid of its own). From a script: `ResourceSaver.save(load(kit_recipe).duplicate(true), game_path)`; a copy of the file's text keeps the kit's `uid="…"` in its first line: take it out. The kit's recipe itself is shared by every game, and a game's scene that uses it as it is shows a warning; so does a kit palette on a `SkyDayCycle`.

## How it works

- **One shader from layers.** A `SkyRecipe` writes one sky shader: each layer brings its include (its functions, in `shaders/layers/`), its uniforms (its properties, prefixed by its name: `clouds_cover`, and `clouds_2_cover` for a second deck) and a few lines of `sky()`. Only the layers in the recipe compile, and only their switches' lines (a cloud style that is not chosen is not in the shader). A value change only sets a uniform; a change that alters the code writes a new shader. **Bake to files** saves that shader and its material (`.gdshader` and `.tres`): use them without the composer, or edit them by hand.
- **The sky is set, not saved.** The composer sets its sky on the Environment's RenderingServer side while it is in the tree and gives it back when it leaves: the Environment resource never changes, and a scene saved in the editor carries none of it.
- **What moves goes through global uniforms.** The time, the sun, the moon, the wind, the clouds' evolution, the camera, the day's colours, the weather and the cloud deck reach the shader as global shader uniforms (`SkyGlobals`), each written by one node. The sky moves every frame without touching its material; its reflections (the ambient and reflected light the world gets from the sky) follow every `reflections_every` seconds, at once when the look changes or the sun jumps (a new hour, a loaded game). A sky that used `TIME` or changed a uniform every frame would re-render them every frame.
- **One cloud shape.** Where the clouds are is one function of the world (`sky_deck.gdshaderinc`): the 2D clouds, the volumetric clouds, the mesh clouds, the shadows and the rays all ask it, so a shadow falls under its cloud and a mesh cloud grows where the sky has cloud. The first cloud layer that casts shadows writes its deck (height, size, cover, softness, drift, pattern, stretch) to the globals; the wind (the composer's `wind`) carries it.
- **Clouds that change.** The clouds form, grow and melt away as they go, at the composer's `cloud_evolution` (1: a cloud becomes another in about two minutes; `skykit_evolution`). The deck reads its cover map twice, the two reads sliding apart along a diagonal, and blends them back into values spread as evenly as one read: a cloud grows where the two meet high and melts where they part, while the share of the sky the deck covers stays its cover. The banks of clouds and clear spells pass slowly over it; the volumetric clouds' billows rise through them and their detail faster (they boil); the 2D clouds' detail churns; the mesh clouds grow and shrink with the deck and their lumps roll. Everything that asks the deck, shadows included, changes with it.
- **The weather moves the cover.** A deck's cover is what it shows with no weather. A `SkyWeather`'s cover moves every deck that follows the weather (`cover_from` `WEATHER`, the default; `OWN` keeps its own): 0.5 leaves each as it is set, below it thins them toward clear, above it fills them toward overcast, so a recipe with a high thin deck and a low thick one keeps them apart. The banks and clear spells are moved too: at 0 the sky is clear and at 1 overcast. Out of the tree a `SkyWeather` leaves the cover at 0.5.
- **The camera.** The composer writes where its camera is (`camera`, else the viewport's, in the editor the 3D view's): clouds near the camera pass faster than far ones, the camera can fly under, into and over a deck, and moving the camera does not re-render the reflections (a sky shader's `POSITION` would).
- **The day.** `SkyDayCycle` keeps a `SkyClock` (its core): from the hour, the latitude, the season and north it gives the sun's direction, the moon's (it trails the sun by its phase), the sky's pole and how far the stars turned. It owns its lights: it turns them, colours them (from the palette, or from the air: `SkyAir`, white high, orange low), sets their energy, and hides each one when it is down. It writes the Environment's ambient light, fog and exposure every frame through the RenderingServer, from the palette's curves times the Environment's own values, and gives them back when it leaves the tree. A palette's hours are stretched so sunrise is always 6:00 and sunset 18:00, so one palette fits a long summer day and a short winter one.
- **The weather.** `SkyWeather` keeps a `SkyForecast` (its core): the cover and the storm over time, and lightning from hashes of a seed and the time (no random number generator), so the strikes of any moment are known without playing the ones before: two machines with the same seed and seconds see the same bolts. A strike's direction and brightness go to `skykit_flash`: `SkyLightning` draws the bolt, the clouds light up, `flash_light` lights the world.
- **Shadows.** `SkyCloudShadows` draws one quad over the screen that reads the depth, rebuilds each pixel's place in the world and darkens it where the deck hides the sun (only by the sun's share: faces turned away lose less). It writes black with an alpha, so it needs no copy of the screen and runs on the web. A game's own shader can instead call `skykit_cloud_light_at()` in its `light()` (`sky_shadows.gdshaderinc`): exact, on the sun only. With the pass on, those calls give 1, so nothing is darkened twice.
- **Volumetric clouds.** `SkyVolumetric` marches the deck's thickness (curved with the earth) with a height profile per cloud type (a towering cloud narrows as it rises, a cumulonimbus spreads into an anvil), eroded by a 3D noise (billows, then wisps or cauliflower), lit by the sun and the moon through themselves (Beer, a powder term, two Henyey-Greenstein lobes for the silver lining, octaves of multiple scattering that keep a cloud's base grey and not black), darkened by the storm, lit by lightning, with rain under its thick parts (`rain`). Past `far` it turns into a flat layer that becomes the share of the sky the deck covers, so the clouds reach the horizon without shimmering. Several decks in one recipe (cumulus under a storm, a high deck over a low one) are drawn in the order each ray meets them. The reflections get a cheap march of every deck, so an overcast darkens the light the sky gives the world. In Forward+ it draws in the sky's half- or quarter-resolution pass, or in the sky itself at `FULL`; in Mobile at full resolution; in Compatibility at full resolution with `compatibility_steps` (a `SkyCloudBuffer` marches a sixteenth of them each frame), or, with `on_compatibility` `FALLBACK`, a `SkyClouds` of the same shape (height, thickness, size, cover, softness, drift, pattern; the light is the 2D clouds' own): the cheapest, for a weak phone. `SkyCloudPass` marches the same clouds from the camera to what each pixel shows, over the world.
- **The cloud buffer.** Marching every pixel every frame leaves grain (each pixel starts its steps elsewhere) and costs the most of any piece. `SkyCloudBuffer` keeps the clouds of the whole view in a buffer half the screen's size each way, in three 2D viewports of its own: each frame one marches one pixel of each 2 × 2 block (a block in 4 frames, each frame's steps starting elsewhere), one lays them over what the buffer held, moved to where the camera looks now and kept within the spread of the new pixels around it, their mean give or take their deviation (so a turn leaves no trail, and clouds that change fast leave no steps), one keeps a copy for the next frame. The sky lays the buffer instead of marching its decks; `SkyCloudPass` reads it where the world is past every deck and marches the rest (a peak inside a deck, a plane in the clouds). A sixteenth of the rays each frame, averaged over frames: smooth clouds for less. A cut (the camera jumps over 200 m), a new size or field of view starts it again; a lightning flash goes in at once. It follows one camera: another one marches as without it.
- **Mesh clouds.** `SkyCloudPuffs3D` keeps a `SkyPuffField` (its core): clouds on a jittered grid over a square that tiles the world, each a heap of puffs. Its shader carries them with the wind, wraps them around the square (which follows the camera) and grows each one as much as the deck has cloud over it. One MultiMesh drawn through the RenderingServer; lit by hand (sun, moon, lightning, a silver rim), faded with a dither near the camera and at the square's edge, so they stay opaque and need no sorting.
- **Compatibility's colour.** Compatibility puts the sky shader's colour through an sRGB round trip (and the world reads the reflections the same way). Every layer reads its colours with `skykit_rgb()` and the shader writes through `skykit_out()`, so the same layer gives the same light in every renderer. Compatibility's materials take `ALBEDO` as sRGB too: the cloud pass and the mesh clouds encode their light there.

## Which renderer runs what

| | Compatibility (WebGL 2) | Forward+ | Mobile |
|---|---|---|---|
| Every layer but `SkyVolumetric` | Yes | Yes | Yes |
| `SkyVolumetric` | Marched at full resolution (`DRAW`, the default; with a `SkyCloudBuffer` a sixteenth each frame), or 2D clouds of the same shape (`FALLBACK`) | Full, half or quarter resolution (`resolution`) | Full resolution |
| `SkyCloudPass` | Yes (not with `FALLBACK`) | Yes | Yes |
| `SkyCloudBuffer` | Yes, not with `FALLBACK` (kept in a way an 8-bit target holds: the web without float targets) | Yes | Yes |
| `SkyDayCycle`, `SkyWeather`, `SkyCloudShadows`, `SkyCloudPuffs3D` | Yes | Yes | Yes |

With no display (a dedicated server) the shadows' pass, the cloud pass, the cloud buffer and the mesh clouds draw nothing; the day cycle and the weather keep their clocks.

## What it costs

Rough work per sky pixel (noise lookups unless said otherwise). Where there is a time, it was measured on a Mac (M4) at 1280 × 720 with `volumetric_day`: the lowest of several runs, over the same frame without clouds.

| Piece | Cost |
|---|---|
| `SkyGradient`, `SkySun`, `SkyMoon`, `SkyHills`, `SkyHaze`, `SkyPanorama` | A few math lines each |
| `SkyStars` | One cell per pixel (a star costs nothing where there is none) |
| `SkyAtmosphere` | `steps` (12) along the view, 4 toward the sun at each; the reflections use half |
| `SkyAurora`, `SkySpace`, `SkyPlanet` | `steps` (24) planes; a few octaves; a disc and a ring |
| `SkyClouds` | Realistic with 4 light steps: about 75; toon, painted and pixel: about 30. In the reflections, the shape only |
| `SkyRays` | About 12 deck reads, only within `reach` degrees of the sun |
| `SkyLightning` | Almost nothing without a flash |
| `SkyVolumetric` (Forward+) | LOW almost nothing, MEDIUM (the default) about +1 ms, HIGH about +2 ms, ULTRA (every pixel) about +17 ms |
| `SkyVolumetric` (Mobile, full resolution) | About +1 ms over a 7 ms frame |
| `SkyVolumetric` (Compatibility) | `DRAW` (the default) about +3 ms (`light_steps` 2: about +2 ms); `FALLBACK` about +0.3 ms |
| `SkyCloudBuffer` | Its march is a sixteenth of the view a frame, then one resolve: about +0.3 ms in Compatibility and Forward+, and in Mobile no more than a frame without clouds |
| `SkyCloudPass` | `steps` (64) × `light_steps` (3) per pixel that shows the world through the deck: about 12.6 ms looking down through it, 6.4 ms at 32 / 2; almost nothing where a ray never meets the deck |
| `SkyCloudShadows` | One deck read (about 11 noise lookups) per pixel; hidden with no deck, no sun or the sun down |
| `SkyCloudPuffs3D` | 100 clouds (1,400 puffs at detail 2): +0.1 to 0.3 ms in Compatibility, +0.2 to 2.8 ms in Forward+; 400 clouds about +1 ms and +3 ms; shadows add a cascade's draw |

The reflections are drawn at `reflections_size` (64) and, by default, spread over a few frames (`reflections_mode`): what a refresh costs is spread too. On the web, give volumetric clouds a `SkyCloudBuffer` (without one, `light_steps` 2 saves about a third of what they cost there). On a weak phone, prefer the 2D clouds (`on_compatibility` `FALLBACK` for a volumetric deck), a profile with `detail` 1 for mesh clouds, and a lower `SkyAtmosphere.steps`.

## API

### `SkyComposer` (Node)

| | |
|---|---|
| `recipe: SkyRecipe` | The layers (empty: a copy of `recipes/clear_day.tres` of its own, `drawn_recipe()`). A change reaches the sky at once |
| `sun`, `moon: DirectionalLight3D` | The lights the sky follows. Empty: the scene's `SkyDayCycle`'s, else the first directional light whose Sky Mode is not Light Only (the sun); no moon: opposite the sun, no light |
| `camera: Camera3D` | Where the sky is seen from (empty: the viewport's; in the editor, the 3D view's) |
| `world_environment` | Whose sky it draws (empty: the world's Environment) |
| `preview_in_editor` | Shows the sky in the editor (true) |
| Time: `time_scale` (1), `animate_in_editor` (false), `wind: Vector2` (m/s on x and z: 12, 4), `cloud_evolution` (1: a cloud becomes another in about two minutes; 0: they keep their shapes) | `time` is the sky's own seconds (`skykit_time`); `sync(seconds)` sets it from the seconds since a shared start (every machine the same clouds). Changing the wind or `cloud_evolution` goes on from where the clouds are |
| Reflections: `reflections_every` (1 s; 0: only when the look changes), `reflections_size` (64), `reflections_mode` (incremental) | |
| `bake(path) -> Error`, `bake_path`, button **Bake to files** | Saves the shader and its material |
| `material() -> ShaderMaterial`, `drawn_recipe()`, `layer(type) -> SkyLayer`, `environment()` | Read them, do not keep them |
| `refresh_reflections()` | Re-renders the reflections on the next frame (after a change the composer does not see) |
| `sun_light()`, `moon_light()`, `static find_sun(root, skip)` | The lights it follows |
| `static decks_in(root) -> Array` | The `SkyVolumetric` decks of the first composer under `root` (what `SkyCloudPass` and `SkyCloudBuffer` draw when their `clouds` is empty) |
| Editor | Warnings: no WorldEnvironment, a recipe that draws nothing, a background over other layers, a layer this renderer cannot draw and that has no fallback, no sun, another composer, one of the kit's recipes (or its layers) in a game's scene |

### `SkyDayCycle` (Node)

| | |
|---|---|
| `palette: SkyPalette` | The colours by the hour (empty: a copy of `palettes/earth.tres` of its own, `drawn_palette()`) |
| `hour` (0 to 24), `running` (true), `day_length` (600 s) | The time of day; in the editor it stands still, scrub it |
| `sun`, `moon: DirectionalLight3D`, `world_environment` | What it owns (empty sun: the scene's first directional light that is not Light Only and not its moon; no moon: no moonlight) |
| Light: `sun_energy` (1), `moon_energy` (0.15), `light_step` (0°: the lights move by steps of this many degrees, for shadows that do not crawl) | |
| Place: `latitude` (35°), `season` (0: an equinox, ±23.44 the solstices), `north` | |
| Moon: `moon_start` (0.5: full on day 0), `month_days` (29.53) | |
| Weather: `weather: SkyWeather` (empty: the weather changes nothing here), `overcast_light` (0.15), `overcast_color`, `storm_fog` (1) | The weather's cover past 0.5 dims the lights down to `overcast_light` at 1 and turns them toward `overcast_color` (the moon only with the palette's `moon_color`); a storm thickens the fog (density and height density; depth fog stops at 1, volumetric fog is left alone) up to `storm_fog` times. The sky keeps the clear sun (the clouds over the cover are in full sun). A light the cycle no longer turns, or the cycle out of the tree: the light gets its clear colour and energy back |
| `clock: SkyClock`, `day: int` | The core, and the whole days since the start |
| `sync(seconds, start_hour = 12)` | Sets the clock from the seconds since a shared start |
| `is_day()`, `drawn_palette()`, `sun_light()`, `environment()` | |
| `overcast()`, `fog_density()` | How far the weather shuts the light out (0 to 1, `SkyForecast.overcast()` of the weather's cover), and the fog's density the Environment gets now |
| `turns(light)`, `clear_color(light)`, `clear_energy(light)` | Whether a light is its sun or moon, and that light before the weather (what a `SkyComposer` lights the sky with while the weather dims it) |
| Signals | `sunrise`, `sunset`, `new_day(day)` (not in the editor) |
| Editor | Warnings: no sun, the moon is the sun, a palette that sets the Environment with none, another day cycle, one of the kit's palettes (or its curves) in a game's scene |

### `SkyWeather` (Node)

| | |
|---|---|
| `cover` (0.5: every deck as it is set; 0 clear, 1 overcast), `storm` (0), `running` (true) | Now; setting one changes it at once |
| Lightning: `strikes_per_minute` (6 at a full storm), `lightning_from` (0.35 storm), `near` (800 m), `far` (12 km), `flash_light` (a `DirectionalLight3D` with Sky Mode Light Only), `flash_energy` (2), `flash_color` | |
| Seed: `rng_seed` (0: one of its own), `rng: RandomNumberGenerator` (the match's: one number taken when assigned) | |
| `forecast: SkyForecast`, `time` | The core, and its seconds |
| `change_to(cover_to, storm_to, seconds, start = -1)` | Over time; the same `start` on every machine for a shared change. Until a later `start` the running change goes on (one is kept: a second call for later replaces it) |
| `sync(seconds)` | The seconds since the shared start |
| `strike(toward = ZERO, distance = -1)` | One of the game's own (only on this machine unless every machine calls it) |
| Signal `struck(toward, distance, thunder_in)` | Where a strike fell (level), how far, and when its thunder is heard. Once for each strike; a clock that jumps more than `CATCH_UP_S` (2 s: a far `sync`, a loaded game) tells none of the strikes it jumped |
| Editor | Button **Strike**; warnings: a flash light that shows in the sky, another weather |

### `SkyCloudShadows` (Node)

`darkness` (0.5), `reach` (6000 m; 0: no limit), `on_everything` (true: the pass; false: only shaders that include `sky_shadows.gdshaderinc`), `camera`, `layers`, `preview_in_editor`, `is_drawing()`. Warnings: no cloud layer that casts shadows, another `SkyCloudShadows`.

### `SkyCloudPuffs3D` (Node3D)

| | |
|---|---|
| `profile: SkyPuffProfile` | How they look (empty: a cumulus); `puffs/` has cumulus, toon, pixel, storm |
| `cover_from` (`DECK`: the sky's deck; `WEATHER`: `cover` as the weather moves it; `OWN`), `cover`, `cloud_size`, `softness`, `drift`, `pattern`, `height` | Where the clouds are when they do not follow the deck |
| `area` (3000 m), `clouds` (100), `follow_camera` (true), `cast_shadows` (false), `mesh` (empty: the kit's ball) | |
| Fade: `fade_near` (40 m), `fade_edge` (0.2) | |
| `rng_seed` (1; 0: one of its own), `rng` (the game's: one number when assigned and at each `regenerate()`) | The same seed grows the same clouds, however often they grow again |
| `field: SkyPuffField`, `regenerate()`, `drawn_profile()`, `material()`, `middle()` | The core; button **Regenerate** |
| Editor | Warnings: rotated or scaled (ignored), following a deck that no layer casts (it uses its own numbers), following a camera when the scene has none, more than 20,000 puffs, one of the kit's profiles (`puffs/`) in a game's scene |

### `SkyCloudPass` (Node)

`clouds: SkyVolumetric` (empty: every `SkyVolumetric` deck in the recipe of a composer in the scene, laid in the order each ray meets them; each deck costs its own march), `camera`, `layers`, `preview_in_editor`; Cost: `steps` (64), `light_steps` (3), `compatibility_steps` (16), `vary_each_frame` (false: on with TAA or FSR 2, and fewer steps); `drawn_clouds() -> Array`, `is_drawing()`, `material()`, `static shader_code(volumes: Array)` (the decks' uniforms are prefixed `static prefix_of(index)`: `cloud_`, `cloud_2_` and on). Warnings: no clouds, clouds turned off, Compatibility with `FALLBACK`, another pass on any of the same clouds. With a `SkyCloudBuffer` holding the same decks, a pixel whose world is past every deck reads the buffer.

### `SkyCloudBuffer` (Node)

| | |
|---|---|
| `clouds: SkyVolumetric` | The clouds it holds (empty: every `SkyVolumetric` deck in the recipe of a composer in the scene) |
| `camera: Camera3D` | The camera it follows (empty: the viewport's; in the editor, the 3D view's). Another camera marches its own clouds |
| `resolution` (`HALF`) | The buffer's size: `FULL` the screen's, `HALF` half each way (a sixteenth of the rays each frame), `QUARTER` |
| `preview_in_editor` (true) | Uses it in the editor's 3D view |
| `reset()` | Starts it again (after a cut it does not see: it sees a jump over 200 m, a new size and a new field of view) |
| `is_drawing()`, `drawn_clouds() -> Array`, `texture()`, `static shader_code(volumes: Array)` | Read them |
| Editor | Warnings: no clouds, clouds turned off, Compatibility with `FALLBACK`, a camera that is not a perspective one, another buffer, a `SkyCloudPass` drawing other clouds |

A turn shows the clouds that come in softer for a few frames, and flying through them smears their edges a little. To turn it off, take it out of the tree.

### `SkyRecipe` (Resource)

`layers: Array[SkyLayer]` (back to front; consecutive cloud decks with a height, `_sky_slab()`, are drawn in the order each ray meets them, whatever their order here; assign a new array or use `add_layer(layer, at = -1)` and `remove_layer(layer)`: an array changed in place is not heard in the game; in the editor a `SkyComposer` hears it, for **Make Unique (Recursive)**); `drawn(renderer)` (the enabled layers, with fallbacks), `layer(type)`, `prefixes(renderer)`, `shader_code(renderer)`, `values(renderer)`, `static subpass_of(item, renderer)`, `static top_down(decks)` (the decks' indices from the highest to the lowest).

### Layers

Every layer has `enabled`. Colours are as the inspector shows them.

| Layer | Kind | Main properties |
|---|---|---|
| `SkyGradient` | Background | `colors_from` (`OWN` or `DAY`: the palette's), `top`, `horizon`, `ground`, `glow`, `middle` + `middle_amount` (a dawn's rose band), `horizon_size`, `ground_amount`, `ground_size`, `glow_size`, `energy` |
| `SkyAtmosphere` | Background | `air_tint`, `air_density`, `haze_tint`, `haze_density`, `haze_height`, `haze_forward`, `ozone`, `multiple`, `altitude`, `sun_intensity`, `moon_intensity`, `adapt` (eyes that adapt at dusk), `night`, `ground`, `ground_amount`, `energy`, `steps` |
| `SkyPanorama` | Background | `panorama` (equirectangular), `hdr`, `tint`, `energy`, `rotation`, `flow` + `flow_speed` + `flow_strength` (a flow map moves its clouds) |
| `SkySpace` | Body | Nebulae (`nebula_color`, `nebula_color_2`, `nebula_amount`, `nebula_scale`), a galaxy band (`band_*`), a star `map` + `map_energy`, `turn`, `day_visibility`, `below_horizon`, `detail`, `pattern` |
| `SkySun` | Body | `colors_from`, `color`, `size`, `energy`, `edge` (how soft the disc's edge is), `rim` (limb darkening), `halo`, `halo_size`, `below_horizon` |
| `SkyMoon` | Body | `place` (the moon light or fixed `azimuth` / `elevation`), `phase_from` (the sun, the day or `phase`), `color`, `size`, `energy`, `face` (a texture), `detail`, `earthshine`, `halo`, `halo_size`, `day_visibility`, `below_horizon` |
| `SkyStars` | Body | `amount`, `scale`, `size`, `brightness`, `twinkle`, `twinkle_speed`, `colors`, `shape` (round, sparkle, square), `turn`, `day_visibility`, `horizon_fade`, `pattern` |
| `SkyAurora` | Body | `low_color`, `high_color`, `energy`, `height`, `thickness`, `scale`, `speed`, `waviness`, `sharpness`, `coverage`, `azimuth`, `spread`, `steps`, `day_visibility` |
| `SkyPlanet` | Body | `azimuth`, `elevation`, `size`, `turn`, `color`, `night_color`, `surface` (a texture) + `spin`, `bands` + `band_count`, `air` + `air_amount`, a ring (`ring`, `ring_inner`, `ring_outer`, `ring_tilt`, `ring_roll`, `ring_color`), `energy`, `day_visibility`, `below_horizon`, `pattern` |
| `SkyClouds` | Clouds | `style` (realistic, toon, painted, pixel), `height`, `thickness`, `size`, `cover_from` (`WEATHER`: moved by a `SkyWeather`; `OWN`) + `cover`, `cover_variation` (banks of clouds and clear spells), `softness`, `detail`, `stretch` (streaks along the wind), `drift`, `pattern`, `opacity`, `reach`, `lit_color`, `shade_color`, `sky_tint`, `casts_shadows`, `in_reflections`; per style: realistic `light_steps`, `silver`, `translucency`; toon `bands`, `outline`, `outline_color`; painted `bands`, `brush`; pixel `bands`, `pixel_size`, `dither` |
| `SkyVolumetric` | Clouds | Shape: `bottom`, `thickness`, `cloud_type` (0 stratus to 1 cumulonimbus), `bottom_smooth`, `top_smooth`, `size`, `cover_from` (`WEATHER` or `OWN`) + `cover`, `cover_variation` (banks of clouds and clear spells), `softness`, `drift`, `pattern`. Detail: `shape_size`, `billow`, `flat_base`, `detail_size`, `erosion`, `wispy_bottom`, `wispy_top` (1 wisps, 0 cauliflower), `noise`. Light: `density`, `density_at_base`, `brightness`, `sky_light`, `base_color`, `top_color`, `color_height`, `ground_light`, `silver`, `forward`, `back`, `powder`. Rain: `rain`. Distance: `fade`, `far` (marched up to it, a flat layer past it). `casts_shadows`. Cost: `quality` (low, medium, high, ultra, custom), `steps`, `light_steps`, `resolution`, `on_compatibility`, `compatibility_steps` |
| `SkyHills` | Horizon | `color`, `rows`, `height`, `roughness`, `shape` (hills, peaks, mesas, trees), `fade`, `night_dark`, `rim`, `pattern` |
| `SkyHaze` | Horizon | `colors_from`, `color`, `height`, `density`, `softness`, `sun_glow`, `below` |
| `SkyRays` | Effect | `intensity`, `reach`, `low_sun`, `contrast`, `steps`, `colors_from`, `color` |
| `SkyLightning` | Effect | `color`, `energy`, `width`, `glow`, `glow_size`, `jag`, `branches`, `flash`, `flash_size`, `darken`, `height` |

**A layer of your own** extends `SkyLayer` and overrides: `_sky_kind()`, `_sky_include()` (a `.gdshaderinc` with its functions), `_sky_uniforms()` (the properties that become uniforms: float, int, bool, vectors, colours, textures, `Gradient` and `Curve`), `_sky_code(p)` (its lines in `sky()`; `p` is its uniforms' prefix, `sk` the sky's state), and if it needs them `_sky_in_radiance()`, `_sky_radiance_code(p)` (its own, cheaper lines in the reflections), `_sky_runs_on(renderer)`, `_sky_fallback()`, `_sky_deck()`, `_sky_light(sun, moon, moon_light)` (a background's light on the clouds: `horizon`, `above`, `adapt`), `_sky_slab()` (a deck's bottom and top, so decks are drawn in the order each ray meets them), `_sky_subpass()`, `_sky_subpass_code(p)`, `_sky_lay_code(p)` (lines in the full pass after its lower-resolution pass is laid), `_sky_texture_hint(property)`. Its setters call `emit_changed()` (or `_watch(before, after)` for a `Gradient`, `Curve` or texture, so their own changes reach the sky). `sky_common.gdshaderinc` has the state (`sk.dir`, `sk.uv`, `sk.pixel`, `sk.pixel_angle`, `sk.sun`, `sk.sun_color`, `sk.sun_energy`, `sk.sun_size`, `sk.moon` and its `_color`, `_energy`, `_size`, `_phase`, `sk.hour`, `sk.pole`, `sk.stars_turn`, `sk.time`, `sk.night`, `sk.color`, `sk.horizon`, `sk.cubemap`, `sk.clouds_laid`) and the helpers (`skykit_rgb`, `skykit_over`, `skykit_luma`, `skykit_turn`, `skykit_equirect`, `skykit_star_dir` and more).

### `SkyPalette` (Resource)

Gradients over the day (0:00 left to 24:00 right): `sky_top`, `sky_horizon`, `sky_ground`, `sky_glow` (alpha: how strong), `sun_color`, `moon_color`, `ambient_color`, `fog_color`. Curves over the day, multipliers: `sun_energy` (× the cycle's), `moon_energy`, `ambient_energy` and `exposure` (× the Environment's). `fog_follows_horizon`. One left empty is not written, except `sun_color` and `sun_energy` (then the air's: `SkyAir`) and `moon_energy` (then 1). Make 0:00 and 24:00 the same. Statics `color_at(gradient, hour, otherwise = WHITE)`, `value_at(curve, hour, otherwise = 1)`.

### `SkyPuffProfile` (Resource)

Shape: `puffs`, `width`, `height`, `puff_size`, `edge_size`, `lumpiness`, `flat_base`, `merge`, `detail` (0 to 3: 20, 80, 320 or 1,280 faces a puff). Look: `style` (soft, toon, pixel), `color`, `shade`, `ambient`, `base_light`, `bands`, `rim`, `storm_darkness`, `pixel_size`. Presets `cumulus()`, `toon()`, `pixel()`, `storm()`.

### Cores (RefCounted)

- `SkyClock`: `hour`, `day`, `day_length`, `latitude`, `season`, `north`, `moon_start`, `month_days`; `advance(seconds)`, `set_elapsed(seconds, start_hour)`, `days()`, `sun_direction()`, `moon_direction()`, `moon_phase()`, `moon_lit()`, `pole()`, `stars_turn()`, `is_day()`, `sunrise()`, `sunset()`, `palette_hour()`, `direction(hour_angle, declination)`.
- `SkyAir` (statics): `through(toward, air, haze, ozone) -> Color` (what of a light reaches the ground, linear), `light(toward, …) -> {color, energy}`.
- `SkyForecast`: `time`, `strike_seed`, `strikes_per_minute`, `lightning_from`, `near_m`, `far_m`, `flash_height_m`; `advance()`, `set_elapsed()`, `cover()`, `storm()`, `cover_at()`, `storm_at()`, `set_now()`, `change_to()`, `strike_in(index)`, `strikes_between(from, to)`, `strike()`, `flash_at()`, `flash()`, `brightness()`, `static thunder_delay(distance)`, `static overcast(cover)` (0 up to a cover of 0.5, 1 at 1).
- `SkyPuffField`: `size`, `clouds`, `profile`, `puffs`, `customs`; `build(rng)`, `count()`, `static wrapped()`, `static grown()`, `static puff_mesh(detail)`.
- `SkyGlobals`: `ALL` (every global, its type and default), `declare()`, `add_to_project()`, `write(name, value, written)`, `value(name)`, `linear(color, alpha = 1)`.

### Global shader uniforms

Any shader can `#include "res://addons/sky_kit/shaders/sky_globals.gdshaderinc"` and read them. Colours are linear.

| Uniform | Written by | Holds |
|---|---|---|
| `skykit_time`, `skykit_camera`, `skykit_wind`, `skykit_evolution` | `SkyComposer` | The sky's seconds; where it is seen from; the wind's carried offset (xy, m) and speed (zw, m/s); how far the clouds have changed shape (`cloud_evolution` times the seconds) |
| `skykit_sun`, `skykit_sun_color`, `skykit_moon`, `skykit_moon_color` | `SkyComposer` | Toward each body and its light's energy; its light's colour and angular size |
| `skykit_deck`, `skykit_deck_shape` | `SkyComposer` | The cloud deck that casts shadows: height, cloud size, cover (negative, -1 - the cover: moved by the weather), softness; drift, pattern, stretch |
| `skykit_day`, `skykit_pole`, `skykit_day_top`, `skykit_day_horizon`, `skykit_day_ground`, `skykit_day_glow` | `SkyDayCycle` | The palette's hour and the moon's phase; the sky's pole and how far the stars turned; the day's sky colours |
| `skykit_weather`, `skykit_flash` | `SkyWeather` | Cover (0.5 with none: every deck as set) and storm; toward the last strike (its length 1 + its distance in km) and its brightness |
| `skykit_shadows` | `SkyCloudShadows` | How dark, how far, whether the pass draws them |
| `skykit_air`, `skykit_air_light`, `skykit_sun_space` | `SkyComposer` | The air's colour toward the horizon and the fog's density; the sky's light from above; the sun's light before the air and how much the sky brightens at dusk |
| `skykit_cover_map`, `skykit_blue_noise` | The plugin (textures) | The clouds' cover map; the blue noise where each march starts |
| `skykit_cloud_buffer`, `skykit_cloud_buffer_view`, `skykit_cloud_buffer_at` | `SkyCloudBuffer` | The buffer; the view it holds (projection times the camera's rotation); where its camera is (xyz) and whether it holds clouds (w) |

### Shader includes for a game's own shaders

- `shaders/sky_shadows.gdshaderinc`: `skykit_cloud_light_at(world, LIGHT, INV_VIEW_MATRIX)` in `light()` (the clouds' shadow on that light; the world position comes in through a varying, see the file's header) and `skykit_cloud_shade_view(VERTEX, INV_VIEW_MATRIX)` in `fragment()`.
- `shaders/sky_deck.gdshaderinc`: `skykit_deck_at(world_xz)` (how much cloud is over a point), `skykit_deck_light(world, toward, darkness)`, `skykit_cloud_cover(world_xz, size, cover, softness, drift, pattern, variation)` and `skykit_cloud_field(…)` (also how deep inside its cloud), `skykit_cloud_cover_far(world_xz, footprint, …)` (seen from far, without shimmer), the pieces `skykit_cloud_place`, `skykit_cloud_shape(place, lod)` (the cover map's two reads that change as the clouds evolve), `skykit_cloud_cover_here`, `skykit_cloud_soft`, and `skykit_deck_streak(xz, stretch)`. A `cover` argument is 0 to 1, or -1 - the cover for one the weather moves (`skykit_cover_of`, `skykit_cover_own`, `skykit_cover_weathered`).
- `shaders/layers/sky_volumetric.gdshaderinc`: the volumetric clouds along a ray, to draw them in a pass of your own: `skykit_volume_clouds(origin, dir, reach, jitter, pixel_angle, noise, SkyVolume)` (all of it: rgb premultiplied, a the cover), or its pieces `skykit_volume_march(…, out mean_t)`, `skykit_volume_beyond(…)`, `skykit_volume_air(clouds, t, SkyVolume)` and `skykit_volume_light(SkyVolume) -> SkyVolumeLight`; `skykit_volume_under(front, back)` lays one premultiplied colour under another; `SkyVolumetric.volume_code(p)` writes the `SkyVolume` from a layer's uniforms.
- `shaders/sky_cloud_pass.gdshaderinc`: `skykit_cloud_pass_ray(SCREEN_UV, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, out camera, out dir, out reach)` (false for the sky's pixels), `skykit_cloud_pass_where(camera, dir, reach, SkyVolume)` (0 no deck on the ray, 1 the world past it, 2 inside or in front), `skykit_cloud_pass(camera, dir, reach, FRAGCOORD.xy, VIEWPORT_SIZE, TIME, INV_PROJECTION_MATRIX, noise, SkyVolume)` (one deck over the world).
- `shaders/sky_cloud_buffer.gdshaderinc`: `skykit_cloud_buffer_read(dir, camera, out clouds)` (the clouds along a direction as a `SkyCloudBuffer` holds them; false with no buffer, from another camera or out of its view), `skykit_cloud_buffer_on(camera)`, `skykit_cloud_buffer_encode` / `_decode`, `skykit_cloud_buffer_dir(uv, inv_projection, basis)`.

## You want → you write

| You want | You write |
|---|---|
| A sky in one minute | A `SkyComposer` with a recipe from `recipes/` |
| Day and night | A `SkyDayCycle` with a palette; `hour`, `running`, `day_length` |
| The same sky for every player | `SkyDayCycle.sync(seconds)`, `SkyComposer.sync(seconds)` and `SkyWeather.sync(seconds)` (the same `rng_seed`) from the match's clock |
| Winter days in the north | `latitude = 60`, `season = -23.44` |
| Lights that do not crawl shadows every frame | `light_step = 0.5` |
| A night that reads | A palette whose `moon_energy` and `ambient_energy` stay up at night, and a `moon` light |
| Clouds in a toon or pixel game | `SkyClouds` with `style` toon or pixel (the `toon` and `pixel` recipes) |
| Streaky cirrus | `SkyClouds` with `stretch` 4 to 8, a high `height`, `casts_shadows` off |
| Clouds' shadows on the ground | A `SkyCloudShadows`, with a cloud layer that casts shadows |
| Them only on your terrain shader | `on_everything = false` and `skykit_cloud_light_at()` in its `light()` |
| A storm coming in | `SkyWeather.change_to(0.95, 1.0, 20.0)` and a recipe with `SkyLightning` |
| A grey, overcast day with a dim light | `SkyDayCycle.weather` = the `SkyWeather`, its cover over 0.5; `storm_fog` 2–4 for a thicker fog in a storm |
| A sky that clears, or clouds over | `SkyWeather.change_to(0.1, 0.0, 60.0)` or `change_to(0.9, 0.0, 60.0)`: every deck follows |
| A deck the weather leaves alone (a high cirrus) | `cover_from = OWN` on that layer |
| Livelier or calmer clouds | `SkyComposer.cloud_evolution` (2: a cloud changes in a minute; 0: never) and `wind` |
| Thunder | `struck` → play the sound after `thunder_in` seconds |
| Realistic clouds on a computer | `SkyVolumetric` (`volumetric_day`) in Forward+ |
| Small cumulus under a storm, or a high deck over a low one | Two `SkyVolumetric` in the recipe (`cumulonimbus`); each costs its own march |
| Rain seen from afar | `SkyVolumetric.rain`, or a `SkyWeather` storm |
| Fly through them | `SkyCloudPass` |
| Volumetric clouds with no grain, for less | A `SkyCloudBuffer` |
| The same game on the web | Add a `SkyCloudBuffer`: the volumetric clouds march a sixteenth of the view each frame. On a weak phone, `on_compatibility = FALLBACK`: 2D clouds there |
| Stylised 3D clouds | `SkyCloudPuffs3D` with a profile from `puffs/` |
| Your own look | Duplicate a recipe and change its layers; or **Bake to files** and edit the shader |
| A new kind of layer | Extend `SkyLayer` (above) |

## Tips

- **Compatibility can light the ground much more** than Forward+ when a shadowed directional light and a sky are both on (a grey floor can turn white). Godot does this with any sky (also `ProceduralSkyMaterial`); compare looks in the renderer you ship.
- **The reflections lag on purpose.** A moving sun re-renders them every `reflections_every` seconds; a jump does at once, and a new look at once and again over the next seconds (its shader may still be compiling). For a shiny world under a fast day lower it; for a phone raise it.
- **Clouds are drawn in the sky.** `SkyClouds` and `SkyVolumetric` are never in front of the ground or the world: seen from above the deck the sky shows their tops, but only `SkyCloudPass` (volumetric) or `SkyCloudPuffs3D` (meshes) put clouds in front of a mountain.
- **Smooth gradients band in 8 bits.** A wide, smooth sky (a clear dusk, an overcast day) can show steps between shades on screen. Turn on `rendering/anti_aliasing/quality/use_debanding` in the project settings: Godot dithers the final image and the steps go away.
- **Rays are in the sky too.** `SkyRays` shows shafts in the sky; for shafts over the ground and the world use a post-process.
- **Volumetric grain.** The march's random start shows as grain, most on lit edges and far away. A `SkyCloudBuffer` averages it away over frames. Without one, with TAA or FSR 2 turn on `SkyCloudPass.vary_each_frame` and lower its steps.
- **The pass and the fog.** The Environment's fog does not reach `SkyCloudPass` (the clouds fade with their own `fade`), and glass in front of the clouds (a cockpit) is covered by them: the pass is drawn last.
- **The flash light** must have its Sky Mode set to Light Only, or the sky takes it for the sun.
- **Warm the sky** behind a loading screen on the web: the first frame compiles it.
- **Volumetric clouds and the tonemapper.** Their bright tops and grey bases need room: use ACES or AgX (Linear clips the tops white), and a thin exponential fog (density about 0.00003) so the far clouds and the far ground melt into the same air.
- **An overcast day.** Give the `SkyDayCycle` the `SkyWeather`: past a cover of 0.5 the sun dims and turns grey, so the shadows fade (they stay as sharp: for softer ones, the game raises the sun's `light_angular_distance` in Forward+), and the sky's clouds keep their light. `SkyCloudShadows` darkens what light is left: under a closed sky lower its `darkness`, or the ground goes twice as dark.
- **The fog's colour.** With a sky of the day's colours, `fog_follows_horizon` melts the far ground into the horizon; with `SkyAtmosphere` give the Environment's fog some aerial perspective instead.

## Sources

The atmosphere follows Nishita et al. 1993 and S. Hillaire, "A Scalable and Production Ready Sky and Atmosphere Rendering Technique" (EGSR 2020), with E. Bruneton's constants ("Precomputed Atmospheric Scattering", 2008). The volumetric clouds follow A. Schneider, "The Real-time Volumetric Cloudscapes of Horizon Zero Dawn" (SIGGRAPH 2015) and its 2017 follow-up, M. Wrenninge et al., "Oz: The Great and Volumetric" (SIGGRAPH 2013) and S. Hillaire, "Physically Based Sky, Atmosphere and Cloud Rendering in Frostbite" (SIGGRAPH 2016). The 2D clouds' light steps follow "2D Clouds" by drift (Shadertoy 4tdSWr); the rays turn around K. Mitchell, "Volumetric Light Scattering as a Post-Process" (GPU Gems 3, ch. 13); the hashes are D. Hoskins' "Hash without Sine" (Shadertoy 4djSRW). Each include names its sources.

## Tests

```bash
godot --headless --path skykit_lab --import
godot --headless --path skykit_lab --script res://addons/sky_kit/tests/sky_test_runner.gd
```

`SKYKIT TESTS PASS (n)`. With a window: `godot --editor --path skykit_lab -- --skykit-editor-check` checks it in the real editor; the probes in `skykit_lab/probe/` save screenshots of every recipe, hour, cloud style, the weather, the shadows, the mesh clouds and the volumetric clouds (`skykit_lab/README.md`).
