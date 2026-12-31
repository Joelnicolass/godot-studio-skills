---
name: godot-infinigen
description: >-
  Generates procedural 3D models for Godot 4 with Infinigen (Princeton, on top
  of Blender): rocks, furniture, lamps, doors, windows, vases, landforms and
  furnished rooms, each one different for each seed, and turns them into a
  light .glb with its textures. Use when a 3D game needs many variants of a
  realistic prop, an interior to fill, rocks that do not repeat, or when the
  user names Infinigen. Ask before installing or generating; ask for
  references. Not for pixel art, stylized low poly, leafy trees or characters,
  and it does not run inside the game.
---

# Godot — procedural models (Infinigen)

[Infinigen](https://github.com/princeton-vl/infinigen) generates realistic 3D objects and scenes with code, on top of Blender. The same seed gives the same object; another seed, another variant. It is an **authoring tool**, like Blender or Material Maker: it runs on the developer's machine and `.glb` files go into the game. BSD-3 license.

It is made for computer vision research, not for games: its meshes are huge and its materials are Blender nodes that Godot cannot read. So everything goes through [to_glb.py](to_glb.py), a Blender script in this skill's folder: it cuts the triangles and bakes the textures.

Placing the models in the world: [godot-prop-kit](../godot-prop-kit/SKILL.md). Repeating surfaces (floor, wall): [godot-material-maker](../godot-material-maker/SKILL.md). Other tools: [tools.md](../godot-composition-first/tools.md).

## When to offer it

| Good for | Not for |
|---|---|
| Ten different rocks for a field | A pixel, low poly or cartoon look |
| Realistic furniture, lamps, doors and vases | A single prop with its own design: Blender |
| The pieces of a room to look at and pick from | Trees and plants with leaves: cutting the triangles breaks them. They go with [godot-vegetation](../godot-vegetation/SKILL.md) |
| A distant landform (mountain, canyon) as a mesh | Terrain you walk on and edit (mud, snow or sand with footprints: [GroundKit](../godot-ground-kit/SKILL.md)); a world generated while playing |
| | Glass, water, characters, anything with bones |

## Before (mandatory)

1. Ask: procedural models with Infinigen, the user's own models, Blender, or a placeholder for now?
2. Ask for references, the real size in meters, how many variants, and the triangle and texture budget.
3. Say what gets downloaded: about 340 MB from PyPI (Blender as a Python module, `bpy` 4.2, is most of it) plus Python 3.11 if it is missing. `to_glb.py` also needs Blender 4.2 or newer.
4. Without OK: `PlaceholderMesh` or a box, and keep coding.

## Install (only with OK)

Outside the game folder, in its own environment. Pin the version: 2 is still a preview and its names change between releases.

```bash
uv venv --python 3.11
uv pip install "infinigen==2.0.0a5"
uv run --no-project infinigen --list Object
```

`--list` with no category shows everything; the useful ones are `Object`, `Scene` and `Material`.

## Flow

1. **Generate one seed and look at it.** The sample render lands in the `--output` folder, next to `scene.blend`:

   ```bash
   uv run --no-project infinigen boulder_rock_rand object_demo render_cycles \
     --seed 1 -r 256 256 -s 64 \
     --displacement_mode REALIZE_MESH --save_blend --output out/rock_1
   ```

   - `REALIZE_MESH` moves the material's relief into the mesh. Without it the silhouette stays smooth and rocks look like balls. It only acts if the chain has a render, so do not drop `render_cycles`.
   - Change `--seed` for another variant. One first, the batch later: one at a time, since each one takes a lot of memory.
2. **Pick the seeds with the user**, looking at the renders.
3. **Turn it into a `.glb`.** Names first: the scene also has the backdrop and a scale sphere.

   ```bash
   blender -b out/rock_1/scene.blend --python /PATH/TO/THIS/SKILL/to_glb.py -- --list
   blender -b out/rock_1/scene.blend --python /PATH/TO/THIS/SKILL/to_glb.py -- \
     --objects NAME --tris 3000 --size 1024 --out /ABS/GODOT_ROOT/props/rock/rock_1.glb
   ```

   | Option | What it does |
   |---|---|
   | `--objects A B` | The objects to take; several are joined into one mesh |
   | `--tris` | Triangle cap (5000). A small rock, 500 to 1500; a piece of furniture, 2000 to 8000 |
   | `--size` | Texture side (1024) |
   | `--levels` | Cap on the original's subdivision (3): lower it if memory runs out |
   | `--cage` | Bake reach, as a part of the size (0.03): raise it if there are black spots, lower it if one face takes another's color |

   Out comes one mesh with one material (color, roughness, metallic, normals), resting on the floor, with its origin at the center of the base. The `.blend` is not modified.
4. **In Godot:** the `.glb` in the entity's folder. Godot builds the levels of detail on import. The material, outside: **Advanced…** › Materials › **Use External** with a `_material.tres`. The collision, a simple shape (convex or box), not the mesh.
5. **Write the recipe down** next to the `.glb` (`rock_1.txt`: version, generator, seed and both commands). That is enough to redo it; the `.blend` is heavy and stays out of the repo.

`to_glb.py` works with any procedural `.blend`, not only Infinigen's.

## Version 1: nature

Corals, shells, cacti, fruit, critters and fish are only in the version 1 generators (`infinigen_examples.generate_individual_assets`). They need extra dependencies, and some are compiled on your machine. Offer it only if the user wants exactly that, and follow the repo's [installation guide](https://github.com/princeton-vl/infinigen/blob/main/docs/source/Installation.md).

```bash
python -m infinigen_examples.generate_individual_assets \
  --output_folder out/shell -f ConchFactory -n 1 --render none --save_blend
```

Its exporter (`--export fbx`, `obj`, `usdc`) does not write glTF or cut the triangles: use `to_glb.py` with the `.blend`.

## What has been checked

`to_glb.py` was tested with Blender 5.2.1 and Godot 4.8 on procedural scenes built for that: sizes, textures, levels of detail, and the same look as the original. The Infinigen commands come from the 2.0.0a5 source; if one fails, look at `--help` and `--list` before trying variations.

## Anti-patterns

- Generating a batch before the user has seen a single sample.
- Putting the FBX, OBJ or `.blend` in the game as it comes out: hundreds of thousands of triangles per rock.
- A whole room in one `.glb`: each piece of furniture is its own scene, and the room is put together in Godot.
- The documentation's `export_usd`: it is on the repo's main branch, not in the published version, and Godot does not import USD.
- Infinigen as a dependency of the game or of CI.
- Three styles in one scene: a photorealistic rock next to a cartoon character.
