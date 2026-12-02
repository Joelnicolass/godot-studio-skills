---
description: "A loading screen that warms shaders and assets (WarmupKit addon): a Warmup draws once, behind the screen, what the level shows later, so nothing hitches the first time it appears; a WarmupScreen covers the change from the menu and loads the level on a thread."
---

Add **a loading screen that warms the level** to the **game's Godot project** with the WarmupKit addon:
- a `Warmup` in each level that hitches, with `scan` on and in `scenes` / `materials` only what scan cannot see;
- a screen on top (`warmup_screen.tscn`, or an inherited scene with the game's look);
- the level starting on `finished`, and the menu changing scene with `WarmupScreen.change_scene`.

Then the person plays from the menu, on the slowest target (the web build, a phone); the agent builds and explains.

This is **not** saving or loading a game, the menus, or the network. It does **not** decide when the match starts: the game does, on `finished`.

Load: `godot-warmup-kit`, `godot-composition-first`.

If `addons/warmup_kit/` is missing:

```bash
./install.sh --addon /ABS/GODOT_ROOT warmup_kit
```

Enable **WarmupKit**. If `godot-studio-workflow` is loaded: orchestrator → tree (this chat if it is 1–3 files; otherwise `studio-tech-lead`) → OK → `studio-developer`. No extra subagent.

## 1. Scope

If missing, ask in one batch:

1. What hitches, and when: an effect, a bullet, an enemy, a cutscene, a material; only the first time? (If it hitches every time, it is not this.)
2. On which target it is worst: the web build, a phone, the PC; which renderer (Compatibility, Mobile, Forward+).
3. Which levels, and how the game gets there: a menu, a level select, MpKit's flow (`MpFlow`).
4. Whether the game already has a loading screen, and its look (an inherited scene of the kit's, or the game's own driven with `show_progress`).
5. Where those scenes, materials and environments are named: exports (scan finds them), resource types, or paths built in code (they must be listed). Whether the level switches environments (a day cycle, a cave).
6. What must wait for the warmup: the match start, the clock, the AI, the spawns.

## 2. Plan

Show the file tree before touching the game (`[+]` new, `[~]` changed, `[-]` deleted), for example:

```
[~] project.godot                           # WarmupKit plugin
[~] levels/forest/forest.tscn               # Warmup (scan on, screen = ui/loading/loading_screen.tscn)
[~] levels/forest/forest.gd                 # the match starts on %Warmup.finished
[+] ui/loading/loading_screen.tscn          # inherited from warmup_screen.tscn: the game's look
[~] ui/menu/menu.gd                         # Play → WarmupScreen.change_scene(get_tree(), level_path, loading_screen)
```

With MpKit: `[~]` the world script connects `progressed` → `report_world_progress` and `finished` → `report_world_loaded`, and the flow gets `world_reports_loaded`.

Start from `addons/warmup_kit/examples/minimal/menu.tscn`.

## 3. Implement

Follow [godot-warmup-kit](../skills/godot-warmup-kit/SKILL.md) and `addons/warmup_kit/README.md`.

- One `Warmup` per level, in the level. `scan` on; press **List what it warms** and compare with what hitched; list in `scenes` / `materials` / `environments` what is missing.
- A material the game assigns in `_ready`: save it in the scene, or list it.
- The level's match, clock, AI and spawns start on `finished`.
- The menu names the level by path (`@export_file`), never a `PackedScene` export or `preload`; on `failed` it gives the button back.
- The screen's look in an inherited scene; its texts as translation keys.
- With MpKit: the two Callables above; leave `screen` empty if the game's screen already listens to `world_load_progressed`.
- Tell the person how to check it: play from the menu on the slowest target; the first burst, shot or enemy must not hitch.

## 4. Done when

- The `Warmup` shows no warnings and its list has everything that hitched.
- From the menu: one screen covers the whole change and the bar fills; nothing hitches the first time it appears.
- The web build (no threads) was tested in a browser, if the game has one.
- No game rules, menus or network inside `addons/warmup_kit`.

## Anti-patterns

- Warming in the menu or an empty scene: the variants depend on the level's lights and environment.
- Instancing the real scenes off screen to warm them: their scripts run.
- A `PackedScene` export of the level in the menu: it loads with the menu.
- Starting the match in `_ready` instead of on `finished`.
- Two loading screens on top of each other.
