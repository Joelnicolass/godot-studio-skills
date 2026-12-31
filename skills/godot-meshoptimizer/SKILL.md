---
name: godot-meshoptimizer
description: >-
  Levels of detail and heavy meshes in Godot 4: what the importer already does
  with meshoptimizer, how to tune it, and how to open a .glb compressed for the
  web that Godot rejects (EXT_meshopt_compression, KHR_mesh_quantization,
  Draco) with gltfpack. Use when a .glb does not import because of a missing
  extension, a model has too many triangles, detail pops, or the user names
  meshoptimizer or gltfpack.
---

# Godot — heavy meshes (meshoptimizer)

[meshoptimizer](https://github.com/zeux/meshoptimizer) (MIT) orders, simplifies and compresses meshes. **Godot already has it**: the importer uses it to build the levels of detail (LOD). There is nothing to install for that.

## What Godot already does

When importing a `.glb`, `.blend` or `.fbx`, **Generate LODs** (on by default) stores versions of each mesh with fewer triangles, and the engine picks one by its size on screen.

| I want | Where |
|---|---|
| Everything to switch level earlier or later | Project Settings › Rendering › Mesh LOD › LOD Change › **Threshold Pixels** (1 by default; higher, less detail) |
| **One** object to keep or lose detail | The node's **LOD Bias** (above 1 keeps, below 1 loses) |
| To turn it off on a mesh that breaks | **Advanced…** in the import › the mesh › Generate LODs |
| A distant object not to be drawn | The node's **Visibility Range** |

- It cuts triangles, **not draw calls**. A hundred loose rocks are still a hundred: for that, [godot-prop-kit](../godot-prop-kit/SKILL.md).
- Thousands of distant models, in Forward+: photos instead of meshes, [godot-impostor-kit](../godot-impostor-kit/SKILL.md).
- A mesh built from code has no levels. Build it with `ImporterMesh`, `generate_lods(60.0, 25.0, [])` and `get_mesh()`.
- The editor shows which level it uses: the 3D view's menu › **Display Wireframe**.

## A `.glb` that does not open

```
glTF: Can't import file 'rock', required extension 'EXT_meshopt_compression' is not supported.
```

The file was prepared for the web. Godot 4.8 does not read these extensions:

| Extension | Where it comes from | Fix |
|---|---|---|
| `KHR_mesh_quantization` | gltfpack, by default | gltfpack with `-noq` |
| `EXT_meshopt_compression` | gltfpack with `-c` or `-cc`, other programs' web preset | gltfpack with `-noq` |
| `KHR_draco_mesh_compression` | Blender with **Compression** on, gltf-transform | gltfpack does not read it: open it in Blender and export it uncompressed |

It does read WebP and KTX2 textures.

**First, look for the uncompressed original.** If there is none, with OK, download gltfpack from the [meshoptimizer releases](https://github.com/zeux/meshoptimizer/releases) and convert it:

```bash
gltfpack -i web.glb -o godot.glb -noq -kn -km
```

- `-noq`: no quantization. This is what makes it readable for Godot.
- `-kn` and `-km`: keep the node and material names. Without them, it merges meshes and materials.
- Do not add `-c`, `-cc`, `-cz` or `-mi`.

Compression loses precision, and converting does not bring it back.

## A model with too many triangles

Levels of detail are not enough if it is already too much up close. Cut it down before importing:

- Quick: the same command with `-si 0.3` leaves about 30% of the triangles. Look at the silhouette and the UV seams.
- Better: a light mesh with the heavy one's normals baked in. The script in [godot-infinigen](../godot-infinigen/SKILL.md) does it with any `.blend`.
- A crown made of cards of leaves is not simplified: its leaves fall off. Far away it goes as photos (skill [godot-impostor-kit](../godot-impostor-kit/SKILL.md)), and a light tree is made that way from the start (skill [godot-vegetation](../godot-vegetation/SKILL.md)).

## Anti-patterns

- Making `_LOD1`, `_LOD2` by hand for a prop: Godot already builds them.
- Running every model through gltfpack "to optimize": the importer rebuilds the mesh anyway.
- Exporting for Godot with compression so the repo is smaller: use Git LFS.

The list of extensions was checked in Godot 4.8. The gltfpack command comes from its documentation.
