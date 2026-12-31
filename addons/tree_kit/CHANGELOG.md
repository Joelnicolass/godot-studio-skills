# Cambios de TreeKit

## 0.1.0

Primera versión:

- **El programa** (`blender/tree_maker.py`), que corre con Blender y sin Godot, a partir de una receta en `.json`. `leaves` saca ramas enteras de un árbol escaneado y las muestra numeradas; `grow` hace la lámina de hojas y los árboles en `.glb`; `check` dice en números qué delata a cada uno. No necesita nada más que Blender.
- **Los árboles**: ramas que crecen buscando luz, uno o varios tallos, tronco sólido, normales por gajo, cuánto cielo llega a cada hoja, y el viento pintado. La densidad de la copa es un solo número (`full`): cada lámina nueva va donde se ve cielo.
- **En Godot**: `TreeRecipe` con sus tres botones, `TreeSpecies` y `TreeScan`, donde se eligen las ramas con un clic. Pone los materiales y la importación. `tools/make_trees.gd` hace lo mismo sin el editor.
- **Shaders** de hojas y corteza: luz que atraviesa, noche, y viento en tres escalas que no se corre con TAA, FSR 2 ni MetalFX. Con enganches para el viento del juego y para lo que reemplaza al árbol a lo lejos.
- `tools/look_at_trees.gd`: brillo de día y de noche, y nitidez en movimiento, con una lámina de fotos.
- Ejemplo: una arboleda con cuatro especies, sus hojas y su corteza.
