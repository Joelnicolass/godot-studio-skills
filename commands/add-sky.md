---
description: "Skies of any kind (SkyKit addon): a SkyComposer stacks layers into one sky shader from a recipe (realistic, volumetric, toon, painted, pixel, space, storm), a SkyDayCycle moves the sun and the moon through the day, SkyWeather brings storms and lightning, and the clouds cast shadows on the ground."
---

Add a **sky** to the **game's Godot project** with the SkyKit addon:
- a `SkyComposer` with a recipe for the game's look (a copy of one of the kit's, tuned in the inspector);
- a `SkyDayCycle` if the game has a day (the sun, the moon, the light, the fog and the exposure by the hour);
- the weather, the clouds' shadows, mesh clouds or volumetric clouds in front of the world, if the game wants them.

Then the person scrubs the hour and flies around; the agent builds and explains.

This is **not** rain, snow or fog particles, nor post-process over the world (`/add-post`). It does **not** decide what happens at night in the game.

Load: `godot-sky-kit`, `godot-composition-first`.

If `addons/sky_kit/` is missing:

```bash
./install.sh --addon /ABS/GODOT_ROOT sky_kit
```

Enable **SkyKit**. If `godot-studio-workflow` is loaded: orchestrator → tree (this chat if it is 1–3 files; otherwise `studio-tech-lead`) → OK → `studio-developer`. No extra subagent.

## 1. Scope

If missing, ask in one batch:

1. Which look: realistic, volumetric clouds, toon, painted, pixel, PS1-like, space, a storm? A reference (a screenshot, a game) helps; the showcase (`addons/sky_kit/examples/showcase/showcase.tscn`, its panel) shows every recipe and turns each piece on and off.
2. Which renderer and targets: the web or a phone (Compatibility), a computer (Forward+, Mobile)?
3. Does the game have a day? Its own clock (turns, a calendar), real time, or a fixed hour per level? Multiplayer (every player the same hour)?
4. Weather: does it change? Storms, lightning, thunder?
5. Clouds: only in the sky, their shadows on the ground, mesh clouds, or flying through them?

## 2. Plan

Show the file tree before touching the game (`[+]` new, `[~]` changed, `[-]` deleted), for example:

```
[~] project.godot                                  # SkyKit plugin (adds its shader globals)
[+] sky/forest_sky.tres                            # copy of recipes/cumulus.tres, tuned
[~] levels/forest/forest.tscn                      # SkyComposer, SkyDayCycle, Sun, Moon, SkyCloudShadows
[~] world/game_clock.gd                            # the game's hour → %SkyDayCycle.hour
[~] world/weather.gd                               # storms → %SkyWeather.change_to(); struck → thunder
```

Start from `addons/sky_kit/examples/minimal/minimal.tscn` (saved into the game, its recipe and palette are still the kit's: make both unique, as the warnings say).

## 3. Implement

Follow [godot-sky-kit](../skills/godot-sky-kit/SKILL.md) and `addons/sky_kit/README.md`.

- A `SkyComposer` with the game's copy of the closest recipe (never the kit's file: **Make Unique (Recursive)** in the inspector, or a file of the game's from the FileSystem dock's **Duplicate...**), tuned in the inspector while the 3D view shows it; its `wind` carries the clouds and its `cloud_evolution` changes their shape (0 for both only if the sky should look painted).
- A `SkyDayCycle` with its sun and moon lights and a palette (empty: its own copy of `palettes/earth.tres`; or the game's copy of `toon.tres` or another); the game's clock sets `hour` with `running` off, or `running` with `day_length`; `sync()` in multiplayer; `latitude` and `season` for the world's place.
- A `SkyWeather` if the weather changes: the game's events call `change_to()` (cover 0.5 leaves each deck as the recipe set it, 0 clears the sky, 1 covers it); `struck` plays the thunder after `thunder_in`; a `flash_light` with Sky Mode Light Only. Give it to the `SkyDayCycle` (`weather`) so a covered sky dims the sun and a storm thickens the fog (`storm_fog`).
- A `SkyCloudShadows` for the clouds' shadows; `SkyCloudPuffs3D` for mesh clouds; `SkyCloudPass` to fly through volumetric clouds (every renderer); a `SkyCloudBuffer` with volumetric clouds, for no grain and fewer rays.
- On the web: volumetric clouds with a `SkyCloudBuffer`. On a weak phone: 2D clouds (`on_compatibility = FALLBACK` for a volumetric deck), fewer atmosphere steps, mesh clouds at `detail = 1`.
- Tell the person how to check it: select the SkyDayCycle and scrub `hour`; select the SkyWeather and press **Strike**; play and fly.

## 4. Done when

- No SkyKit node shows warnings; the 3D view shows the sky at any hour.
- Sunrise, noon, sunset and night read well in the renderer the game ships, with its frame rate on the slowest target.
- Nothing else in the game rotates the sun or writes the Environment's light and fog.
- No game rules inside `addons/sky_kit`.

## Anti-patterns

- A sky shader of the game's that uses `TIME`: it re-renders the reflections every frame.
- Two owners of the sun (a script and the day cycle).
- The kit's recipes or palettes edited instead of a copy.
