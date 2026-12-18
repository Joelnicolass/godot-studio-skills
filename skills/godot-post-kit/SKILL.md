---
name: godot-post-kit
description: >-
  Postproceso para un juego Godot 4 3D que también corre en la web, con el
  addon PostKit: un PostStack dibuja profundidad de campo suave en lo
  lejano, un desenfoque radial de velocidad, encandilamiento anamórfico en
  el sol y las lámparas, ondas de choque con un pulso de lente y bordes de
  color, rayos de sol, oclusión ambiental solo con la profundidad y sombras
  de contacto hacia el sol que dejan claro el piso al sol, y una viñeta, en
  tres pasadas a pantalla completa (los desenfoques debajo de la bruma, las
  partículas y el vidrio, la lente encima), en Compatibility (WebGL 2),
  Forward+ y Mobile. Presets low, medium y high, un material de look con todos los
  números, fire() para explosiones y golpes, se ve en la vista 3D del
  editor, y el tonemapper de Compatibility deshecho para que los colores no
  cambien. Usar cuando el usuario quiere postproceso, post-processing,
  efectos de pantalla, profundidad de campo, tilt-shift, motion blur o
  desenfoque de velocidad, encandilamiento tipo bloom, estelas de lens
  flare, ondas de choque, distorsión de pantalla en explosiones, aberración
  cromática, rayos de sol, haces de luz (god rays), SSAO en la web, sombras
  de contacto (cosas que flotan, pasto o piedritas sin sombra), una viñeta,
  presets de calidad de los efectos o /add-post. No es el temblor de
  cámara, el hit-stop, las partículas, el color grading con LUTs, ni lo que
  hace una explosión en el juego; tampoco un estilo de toda la pantalla que
  no lee la profundidad (una paleta, píxeles grandes, tramado, un televisor
  de tubo, película, un grade sobre un juego 2D): eso es FilterKit
  (/add-filter).
---

# Godot — postproceso en todos los renderers (PostKit)

Addon `addons/post_kit/` en el proyecto del **juego**. Referencia: `addons/post_kit/README.md`.

Si el addon no está:

```bash
./install.sh --addon /path/to/godot-project post_kit
```

Habilitá el plugin **PostKit**. Pedido acotado: `/add-post`. Composición: [godot-composition-first](../godot-composition-first/SKILL.md); el resto del feel (temblor, hit-stop, partículas): [godot-juicy](../godot-juicy/SKILL.md).

## Reglas

- **Solo presentación.** Las pasadas leen la pantalla y dibujan encima: ningún gameplay la lee. Sin pantalla (un servidor dedicado), el stack no dibuja nada.
- **No es FilterKit.** Un estilo de toda la pantalla que no lee la profundidad (una paleta, píxeles grandes, tramado, un televisor de tubo, grano de película, un grade, también sobre un juego 2D) es de FilterKit (`/add-filter`). Los dos pueden correr: el filtro dibuja encima de las pasadas del stack.
- **Un PostStack por vista.** Su `camera` es la cámara de la vista; su `sun`, la `DirectionalLight3D` de los rayos de sol y las sombras de contacto. Una segunda cámara del mismo mundo (un minimapa) deja las `layers` del stack fuera de su cull mask, y también un ReflectionProbe. La `light_cull_mask` del sol las incluye.
- **Preguntá primero el renderer.** En la web o en un teléfono viejo (Compatibility), PostKit es la única forma de tener profundidad de campo, oclusión ambiental y rayos de sol. En una computadora con Forward+, el SSAO, el glow y la profundidad de campo propios de Godot (`Environment`, `CameraAttributes`) se ven mejor: apagá ahí la oclusión ambiental y la profundidad de campo de PostKit, y dejá el resto. Godot no tiene sombras de contacto: dejá las de PostKit con el SSAO de Godot.
- **Tres pasadas.** La pasada de sombra oscurece la escena opaca (oclusión ambiental, sombras de contacto); la pasada de desenfoque la mueve y la desenfoca (profundidad de campo, desenfoque de velocidad, los anillos de los golpes) antes de que se dibujen las cosas transparentes, así la bruma, las partículas y el vidrio quedan encima del desenfoque, nítidos; la pasada principal es la lente encima de todo (viñeta, bordes de color, encandilamiento, rayos de sol). Para dibujar algo después de la lente (sin viñeta encima), su material va con `render_priority` 127 y un `sorting_offset` mayor que su distancia a la cámara más 100 m. Las sombras de contacto sacan solo la luz del sol, y la oclusión ambiental el resto (`ao_light_affect` en 0, como el SSAO de Godot por defecto). En Forward+ y Mobile la pasada de sombra lee la sombra del sol mismo en cada píxel (no oscurece dos veces, nada de noche); en Compatibility estima por el brillo de cada píxel (`sunlit_floor`) y la luz del sol, y sigue la pasada propia de Compatibility para un sol con sombras. Las cosas finas (pasto, varillas) quieren un `contact_thickness_m` chico. En una escena con muchas lámparas con sombra, poné las `layers` del stack en una capa que las lámparas dejan afuera de su `light_cull_mask`.
- **Las decals emisivas** también caen sobre la pasada de sombra iluminada: dejá las `layers` del stack fuera de su `cull_mask` (el stack avisa).
- **Dejá afuera lo que se sombrea solo.** Pasto con su propio sombreado, una cara: su material escribe un valor de stencil (`StandardMaterial3D`: stencil Custom, Write, Always; un shader: `stencil_mode write, compare_always, 128;`) y el `shade_skip_stencil` del stack es ese valor.
- **Un preset por nivel de calidad.** `presets/high.tres` en una computadora, medium o low en un teléfono o en la web; el menú de opciones del juego cambia `preset`. Los rayos de sol y la oclusión ambiental están solo en high: son los que más profundidad leen. Las sombras de contacto están en medium y high (`contact_steps` en el look).
- **El look son los números.** `looks/default.tres`, o una copia por nivel o por clima (duplicalo, cambiá la copia, ponela en `look`). Un dueño por número: el look. En el juego, `set_look_value(name, value)` (todas las copias que dibuja el stack), nunca el `.tres` compartido.
- **Alimentalo, no lo manejes.** `speed_amount` (0 a 1) y `speed_heading` desde la rapidez y la velocidad del jugador; `fire(punto_del_mundo, strength, kick)` desde la explosión o el golpe del juego; `fire_on_screen(píxel)` para un golpe en el HUD; `clear()` en un corte o un menú; `rays_scale` desde un ciclo de día.
- **Los golpes son recursos.** `kicks/hit.tres`, `blast.tres`, `boom.tres`, o un `PostKick` propio del juego por tipo de evento; `strength` lo escala según qué tan grande fue. Las partículas de una explosión se dibujan encima del anillo, sin que las doble.
- **El encandilamiento necesita luz por encima del umbral:** un material emisivo (`emission_energy_multiplier` por encima de 2) o el disco del sol; un material unshaded no tiene emisión.
- **Las copias del encandilamiento se desenfocan con la distancia** (`glare_blur`, 0.25; 0 para copias nítidas). Una luz chica con una estela larga (más de diez veces más larga que el ancho de la luz) se ve granulada con las 8 `glare_taps` del look: de 12 a 16 la suavizan, y cada lectura cuesta unos 0,1 ms a 1600 × 900 en un M4 (los costos del README).
- **Precalentalo.** Las pasadas se compilan la primera vez que dibujan (el stack siempre dibuja su primer frame, la pasada de sombra iluminada cuando tiene un sol): poné `sun` y `shade_skip_stencil` en la escena, no después. En Compatibility eso es un tirón: tené el stack en el nivel mientras carga, o detrás de una pantalla de carga que precaliente shaders (WarmupKit: `/add-warmup`).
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

