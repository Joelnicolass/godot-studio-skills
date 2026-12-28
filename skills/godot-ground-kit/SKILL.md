---
name: godot-ground-kit
description: >-
  Huellas en el barro, la nieve o la arena: un suelo que cede en un juego
  Godot 4 3D, con el addon GroundKit. Un SoftGround3D dibuja hasta cuatro
  capas (barro, nieve, arena, hojarasca, roca), con terrones que mueven la malla, charcos en lo bajo y huellas que
  hunden el suelo de verdad y quedan. Un GroundSteps3D en el personaje deja las
  huellas al caminar; cualquier otra cosa marca con press(). El terreno sale de
  dos imágenes (alturas y capas), la humedad se cambia para la lluvia, y una
  imagen de sombra lo oscurece al pie de lo que tiene encima. Cada material es un
  recurso (GroundLayer) y cada marca otro (GroundMark). Para Forward+; Mobile
  también lo dibuja y Compatibility (la web) no. Usar cuando el usuario quiere
  huellas, pisadas en la nieve o en el barro, un suelo deformable, un terreno con
  barro, arena o nieve, charcos, un camino embarrado, rastros de un barril o de
  una rueda, o /add-ground. No es pasto (GrassKit), ni manchas de sangre en el
  piso (SpillKit), ni un editor de terrenos.
---

# Godot — suelo que cede (GroundKit)

Addon `addons/ground_kit/` en el proyecto del **juego**. Referencia: `addons/ground_kit/README.md`.

Si el addon no está:

```bash
./install.sh --addon /path/to/godot-project ground_kit
```

No hay nada que habilitar. Pedido acotado: `/add-ground`. Composición: [godot-composition-first](../godot-composition-first/SKILL.md).

## Reglas

- **Mirá el renderer antes que nada.** Es para Forward+. Mobile también lo dibuja. En Compatibility no aparece, así que un juego para la web no lo puede usar: decilo antes de empezar.
- **Un nodo para el suelo y uno para los pies.** `SoftGround3D` con una capa en `layers`, y un `GroundSteps3D` en el personaje a la altura de los pies, con su `mark`. Caminar ya deja huellas.
- **Lo demás que apoya llama a `press`.** `ground.press(mark, where, angle, strength)`: un barril, una rueda, un golpe. El juego decide cuándo.
- **Cada material es un `.tres`.** Arrancá desde una copia de `layers/mud.tres`, `sand.tres` o `snow.tres` en las carpetas del juego. `softness` dice cuánto se hunde, `rim` si levanta borde, `holds_shape` si guarda la forma, `wetness` cuánto brilla. Hasta cuatro capas; la primera es la que hay donde ninguna imagen dice otra cosa.
- **Cada marca es otro.** Un `GroundMark` es una imagen vista desde arriba, **con el frente hacia arriba** y del pie derecho: gris medio es el ras del suelo, negro lo hondo, blanco lo que sube alrededor.
- **El terreno son dos imágenes.** `set_shape(heights, cover, area)`: metros en el rojo de una, y cuánto hay de cada capa en los cuatro canales de la otra. El juego las genera o las carga; el kit no trae un editor de terreno.
- **La colisión sigue a las alturas, no a las huellas.** Son centímetros, y así la cámara no tiembla. No la uses para que alguien se hunda: eso es del movimiento del juego.
- **Solo presentación.** Ninguna regla lee las huellas. Lo que frena en el barro se pregunta con `layers_at(where)`.
- **No las guarda ni las manda por red.** Cada peer dibuja las suyas desde sus propios personajes; no se guardan en la partida.
- **La sombra de lo que hay encima entra como imagen.** `set_shade(image)` toma cualquier imagen (rojo, de 0 a 1) y `shade_feet(places, radii)` oscurece al pie de árboles y postes. Con GrassKit, el juego las une: `ground.set_shade(grass_ground.shade_image())`. Ningún kit nombra al otro.
- **Un suelo por escena, si alcanza.** Con varios, elegí en `ground` cuál pisa cada `GroundSteps3D`.

## Árbol

```
World (Node3D)
├── SoftGround3D            # layers = [mud.tres, leaves.tres]; set_shape desde el nivel
├── Player (CharacterBody3D)
│   └── GroundSteps3D       # a la altura de los pies; mark = boot.tres; stepped → sonido
└── Barrel                  # al caer: ground.press(round, global_position)
```

Arrancá desde `addons/ground_kit/examples/surfaces/surfaces.tscn` (barro, arena y nieve, con dos que caminan).

## Qué va dónde

| Kit | Juego |
|---|---|
| La malla, los terrones, el agua, las huellas y cómo aparecen | Dónde hay cada material y qué alturas tiene (`heights`, `cover`) |
| `GroundSteps3D`: cuándo apoya cada pie | El sonido del paso (`stepped`), el movimiento, quién pisa |
| `layers_at(where)` | Cuánto frena el barro |
| `wetness` | Cuándo llueve |

## Listo cuando

- El suelo no muestra avisos y se ve en el editor.
- Al caminar, los dedos apuntan hacia donde va el personaje, y el pie izquierdo queda a la izquierda.
- Las huellas no aparecen en un salto, y la cámara no tiembla.
- El costo entra en el presupuesto del hardware objetivo (si no: menos `cells`, o `fine_shadows` y `cast_shadows` apagados).
- `godot --headless --path groundkit_lab --script res://addons/ground_kit/tests/ground_test_runner.gd` da `GROUNDKIT TESTS PASS` (en el repo del kit).

## Antipatrones

- Ofrecerlo para un juego web: en Compatibility no se dibuja.
- Decals para las huellas sobre este suelo: no lo hunden, y se ven pegadas.
- Editar las capas o las marcas del kit en su lugar: copialas a las carpetas del juego.
- Una marca con el frente hacia abajo para "arreglar" una pisada al revés: el frente va hacia arriba.
- Girar o escalar el `SoftGround3D`: solo se mueve.
- Sangre o pintura con `press`: una marca hunde, no tiñe. En el piso es SpillKit y en el pasto GrassKit.
