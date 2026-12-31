# External tools — which ones are useful for Godot

Index of outside programs that help make a Godot game, and of other well-known ones that do **not** apply. Each useful one has its skill, with when to offer it, its license and its limits. Aseprite and the official Blender MCP are in [assets.md](assets.md).

**Rules for all of them:**

- **Ask first.** Say what gets downloaded, how big it is and its license. Without OK: placeholder and carry on.
- They are installed **outside** the game folder. The result goes into the game (`.glb`, PNG, `.tres`), unless it is an addon.
- One per need. Two that do the same thing get in each other's way.
- A cloud service receives the user's model: say so before uploading anything.

| Need | Tool | Skill | License |
|---|---|---|---|
| Many variants of a realistic prop | Infinigen | [godot-infinigen](../godot-infinigen/SKILL.md) | BSD-3 |
| Trees and bushes that pass for a photo | TreeKit, with Blender and scans from Poly Haven | [godot-vegetation](../godot-vegetation/SKILL.md) | The scans, CC0 |
| Procedural materials and textures | Material Maker | [godot-material-maker](../godot-material-maker/SKILL.md) | MIT |
| Processing models in a batch and checking a `.glb`, without opening Blender | Blender Agent Skills | [godot-blender-skills](../godot-blender-skills/SKILL.md) | MIT |
| Catalog or AI-generated models | MCP for Blender | [godot-blender-mcp](../godot-blender-mcp/SKILL.md) | GPL-3.0 |
| A skeleton and weights for a mesh | SkinTokens, UniRig | [godot-unirig](../godot-unirig/SKILL.md) | MIT |
| Levels of detail, a `.glb` that does not open | meshoptimizer, gltfpack | [godot-meshoptimizer](../godot-meshoptimizer/SKILL.md) | MIT |
| Ghost collisions, liquids, the same physics on every machine | Godot Rapier | [godot-rapier](../godot-rapier/SKILL.md) | MIT |
| A well-known shader function | LYGIA | [godot-lygia](../godot-lygia/SKILL.md) | **Noncommercial** unless you sponsor |
| The trailer | HyperFrames | [godot-hyperframes](../godot-hyperframes/SKILL.md) | Apache-2.0 |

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
| Genesis | Simulation for robotics | Godot's physics, or [godot-rapier](../godot-rapier/SKILL.md) |
