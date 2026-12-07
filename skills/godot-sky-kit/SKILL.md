---
name: godot-sky-kit
description: >-
  Skies of any kind for a Godot 4 3D game, with the SkyKit addon: a
  SkyComposer stacks layers into one sky shader (a gradient, a physical
  atmosphere, a panorama, space, the sun, the moon with phases, stars,
  auroras, planets, 2D clouds in realistic, toon, painted or pixel style,
  volumetric clouds, hills, haze, sun rays, lightning), with 14 ready
  recipes; a SkyDayCycle moves the sun and the moon through the day with a
  palette and sets the light, fog and exposure by the hour; SkyWeather
  brings storms and lightning the same on every machine; SkyCloudShadows
  casts the clouds' shadows on the ground; SkyCloudPuffs3D draws mesh
  clouds; SkyCloudPass draws volumetric clouds in front of the world to fly
  through them; SkyCloudBuffer marches them a little each frame (no grain,
  far fewer rays). Compatibility (WebGL 2), Forward+ and Mobile, shown in the
  editor. Use when the user wants a sky, a skybox, a day and night cycle,
  sunrise and sunset, a moon, stars, an aurora, a space sky, clouds,
  volumetric clouds, flying through clouds, cloud shadows, god rays in the
  sky, weather, a storm, lightning, a toon, painted or pixel sky, or
  /add-sky. Not the game's clock rules (what happens at night), rain or
  snow particles, nor post-process over the world.
---

# Godot — skies of any kind (SkyKit)

Addon `addons/sky_kit/` in the **game's** project. Reference: `addons/sky_kit/README.md`.

If the addon is missing:

```bash
./install.sh --addon /path/to/godot-project sky_kit
```