Arrancá desde `addons/post_kit/examples/minimal/minimal.tscn` (un camino de columnas hacia un sol bajo, piedritas sin sombra propia; las teclas 1 a 8 prenden y apagan cada efecto).

## Qué va dónde

| Kit | Juego |
|---|---|
| La pasada, sus efectos, los interruptores, los presets | Qué preset (un menú de opciones), qué efectos apaga un nivel |
| El look (`looks/default.tres`) | Sus propios looks por nivel o por clima |
| `fire`, `fire_on_screen`, `clear`, los golpes | Cuándo algo explota o golpea, qué tan grande; sus propios golpes |
| `speed_amount`, `speed_heading`, `sun`, `rays_scale` | Su rapidez, su velocidad, su sol (también para las sombras de contacto), su ciclo de día |
| El color de Compatibility (el tonemapper deshecho) | Su `Environment` |

## Listo cuando

- El `PostStack` no muestra avisos, y la vista 3D muestra los efectos como los verá el juego.
- **Fire a kick** en el inspector reproduce un anillo en la vista 3D; jugando, una explosión manda uno desde donde fue, y una corrida estira los bordes.
- Los colores con el stack prendido son iguales a los colores con todos los efectos apagados (ni más claros, ni corridos), en el renderer con el que sale el juego.
- El preset del destino más lento (el build web, un teléfono) mantiene su frame rate.
- `godot --headless --path postkit_lab --script res://addons/post_kit/tests/post_test_runner.gd` da `POSTKIT TESTS PASS` (en el repo del kit).

## Antipatrones

- Dos pasadas a pantalla completa que deberían encadenarse (un desenfoque, después un anillo): leen la misma copia de la pantalla; por eso la pasada de desenfoque de PostKit tiene todos los efectos que mueven o desenfocan la imagen, su pasada de sombra solo oscurece, y su pasada principal solo oscurece las esquinas y suma (luz, la diferencia de los bordes de color).
- Un shader propio del juego que lee la pantalla en Compatibility y devuelve lo que leyó: aclara una imagen que ya pasó por el tonemapper (`post_display.gdshaderinc` de PostKit muestra el camino de vuelta).
- Todos los efectos prendidos en un teléfono: usá un preset.
- Pintar el look compartido en el juego, o `material()` para la oclusión ambiental, las sombras de contacto, la profundidad de campo o el desenfoque de velocidad (las pasadas de sombra y de desenfoque tienen sus propias copias, `shade_material()` y `blur_material()`): usá `set_look_value()`.
- Esperar de PostKit un temblor de cámara o un hit-stop: eso es del juego (godot-juicy).
