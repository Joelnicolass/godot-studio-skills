---
name: godot-post-kit
description: >-
  Postproceso para un juego Godot 4 3D que también corre en la web, con el
  addon PostKit: un PostStack dibuja profundidad de campo suave en lo
  lejano, un desenfoque radial de velocidad, encandilamiento anamórfico en
  el sol y las lámparas, ondas de choque con un pulso de lente y bordes de
  color, rayos de sol, oclusión ambiental solo con la profundidad y una
  viñeta, en una pasada a pantalla completa, en Compatibility (WebGL 2),
  Forward+ y Mobile. Presets low, medium y high, un material de look con
  todos los números, fire() para explosiones y golpes, se ve en la vista 3D
  del editor, y el tonemapper de Compatibility deshecho para que los
  colores no cambien. Usar cuando el usuario quiere postproceso,
  post-processing, efectos de pantalla, profundidad de campo, tilt-shift,
  motion blur o desenfoque de velocidad, encandilamiento tipo bloom,
  estelas de lens flare, ondas de choque, distorsión de pantalla en
  explosiones, aberración cromática, rayos de sol, haces de luz (god rays),
  SSAO en la web, una viñeta, presets de calidad de los efectos o
  /add-post. No es el temblor de cámara, el hit-stop, las partículas, el
  color grading con LUTs, ni lo que hace una explosión en el juego.
---

# Godot — postproceso en todos los renderers (PostKit)

Addon `addons/post_kit/` en el proyecto del **juego**. Referencia: `addons/post_kit/README.md`.

Si el addon no está:

```bash
./install.sh --addon /path/to/godot-project post_kit
```

Habilitá el plugin **PostKit**. Pedido acotado: `/add-post`. Composición: [godot-composition-first](../godot-composition-first/SKILL.md); el resto del feel (temblor, hit-stop, partículas): [godot-juicy](../godot-juicy/SKILL.md).

## Reglas

- **Solo presentación.** La pasada lee la pantalla y dibuja encima: ningún gameplay la lee. Sin pantalla (un servidor dedicado), el stack no dibuja nada.
- **Un PostStack por vista.** Su `camera` es la cámara de la vista; su `sun`, la `DirectionalLight3D` de los rayos de sol. Una segunda cámara del mismo mundo (un minimapa) deja las `layers` del stack fuera de su cull mask, y también un ReflectionProbe.
- **Preguntá primero el renderer.** En la web o en un teléfono viejo (Compatibility), PostKit es la única forma de tener profundidad de campo, oclusión ambiental y rayos de sol. En una computadora con Forward+, el SSAO, el glow y la profundidad de campo propios de Godot (`Environment`, `CameraAttributes`) se ven mejor: apagá ahí la oclusión ambiental y la profundidad de campo de PostKit, y dejá el resto.
- **Un preset por nivel de calidad.** `presets/high.tres` en una computadora, medium o low en un teléfono o en la web; el menú de opciones del juego cambia `preset`. Los rayos de sol y la oclusión ambiental están solo en high: son los que más profundidad leen.
- **El look son los números.** `looks/default.tres`, o una copia por nivel o por clima (duplicalo, cambiá la copia, ponela en `look`). Un dueño por número: el look. En el juego, cambiá `material()` (la copia del stack), nunca el `.tres` compartido.
- **Alimentalo, no lo manejes.** `speed_amount` (0 a 1) y `speed_heading` desde la rapidez y la velocidad del jugador; `fire(punto_del_mundo, strength, kick)` desde la explosión o el golpe del juego; `fire_on_screen(píxel)` para un golpe en el HUD; `clear()` en un corte o un menú; `rays_scale` desde un ciclo de día.
- **Los golpes son recursos.** `kicks/hit.tres`, `blast.tres`, `boom.tres`, o un `PostKick` propio del juego por tipo de evento; `strength` lo escala según qué tan grande fue. Dentro de un anillo y donde los bordes de color separan la imagen, las cosas transparentes (las partículas de una explosión) no se ven mientras dura el golpe: un golpe con `fringe_px` en 0 las oculta solo dentro de su anillo.
- **El encandilamiento necesita luz por encima del umbral:** un material emisivo (`emission_energy_multiplier` por encima de 2) o el disco del sol; un material unshaded no tiene emisión.
- **Precalentalo.** La pasada se compila la primera vez que dibuja (el stack siempre dibuja su primer frame). En Compatibility eso es un tirón: tené el stack en el nivel mientras carga, o detrás de una pantalla de carga que precaliente shaders (WarmupKit: `/add-warmup`).
- **Ningún kit depende de otro.** El juego llama a `fire()` desde su propia explosión, y pone `speed_amount` desde su propia velocidad.

## Árbol

```
Level (Node3D)
├── WorldEnvironment                      # cualquier tonemapper, glow, ajustes: PostKit los sigue
├── Sun (DirectionalLight3D)
├── Player (CharacterBody3D, player.gd)   # pone %PostStack.speed_amount y speed_heading
│   └── Camera3D
├── Explosions (Node3D, explosions.gd)    # %PostStack.fire(at, 1.0, BOOM) en cada explosión
└── PostStack                             # preset desde las opciones; camera = Camera3D; sun = Sun
```

Arrancá desde `addons/post_kit/examples/minimal/minimal.tscn` (un camino de columnas hacia un sol bajo; teclas para prender y apagar cada efecto).

## Qué va dónde

| Kit | Juego |
|---|---|
| La pasada, sus efectos, los interruptores, los presets | Qué preset (un menú de opciones), qué efectos apaga un nivel |
| El look (`looks/default.tres`) | Sus propios looks por nivel o por clima |
| `fire`, `fire_on_screen`, `clear`, los golpes | Cuándo algo explota o golpea, qué tan grande; sus propios golpes |
| `speed_amount`, `speed_heading`, `sun`, `rays_scale` | Su rapidez, su velocidad, su sol, su ciclo de día |
| El color de Compatibility (el tonemapper deshecho) | Su `Environment` |

## Listo cuando

- El `PostStack` no muestra avisos, y la vista 3D muestra los efectos como los verá el juego.
- **Fire a kick** en el inspector reproduce un anillo en la vista 3D; jugando, una explosión manda uno desde donde fue, y una corrida estira los bordes.
- Los colores con el stack prendido son iguales a los colores con todos los efectos apagados (ni más claros, ni corridos), en el renderer con el que sale el juego.
- El preset del destino más lento (el build web, un teléfono) mantiene su frame rate.
- `godot --headless --path postkit_lab --script res://addons/post_kit/tests/post_test_runner.gd` da `POSTKIT TESTS PASS` (en el repo del kit).

## Antipatrones

- Dos pasadas a pantalla completa que deberían encadenarse (un desenfoque, después un anillo): leen la misma copia de la pantalla; por eso los efectos de PostKit son una sola pasada.
- Un shader propio del juego que lee la pantalla en Compatibility y devuelve lo que leyó: aclara una imagen que ya pasó por el tonemapper (`post_display.gdshaderinc` de PostKit muestra el camino de vuelta).
- Todos los efectos prendidos en un teléfono: usá un preset.
- Pintar el look compartido en el juego: cambiá `material()`.
- Esperar de PostKit un temblor de cámara o un hit-stop: eso es del juego (godot-juicy).