Enable the **SkyKit** plugin (it adds the kit's global shader uniforms to Project Settings). Scoped request: `/add-sky`. Composition: [godot-composition-first](../godot-composition-first/SKILL.md).

## Rules

- **Start from a recipe.** `recipes/` has clear_day, cumulus, cirrus_and_cumulus, overcast, sunbeams, storm, volumetric_day, volumetric_sunset, cumulonimbus, toon, painted, pixel, space and aurora_night. Pick the closest one in the showcase (`examples/showcase/showcase.tscn`, F6; its panel picks the recipe), duplicate it into the game (`sky/forest_sky.tres`: the FileSystem dock's **Duplicate...**, or from a script `ResourceSaver.save(load(kit_recipe).duplicate(true), game_path)`; a copied file's text keeps the kit's `uid="…"`: take it out) or make it the scene's own (**Make Unique (Recursive)** in the inspector) and change the copy in the inspector while the 3D view shows it. Never edit the kit's recipe or palette: the editor saves the change into the kit's file, and the composer and the day cycle warn about one used as it is.
- **One composer per sky, one day cycle per world.** The composer draws the `WorldEnvironment`'s sky; the day cycle owns the sun and moon `DirectionalLight3D`s (their rotation, colour, energy, visibility) and writes the Environment's ambient light, fog and exposure. Nothing else in the game rotates the sun or writes those.
- **The game's clock is the game's.** The day cycle's `hour` is a view of it: a game with its own clock (turns, a calendar) sets `hour` from it with `running` off; a multiplayer game calls `sync(seconds_since_start)` on every machine. What happens at night (spawns, shops closing) listens to `sunrise` / `sunset` or reads `is_day()`.
- **Ask the renderer and the targets first.** Volumetric clouds (`SkyVolumetric`) draw in every renderer, the web included (Compatibility marches them at full resolution with `compatibility_steps`; with a `SkyCloudBuffer`, a sixteenth of them each frame). For a weak phone: `on_compatibility = FALLBACK` (2D clouds with the same numbers) or 2D clouds, a lower `SkyAtmosphere.steps`, mesh clouds with `detail = 1`.
- **Clouds in front of the world are nodes, not layers.** Every layer is drawn in the sky, behind everything. To fly into clouds or see a mountain go into them: `SkyCloudPass` (volumetric; every renderer, not over clouds with `on_compatibility = FALLBACK`) or `SkyCloudPuffs3D` (meshes, everywhere).
- **Volumetric clouds with a `SkyCloudBuffer`.** It marches a sixteenth of the view's rays each frame and keeps them; the sky and the pass read it. Add one with any volumetric deck unless the game has two cameras that both see the clouds (it follows one). Turn it off by taking it out of the tree.
- **Shadows follow one deck.** The first cloud layer with `casts_shadows` defines where the clouds are; `SkyCloudShadows`, the rays and the mesh clouds read it. A second deck (cirrus) turns `casts_shadows` off.
- **Weather is data.** `SkyWeather.change_to(cover, storm, seconds)` from the game's weather events; the lightning is the same on every machine from `rng_seed` (or the match's `rng`) and `sync()`. The thunder is the game's sound, played from `struck` after `thunder_in`.
- **The weather's cover moves every deck's own.** At 0.5 each cloud layer is as the recipe set it, 0 clears the sky, 1 covers it. A deck that keeps its cover whatever the weather (a high cirrus) sets `cover_from = OWN`.
- **An overcast sky dims the light.** Give the `SkyDayCycle` the `SkyWeather` (`weather`): past a cover of 0.5 the sun and the moon dim and turn grey (`overcast_light`, `overcast_color`; the moon only with the palette's `moon_color`), the shadows fade, and a storm thickens the fog (`storm_fog`; not volumetric fog), while the sky keeps the clear sun. The cycle out of the tree gives its lights their clear light back. With `SkyCloudShadows` on, lower its `darkness` for a closed sky.
- **The sky is never still.** The composer's `wind` carries the clouds and its `cloud_evolution` changes their shape (1: a cloud becomes another in about two minutes; 0: only the wind moves them); `time_scale` runs all of the sky's own motion faster or slower. A multiplayer game calls the composer's `sync(seconds)` with the day cycle's and the weather's, so every player sees the same clouds.
- **A flash light needs Sky Mode Light Only**, or the sky takes it for the sun.
- **Warm it.** The sky shader compiles the first time it draws: on the web that is a hitch. Load the level behind a loading screen that warms shaders (WarmupKit: `/add-warmup`).
- **A layer of its own** extends `SkyLayer` (hooks in the README) when no layer or recipe does it; **Bake to files** when a team wants a plain `.gdshader` to edit.
- **No kit depends on another.** The game connects them (its weather to `change_to`, its clock to `hour`).

## Tree

```
Level (Node3D)
├── WorldEnvironment                 # its Environment needs no sky: the composer sets it
├── Sun (DirectionalLight3D)         # owned by the day cycle
├── Moon (DirectionalLight3D)        # owned by the day cycle
├── Flash (DirectionalLight3D)       # Sky Mode: Light Only; the weather's flash_light
├── SkyComposer                      # recipe = sky/forest_sky.tres
├── SkyDayCycle                      # palette empty (its own copy of earth) or the game's; moon = Moon
├── SkyWeather                       # rng_seed or the match's rng
├── SkyCloudShadows
└── Weather (Node, weather.gd)       # the game's: storms → %SkyWeather.change_to(); struck → thunder
```

Start from `addons/sky_kit/examples/minimal/minimal.tscn` (saved into the game, its recipe and palette are still the kit's: make both unique, as the warnings say); every recipe and every piece, each turned on and off from a panel, is in `examples/showcase/showcase.tscn`.

## What goes where

| Kit | Game |
|---|---|
| The layers, the recipes, the shader | Its own recipe (a copy), its own layer if needed |
| The sun's path, the lights, the Environment's light and fog by the hour | The hour (or its clock), the latitude and season of its world, its palette |
| Cover, storm, lightning, the flash | When a storm comes, the thunder's sound, what lightning does in the game |
| Shadows, mesh clouds, the cloud pass | Which of them its targets can pay for |

## Done when

- No SkyKit node shows warnings; the 3D view shows the sky, and scrubbing the day cycle's `hour` shows sunrise, noon and night as the game will.
- The sky looks the same in the renderer the game ships (a web build if it has one), with the frame rate kept on the slowest target.
- Reflections on shiny things follow the hour without a visible jump (`reflections_every`).
- `godot --headless --path skykit_lab --script res://addons/sky_kit/tests/sky_test_runner.gd` gives `SKYKIT TESTS PASS` (in the kit's repo).

## Antipatterns

- A script that rotates the sun or sets the Environment's colours every frame next to a `SkyDayCycle`: two owners.
- `TIME` or a uniform changed every frame in a sky shader of the game's: it re-renders the reflections every frame. Read `skykit_time` (a global) instead.
- `SkyCloudPass` or `SkyCloudBuffer` over clouds with `on_compatibility = FALLBACK` in Compatibility: there is nothing for them to march.
- Editing `recipes/*.tres` or `palettes/*.tres` of the kit instead of a copy.
- `cloud_evolution` and `wind` both at 0 for a sky that should feel alive: the clouds look painted on.
- Rain, snow or fog particles expected from SkyKit: they are the game's (GPUParticles3D), reading `skykit_weather` if they like.
