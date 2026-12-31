---
name: godot-meshoptimizer
description: >-
  Niveles de detalle y mallas pesadas en Godot 4: qué hace ya el importador con
  meshoptimizer, cómo ajustarlo, y cómo abrir un .glb comprimido para la web
  que Godot rechaza (EXT_meshopt_compression, KHR_mesh_quantization, Draco) con
  gltfpack. Usar cuando un .glb no importa por una extensión que falta, un
  modelo tiene demasiados triángulos, se ven saltos de detalle, o el usuario
  nombra meshoptimizer o gltfpack.
---

# Godot — mallas pesadas (meshoptimizer)

[meshoptimizer](https://github.com/zeux/meshoptimizer) (MIT) ordena, simplifica y comprime mallas. **Godot ya lo trae**: el importador lo usa para armar los niveles de detalle (LOD). No hay nada que instalar para eso.

## Lo que Godot ya hace

Al importar un `.glb`, `.blend` o `.fbx`, **Generate LODs** (encendido por defecto) guarda versiones de cada malla con menos triángulos, y el motor elige según el tamaño en pantalla.

| Quiero | Dónde |
|---|---|
| Que todo cambie de nivel antes o después | Project Settings › Rendering › Mesh LOD › LOD Change › **Threshold Pixels** (1 por defecto; más alto, menos detalle) |
| Que **un** objeto conserve o pierda detalle | **LOD Bias** del nodo (más de 1 conserva, menos de 1 pierde) |
| Apagarlo en una malla que se rompe | **Advanced…** en el import › la malla › Generate LODs |
| Que un objeto lejano no se dibuje | **Visibility Range** del nodo |

- Baja triángulos, **no llamadas de dibujo**. Cien rocas sueltas siguen siendo cien: para eso, [godot-prop-kit](../godot-prop-kit/SKILL.md).
- Miles de modelos lejanos, en Forward+: fotos en lugar de mallas, [godot-impostor-kit](../godot-impostor-kit/SKILL.md).
- Una malla armada por código no tiene niveles. Se arma con `ImporterMesh`, `generate_lods(60.0, 25.0, [])` y `get_mesh()`.
- El editor muestra qué nivel usa: menú de la vista 3D › **Display Wireframe**.

## Un `.glb` que no abre

```
glTF: Can't import file 'rock', required extension 'EXT_meshopt_compression' is not supported.
```

El archivo está preparado para la web. Godot 4.8 no lee estas extensiones:

| Extensión | De dónde sale | Arreglo |
|---|---|---|
| `KHR_mesh_quantization` | gltfpack, por defecto | gltfpack con `-noq` |
| `EXT_meshopt_compression` | gltfpack con `-c` o `-cc`, el preset web de otros programas | gltfpack con `-noq` |
| `KHR_draco_mesh_compression` | Blender con **Compression** encendido, gltf-transform | gltfpack no la lee: abrilo en Blender y exportalo sin compresión |

Las texturas WebP y KTX2 sí las lee.

**Primero, buscá el original sin comprimir.** Si no hay, con OK, bajá gltfpack de las [entregas de meshoptimizer](https://github.com/zeux/meshoptimizer/releases) y convertilo:

```bash
gltfpack -i web.glb -o godot.glb -noq -kn -km
```

- `-noq`: sin cuantización. Es lo que lo hace legible para Godot.
- `-kn` y `-km`: conservan los nombres de los nodos y de los materiales. Sin eso, junta mallas y materiales.
- No sumes `-c`, `-cc`, `-cz` ni `-mi`.

La compresión pierde precisión y convertirlo no la devuelve.

## Un modelo con demasiados triángulos

Los niveles de detalle no alcanzan si de cerca ya es demasiado. Bajalo antes de importarlo:

- Rápido: el mismo comando con `-si 0.3` deja cerca del 30 % de los triángulos. Mirá la silueta y las costuras de las UV.
- Mejor: una malla liviana con las normales horneadas de la pesada. El script de [godot-infinigen](../godot-infinigen/SKILL.md) lo hace con cualquier `.blend`.
- Una copa de tarjetas de hojas no se simplifica: se le caen hojas. De lejos van fotos (skill [godot-impostor-kit](../godot-impostor-kit/SKILL.md)), y un árbol liviano se hace así desde el principio (skill [godot-vegetation](../godot-vegetation/SKILL.md)).

## Anti-patrones

- Hacer `_LOD1`, `_LOD2` a mano para un prop: Godot ya los arma.
- Pasar todos los modelos por gltfpack «para optimizar»: el importador rehace la malla igual.
- Exportar para Godot con compresión para que el repo pese menos: usá Git LFS.

La lista de extensiones se comprobó en Godot 4.8. El comando de gltfpack sale de su documentación.
