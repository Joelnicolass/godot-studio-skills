---
description: "Agrega un look a toda la pantalla: pixelado, paleta, CRT, Game Boy, sepia, película, 2D o 3D (FilterKit)."
---

Agregá **estilos de pantalla** al **proyecto Godot del juego** con el addon FilterKit:
- un `ScreenFilter` en cada vista, en la capa correcta (debajo del HUD);
- los estilos que ofrece el juego (los del kit, copias de ellos, o sus propias paletas);
- el juego poniendo `style` desde un menú o un nivel, y sus overrides (un juego de pixel art conserva sus propios píxeles).

Después la persona juega y cambia de estilo; el agente arma y explica.

**No** es el postproceso que lee la profundidad (`/add-post`), ni el arte propio del juego. **No** decide qué look tiene que tener un nivel.

Cargar: `godot-filter-kit`, `godot-composition-first`.

Si falta `addons/filter_kit/`:

```bash
bash <repo>/install.sh --addon-only /ABS/GODOT_ROOT filter_kit  # <repo>: el clon de los kits (skill godot-kits, §5)
```

Habilitá **FilterKit**. Si está cargada `godot-studio-workflow`: orquestador → árbol (este chat si son 1–3 archivos; si no, `studio-tech-lead`) → OK → `studio-developer`. Sin subagente extra.

## 1. Alcance

Si falta, preguntá en un solo lote:

1. ¿2D o 3D? ¿El arte es pixel art (entonces los estilos no lo tienen que volver a pixelar)?
2. Qué looks: la paleta de una consola, la de una portátil, 1 bit, sepia o noir, película, un televisor de tubo, una maqueta, una cámara corporal o de teléfono, una corrección de color o una LUT que ya tenga; o algo que deforma la imagen a su alrededor (aire caliente, un portal), o la imagen entera por un momento (un mareo, un sueño). Una referencia (una captura, una paleta de Lospec) ayuda.
3. ¿Fijo por nivel, o lo elige el jugador en un menú de opciones?
4. Dónde está el HUD (¿una CanvasLayer? ¿en qué capa?), y si se tiene que filtrar.

## 2. Plan

Mostrá el árbol de archivos antes de tocar el juego (`[+]` nuevo, `[~]` cambia, `[-]` se borra), por ejemplo:

```
[~] project.godot                                  # plugin FilterKit
[~] main/main.tscn                                 # ScreenFilter: layer, un estilo por defecto
[+] content/looks/dungeon.tres                     # una copia de styles/nes.tres, ajustada para el juego
[+] content/looks/palettes/dungeon.png             # la paleta que leyó Load palette
[~] ui/settings.gd                                 # look → ScreenFilter.style; pixel art: set_override(&"pixel_size", 0.0)
```

Arrancá desde `addons/filter_kit/examples/minimal/minimal.tscn`.

## 3. Implementar

Seguí `godot-filter-kit` y `addons/filter_kit/README.md`.

- Un `ScreenFilter` por vista: `layer` −1 en 3D, 1 en 2D con el HUD en 2 o más.
- Estilos: los del kit, o copias en las carpetas del juego ajustadas en el inspector mientras la vista las muestra; paletas con **Load palette**.
- Un juego de pixel art: `set_override(&"pixel_size", 0.0)` (y `dither_size` del tamaño de su píxel).
- Un estilo que tapa la imagen: `palette_keep_light`, un `pixel_size` más chico, o `amount` debajo de 1.
- Una cámara corporal: las etapas de lente, obturador y compresión en un estilo propio (receta en el README), `camera.fov = style.lens_fov(fov, aspect)`, y una opción que apague el barrido.
- Aire caliente, un portal: un `ScreenWarp3D` en la escena de la cosa, `warp_bend` y `warp_smear` en el estilo (o en `overrides`), y el juego mueve `strength`. Que no se lea un círculo: `fray` en el nodo, y `warp_full` en el estilo si se ve de lejos. Arrancá desde `examples/warp/warp.tscn`.
- Un mareo, un sueño, ver doble: `warp_bend` y `warp_smear` en el estilo (o en `overrides`), y el juego lleva `adrift` y `echoes` del `ScreenFilter` con un tween que vuelve a 0. `daze()` en `examples/warp/warp.gd`. Una opción que los apague.
- Una mira, una linterna, una lente que busca algo: `spot_dim` y `spot_blur` en el estilo (o en `overrides`), y el juego mueve `spot_strength`, `spot_center` y `spot_radius` del `ScreenFilter` (con una carga, también `spot_stir` y `spot_reach`). Arrancá desde `examples/spot/spot.tscn`.
- Un menú de opciones pone `style` (null: ninguno) y muestra `title`.
- Decile a la persona cómo revisarlo: cambiar de estilo en el menú, en la escena más oscura y más cargada.

## 4. Listo cuando

- Ningún `ScreenFilter` muestra avisos; la vista muestra el estilo; el HUD no se filtra.
- La escena más oscura y más cargada del juego se entiende con cada estilo que ofrece.
- Nada de reglas del juego dentro de `addons/filter_kit`.

## Antipatrones

- Volver a pixelar pixel art.
- Los estilos del kit editados en su lugar: copias en las carpetas del juego.
- Los números de un estilo en el código del juego en vez de un `.tres`.
