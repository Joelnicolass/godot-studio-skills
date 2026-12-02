---
name: godot-warmup-kit
description: >-
  A loading screen that warms shaders and assets in a Godot 4 game, with the
  WarmupKit addon: a Warmup node draws once, behind the screen and in front of
  the camera, what the level shows later (effects, particles, bullets,
  enemies, cutscenes, materials your code swaps in), as copies that run none
  of the game's code, so the first time it appears there is no hitch while
  its shader compiles. Worst on the web and the Compatibility renderer. It
  finds what to warm in the game's exports (scan), says how far it got, and a
  WarmupScreen covers a scene change and loads the level on a thread. Use
  when the user reports a hitch, stutter, freeze or frame drop the first time
  something appears, shader compilation stutter, a loading screen, preloading
  or precompiling shaders, warming up materials or particles, a slow first
  frame on the web, or /add-warmup. Not the game's loading of save data, its
  menus, its network, nor what happens when the level starts.
---

# Godot — warming shaders behind a loading screen (WarmupKit)

Addon `addons/warmup_kit/` in the **game's** project. Reference: `addons/warmup_kit/README.md`.

If the addon is missing:

```bash
./install.sh --addon /path/to/godot-project warmup_kit
```

Enable the **WarmupKit** plugin (`Warmup` and `WarmupScreen` in Create Node). Scoped request: `/add-warmup`. Composition: [godot-composition-first](../godot-composition-first/SKILL.md).

## Rules

- **First measure, then warm.** The hitch only happens the first time something is drawn: an effect, a bullet, an enemy, a cutscene, a material set by code. Confirm it is that (it goes away the second time) before adding the kit. Steady low FPS is another problem.
- **One Warmup in the level, not in the menu.** Which shader variants compile depends on the lights, shadows, fog and environment around them: warm in the real level, under a screen.
- **`scan` first, lists second.** `scan` (on) finds the `PackedScene`s, `Material`s and `Environment`s in your scripts' exports, in your own resource types (an `EnemyType` with its scene) and in the scenes they name, plus the nodes that start hidden. It skips the kit's own nodes and a scene with its own Warmup (another level). Only what it cannot see goes in `scenes` / `materials` / `environments`: a scene your code loads by path, a material your code builds, the environments of a day cycle it creates. The inspector's **List what it warms** prints what it found.
- **Environments too.** A day cycle or a cave that switches the `Environment` compiles its sky the first time: put those environments in exports (scan finds them) or in `environments`; each goes on the camera for a moment, then the camera's own comes back.
- **It checks that it compiled.** A driver can drop the frame after a long compile, so a batch may never be drawn: the Warmup goes over the list again while a pass had a slow frame (`max_passes`, 3). Leave it; 1 only for a game that measures the cost.
- **No camera yet is fine.** When the player's camera spawns later, the Warmup uses a camera of its own while it warms.
- **The level waits for `finished`.** The match, the clock, the AI and the spawns start there. `progressed(ratio)` feeds a bar of your own.
- **A screen on top.** `screen` = `warmup_screen.tscn` or an inherited scene with your look (**New Inherited Scene**). Without one, the copies show for a few frames.
- **From a menu: `WarmupScreen.change_scene(get_tree(), path)`.** It is drawn first, loads the level on a thread (at once on the web without threads), swaps it and hands itself to the level's Warmup: one screen from the menu to play, half the bar for the files and half for the warmup. The level is named by path, so the menu does not load it. On `failed(path)` give the player the button back.
- **Nothing of the game runs in a copy.** The kit rebuilds each scene from what it saved and copies only the classes that draw: no script, physics, sound, video, timer, camera or animation player. What the game sets in code in `_ready` (a material, a mesh) is not in the copy: save it in the scene, or list the material.
- **No kit depends on another.** With MpKit, the world connects the Warmup to MpFlow (below); the kit has no network.

## With MpKit

`MpFlow.world_reports_loaded` on, and in the world:

```gdscript
func _ready() -> void:
	var flow := MpFlow.find_in_tree(self)
	if flow != null:
		%Warmup.progressed.connect(flow.report_world_progress)
		%Warmup.finished.connect(flow.report_world_loaded)
```

Each peer counts as loaded at the start gate once its world is warm; the gate pauses the tree and the Warmup keeps going. A dedicated server has no display: its Warmup finishes at once. If the game's loading screen already listens to `world_load_progressed`, leave `screen` empty.

## Tree

```
Menu (Control, menu.gd)              # Play → WarmupScreen.change_scene(get_tree(), "res://levels/forest/forest.tscn")

Forest (Node3D, forest.gd)           # starts the match on %Warmup.finished
├── WorldEnvironment, Sun, Camera3D
├── Spawner (Node3D, spawner.gd)     # @export var bullet: PackedScene → found by scan
└── Warmup (Warmup)                  # scan on; screen = warmup_screen.tscn (or yours, inherited)
```

Start from `addons/warmup_kit/examples/minimal/menu.tscn` (menu → level with a burst; Space fires it).

## What goes where

| Kit | Game |
|---|---|
| Finding what is shown later (`scan`), copying it with no code, drawing it once in front of the camera | Which scenes and materials exist, what each one does |
| `progressed`, `finished` | When the match starts, what is paused meanwhile |
| `WarmupScreen`: a bar, a text, a fade, the scene change on a thread | The screen's look (an inherited scene), its texts (translation keys) |
| Nothing on a display-less server | Whether the server waits for its clients (MpKit's gate) |

## Done when

- The `Warmup` shows no warnings, and **List what it warms** lists every effect, bullet, enemy and material that hitched.
- Playing from the menu: the screen covers the whole change, the bar fills, and the first appearance of each effect does not hitch (measure it on the slowest target: the web build, a phone).
- On the web: the build is exported without threads and tested in the browser.
- `godot --headless --path warmupkit_lab --script res://addons/warmup_kit/tests/warmup_test_runner.gd` gives `WARMUPKIT TESTS PASS` (in the kit's repo); `warmupkit_lab/run/stutter.sh` measures the hitch with a window.

## Antipatterns

- A Warmup in an empty scene or in the menu: the variants depend on the level's lights and environment.
- Loading the level from the menu with a `PackedScene` export or `preload`: it loads with the menu, before the screen shows. Name it by path.
- A scene loaded by building a path (`"res://fx/" + name + ".tscn"`): `scan` cannot see it; export it or list it.
- Starting the match in the level's `_ready`: wait for `finished`.
- Instancing the real effects off screen to warm them: their scripts run (sounds, spawns, score). The kit's copies have no code.
- A second loading screen on top of the kit's: one screen; `show_progress` lets your own load drive it.
- Warming every frame or in `_process`: it runs once per level, behind the screen.
