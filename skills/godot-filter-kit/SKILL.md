---
name: godot-filter-kit
description: >-
  Look retro en toda la pantalla, 2D o 3D: pixelado, paleta, Game Boy, CRT, sepia, película,
  maqueta, cámara corporal. Addon FilterKit: un ScreenFilter vuelve a dibujar la imagen debajo del HUD con una paleta
  (de Lospec, por ejemplo), píxeles grandes, tramado, contorno, corrección de color, resplandor,
  líneas de televisor, grano y viñeta; 22 estilos listos, se ve en el editor y anda en la web; un
  ScreenWarp3D deforma la imagen alrededor de algo; un círculo claro sirve de mira o linterna; la imagen entera puede ondular y verse doble. Usar para un filtro de color, una LUT, dithering,
  1 bit, noir, blanco y negro, tilt-shift, aire caliente sobre un fuego, un portal que distorsiona, un mareo, un sueño, un
  shader de pantalla, opciones de look en un menú o /add-filter. No lee la profundidad: desenfoque de fondo,
  oclusión y rayos de sol son PostKit.
---

# Godot — estilos de pantalla (FilterKit)

Addon `addons/filter_kit/` en el proyecto del **juego**. Referencia: `addons/filter_kit/README.md`.

Si el addon no está:

```bash
bash <repo>/install.sh --addon-only /path/to/godot-project filter_kit  # <repo>: el clon de los kits (skill godot-kits, §5)
```

Habilitá el plugin **FilterKit** (solo para **Load palette** y la manija de `ScreenWarp3D`). Pedido acotado: `/add-filter`. Composición: [godot-composition-first](../godot-composition-first/SKILL.md).

## Reglas

- **Solo presentación.** El filtro lee la pantalla y dibuja encima: ningún gameplay la lee.
- **Un filtro por vista, en la capa correcta.** Tapa la imagen 3D y las capas de canvas debajo de su `layer`. Juego 3D: −1 (el valor por defecto), el HUD en 0 o más. Juego 2D: el mundo está en la capa 0, así que el filtro va en la 1 y el HUD en la 2 o más (si no, avisa).
- **Preguntá qué es el juego.** Un juego de pixel art tiene sus píxeles: `set_override(&"pixel_size", 0.0)` los conserva y los estilos solo cambian los colores (y `dither_size` el tamaño de su píxel; con el modo de estiramiento `viewport` el filtro ya trabaja en el tamaño del juego, así que 1). Un juego 3D o de alta resolución puede usar los estilos de píxeles tal cual.
- **La imagen se tiene que seguir entendiendo.** Una paleta corta vuelve un solo color formas de igual luminosidad: subí `palette_keep_light` (0.3 a 0.6), bajá `pixel_size` o `amount`. Mirá la escena más oscura y más cargada del juego con cada estilo antes de quedarte con él.
- **Un estilo es un `.tres`.** Un dueño por número: el estilo. Los estilos propios del juego son copias de los del kit (o `FilterStyle` nuevos) en las carpetas del juego; un menú de opciones los lista y pone `style` (null: ninguno), con `title` para la etiqueta. Nunca edites los estilos del kit en su lugar.
- **Los overrides son las decisiones del juego sobre todos los estilos** (`set_override`, `clear_override`, o asignar un `overrides` nuevo): no valores escritos en cada estilo.
- **Paletas desde archivos.** **Load palette** en un estilo lee un PNG de Lospec (a cualquier escala), un `.hex`, un `.txt` de paint.net o un `.gpl`. Hasta 64 colores; ZONES necesita por lo menos una fila entera (`palette_row_size`). NEAREST para muchos tonos, BRIGHTNESS para una rampa (una portátil, tinta y papel), ZONES para filas que son rampas cada una (las paletas de color de una portátil).
- **El color de una película es una LUT.** `lut_picture` en el estilo: una tira de 1024 × 32 que se hace en un editor de fotos a partir de `luts/neutral.png` (los pasos, en el README). No escribas un shader para eso, y no la inventes: pedila, o ajustá la corrección de color. Para un golpe o una muerte, `dramatic_lut.py` de [godot-vfx-direction](../godot-vfx-direction/SKILL.md) hace una.
- **Una cámara corporal, de teléfono o de vigilancia** son las etapas de lente, obturador y compresión de un estilo propio (la receta está en el README). El barrido sigue solo el giro de la `Camera3D`: no lo conectes. Con `lens_curve`, abrí la cámara con `style.lens_fov(fov, aspect)`. Ofrecé apagar el barrido y la lente en las opciones, para quien se marea.
- **Lo que deforma la imagen alrededor de algo es `ScreenWarp3D`**: aire caliente, un portal, una aparición. Va adentro de la escena de la cosa (`radius`, su tamaño); el look va una sola vez, en el estilo del `ScreenFilter` (`warp_bend`, `warp_smear`, `warp_fringe`) o en sus `overrides`, y es el mismo para todos. El juego mueve solo `strength`, con un tween. Si se lee un círculo, subí `fray` del nodo (0.5 a 0.9); si además se ve de lejos, `warp_full` 60 en el estilo. Hasta 8 a la vez. No lee la profundidad: detrás de una pared deforma la pared. La onda que se expande de una explosión es de PostKit, y un tajo que rasga la pantalla, de StrokeKit.
- **Mirar por un círculo (mira, catalejo, linterna, una lente que se carga) es el grupo Spot.** El look va en el estilo (`spot_dim`, `spot_blur`, `spot_soft`, `spot_warp`); el juego mueve en cada frame, después de la cámara, `spot_strength`, `spot_center` y `spot_radius` del `ScreenFilter`. Una carga o una tensión que crece se anima con `spot_stir` (cuánto hierve el aire) y `spot_reach` (hasta dónde llega). Para seguir algo en 3D copiá `follow()` de `examples/spot/spot.gd`. No escribas otro shader ni pongas una textura con un agujero en el HUD. Es un efecto de la pantalla, no una luz: una linterna que ilumina el mundo es un `SpotLight3D`.
- **Un mareo, un sueño, un golpe, un lugar que cambia: la imagen entera es `adrift` y `echoes`**, en el `ScreenFilter`. `adrift` toma el empuje, las vetas y los colores del grupo Warp del estilo (sin eso no hace nada, y avisa); `echoes` (ver doble) anda con cualquier estilo. El juego los mueve con un tween que siempre vuelve a 0. No pongas un `ScreenWarp3D` enorme para eso ni escribas otro shader. Cuestan más que todo lo demás del kit (cerca de 1,5 ms los dos en una M4): son para un momento. A quien se marea, ofrecele una opción que los apague.
- **No es PostKit.** FilterKit lee solo la imagen terminada (también 2D); la profundidad de campo, la oclusión ambiental, los rayos de sol y el encandilamiento que leen la profundidad son de PostKit (`/add-post`). Pueden correr los dos: el filtro dibuja encima de las pasadas de PostKit.
- **Ningún kit depende de otro.** El juego pone `style` desde su propio menú.

