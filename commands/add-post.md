---
description: "Post-process that also runs on the web (PostKit addon): one PostStack draws depth of field, speed blur, glare, shockwaves, god rays, AO, contact shadows and a vignette in three full-screen passes, with presets low, medium and high; fire() for blasts."
---

Add **post-process** to the **game's Godot project** with the PostKit addon:
- a `PostStack` in each level with its camera, its sun and a preset (from the game's settings if it has them);
- a look (the default or the game's own copy) with the numbers for its mood;
- the game feeding it: the speed for the speed blur, `fire()` on blasts and hits.

Then the person plays, runs and blows something up; the agent builds and explains.

This is **not** camera shake, hit-stop or particles (`/add-juicy`), nor colour grading. It does **not** decide what an explosion does in the game.

Load: `godot-post-kit`, `godot-composition-first`.

If `addons/post_kit/` is missing:

```bash
./install.sh --addon /ABS/GODOT_ROOT post_kit
```

Enable **PostKit**. If `godot-studio-workflow` is loaded: orchestrator → tree (this chat if it is 1–3 files; otherwise `studio-tech-lead`) → OK → `studio-developer`. No extra subagent.

## 1. Scope

If missing, ask in one batch:

1. Which renderer and targets: the web or a phone (Compatibility), a computer (Forward+, Mobile)? A settings menu with quality levels?
2. Which effects: depth of field (and a tilt-shift feel), speed blur, glare on lights, shockwaves on blasts and hits, god rays from the sun, ambient occlusion, contact shadows (things that look like they float, grass or pebbles with no shadow), vignette. A reference (a screenshot, a game) helps.
3. What moves fast (a car, a runner) and where its speed comes from.
4. What explodes or hits, and how big: a hit, a blast, a boom.
5. The sun: a `DirectionalLight3D`? A day cycle? Lamps with shadows?
6. Other cameras of the same world (a minimap, a mirror) that should not get the effects.

## 2. Plan

Show the file tree before touching the game (`[+]` new, `[~]` changed, `[-]` deleted), for example:

```
[~] project.godot                                  # PostKit plugin
[~] levels/road/road.tscn                          # PostStack: camera, sun, preset
[+] levels/road/road_look.tres                     # copy of looks/default.tres, tuned for the level
[~] player/player.gd                               # %PostStack.speed_amount / speed_heading from the speed
[~] weapons/explosion.gd                           # %PostStack.fire(global_position, size, BOOM)
[~] ui/settings.gd                                 # quality → PostStack.preset (low / medium / high)
```

Start from `addons/post_kit/examples/minimal/minimal.tscn`.

## 3. Implement

Follow [godot-post-kit](../skills/godot-post-kit/SKILL.md) and `addons/post_kit/README.md`.

- One `PostStack` per level: `camera`, `sun`, a preset (high on a computer, medium or low on a phone or the web). In Forward+, Godot's own SSAO and depth of field look better than PostKit's (PostKit's AO costs less); PostKit's contact shadows stay (Godot has none). The sun's `light_cull_mask` keeps the stack's `layers`; shadowed lamps leave them out.
- What shades itself (grass with its own shading) writes a stencil value, and `shade_skip_stencil` is that value.
- A look: the default, or a copy for the level, tuned in the inspector while the 3D view shows it. At runtime (a day cycle, a settings menu), `set_look_value()`. Glare: `glare_blur` softens the streak's copies of a light, `glare_taps` smooths a long streak (and costs more).
- The player's speed → `speed_amount` (0 to 1) and its velocity → `speed_heading`.
- Each blast or hit → `fire(point, strength, kick)` (the kit's kicks or the game's own `PostKick`); a HUD hit → `fire_on_screen`; a cut or a menu → `clear()`.
- A minimap camera leaves the stack's `layers` out of its cull mask.
- Tell the person how to check it: select the PostStack, press **Fire a kick**; then play: run, blow something up, look at the sun, look at where things touch the ground.

## 4. Done when

- No `PostStack` shows warnings; the 3D view shows the effects.
- With every effect off and with the stack on, the colours are the same where nothing bends, blurs or glows.
- Mist, particles and glass still show where the background blurs and inside a ring.
- The web build or the phone, if the game has one, keeps its frame rate with its preset.
- No game rules inside `addons/post_kit`.

## Anti-patterns

- A second full-screen shader of the game's that should chain with PostKit's: they read the same screen.
- Every effect on for the web or a phone.
- The look's numbers in the game's code instead of a look `.tres`.
