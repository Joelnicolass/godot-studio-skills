---
description: "Hair and fur (HairKit addon): hair cards laid on a character by a Blender script, strand textures from a few numbers, card, physical and toon hair shaders with no sorting, fur shells over any mesh with UVs, and locks that swing on spring bones with wind."
---

Add **hair or fur** to the **game's Godot project** with the HairKit addon:
- hair cards on each character that needs hair (laid by the kit's Blender script, from another app, or a few `HairCardMesh`), with brows and lashes if asked;
- a material per look from the kit's presets, saved as the game's own `.tres` when tuned;
- a `HairLocks3D` under each skeleton with locks, its collisions, and the game's wind and shakes passed to it;
- a `HairShells3D` on each mesh that grows fur.

Then the person plays and watches; the agent builds and explains.

This is **not** the head or body model, cloth, the animation, or what the hair means for the game.

Load: `godot-hair-kit`, `godot-composition-first`.

If `addons/hair_kit/` is missing:

```bash
./install.sh --addon /ABS/GODOT_ROOT hair_kit
```

Enable **HairKit**. If `godot-studio-workflow` is loaded: orchestrator → tree (this chat if it is 1–3 files; otherwise `studio-tech-lead`) → OK → `studio-developer`. No extra subagent.

## 1. Scope

If missing, ask in one batch:

1. Which characters (or creatures, props) get hair or fur, and how close the camera gets to them.
2. The style of each: long and loose, a bob, bangs, a ponytail, an afro, a braid, brows and lashes, stubble, fur; and the look: realistic (cards or physical), anime or toon. A reference helps.
3. The colours: natural (blonde, brown, black, ginger, grey) or dyed.
4. Where the models come from: Blender (the kit's script lays the cards; ask before using a Blender MCP), another app with hair already (its bones' names), or a mesh that only needs fur.
5. Motion: should it swing, blow in the game's wind, react to hits or jumps? What it must not pass through (shoulders, a collar, a hat).
6. The renderer and platforms (Compatibility and the web, Forward+, Mobile; TAA or FSR 2 on?).

## 2. Plan

Show the file tree before touching the game (`[+]` new, `[~]` changed, `[-]` deleted), for example:

```
[~] project.godot                                  # HairKit plugin
[~] art/hero/hero.blend                            # group Scalp; hair_cards.py --style lank,brows,lashes
[~] art/hero/hero.glb                              # exported with the hair and its lock bones
[+] characters/hero/hero_hair.tres                 # from presets/materials/physical_brown.tres, tuned
[~] characters/hero/hero.tscn                      # Material Override on Hair, Brows, Lashes; HairLocks3D + collisions
[~] characters/hero/hero.gd                        # %HairLocks3D.shake() when hit
[~] world/weather.gd                               # passes its wind to each HairLocks3D
[~] creatures/wolf/wolf.tscn                       # HairShells3D under the body, fur_short
```

Start from `addons/hair_kit/examples/minimal/minimal.tscn`.

## 3. Implement

Follow [godot-hair-kit](../skills/godot-hair-kit/SKILL.md) and `addons/hair_kit/README.md`.

- Cards: run `blender/hair_cards.py` on the character (`--head`, `--armature`, `--style`, `--seed`, `--out`), or check another app's cards against the README's card contract.
- A preset on each hair mesh's **Material Override**; tuned looks saved as the game's `.tres`.
- `HairLocks3D` under the `Skeleton3D` with its collisions on their bones; the game's wind into `wind`, `shake()` on hits.
- `HairShells3D` under each furry mesh, a `fur_*` material, the parent's material at the fur's root colour.
- Tell the person how to check it: open the character, select `HairLocks3D` (it names the locks it found) and press **Shake**; then play and turn the character, hit it, change the wind.

## 4. Done when

- No `HairLocks3D` or `HairShells3D` shows warnings; the materials show in the editor.
- In play the hair swings and settles, keeps out of the head and shoulders, blows with the wind; no flicker, no hair fading far away, no steps along the hairline.
- No game rules inside `addons/hair_kit`.

## Anti-patterns

- Alpha Blend on a whole head of cards.
- Hand-painted strand textures when a `HairStrands` bakes them.
- The hair's numbers in the game's code instead of a `.tres`.
- Spring bones set up one chain at a time.