## Árbol

```
Level (Node3D)
├── WorldEnvironment
├── Player
│   └── Camera3D
├── ScreenFilter                      # style desde las opciones; layer −1
└── Hud (CanvasLayer)                 # capa 1: nunca filtrado
```

```
Level (Node2D)
├── World …                           # capa 0
├── ScreenFilter                      # capa 1; pixel art: overrides = {pixel_size = 0}
└── Hud (CanvasLayer)                 # capa 2
```

Arrancá desde `addons/filter_kit/examples/minimal/minimal.tscn` (← / → estilos, ↑ / ↓ cantidad, P conserva los propios píxeles de la imagen). La deformación: `examples/warp/warp.tscn` (con 3, la imagen entera). El círculo: `examples/spot/spot.tscn`.

## Qué va dónde

| Kit | Juego |
|---|---|
| La pasada, sus etapas, los 22 estilos | Qué estilos ofrece, sus propias copias y paletas |
| `style`, `amount`, `enabled`, `overrides`, `layer` | El menú de opciones, qué estilo usa un nivel o un clima, que uno aparezca de a poco, esconderlo para un modo foto |
| **Load palette**, los lectores de paletas | Sus archivos de paleta |

## Listo cuando

- El `ScreenFilter` no muestra avisos y la vista 2D o 3D muestra el estilo.
- El HUD nunca se filtra (salvo que el juego lo quiera).
- Con cada estilo que ofrece el juego, su escena más oscura y más cargada se sigue entendiendo (figuras contra el fondo, texto en el mundo).
- `godot --headless --path filterkit_lab --script res://addons/filter_kit/tests/filter_test_runner.gd` da `FILTERKIT TESTS PASS` (en el repo del kit).

## Antipatrones

- Volver a pixelar un juego de pixel art: una segunda grilla sobre la suya. Usá `pixel_size` 0.
- El filtro en la capa −1 en un juego 2D: el mundo se dibuja encima.
- Cambiar un estilo del kit en el juego para retocar un filtro: cambia todos los filtros que lo usan, y su archivo en el editor. Usá `overrides` o una copia.
- Un shader de pantalla propio del juego para una paleta, una corrección de color o aire caliente: las etapas de FilterKit están apagadas en 0 y probadas en todos los renderers.
