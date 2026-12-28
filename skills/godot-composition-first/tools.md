# Herramientas externas — cuáles sirven para Godot

Programas de afuera que ayudan a hacer un juego de Godot, y otros muy nombrados que **no** aplican, con lo que Godot ya trae en su lugar. Aseprite, el MCP oficial de Blender y Material Maker están en [assets.md](assets.md).

**Reglas para todas:**

- **Preguntá primero.** Decí qué se descarga, cuánto pesa y su licencia. Sin OK: placeholder y seguí.
- Se instalan **fuera** de la carpeta del juego. Al juego entra el resultado (`.glb`, PNG, `.tres`), salvo un addon.
- Una por necesidad. Dos que hacen lo mismo se pisan.
- Un servicio en la nube recibe el modelo del usuario: decilo antes de subir nada.

| Necesidad | Herramienta | Licencia |
|---|---|---|
| Muchas variantes de un prop realista | [Infinigen](https://github.com/princeton-vl/infinigen), skill [godot-infinigen](../godot-infinigen/SKILL.md) | BSD-3 |
| Modelar con el agente, sin abrir Blender | [Blender Agent Skills](#blender-con-el-agente) | MIT |
| Traer modelos de catálogos a Blender | [MCP for Blender](#blender-con-el-agente) | GPL-3.0 |
| Esqueleto y pesos para una malla | [SkinTokens / UniRig](#esqueletos-skintokens-y-unirig) | MIT |
| Un `.glb` comprimido que Godot no abre | [gltfpack](#mallas-pesadas-meshoptimizer) | MIT |
| Física igual entre plataformas, líquidos, choques fantasma | [Godot Rapier](#física-godot-rapier) | MIT |
| Una función de shader conocida | [LYGIA](#shaders-lygia) | **No comercial** salvo patrocinio |
| Montar el tráiler | [HyperFrames](#el-tráiler) | Apache-2.0 |

## Blender con el agente

El primero a ofrecer sigue siendo el **MCP oficial** ([assets.md](assets.md)). Estos dos lo complementan:

- **[Blender Agent Skills](https://github.com/EL4CTEO/blender-skills)** (EL4CTEO): 28 skills y 45 herramientas que corren Blender en segundo plano, sin MCP y sin ventana. Pide Blender 5.2 LTS o 5.3 y Python 3.9+. Útil para lotes, para medir una malla y para comprobar un export: trae el preset `godot` y vuelve a abrir el `.glb` para compararlo.
  - Claude Code: `/plugin marketplace add EL4CTEO/blender-skills` y `/plugin install blender-agent-skills@blender-agent-skills`.
  - Cursor: `npx @el4cteo/blender-skills --project . --agent cursor --skills blender-core,blender-export-pipelines,blender-game-optimization,blender-asset-qa`. Elegí las que hagan falta: las 28 ocupan contexto.
- **[MCP for Blender](https://github.com/ahujasid/mcp-for-blender)** (de la comunidad, antes `blender-mcp`): además de modelar, trae modelos de Poly Haven, Sketchfab y Poly Pizza y los genera con servicios de IA. Usalo **en lugar** del oficial, no a la vez: los dos escuchan en el puerto 9876 y hablan protocolos distintos. Se instala con `uvx mcp-for-blender setup`, que agrega su entrada a la configuración de los clientes que elijas y deja una copia `.bak`. Cada modelo tiene su licencia: anotala junto al archivo. La telemetría del contenido viene apagada; `DISABLE_TELEMETRY=true` apaga también el registro de uso.

Hay otro paquete con nombre parecido, [arjun988/blender-skills](https://github.com/arjun988/blender-skills) (95 skills de estilos y géneros). Necesita el MCP de la comunidad y llena el listado de skills: solo si el usuario lo pide, con `--pack lite`.

Todos ejecutan Python generado por la IA sobre la escena, sin sandbox: trabajá en una copia.

## Esqueletos: SkinTokens y UniRig

Le ponen huesos y pesos a una malla sin esqueleto: un animal, un monstruo, un personaje. [SkinTokens](https://github.com/VAST-AI-Research/SkinTokens) es el sucesor de [UniRig](https://github.com/VAST-AI-Research/UniRig), de los mismos autores, y es el que conviene.

- **Piden una placa NVIDIA**: 14 GB de memoria SkinTokens, 8 GB UniRig. En una Mac no corren. Queda su [demo web](https://huggingface.co/spaces/VAST-AI/SkinTokens), que sube el modelo a un tercero: preguntá.
- Con placa: `python demo.py --input dragon.glb --output dragon_rig.glb --use_transfer` (`--use_transfer` conserva las texturas y la escala). Si la malla ya tiene huesos y le faltan pesos, `--use_skeleton`.
- **Mirá el resultado en Blender** antes de animar: doblá codos, cola y alas. Un hueso que falta se corrige ahí.
- **En Godot**, para usar animaciones de otro personaje humanoide: en el import, **Advanced…** › el `Skeleton3D` › Retarget › **Bone Map**, con `SkeletonProfileHumanoid`. Los huesos generados no traen nombres estándar, así que se asignan a mano.
- Un humanoide común sin placa NVIDIA: **Rigify**, que viene con Blender.

## Mallas pesadas: meshoptimizer

**Ya viene en Godot.** El importador lo usa para armar los niveles de detalle de cada malla (**Generate LODs**, encendido por defecto). No hay nada que instalar ni que simplificar a mano para que un modelo lejano cueste menos.

Lo que sí pasa es lo contrario: un `.glb` preparado para la web **no abre**. Godot 4.8 no lee `KHR_mesh_quantization` ni `EXT_meshopt_compression`, y [gltfpack](https://github.com/zeux/meshoptimizer/tree/master/gltf) (la herramienta de meshoptimizer) escribe la primera por defecto. El error lo dice: `required extension 'EXT_meshopt_compression' is not supported`.

- Si podés, bajá el original sin comprimir.
- Si no, convertilo: `gltfpack -i web.glb -o godot.glb -noq -kn -km`. `-noq` saca la cuantización, `-kn` y `-km` conservan los nombres de nodos y materiales. Sin `-c`, `-cc` ni `-mi`.
- Al exportar para Godot desde cualquier programa: sin Draco, sin meshopt, sin cuantización. Las texturas WebP y KTX2 sí las lee.

## Física: Godot Rapier

[Godot Rapier](https://godot.rapier.rs) cambia el motor de física del proyecto por [Rapier](https://github.com/dimforge/rapier), en 2D, en 3D o en los dos. Tus nodos y tu código siguen iguales. La 0.36.2 es la primera con soporte de Godot 4.8. Corre en escritorio, teléfonos y web.

**Ofrecelo solo si aparece uno de estos problemas:**

- Un personaje 2D que se traba en la unión de dos tiles (choques fantasma), o pilas de cajas que tiemblan.
- Agua u otro líquido con partículas que chocan (`Fluid2D`, `Fluid3D`).
- Guardar y volver a un estado exacto de la física (rebobinar, rollback).
- La misma simulación en máquinas distintas: la física de Godot [no es determinista](https://docs.godotengine.org/en/stable/tutorials/physics/physics_introduction.html), con ningún motor de los que trae. Alcanza a la física, no a tu juego: las animaciones, los scripts y el orden de los nodos siguen a tu cargo. Banco de pruebas: [godot-determinism](../godot-determinism/SKILL.md).

**Antes de cambiar:**

- No hay `SoftBody3D`. No hay choques de un solo lado: si A mira la capa de B, los dos chocan aunque B no mire la de A. El 3D está menos maduro que el 2D.
- Cambia **toda** la física: saltos, fricción y rebotes se sienten distinto. Probalo en una rama, con el juego ya jugable.
- Pesa: unos 110 MB el addon 2D y 125 MB el 3D, con todas las plataformas.

Se instala desde la pestaña **Asset Store** del editor (*Rapier Physics 2D* o *3D*) y se elige en Project Settings › Physics › 2D o 3D › **Physics Engine** (con **Advanced Settings**).

## Shaders: LYGIA

[LYGIA](https://github.com/patriciogonzalezvivo/lygia) es una biblioteca de funciones para shaders (ruido, color, SDF, iluminación). Buscá antes en Godot Shaders, y mirá si la función ya viene en un kit.

- **La licencia manda.** Es gratis para uso no comercial; un juego que se vende necesita la licencia de patrocinador. Algunas funciones traen la suya en el campo `license:` del archivo (`snoise`, por ejemplo, es MIT). Las que incluye pueden no tenerla: revisalas todas.
- **No se incluye tal cual.** Godot no acepta un `.glsl` en `#include`. Copiá la función y las que ella incluye como `.gdshaderinc`, con las rutas de los `#include` cambiadas. Así compila en Godot 4.8 (probado con `snoise`). El shader que la usa sigue siendo un pass.

## El tráiler

Godot graba solo, cuadro por cuadro y sin saltos aunque la escena vaya lenta: `godot --path . --write-movie out/trailer.avi --fixed-fps 60 res://trailer/shot_1.tscn`. Para montar las tomas con títulos y música, [HyperFrames](https://github.com/heygen-com/hyperframes) arma el video desde HTML y saca un MP4 (`npx hyperframes init`, Node 22.19+ y FFmpeg). Va en su propia carpeta, fuera del juego.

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
| Genesis | Simulación para robótica | La física de Godot, o Rapier |
