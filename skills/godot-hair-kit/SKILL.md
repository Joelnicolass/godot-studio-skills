---
name: godot-hair-kit
description: >-
  Hair and fur for 3D characters in a Godot 4 game with the HairKit addon:
  hair cards (ribbons painted with many strands, the way games draw hair)
  laid on any character by the kit's Blender script with the bones that
  swing them, or made in Godot (HairCardMesh); strand textures painted from
  a few numbers (straight, wavy, curly, coily, clumped, a braid, brows,
  lashes, stubble) and baked in the editor (HairStrands); card shaders that
  need no sorting in every renderer and on the web (Kajiya-Kay, physical
  hair coloured by melanin and lit by Marschner's lobes, toon hair with an
  angel ring and an outline, soft-edged ones for brows and lashes); fur
  shells over any mesh with UVs, skinned or not (HairShells3D); locks that
  swing on spring bones, keep out of the head and shoulders and blow in a
  wind with gusts (HairLocks3D). Use when the user wants hair, a hairstyle, hair
  cards, a ponytail, a braid, an afro, bangs, brows, lashes, a beard's
  stubble, fur, a pelt, a furry animal, velvet, hair that moves or blows in
  the wind, anime or toon hair, dyed or grey hair, or /add-hair. Not the
  head or body model, cloth, the animation, nor what the hair means for the
  game.
---

# Godot — hair and fur (HairKit)

Addon `addons/hair_kit/` in the **game's** project. Reference: `addons/hair_kit/README.md`.

If the addon is missing:

```bash
./install.sh --addon /path/to/godot-project hair_kit
```

Enable the **HairKit** plugin (selecting a HairLocks3D finds its locks again, selecting a HairShells3D remakes its copies; the classes and their buttons work without it). The Blender script is `addons/hair_kit/blender/hair_cards.py` (Blender 4.2+). Scoped request: `/add-hair`. Composition: [godot-composition-first](../godot-composition-first/SKILL.md); models through Blender: ask before using a Blender MCP, as that skill says.

## Rules

- **Cards, not strands.** A head of hair is a few hundred cards in layers, each painted with many strands. Lay them with the kit's Blender script (`--style lank,bob,bangs,ponytail,afro,braid,brows,lashes`) or bring cards from any app with the same UVs (u across one atlas column, v from the root to the tip), tangents across and, optionally, vertex colours (R a value per card, G how far out its layer is).
- **A preset first, then its numbers.** Hair, brows and lashes each take a material from `presets/materials/` on their **Material Override**; the game's own look is a copy saved as the game's `.tres`, never numbers in code. Brows and lashes take a soft one (`*_soft_face`, `toon_face`).
- **Real hair colours from melanin.** With `hair_physical`, any natural colour is `melanin` and `redness`; a dye, grey strands and lighter tips are `dye`, `grey`, `tip_lighten`, not a new texture.
- **The edge matches the renderer.** `Dither Still` (the default) with no TAA, `Dither Moving` with TAA or FSR 2, `Cut` for toon or far away. Blended (soft) cards only where they are few and close to the skin.
- **The glow from behind needs shadows.** A rim light behind the character, with shadows on; without them the back light lights the whole head.
- **Locks are bones.** The script adds chains `Hair00.0`, `Hair00.1`… under the head bone; another app's rig works with any prefix. A `HairLocks3D` under the `Skeleton3D` finds them; collision spheres and capsules under it for the head, the neck and the shoulders, each on its bone.
- **Motion from the game through two calls.** `locks.wind = Vector3(...)` from the game's wind, `locks.shake(strength)` on a hit or a jump. The kit names no other system.
- **Fur is shells.** A `HairShells3D` under the mesh, a `fur_*` material; the parent's own material is the skin between the strands (the fur's root colour). Fewer `shells` on small or far things.
- **Strand textures from numbers.** A `HairStrands` with `HairStrandKind` columns and **Bake**: no hand-painted strand texture unless the game has one. The same `rng_seed`, the same atlas.
- **The same hair every run.** The script's `--seed`, the atlas's `rng_seed`, the locks' `rng_seed` (or the match's `rng`).
- **No kit depends on another.** The game passes the wind and the shakes.

## Tree

```
Hero (CharacterBody3D, hero.gd)                    # calls %HairLocks3D.shake() when hit
└── Model (hero.glb, Editable Children)
    └── Rig
        └── Skeleton3D
            ├── Body
            ├── Hair                                # Material Override: hero_hair.tres (from physical_brown)
            ├── Brows, Lashes                       # Material Override: physical_soft_face.tres
            └── HairLocks3D                         # prefix = "Hair"
                ├── Head (SpringBoneCollisionSphere3D)
                └── Shoulders (SpringBoneCollisionCapsule3D)
```

Start from `addons/hair_kit/examples/minimal/minimal.tscn` (a chibi with long hair, five looks) and `examples/gallery/gallery.tscn` (every style, fur, every card shape).

## What goes where

| Kit | Game |
|---|---|
| Strand atlases and their baking, cards (`HairCardMesh`, the Blender script), the hair and fur shaders, swinging the locks, wind and shakes, fur shells | The character model and its `Scalp` group, which style and which look, the game's own materials (`.tres`), where the wind comes from, when to shake |
| Presets (kinds, atlases, materials) | Its own looks and atlases (`.tres`) |

## Done when

- The hair, brows and lashes show their materials in the editor; no `HairLocks3D` or `HairShells3D` shows a warning; the locks' `found` names the locks.
- **Shake** in the inspector tosses the hair in the 3D view; in play the hair lags behind the head and settles, stays out of the head and shoulders, and blows with the wind.
- The look holds in the game's renderer (and on the web if it ships there): no flicker, no hair fading away at a distance, a hairline without steps.
- `godot --headless --path hairkit_lab --script res://addons/hair_kit/tests/hair_test_runner.gd` gives `HAIRKIT TESTS PASS` (in the kit's repo).

## Antipatterns

- Alpha Blend on a whole head of cards (it blinks: blended cards sort by mesh).
- One tube per strand, or thousands of cards for a background character.
- A strand texture painted by hand when a few numbers make it.
- The wind or the shakes written into the kit, or the hair's numbers in code.
- Spring bones set up by hand, one chain at a time, all alike.
- A back light with no shadows on hair (the whole head glows).
