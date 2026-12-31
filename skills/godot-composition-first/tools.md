# Herramientas externas — cuáles sirven para Godot

Índice de programas de afuera que ayudan a hacer un juego de Godot, y de otros muy nombrados que **no** aplican. Cada una que sirve tiene su skill, con cuándo ofrecerla, su licencia y sus límites. Aseprite y el MCP oficial de Blender están en [assets.md](assets.md).

**Reglas para todas:**

- **Preguntá primero.** Decí qué se descarga, cuánto pesa y su licencia. Sin OK: placeholder y seguí.
- Se instalan **fuera** de la carpeta del juego. Al juego entra el resultado (`.glb`, PNG, `.tres`), salvo un addon.
- Una por necesidad. Dos que hacen lo mismo se pisan.
- Un servicio en la nube recibe el modelo del usuario: decilo antes de subir nada.

| Necesidad | Herramienta | Skill | Licencia |
|---|---|---|---|
| Muchas variantes de un prop realista | Infinigen | [godot-infinigen](../godot-infinigen/SKILL.md) | BSD-3 |
| Árboles y arbustos que pasen por una foto | TreeKit, con Blender y escaneos de Poly Haven | [godot-vegetation](../godot-vegetation/SKILL.md) | CC0 los escaneos |
| Materiales y texturas procedurales | Material Maker | [godot-material-maker](../godot-material-maker/SKILL.md) | MIT |
| Procesar modelos en lote y comprobar un `.glb`, sin abrir Blender | Blender Agent Skills | [godot-blender-skills](../godot-blender-skills/SKILL.md) | MIT |
| Modelos de catálogo o generados con IA | MCP for Blender | [godot-blender-mcp](../godot-blender-mcp/SKILL.md) | GPL-3.0 |
| Esqueleto y pesos para una malla | SkinTokens, UniRig | [godot-unirig](../godot-unirig/SKILL.md) | MIT |
| Niveles de detalle, un `.glb` que no abre | meshoptimizer, gltfpack | [godot-meshoptimizer](../godot-meshoptimizer/SKILL.md) | MIT |
| Choques fantasma, líquidos, física igual entre máquinas | Godot Rapier | [godot-rapier](../godot-rapier/SKILL.md) | MIT |
| Una función de shader conocida | LYGIA | [godot-lygia](../godot-lygia/SKILL.md) | **No comercial** salvo patrocinio |
| El tráiler | HyperFrames | [godot-hyperframes](../godot-hyperframes/SKILL.md) | Apache-2.0 |

## Las que no aplican

Son de la web, de otro motor o de otro oficio. Si el usuario las nombra, esto es lo que Godot usa en su lugar:

| Herramienta | Por qué no | En Godot |
|---|---|---|
| three.quarks | Partículas de three.js | `GPUParticles2D` / `3D`, skill [godot-juicy](../godot-juicy/SKILL.md) |
| Postprocessing (pmndrs) | Efectos de three.js | PostKit ([godot-post-kit](../godot-post-kit/SKILL.md)) y FilterKit ([godot-filter-kit](../godot-filter-kit/SKILL.md)) |
| three-gpu-pathtracer | Render de three.js | Imágenes fijas: Cycles, en Blender. Luz horneada: `LightmapGI` |
| Tone.js | Audio del navegador | `AudioStreamInteractive` y `AudioStreamSynchronized` (música por capas), `AudioStreamGenerator` (sonido por código) |
| GSAP | Animaciones de páginas web | `Tween` y `AnimationPlayer`, skill [godot-animation](../godot-animation/SKILL.md) |
| Lottie | Godot no lo importa, y los addons que hay son demos sin mantener | `AnimationPlayer` sobre la UI, o el clip exportado como spritesheet |
| CesiumJS | Mapas reales en el navegador | [3D Tiles for Godot](https://github.com/Battle-Road-Labs/3D-Tiles-For-Godot), solo para un juego sobre la Tierra real; última entrega de 2025, para Windows y Linux |
| Unreal MCP | Maneja otro motor | AgentKit, skill [godot-agent-kit](../godot-agent-kit/SKILL.md) |
| Genesis | Simulación para robótica | La física de Godot, o [godot-rapier](../godot-rapier/SKILL.md) |
