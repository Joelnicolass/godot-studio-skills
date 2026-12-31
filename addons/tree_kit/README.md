# <img src="icons/tree_kit.svg" width="28" height="28" alt=""> TreeKit

Hace árboles y arbustos que pasan por una foto. Saca ramas enteras de un árbol escaneado, las fotografía en una lámina y hace crecer árboles que las llevan en las puntas, con el tronco sólido, luz que atraviesa las hojas, viento y noche.

Son tres pasos, con botones en Godot o por consola en cualquier proyecto: el programa es el mismo y no necesita Godot.

| Paso | Qué hace |
|---|---|
| **Take leaves** (`leaves`) | Saca las ramas de los escaneos y las muestra numeradas. Vos elegís a ojo |
| **Grow** (`grow`) | Hace la lámina definitiva y los árboles, en `.glb`. En Godot, además, los materiales y la importación |
| **Check** (`check`) | Dice en números qué delata a cada árbol: copa rala o chata, tronco que se atraviesa |

**Hace falta** [Blender](https://www.blender.org) 4.2 o más nuevo para hacer los árboles, no para jugar. Godot 4.8. Los árboles andan en Forward+, Mobile y Compatibility.

## En 3 pasos

1. Copiá `addons/tree_kit/` al juego y habilitá el plugin **TreeKit**. Abrí `examples/minimal/minimal.tscn` y apretá F6: una arboleda hecha con el kit. N cambia de día a noche y W, el viento.
2. Abrí `examples/minimal/trees/grove.tres`, guardalo en tu juego con **Save As**, por ejemplo en `res://trees/forest.tres`, y cambiá `folder` a `res://trees`. Es una receta (`TreeRecipe`) con cuatro árboles (`TreeSpecies`): cambiales los números o agregá otros. Copiá solo ese archivo, no la carpeta.
3. Apretá **Grow**. Los `.glb` quedan en esa carpeta, con sus materiales puestos y su choque: arrastralos a la escena. Sin escaneos, usa las hojas que trae el kit.

Blender se busca en la variable `BLENDER`, en Editor Settings › FileSystem › Import › Blender Path y en los lugares donde se suele instalar.

## Hojas propias

1. Bajá un árbol escaneado cuyas hojas sean geometría suelta. Los de [Poly Haven](https://polyhaven.com/models) sirven y son CC0. Son pesados (de 5 a 220 MB): guardalos fuera del juego.

   ```bash
   python3 addons/tree_kit/blender/fetch_scans.py scans 2k tree_small_02
   ```

2. En el `TreeRecipe`, agregá un `TreeScan` con el `.gltf` y apretá **Take leaves**.
3. En el inspector del `TreeScan` aparece la lámina chica: elegí tres o cuatro ramas con un clic. Buscá las que dejan ver aire entre las hojas; una muy tupida se lee como una sola hoja gigante.
4. Apretá **Grow**. Cada escaneo es una fila de la lámina, y `leaves` de cada especie dice cuál usa.

## Sin abrir el editor

La primera vez, después de copiar el addon, importá: si no, Godot todavía no conoce `TreeRecipe`.

```bash
godot --headless --path <juego> --import
godot --headless --path <juego> --script res://addons/tree_kit/tools/make_trees.gd -- res://trees/forest.tres
godot --headless --path <juego> --import
```

Después de la receta van el paso (`leaves`, `grow` o `check`) y, si querés, los nombres de algunos árboles.

Para escribir la receta a mano, copiá `grove.tres`. Un escaneo se le agrega así, con la ruta completa:

```ini
[ext_resource type="Script" path="res://addons/tree_kit/core/tree_scan.gd" id="scan_script"]

[sub_resource type="Resource" id="oak_scan"]
script = ExtResource("scan_script")
file = "/fuera/del/juego/scans/tree_small_02/tree_small_02_2k.gltf"
branches = PackedInt32Array(2, 5, 6, 15)

# y adentro de [resource]
scans = Array[ExtResource("scan_script")]([SubResource("oak_scan")])
```

## Sin Godot

La receta es un `.json`, con las rutas desde donde está él:

```json
{
  "scans": [{"file": "scans/tree_small_02/tree_small_02_2k.gltf", "branches": [2, 5, 6, 15]}],
  "folder": "trees",
  "trees": {
    "round": {"seed": 3, "tall": 12, "trunk": 7, "radius": 0.18, "crown": 0.35, "wide": 3.8, "lobes": 11, "lobe": 1.5},
    "leaning": {"seed": 3, "tall": 12, "trunk": 7, "radius": 0.18, "crown": 0.35, "wide": 3.8, "lean": 0.35}
  }
}
```

```bash
blender -b --factory-startup -P addons/tree_kit/blender/tree_maker.py -- leaves forest.json
blender -b --factory-startup -P addons/tree_kit/blender/tree_maker.py -- grow forest.json
blender -b --factory-startup -P addons/tree_kit/blender/tree_maker.py -- check forest.json round
```

`--factory-startup` deja afuera los add-ons que tengas en Blender.

Sale una carpeta con los `.glb`, la lámina (`leaves_color.png`, `leaves_normal.png`) y la corteza. En cada `.glb` están:

- `Wood`, con el material `bark`, y `Crown`, con el material `leaves`. No llevan las texturas adentro: en otro motor, conectá las de la carpeta.
- `Solid1-convcolonly` y los que sigan: el choque del tronco. Godot los convierte en `StaticBody3D`; en otro motor son mallas simples.
- En la copa, el rojo del vértice dice cuánto cielo llega; el azul es un número al azar por lámina; y UV2 dice cuánto se mueve con el viento, de 0 donde nace la rama a 1 en la punta.

También se puede escribir `"branch_m": [0.6, 1.5]`, el largo de las ramas que saca, y `"cell_px": 1024`, los píxeles de cada una.

## Los números de un árbol

En metros. Los mismos números dan el mismo árbol; otra `seed`, otro de su clase.

| Número | Qué es | De fábrica |
|---|---|---|
| `tall`, `trunk` | Alto, y hasta dónde sigue el tronco. Con las hojas, termina cerca de 1 m más alto | 22 y 14 |
| `radius` | Radio del tronco | 0,2 |
| `stems` | Cuántos tallos salen del mismo pie: varios, para un arbusto o una mata | 1 |
| `lean` | Cuánto se va de costado por cada metro: 0,05 derecho, 0,35 algo inclinado, 0,55 muy inclinado. Con varios tallos, cuánto se abren | 0,05 |
| `wave` | Cuánto se curva | 0,5 |
| `crown` | Dónde empiezan las ramas, como parte del tronco | 0,6 |
| `wide` | A qué distancia del centro van los gajos. De punta a punta la copa mide más del doble: con 3,8, unos 10 m | 4,5 |
| `lobes`, `lobe` | Cuántos gajos y de qué tamaño. Con tres o cuatro es un chupetín | 8 y 1,8 |
| `hang` | Cuánto bajan los gajos de afuera: cerca de 1, casi hasta el piso: quedan unos 20 cm | 0,62 |
| `lights`, `step` | Puntos de luz que buscan las ramas, y largo de cada paso: más fino, más puntas | 1400 y 0,28 |
| `full` | Cuánto tapa la copa, vista de costado: 0,8 es rala; 0,9, tupida. Los últimos puntos son los caros | 0,84 |
| `card` | Tamaño de cada rama de hojas: 1, como en el escaneo | 1 |
| `solid` | Hasta qué altura frena el tronco. 0: se atraviesa | 2,4 |
| `leaves` | Qué fila de la lámina usa | 0 |

`grove.tres` trae cuatro para copiar: un árbol alto, dos de arboleda y un arbusto. `group`, solo en Godot, junta los que comparten materiales: los arbustos van aparte de los árboles, porque se mecen menos.

### Cuánto cuesta una copa tupida

Tapar los últimos huecos lleva muchas hojas. Láminas que pone cada árbol del ejemplo, según `full` (cada una son cuatro triángulos):

| `full` | 0,80 | 0,84 | 0,88 | 0,90 | 0,92 |
|---|---|---|---|---|---|
| `tall` | 587 | 767 | 1073 | 1502 | 2288 |
| `round` | 531 | 694 | 970 | 1451 | 2080 |
| `small` | 403 | 563 | 843 | 1532 | 1532 |
| `bush` | 140 | 193 | 251 | 306 | 553 |

En un juego de verdad, en un Apple M4, subir las copas de un bosque de unos 0,78 a 0,88 costó de 3 a 4 ms más por cuadro. Subirlas a entre 0,82 y 0,88, según el árbol, no costó nada que se pudiera medir. Dejá lo que más se repite entre 0,82 y 0,84, y guardá 0,9 para los pocos que se miran de cerca. **Grow** avisa cuando un poco menos de `full` ahorra mucho.

## Qué dice Check

| Número | Qué es | Avisa si |
|---|---|---|
| `sky` | Cuánto cielo se ve a través de la copa | pasa de 0,18, o si no llegó a lo que pide `full`. Una copa que se ve bien da entre 0,06 y 0,15 |
| `looks_up` | Cuánto miran para arriba las normales de la copa | pasa de 0,35: copa chata |
| `hollow`, `fat` | Tronco que se atraviesa, y aire que frena. Las ramas bajas no cuentan: siempre se atraviesan | pasan del 3 % |
| (hoja gigante) | Una rama que llena más del 28 % de su lugar en la lámina | siempre: elegí otra |
| `triangles`, `crown_triangles` | Cuántos triángulos | no avisa, pero **Grow** sí, si bajar un poco `full` ahorra mucho |

Sirve con cualquier `.glb` que tenga `Crown` y `Wood`, con su lámina (`leaves_color.png` y `leaves.json`) en la misma carpeta. En Godot revisa además la importación de las texturas.

Lo que solo se ve dibujado lo mide otro programa, que abre una ventana chica y la cierra solo. Da el brillo de día, a contraluz, desde abajo y de noche, y cuánta nitidez queda con viento y suavizado temporal. Guarda una lámina con las fotos:

```bash
godot --path <juego> --script res://addons/tree_kit/tools/look_at_trees.gd -- /ruta/completa/fotos.jpg res://trees/round.glb
```

La nitidez solo la mide con el viento del kit, que puede frenar para comparar.

## En el juego

- **La hora.** Escribí `night` (0 de día, 1 de noche) en los materiales de los árboles, corteza y hojas: `material.set_shader_parameter(&"night", 1.0)`.
- **El viento.** `wind_dir` y `wind_strength`, iguales en los dos materiales. `lean_m` es cuánto se inclina la punta en una ráfaga y `tall_m`, el alto del más alto del grupo.
- **La luz de las hojas.** `see_through` y `through_tint`: cuánta luz las atraviesa y de qué color.
- **Muchos.** Cada árbol es una escena común: sirve cualquier forma de dibujar miles.
- **TAA, FSR 2 y MetalFX.** Los shaders le avisan a Godot cómo se mueven. Si escribís uno propio, usá `TIME`: con un reloj que escribe el juego, las hojas se corren.

### Tu propio viento, o una foto a lo lejos

No edites los shaders del kit: escribí uno que los incluya. Lo que podés definir antes:

| Nombre | Para qué |
|---|---|
| `TREE_OWN_WIND` | El viento es el tuyo: `tree_clock()`, `tree_wind_way()` y `tree_lean()` van en tu shader |
| `TREE_IS_GONE(away_m, pixel)` | Si otra cosa dibuja este píxel, como una foto del árbol. `away_m` es la distancia de la cámara al pie |
| `TREE_PHOTO` | Se le está sacando una foto: sin viento y con el color de día |

```glsl
shader_type spatial;
render_mode cull_disabled;

uniform float gone_from_m = 60.0;
#define TREE_IS_GONE(away_m, pixel) (away_m > gone_from_m)
#include "res://addons/tree_kit/shaders/leaves_body.gdshaderinc"
```

La corteza, igual, con `bark_body.gdshaderinc` y sin `render_mode`. Para que lo que reemplaza al árbol tenga la misma luz, `tree_light.gdshaderinc` trae las cuentas.

## API

| Clase | |
|---|---|
| `TreeRecipe` | `scans`, `species`, `folder`, `shortest`, `longest`, `cell_px`; `take_leaves()`, `grow(some)`, `check()`, `to_dict()`, `problem()`; señales `said(line)` y `state_changed` |
| `TreeSpecies` | Los números de arriba, `title` (el nombre del archivo) y `group` |
| `TreeScan` | `file`, `branches`; `toggle(branch)` |
| `TreeMaker` | Corre el programa: `run(step, recipe, some)`, `blender_path()` |
| `TreeImports` | Los materiales y la importación: `prepare(folder, species)`, `problems(folder)` |

`grow()` y `check()` se esperan con `await`. **Grow** no toca los materiales que ya están: para que los haga de nuevo, borralos.

## Límites

- El pie del tronco es simple: sin raíces ni contrafuertes.
- Las copas altas y finas, tipo álamo, no salen bien: los gajos quedan separados.
- Todos los árboles de una receta usan la corteza del primer escaneo. Para otra, dales otro `group` y cambiá las texturas en su material.
- Los escaneos tienen que traer las hojas como geometría, en materiales con `leaves` en el nombre. Probado con los de Poly Haven.
- No hace versiones livianas para lejos: Godot arma niveles de detalle al importar, y la copa casi no los usa.
- Sin probar: un juego exportado a la web o a un teléfono, y Windows y Linux.

## Tests

```bash
godot --headless --path treekit_lab --script res://addons/tree_kit/tests/tree_test_runner.gd
```

Termina con `TREEKIT TESTS PASS (15)`. En el repo del kit, `treekit_lab/README.md` dice cómo probar el programa y los shaders.

## De dónde sale

Las ramas crecen con el método de Runions, Lane y Prusinkiewicz, «Modeling Trees with a Space Colonization Algorithm» (2007). Las hojas y la corteza del ejemplo salen de `tree_small_02`, de Poly Haven (CC0). El código es MIT.
