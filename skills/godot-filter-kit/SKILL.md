---
name: godot-filter-kit
description: >-
  Estilos de pantalla para un juego Godot 4, 2D o 3D, con el addon
  FilterKit: un ScreenFilter vuelve a dibujar la imagen terminada debajo del
  HUD con una paleta (NEAREST en OKLab, una rampa tramada de oscuro a claro,
  o paletas elegidas por zona), píxeles grandes, tramado ordenado, un
  contorno, una corrección de color, una franja de desenfoque (maqueta),
  resplandor, líneas de televisor de tubo, grano de película y una viñeta,
  cada etapa apagada en 0, mezclado con la imagen por amount. 22 estilos (8
  bits, portátiles, PICO-8, 1 bit, sepia, noir, película, televisor de tubo,
  maqueta), overrides sobre todos los estilos (un juego de pixel art
  conserva sus propios píxeles), Load palette desde un PNG de Lospec, .hex,
  .txt o .gpl, se ve en las vistas 2D y 3D del editor, en Compatibility (WebGL 2),
  Forward+ y Mobile. Usar cuando el usuario quiere un look retro, una paleta,
  un filtro de color, pixelado, tramado (dithering), un CRT o líneas de
  barrido, un look de Game Boy o de NES, 1 bit, sepia o blanco y negro, grano
  de película, una corrección de color sobre un juego 2D, una maqueta
  tilt-shift, un shader de pantalla sobre todo el juego, opciones de look en
  un menú, o /add-filter. No es el postproceso que lee la profundidad
  (PostKit: profundidad de campo, oclusión ambiental, rayos de sol), ni el
  arte propio de un juego.
---

# Godot — estilos de pantalla (FilterKit)

Addon `addons/filter_kit/` en el proyecto del **juego**. Referencia: `addons/filter_kit/README.md`.

Si el addon no está:

```bash
./install.sh --addon /path/to/godot-project filter_kit
```

Habilitá el plugin **FilterKit** (solo para **Load palette**). Pedido acotado: `/add-filter`. Composición: [godot-composition-first](../godot-composition-first/SKILL.md).

## Reglas

- **Solo presentación.** El filtro lee la pantalla y dibuja encima: ningún gameplay la lee.
- **Un filtro por vista, en la capa correcta.** Tapa la imagen 3D y las capas de canvas debajo de su `layer`. Juego 3D: −1 (el valor por defecto), el HUD en 0 o más. Juego 2D: el mundo está en la capa 0, así que el filtro va en la 1 y el HUD en la 2 o más (si no, avisa).
- **Preguntá qué es el juego.** Un juego de pixel art tiene sus píxeles: `set_override(&"pixel_size", 0.0)` los conserva y los estilos solo cambian los colores (y `dither_size` el tamaño de su píxel; con el modo de estiramiento `viewport` el filtro ya trabaja en el tamaño del juego, así que 1). Un juego 3D o de alta resolución puede usar los estilos de píxeles tal cual.
- **La imagen se tiene que seguir entendiendo.** Una paleta corta vuelve un solo color formas de igual luminosidad: subí `palette_keep_light` (0.3 a 0.6), bajá `pixel_size` o `amount`. Mirá la escena más oscura y más cargada del juego con cada estilo antes de quedarte con él.
- **Un estilo es un `.tres`.** Un dueño por número: el estilo. Los estilos propios del juego son copias de los del kit (o `FilterStyle` nuevos) en las carpetas del juego; un menú de opciones los lista y pone `style` (null: ninguno), con `title` para la etiqueta. Nunca edites los estilos del kit en su lugar.
- **Los overrides son las decisiones del juego sobre todos los estilos** (`set_override`, `clear_override`, o asignar un `overrides` nuevo): no valores escritos en cada estilo.
- **Paletas desde archivos.** **Load palette** en un estilo lee un PNG de Lospec (a cualquier escala), un `.hex`, un `.txt` de paint.net o un `.gpl`. Hasta 64 colores; ZONES necesita por lo menos una fila entera (`palette_row_size`). NEAREST para muchos tonos, BRIGHTNESS para una rampa (una portátil, tinta y papel), ZONES para filas que son rampas cada una (las paletas de color de una portátil).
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

Arrancá desde `addons/filter_kit/examples/minimal/minimal.tscn` (← / → estilos, ↑ / ↓ cantidad, P conserva los propios píxeles de la imagen).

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
- Un shader de pantalla propio del juego para una paleta o una corrección de color: las etapas de FilterKit están apagadas en 0 y probadas en todos los renderers.
