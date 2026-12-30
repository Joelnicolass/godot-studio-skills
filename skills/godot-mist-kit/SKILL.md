---
name: godot-mist-kit
description: >-
  Low fog on the ground that opens when somebody walks through it; 3D, on the web too. MistKit
  addon: a MistField3D simulates a carpet of mist on the GPU; a body opens a wake that fills again
  and a sword, a gust or a spell push it. It forms banks the wind carries, only where a mask lets
  it, over a world of any size; a MistBanks3D adds tall mist that hides a person in parts (Forward+
  only). Use for mist, haze, swamp or graveyard fog, silhouettes in the fog, swirls, or /add-mist.
  Not distance fog (the Environment), clouds (SkyKit), smoke, or fog of war (GridKit).
---

# Godot — low mist that reacts (MistKit)

Addon `addons/mist_kit/` in the **game's** project. Reference: `addons/mist_kit/README.md`.

If the addon is missing:

```bash
bash <repo>/install.sh --addon-only /path/to/godot-project mist_kit  # <repo>: the clone of the kits (skill godot-kits, §5)
```

Enable the **MistKit** plugin (the window and the mask's area in the 3D view, the «MistKit» bar and the **Mask** brush with a field selected). Scoped request: `/add-mist`. Composition: [godot-composition-first](../godot-composition-first/SKILL.md); the game's own fog and light: the `Environment` (and, for a day and a sky, [godot-sky-kit](../godot-sky-kit/SKILL.md) next to it).

## Rules

- **Presentation only.** The mist is drawn: no collision, nothing in the game's rules reads it. Every client simulates its own; it is not synced over the network, and a dedicated server neither draws nor steps it. A game that needs "in the mist" for its rules asks its own areas, not the field (for a shader, `sim_texture()`).
- **One field per area of mist.** A small place: a field around it (`size`). A big world: one field with `follow` = the camera or the player; only its window is simulated and drawn, and the scene's fog takes over past it.
- **The ground is the colliders of `ground_mask`.** The mist lies on the lowest one under each spot, so posts, rocks and houses on it poke out. The bodies that walk through are on another layer. A level that changes calls `read_ground()`.
- **Where it lies is a mask.** Black where no mist lies (a road, indoors, a lake), painted with the brush or made from an image (`MistMap.grey_of`). Banks with `coverage` below 1 and `evolve` above 0; their shape from `shape_texture`.
- **A sea of mist that rolls is `billows`** (with `hollow`, valleys between the billows and `steps` at 16). If a thick carpet looks like snow under the sun or the moon, lower `shadow_depth` and `direct_light`, not `density`.
- **Somebody who shows through the mist is `MistBanks3D`, not more `height`.** A child of the field that hides in parts: only in Forward+ and with `volumetric_fog_enabled` in the Environment (check the renderer before offering it). It uses the field's ground, wind, mask and furrows. A silhouette reads with light behind it; in the shade, the light is `volumetric_fog_ambient_inject`. On the web or a phone only the carpet is left: the scene has to read without it.
- **Effects are resources.** A stirrer at a body's feet uses the walk; a blade's stirrer `presets/sweep.tres`; the game's attacks and spells `play()` a preset or its own `MistPush` `.tres`, tuned with **Try** in the inspector. One owner per number: the effect's resource, never numbers in the game's code.
- **The wind is the game's.** The game writes `wind` (metres a second on x and z) from its own wind; no kit reads another. A stirrer standing still in it parts the mist around it (`stir_in_wind`, on by default).
- **Unscaled and upright** (turning it around Y is fine). `size` and `height` set the window and the carpet.
- **Global illumination.** `gi_mode` Disabled (the default) keeps the box out of it, and the mist's own light is the Environment's ambient light (what shows through it still takes the GI's); Static makes SDFGI take the box's faces as a lid over what lies under the mist. Under SDFGI in an enclosed place (a cave, under trees), Dynamic lights the mist with SDFGI's light without that lid, unless the scene has a VoxelGI (it takes the box every frame).
- **Cost knobs:** `resolution`, `steps`, `sim_hz`; the pixels the mist covers cost the most (about 2 ms of GPU over a whole 1080p screen on an Apple M4). Lower `steps` for a phone or the web, check the look there.

## Tree

```
Level (Node3D)
├── WorldEnvironment                      # the scene's fog past the window
├── Ground (StaticBody3D)                 # layer 1 = the field's ground_mask
├── Player (CharacterBody3D, layer 2)
│   ├── MistStirrer3D                     # at the feet: the walk
│   └── Sword/Blade/MistStirrer3D         # effect = sweep.tres
└── MistField3D                           # follow = Player, coverage 0.7, mask = level_mask.res
    └── MistBanks3D                       # optional, Forward+ only: tall mist
```

```gdscript
const GUST := preload("res://addons/mist_kit/presets/gust.tres")


func _on_stomp(at: Vector3) -> void:
	%MistField3D.play(GUST, at)
```

Start from `addons/mist_kit/examples/minimal/minimal.tscn` (a carpet around a post, a walker) or `examples/roaming/roaming.tscn` (banks over a big field, the window following the walker, a mask). The tall mist: `examples/banks/banks.tscn`.

## What goes where

| Kit | Game |
|---|---|
| The simulation, the draw, the ground read, the window that follows, the banks, the mask's format and brush | Where the mist lies (its mask), how high and thick, its banks |
| `MistStirrer3D`, `stir`, `play`, `MistPush` and presets | Which bodies stir it, which attacks and spells play which effect, its own effects (`.tres`) |
| `wind` | The game's wind, written each frame |
| `sim_texture()` | Its own shaders that read where the mist is |

## Done when

- The field shows no warnings; its window (in the 3D view) lies on the ground, and posts and rocks poke out.
- In play, walking opens a furrow that fills back in, the game's effects push the mist where they happen, the banks drift with the wind, and no mist lies where the mask is black.
- Over a big world, the window follows without the mist sliding, and its edge is hidden by the scene's fog.
- It looks right on the slowest target (the web build, a phone) with the cost knobs set for it.
- `godot --headless --path mistkit_lab --import`, then `godot --headless --path mistkit_lab --script res://addons/mist_kit/tests/mist_test_runner.gd` gives `MISTKIT TESTS PASS` (in the kit's repo).

## Antipatterns

- A field the size of the whole world at a high `resolution`: use `follow`.
- `FogVolume`s of your own or particle sprites to fake a reacting carpet: they do not part or fill back in, and FogVolume is Forward+ only.
- The bodies that walk through on `ground_mask`: the mist lies on their heads.
- Effects as numbers in the game's code: a `MistPush` resource.
- Reading the mist for game rules (stealth, damage): the game's own areas decide that.
