---
name: godot-infinigen
description: >-
  Genera modelos 3D procedurales para Godot 4 con Infinigen (Princeton, sobre
  Blender): rocas, muebles, lámparas, puertas, ventanas, jarrones, relieves y
  habitaciones amuebladas, cada uno distinto según una semilla, y los lleva a
  un .glb liviano con sus texturas. Usar cuando el juego 3D necesita muchas
  variantes de un prop realista, llenar un interior, piedras que no se repitan,
  o cuando el usuario nombra Infinigen. Preguntá antes de instalar o generar;
  pedí referencias. No es para pixel art, low poly estilizado, árboles con hojas
  ni personajes, y no corre adentro del juego.
---

# Godot — modelos procedurales (Infinigen)

[Infinigen](https://github.com/princeton-vl/infinigen) genera objetos y escenas 3D realistas con código, sobre Blender. La misma semilla da el mismo objeto; otra semilla, otra variante. Es una **herramienta de autor**, como Blender o Material Maker: corre en la máquina del desarrollador y al juego entran archivos `.glb`. Licencia BSD-3.

Está hecho para investigación en visión por computadora, no para juegos: sus mallas son enormes y sus materiales son nodos de Blender que Godot no lee. Por eso todo pasa por [to_glb.py](to_glb.py), un script de Blender que está en la carpeta de esta skill: baja los triángulos y hornea las texturas.

Ubicar los modelos en el mundo: [godot-prop-kit](../godot-prop-kit/SKILL.md). Superficies que se repiten (piso, pared): [godot-material-maker](../godot-material-maker/SKILL.md). Otras herramientas: [tools.md](../godot-composition-first/tools.md).

## Cuándo ofrecerlo

| Sirve | No sirve |
|---|---|
| Diez rocas distintas para un campo | Un look pixel, low poly o cartoon |
| Muebles, lámparas, puertas y jarrones realistas | Un prop único con diseño propio: Blender |
| Piezas de una habitación para mirar y elegir | Árboles y plantas con hojas: al bajar los triángulos se rompen. Van con [godot-vegetation](../godot-vegetation/SKILL.md) |
| Un relieve lejano (montaña, cañón) como malla | El terreno que se pisa y se edita (barro, nieve o arena con huellas: [GroundKit](../godot-ground-kit/SKILL.md)); un mundo que se genera al jugar |
| | Vidrio, agua, personajes, nada con huesos |

## Antes (obligatorio)

1. Preguntá: ¿modelos procedurales con Infinigen, modelos del usuario, Blender, o placeholder por ahora?
2. Pedí referencias, medida real en metros, cuántas variantes y el presupuesto de triángulos y texturas.
3. Decí qué se descarga: unos 340 MB de PyPI (Blender como módulo de Python, `bpy` 4.2, es casi todo) más Python 3.11 si falta. Hace falta también Blender 4.2 o más nuevo para `to_glb.py`.
4. Sin OK: `PlaceholderMesh` o una caja, y seguí con el código.

## Instalar (solo con OK)

Fuera de la carpeta del juego, en un entorno propio. La versión va fija: la 2 sigue en vista previa y sus nombres cambian entre entregas.

```bash
uv venv --python 3.11
uv pip install "infinigen==2.0.0a5"
uv run --no-project infinigen --list Object
```

`--list` sin categoría muestra todo; las útiles son `Object`, `Scene` y `Material`.

## Flujo

1. **Generar una semilla y mirarla.** El render de muestra sale en la carpeta de `--output`, junto a `scene.blend`:

   ```bash
   uv run --no-project infinigen boulder_rock_rand object_demo render_cycles \
     --seed 1 -r 256 256 -s 64 \
     --displacement_mode REALIZE_MESH --save_blend --output out/rock_1
   ```

   - `REALIZE_MESH` pasa el relieve del material a la malla. Sin eso, la silueta queda lisa y las piedras parecen pelotas. Solo actúa si en la cadena hay un render, así que no saques `render_cycles`.
   - Cambiá `--seed` para otra variante. Primero una, después el lote: de a una por vez, que cada una usa mucha memoria.
2. **Elegir con el usuario** qué semillas van, mirando los renders.
3. **Pasarla a `.glb`.** Primero los nombres: la escena trae también el fondo y una esfera de escala.

   ```bash
   blender -b out/rock_1/scene.blend --python /RUTA/A/ESTA/SKILL/to_glb.py -- --list
   blender -b out/rock_1/scene.blend --python /RUTA/A/ESTA/SKILL/to_glb.py -- \
     --objects NOMBRE --tris 3000 --size 1024 --out /ABS/GODOT_ROOT/props/rock/rock_1.glb
   ```

   | Opción | Qué hace |
   |---|---|
   | `--objects A B` | Los objetos que van; varios se unen en una malla |
   | `--tris` | Tope de triángulos (5000). Una piedra chica, 500 a 1500; un mueble, 2000 a 8000 |
   | `--size` | Lado de las texturas (1024) |
   | `--levels` | Tope de subdivisión del original (3): bajalo si falta memoria |
   | `--cage` | Alcance del horneado, como parte del tamaño (0,03): subilo si hay manchas negras, bajalo si una cara toma el color de otra |

   Sale una malla con un material (color, rugosidad, metal, normales), apoyada en el piso y con el origen en el centro de la base. El `.blend` no se modifica.
4. **En Godot:** el `.glb` en la carpeta de la entidad. Godot arma los niveles de detalle al importar. El material, afuera: **Advanced…** › Materials › **Use External** con un `_material.tres`. La colisión, una forma simple (convexa o caja), no la malla.
5. **Anotar la receta** junto al `.glb` (`rock_1.txt`: versión, generador, semilla y las dos órdenes). Con eso se rehace; el `.blend` pesa mucho y queda fuera del repo.

`to_glb.py` anda con cualquier `.blend` procedural, no solo con los de Infinigen.

## La versión 1: naturaleza

Corales, caracoles, cactus, frutas, bichos y peces están solo en los generadores de la versión 1 (`infinigen_examples.generate_individual_assets`). Piden dependencias extra, y algunas se compilan en tu máquina. Ofrecela solo si el usuario quiere justo eso, y seguí la [guía de instalación](https://github.com/princeton-vl/infinigen/blob/main/docs/source/Installation.md) del repo.

```bash
python -m infinigen_examples.generate_individual_assets \
  --output_folder out/shell -f ConchFactory -n 1 --render none --save_blend
```

Su exportador (`--export fbx`, `obj`, `usdc`) no hace glTF ni baja los triángulos: usá `to_glb.py` con el `.blend`.

## Qué está comprobado

`to_glb.py` se probó con Blender 5.2.1 y Godot 4.8 sobre escenas procedurales armadas para eso: medidas, texturas, niveles de detalle y el mismo aspecto que el original. Los comandos de Infinigen salen del código de la 2.0.0a5; si uno falla, mirá `--help` y el `--list` antes de probar variantes.

## Anti-patrones

- Generar un lote sin que el usuario haya visto una sola muestra.
- Meter en el juego el FBX, el OBJ o el `.blend` tal como sale: cientos de miles de triángulos por piedra.
- Una habitación entera en un solo `.glb`: cada mueble es su escena, y el cuarto se arma en Godot.
- `export_usd` de la documentación: está en la rama principal del repo, no en la versión publicada, y Godot no importa USD.
- Infinigen como dependencia del juego o del CI.
- Tres estilos en la misma escena: una piedra fotorrealista al lado de un personaje cartoon.
