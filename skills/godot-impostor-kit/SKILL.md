---
name: godot-impostor-kit
description: >-
  Miles de árboles, rocas o casas a lo lejos por casi nada: fotos en vez de modelos, 3D, solo
  Forward+. Addon ImpostorKit: un ImpostorSet le saca fotos solo a cada modelo desde todos los
  ángulos, y un shader las mezcla según la cámara, con la luz y las sombras del momento. Impostor3D
  cambia un modelo por su foto a cierta distancia y make_field() dibuja miles. Usar para un bosque
  hasta el horizonte, un juego que se pone lento por modelos lejanos, impostores, billboards, LOD
  lejano o /add-impostors. De cerca se nota. No se anima, no anda en la web ni planta los árboles
  (PropKit).
---

# Godot — fotos en lugar de los modelos lejanos (ImpostorKit)

Addon `addons/impostor_kit/` en el proyecto del **juego**. Referencia: `addons/impostor_kit/README.md`.

Si el addon no está:

```bash
bash <repo>/install.sh --addon-only /path/to/godot-project impostor_kit  # <repo>: el clon de los kits (skill godot-kits, §5)
```

No hay nada que habilitar. Pedido acotado: `/add-impostors`. Composición: [godot-composition-first](../godot-composition-first/SKILL.md).

## Reglas

- **Mirá el renderer antes que nada.** Es solo para Forward+. En la web no anda: ahí van los niveles de detalle (skill [godot-meshoptimizer](../godot-meshoptimizer/SKILL.md)).
- **Medí antes.** Sirve cuando lo que cuesta son muchos modelos lejanos. Si el juego va lento por otra cosa, no lo arregla.
- **Es para lejos.** De cerca se nota que son fotos. `from_m` es la distancia del cambio y `fade_m` cuántos metros tarda.
- **Las fotos se sacan una vez y se guardan con el juego.** Un recurso `ImpostorSet` con las escenas en `models` y el botón **Take the photos**. Si cambia un modelo, otra vez.
- **Sin abrir el editor, con una ventana mínima.** `tools/take_photos.gd` con `--resolution 64x64`. Con `--headless` no se dibuja nada. Cerrá antes el editor si tiene el proyecto abierto.
- **Uno o miles.** `Impostor3D` va en la escena del modelo, en el mismo lugar, con `real_model`. `make_field(places, which)` dibuja miles que nunca están cerca, o a los que `hide_far(modelo)` les saca el modelo.
- **Los niveles lejanos que ya tenía el modelo quedan afuera:** sus nombres en `skip_nodes` (`*LOD1`).
- **El tamaño de la foto es el alto que ocupa el modelo en pantalla a `from_m`.** Más no se nota y gasta memoria; con menos se borran las hojas.
- **Un modelo mucho más grande que el resto va en otro set**, con fotos más grandes o el cambio más lejos. Hasta 32 modelos por set.
- **Lo más caro son las sombras.** Acortá `directional_shadow_max_distance`, o apagá `cast_shadow` en los nodos del campo.
- **Un modelo con shader propio** necesita `impostor_fade.gdshaderinc` para irse cuando llega la foto; un `StandardMaterial3D` se va solo. Para los árboles de TreeKit, la skill [godot-vegetation](../godot-vegetation/SKILL.md) trae los dos shaders, el del modelo y el de sus fotos.
- **Solo presentación.** Las colisiones y las reglas siguen en el modelo o en los datos del juego.
- **Los datos los une el juego.** `places` son los `Transform3D` de quien plantó, sea el kit que sea. Con los árboles de PropKit, `far_m` de `trees/levels.tres` va en el mismo lugar que `from_m`. Ningún kit nombra al otro.

## Árbol

```
content/impostors/trees.tres     # ImpostorSet: models, from_m, photo_px; las cuatro fotos al lado
actors/house/house.tscn
├── Model
└── Impostor3D                   # photos = houses.tres, model = "house", real_model = Model
Level (Node3D)
└── (al cargar)                  # add_child(trees.make_field(places, which))
```

Arrancá desde `addons/impostor_kit/examples/minimal/minimal.tscn` (F6): un árbol y una casa al lado de sus fotos, y 4000 atrás.

## Qué va dónde

| Kit | Juego |
|---|---|
| Sacar las fotos, guardarlas y mezclarlas según la cámara | Qué modelos, y cuándo volver a sacarlas |
| La luz, las sombras y el cambio gradual | A qué distancia (`from_m`) y con qué presupuesto |
| Dibujar miles en celdas | Dónde está cada uno (`places`, `which`) |

## Listo cuando

- El cambio no se ve al caminar hacia el modelo y alejarse.
- El frame es más corto que con los modelos, medido en el mismo lugar, con y sin sombras.
- Las cuatro fotos están en el repo del juego, al lado de su `ImpostorSet`.
- `godot --resolution 64x64 --path impostorkit_lab --script res://addons/impostor_kit/tests/impostor_test_runner.gd` da `IMPOSTORKIT TESTS PASS` (en el repo del kit).

## Antipatrones

- Ofrecerlo para un juego web, o en Mobile.
- Usarlo para lo que se mira de cerca o se mueve: las fotos no se animan.
- Sacar las fotos al empezar cada partida, como hace el ejemplo: sacalas una vez y guardalas.
- Cosas más finas que un píxel de la foto (lianas, cables, ramas sueltas): se pierden.
- Prometer que anda en un juego exportado sin probarlo: medilo en el build.
