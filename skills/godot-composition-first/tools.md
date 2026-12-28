# External tools — which ones are useful for Godot

Outside programs that help make a Godot game, and other well-known ones that do **not** apply, with what Godot already has instead. Aseprite, the official Blender MCP and Material Maker are in [assets.md](assets.md).

**Rules for all of them:**

- **Ask first.** Say what gets downloaded, how big it is and its license. Without OK: placeholder and carry on.
- They are installed **outside** the game folder. The result goes into the game (`.glb`, PNG, `.tres`), unless it is an addon.
- One per need. Two that do the same thing get in each other's way.
- A cloud service receives the user's model: say so before uploading anything.

| Need | Tool | License |
|---|---|---|
| Many variants of a realistic prop | [Infinigen](https://github.com/princeton-vl/infinigen), skill [godot-infinigen](../godot-infinigen/SKILL.md) | BSD-3 |
| Modeling with the agent, without opening Blender | [Blender Agent Skills](#blender-with-the-agent) | MIT |
| Bringing catalog models into Blender | [MCP for Blender](#blender-with-the-agent) | GPL-3.0 |
| A skeleton and weights for a mesh | [SkinTokens / UniRig](#skeletons-skintokens-and-unirig) | MIT |
| A compressed `.glb` Godot will not open | [gltfpack](#heavy-meshes-meshoptimizer) | MIT |
| The same physics across platforms, liquids, ghost collisions | [Godot Rapier](#physics-godot-rapier) | MIT |
| A well-known shader function | [LYGIA](#shaders-lygia) | **Noncommercial** unless you sponsor |
| Editing the trailer | [HyperFrames](#the-trailer) | Apache-2.0 |

## Blender with the agent

The first one to offer is still the **official MCP** ([assets.md](assets.md)). These two complement it:

- **[Blender Agent Skills](https://github.com/EL4CTEO/blender-skills)** (EL4CTEO): 28 skills and 45 tools that run Blender in the background, with no MCP and no window. Needs Blender 5.2 LTS or 5.3 and Python 3.9+. Useful for batches, for measuring a mesh and for checking an export: it has a `godot` preset and reopens the `.glb` to compare it.
  - Claude Code: `/plugin marketplace add EL4CTEO/blender-skills` and `/plugin install blender-agent-skills@blender-agent-skills`.
  - Cursor: `npx @el4cteo/blender-skills --project . --agent cursor --skills blender-core,blender-export-pipelines,blender-game-optimization,blender-asset-qa`. Pick the ones you need: all 28 take up context.
- **[MCP for Blender](https://github.com/ahujasid/mcp-for-blender)** (community, formerly `blender-mcp`): besides modeling, it brings in models from Poly Haven, Sketchfab and Poly Pizza and generates them with AI services. Use it **instead of** the official one, not alongside: both listen on port 9876 and speak different protocols. Install it with `uvx mcp-for-blender setup`, which adds its entry to the configuration of the clients you pick and leaves a `.bak` copy. Each model has its own license: note it next to the file. Content telemetry is off by default; `DISABLE_TELEMETRY=true` also turns off the usage record.

There is another package with a similar name, [arjun988/blender-skills](https://github.com/arjun988/blender-skills) (95 skills for styles and genres). It needs the community MCP and fills up the skill list: only if the user asks for it, with `--pack lite`.

All of them run AI-generated Python on the scene, with no sandbox: work on a copy.

## Skeletons: SkinTokens and UniRig

They add bones and weights to a mesh with no skeleton: an animal, a monster, a character. [SkinTokens](https://github.com/VAST-AI-Research/SkinTokens) is the successor to [UniRig](https://github.com/VAST-AI-Research/UniRig), by the same authors, and the one to use.

- **They need an NVIDIA card**: 14 GB of memory for SkinTokens, 8 GB for UniRig. They do not run on a Mac. That leaves its [web demo](https://huggingface.co/spaces/VAST-AI/SkinTokens), which uploads the model to a third party: ask.
- With a card: `python demo.py --input dragon.glb --output dragon_rig.glb --use_transfer` (`--use_transfer` keeps the textures and the scale). If the mesh already has bones and lacks weights, `--use_skeleton`.
- **Look at the result in Blender** before animating: bend elbows, tail and wings. A missing bone is fixed there.
- **In Godot**, to use another humanoid's animations: in the import, **Advanced…** › the `Skeleton3D` › Retarget › **Bone Map**, with `SkeletonProfileHumanoid`. Generated bones have no standard names, so they are assigned by hand.
- An ordinary humanoid without an NVIDIA card: **Rigify**, which ships with Blender.

## Heavy meshes: meshoptimizer

**It is already in Godot.** The importer uses it to build each mesh's levels of detail (**Generate LODs**, on by default). There is nothing to install and nothing to simplify by hand to make a distant model cheaper.

What does happen is the opposite: a `.glb` prepared for the web **does not open**. Godot 4.8 does not read `KHR_mesh_quantization` or `EXT_meshopt_compression`, and [gltfpack](https://github.com/zeux/meshoptimizer/tree/master/gltf) (meshoptimizer's tool) writes the first one by default. The error says so: `required extension 'EXT_meshopt_compression' is not supported`.

- If you can, download the uncompressed original.
- If not, convert it: `gltfpack -i web.glb -o godot.glb -noq -kn -km`. `-noq` removes the quantization, `-kn` and `-km` keep the node and material names. No `-c`, `-cc` or `-mi`.
- When exporting for Godot from any program: no Draco, no meshopt, no quantization. It does read WebP and KTX2 textures.

## Physics: Godot Rapier

[Godot Rapier](https://godot.rapier.rs) swaps the project's physics engine for [Rapier](https://github.com/dimforge/rapier), in 2D, in 3D or in both. Your nodes and your code stay the same. 0.36.2 is the first version with Godot 4.8 support. It runs on desktop, phones and the web.

**Offer it only if one of these problems shows up:**

- A 2D character that catches on the seam between two tiles (ghost collisions), or stacks of boxes that shake.
- Water or another liquid with particles that collide (`Fluid2D`, `Fluid3D`).
- Saving and going back to an exact physics state (rewind, rollback).
- The same simulation on different machines: Godot's physics [is not deterministic](https://docs.godotengine.org/en/stable/tutorials/physics/physics_introduction.html), with any of its built-in engines. This covers the physics, not your game: animations, scripts and node order are still up to you. Test bench: [godot-determinism](../godot-determinism/SKILL.md).

**Before switching:**

- There is no `SoftBody3D`. There are no one-sided collisions: if A scans B's layer, both collide even if B does not scan A's. 3D is less mature than 2D.
- It changes **all** the physics: jumps, friction and bounces feel different. Try it on a branch, with the game already playable.
- It is heavy: the 2D addon is about 110 MB and the 3D one 125 MB, with every platform.

Install it from the editor's **Asset Store** tab (*Rapier Physics 2D* or *3D*) and pick it in Project Settings › Physics › 2D or 3D › **Physics Engine** (with **Advanced Settings**).

## Shaders: LYGIA

[LYGIA](https://github.com/patriciogonzalezvivo/lygia) is a library of shader functions (noise, color, SDF, lighting). Look in Godot Shaders first, and check whether a kit already has the function.

- **The license decides.** It is free for noncommercial use; a game that is sold needs the sponsor license. Some functions carry their own in the file's `license:` field (`snoise`, for example, is MIT). The ones it includes may not have one: check them all.
- **It cannot be included as is.** Godot does not take a `.glsl` in `#include`. Copy the function and the ones it includes as `.gdshaderinc`, with the `#include` paths changed. That way it compiles in Godot 4.8 (tested with `snoise`). The shader that uses it is still a pass.

## The trailer

Godot records on its own, frame by frame and without stutter even if the scene runs slowly: `godot --path . --write-movie out/trailer.avi --fixed-fps 60 res://trailer/shot_1.tscn`. To edit the shots with titles and music, [HyperFrames](https://github.com/heygen-com/hyperframes) builds the video from HTML and outputs an MP4 (`npx hyperframes init`, Node 22.19+ and FFmpeg). It goes in its own folder, outside the game.

## The ones that do not apply

They are for the web, for another engine or for another trade. If the user names one, this is what Godot uses instead:

| Tool | Why not | In Godot |
|---|---|---|
| three.quarks | three.js particles | `GPUParticles2D` / `3D`, skill [godot-juicy](../godot-juicy/SKILL.md) |
| Postprocessing (pmndrs) | three.js effects | PostKit ([godot-post-kit](../godot-post-kit/SKILL.md)) and FilterKit ([godot-filter-kit](../godot-filter-kit/SKILL.md)) |
| three-gpu-pathtracer | three.js rendering | Still images: Cycles, in Blender. Baked light: `LightmapGI` |
| Tone.js | Browser audio | `AudioStreamInteractive` and `AudioStreamSynchronized` (layered music), `AudioStreamGenerator` (sound from code) |
| GSAP | Web page animation | `Tween` and `AnimationPlayer`, skill [godot-animation](../godot-animation/SKILL.md) |
| Lottie | Godot does not import it, and the addons out there are unmaintained demos | `AnimationPlayer` on the UI, or the clip exported as a spritesheet |
| CesiumJS | Real maps in the browser | [3D Tiles for Godot](https://github.com/Battle-Road-Labs/3D-Tiles-For-Godot), only for a game on the real Earth; last release in 2025, for Windows and Linux |
| Unreal MCP | Drives another engine | AgentKit, skill [godot-agent-kit](../godot-agent-kit/SKILL.md) |
| Genesis | Simulation for robotics | Godot's physics, or Rapier |
