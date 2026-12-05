---
name: godot-jiggle-kit
description: >-
  Mallas blandas que tiemblan en un juego Godot 4 3D, con el addon JiggleKit:
  un Jiggle3D arma una grilla chica de partículas con resortes sobre una malla
  y la dobla en su shader, así cuando un personaje corre, salta, gira o cae
  su sombrero se queda atrás y se acomoda, sus orejas o su cola se bambolean,
  su panza rebota, y una gelatina tiembla cuando la tocan. Un lado queda
  quieto (la banda de un sombrero, la raíz de una oreja), esferas lo dejan
  fuera de una cabeza o de un cuerpo, push() para los golpes, perfiles para
  firme o blando, un botón Wobble para verlo en el editor; sin huesos, sin
  cuerpos de física, Compatibility y WebGL 2. Usar cuando el usuario quiere
  jiggle, wobble, temblor, soft body, mallas blandas o que rebotan,
  movimiento secundario en un sombrero, pelo, orejas, cola, antena, panza,
  mochila, una tela que sigue a un personaje, una gelatina o un slime, un
  prop que tiembla al golpearlo, o /add-jiggle. No es una tela que vuela
  suelta o se rompe, ragdolls, física de mallas con skinning, ni lo que hace
  el golpe en el juego.
---

# Godot — mallas blandas que tiemblan (JiggleKit)

Addon `addons/jiggle_kit/` en el proyecto del **juego**. Referencia: `addons/jiggle_kit/README.md`.

Si el addon no está:

```bash
./install.sh --addon /path/to/godot-project jiggle_kit
```

Habilitá el plugin **JiggleKit** (`Jiggle3D` y `JiggleSphere3D` en Crear nodo, la grilla dibujada en la vista 3D). Pedido acotado: `/add-jiggle`. Composición: [godot-composition-first](../godot-composition-first/SKILL.md); el movimiento al que reacciona: [godot-animation](../godot-animation/SKILL.md) (secondary action, follow through).

## Reglas

- **Solo presentación.** Un Jiggle3D dobla lo que se dibuja: sin colisión, ningún gameplay lo lee. Corre en cada cliente; en un servidor dedicado (sin pantalla) no hay nada que doblar, así que sacalo de la escena del servidor u ocultalo (oculto, no cuesta nada).
- **Un Jiggle3D por parte blanda.** Un sombrero, cada oreja, una panza: cada uno su propio nodo con su `held_side` y su profile. Sus mallas son sus hijas (o van en `meshes`) y se mueven con él.
- **Elegí el lado sostenido.** BOTTOM para lo que está apoyado (un sombrero, una gelatina), TOP para lo que cuelga (orejas, una lámpara, una cola desde arriba), BACK para lo que descansa contra un cuerpo (una panza, una mochila). Está en los ejes del propio Jiggle3D, no en los del mundo. `particles_per_axis.y` va del lado sostenido a la punta: más ahí para una parte larga (`2, 4, 2`).
- **Un profile, no números en el código.** Arrancá desde `presets/` (`hat`, `jelly`, `ear`, `belly`), ajustá con **Wobble** en el inspector, guardá el profile como un `.tres` del juego si se comparte. Un dueño por número: el profile.
- **El shader es del juego.** `jiggle_standard.gdshader` para un aspecto simple; para el aspecto propio del juego, su shader con `#include "res://addons/jiggle_kit/shaders/jiggle.gdshaderinc"` y `jiggle_bend(VERTEX, NORMAL, TANGENT, BINORMAL);` primero en `vertex()`; un contorno en `next_pass` con el include también se dobla. Un `StandardMaterial3D`: primero **Convert to ShaderMaterial**. Una malla cuyo material no lo tiene no se dobla y queda como está (el nodo avisa).
- **Suficientes vértices.** Subdividí lo que se dobla; una caja de 12 triángulos solo mueve sus esquinas.
- **Esferas para lo que no puede atravesar.** Un `JiggleSphere3D` bajo la cabeza (**Fit to parent mesh**, y después un poco más grande) en los `colliders` del sombrero; 4 como mucho.
- **Los golpes son `push()`.** `push(direction * speed, hit_point)` desde el golpe del juego; una caída `push(Vector3.UP * speed)`. Un teletransporte o un respawn llama a `reset()`.
- **Teñir el mismo material.** El juego pinta `Jiggle3D.own_material(mesh)`, la copia que dobla el Jiggle3D, nunca el `.tres` compartido.
- **No para mallas con skinning.** La parte blanda es una malla rígida en un `BoneAttachment3D` (o en cualquier nodo); una malla con skinning se dobla en una pose que la grilla no conoce.
- **Ningún kit depende de otro.** El juego llama a `push` desde su propio golpe, caída o explosión.

## Árbol

```
Player (CharacterBody3D, player.gd)       # llama a %Hat.push(...) en un golpe, %Hat.reset() en el respawn
├── Model (el personaje)
│   └── HeadAttachment (BoneAttachment3D)
│       ├── HeadBall (JiggleSphere3D)     # ajustada a la cabeza, un poco más grande
│       └── Hat (Jiggle3D)                # held_side BOTTOM, profile = hat.tres, colliders = [HeadBall]
│           ├── Crown (MeshInstance3D)    # ShaderMaterial con el include del kit
│           └── Stem (MeshInstance3D)
└── ...
```

Arrancá desde `addons/jiggle_kit/examples/minimal/minimal.tscn` (un caminante con sombrero y orejas que cuelgan; una gelatina).

## Qué va dónde

| Kit | Juego |
|---|---|
| La grilla, sus resortes, el lado sostenido, las esferas, el doblez en el shader | Qué mallas son blandas, su aspecto (su shader con el include) |
| `push`, `reset` | Cuándo algo golpea, cae, se teletransporta |
| `JiggleProfile` y presets | Sus propios profiles (`.tres`) para sus personajes |
| Su propia copia de cada material (`own_material`) | Tintes y aspectos pintados sobre esa copia |

## Listo cuando

- Ningún `Jiggle3D` muestra avisos y su grilla (en la vista 3D) cubre las mallas blandas, con la capa sostenida (naranja) del lado correcto.
- **Wobble** en el editor muestra el movimiento que la persona quiere; jugando, una corrida, un giro y una caída lo hacen quedarse atrás, pasarse y acomodarse, y nunca atraviesa la cabeza.
- Se ve igual en el destino más lento (el build web, un teléfono) y a 30 y a 144 fps.
- `godot --headless --path jigglekit_lab --script res://addons/jiggle_kit/tests/jiggle_test_runner.gd` da `JIGGLEKIT TESTS PASS` (en el repo del kit).

## Antipatrones

- Un `SoftBody3D` o un cuerpo de física para un sombrero puesto: pelea con el padre animado y cuesta mucho más.
- Huesos agregados a un prop solo para que tiemble: un Jiggle3D no necesita ninguno.
- Un tween de temblor hecho a mano en cada golpe: `push()` reacciona al golpe real.
- Pintar el material compartido: cambia cada personaje con ese sombrero; pintá `own_material(mesh)`.
- Números del movimiento en el código del juego: viven en un profile.
- Un `max_offset_m` enorme con un `tip_hz` bajo: un giro rápido pliega la malla sobre sí misma.
