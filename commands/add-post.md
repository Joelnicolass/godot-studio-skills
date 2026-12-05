---
description: "Postproceso que también corre en la web (addon PostKit): un PostStack dibuja profundidad de campo, desenfoque de velocidad, encandilamiento, ondas de choque, rayos de sol, oclusión ambiental y una viñeta en una pasada, con presets low, medium y high; fire() para las explosiones."
---

Agregá **postproceso** al **proyecto Godot del juego** con el addon PostKit:
- un `PostStack` en cada nivel con su cámara, su sol y un preset (desde las opciones del juego si las tiene);
- un look (el de por defecto o una copia propia del juego) con los números de su clima;
- el juego alimentándolo: la velocidad para el desenfoque de velocidad, `fire()` en las explosiones y los golpes.

Después la persona juega, corre y hace explotar algo; el agente arma y explica.

**No** es el temblor de cámara, el hit-stop ni las partículas (`/add-juicy`), ni el color grading. **No** decide qué hace una explosión en el juego.

Cargar: `godot-post-kit`, `godot-composition-first`.

Si falta `addons/post_kit/`:

```bash
./install.sh --addon /ABS/GODOT_ROOT post_kit
```

Habilitá **PostKit**. Si está cargada `godot-studio-workflow`: orquestador → árbol (este chat si son 1–3 archivos; si no, `studio-tech-lead`) → OK → `studio-developer`. Sin subagente extra.

## 1. Alcance

Si falta, preguntá en un solo lote:

1. Qué renderer y qué destinos: ¿la web o un teléfono (Compatibility), una computadora (Forward+, Mobile)? ¿Un menú de opciones con niveles de calidad?
2. Qué efectos: profundidad de campo (y un aire de tilt-shift), desenfoque de velocidad, encandilamiento en las luces, ondas de choque en explosiones y golpes, rayos de sol, oclusión ambiental, viñeta. Una referencia (una captura, un juego) ayuda.
3. Qué se mueve rápido (un auto, un corredor) y de dónde sale su velocidad.
4. Qué explota o golpea, y qué tan grande: un golpe, una explosión, una explosión grande.
5. El sol: ¿una `DirectionalLight3D`? ¿Un ciclo de día?
6. Otras cámaras del mismo mundo (un minimapa, un espejo) que no deberían recibir los efectos.

## 2. Plan

Mostrá el árbol de archivos antes de tocar el juego (`[+]` nuevo, `[~]` cambia, `[-]` se borra), por ejemplo:

```
[~] project.godot                                  # plugin PostKit
[~] levels/road/road.tscn                          # PostStack: camera, sun, preset
[+] levels/road/road_look.tres                     # copia de looks/default.tres, ajustada para el nivel
[~] player/player.gd                               # %PostStack.speed_amount / speed_heading desde la velocidad
[~] weapons/explosion.gd                           # %PostStack.fire(global_position, size, BOOM)
[~] ui/settings.gd                                 # calidad → PostStack.preset (low / medium / high)
```

Arrancá desde `addons/post_kit/examples/minimal/minimal.tscn`.

## 3. Implementar

Seguí [godot-post-kit](../skills/godot-post-kit/SKILL.md) y `addons/post_kit/README.md`.

- Un `PostStack` por nivel: `camera`, `sun`, un preset (high en una computadora, medium o low en un teléfono o en la web). En Forward+, el SSAO y la profundidad de campo propios de Godot en vez de los de PostKit.
- Un look: el de por defecto, o una copia para el nivel, ajustada en el inspector mientras la vista 3D la muestra.
- La rapidez del jugador → `speed_amount` (0 a 1) y su velocidad → `speed_heading`.
- Cada explosión o golpe → `fire(punto, strength, kick)` (los golpes del kit o un `PostKick` propio del juego); un golpe en el HUD → `fire_on_screen`; un corte o un menú → `clear()`.
- Una cámara de minimapa deja las `layers` del stack fuera de su cull mask.
- Decile a la persona cómo revisarlo: seleccionar el PostStack y apretar **Fire a kick**; después jugar: correr, hacer explotar algo, mirar al sol.

## 4. Listo cuando

- Ningún `PostStack` muestra avisos; la vista 3D muestra los efectos.
- Con todos los efectos apagados y con el stack prendido, los colores son iguales donde nada se dobla, se desenfoca ni brilla.
- El build web o el teléfono, si el juego tiene uno, mantiene su frame rate con su preset.
- Nada de reglas del juego dentro de `addons/post_kit`.

## Antipatrones

- Un segundo shader a pantalla completa del juego que debería encadenarse con el de PostKit: leen la misma pantalla.
- Todos los efectos prendidos para la web o un teléfono.
- Los números del look en el código del juego en vez de un look `.tres`.
