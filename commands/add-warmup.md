---
description: "Una pantalla de carga que precalienta shaders y assets (addon WarmupKit): un Warmup dibuja una vez, detrás de la pantalla, lo que el nivel muestra después, así nada traba la primera vez que aparece; una WarmupScreen tapa el cambio desde el menú y carga el nivel en un hilo."
---

Agregá **una pantalla de carga que precalienta el nivel** al **proyecto Godot del juego** con el addon WarmupKit:
- un `Warmup` en cada nivel que traba, con `scan` prendido y en `scenes` / `materials` solo lo que scan no ve;
- una pantalla encima (`warmup_screen.tscn`, o una escena heredada con el look del juego);
- el nivel que arranca con `finished`, y el menú que cambia de escena con `WarmupScreen.change_scene`.

Después la persona juega desde el menú, en el destino más lento (el build web, un teléfono); el agente arma y explica.

**No** es guardar ni cargar una partida, los menús ni la red. **No** decide cuándo arranca la partida: lo decide el juego, con `finished`.

Cargar: `godot-warmup-kit`, `godot-composition-first`.

Si falta `addons/warmup_kit/`:

```bash
./install.sh --addon /ABS/GODOT_ROOT warmup_kit
```

Habilitá **WarmupKit**. Si está cargada `godot-studio-workflow`: orquestador → árbol (este chat si son 1–3 archivos; si no, `studio-tech-lead`) → OK → `studio-developer`. Sin subagente extra.

## 1. Alcance

Si falta, preguntá en un solo lote:

1. Qué traba, y cuándo: un efecto, una bala, un enemigo, una cinemática, un material; ¿solo la primera vez? (Si traba siempre, no es esto.)
2. En qué destino es peor: el build web, un teléfono, la PC; qué renderer (Compatibility, Mobile, Forward+).
3. Qué niveles, y cómo llega el juego a ellos: un menú, una selección de nivel, el flujo de MpKit (`MpFlow`).
4. Si el juego ya tiene una pantalla de carga, y su look (una escena heredada de la del kit, o la del juego manejada con `show_progress`).
5. Dónde se nombran esas escenas, materiales y entornos: exports (scan los encuentra), tipos de recurso, o rutas armadas en código (hay que listarlas). Si el nivel cambia de entorno (un ciclo de día, una cueva).
6. Qué tiene que esperar al precalentado: el arranque de la partida, el reloj, la IA, los spawns.

## 2. Plan

Mostrá el árbol de archivos antes de tocar el juego (`[+]` nuevo, `[~]` cambia, `[-]` se borra), por ejemplo:

```
[~] project.godot                           # plugin WarmupKit
[~] levels/forest/forest.tscn               # Warmup (scan prendido, screen = ui/loading/loading_screen.tscn)
[~] levels/forest/forest.gd                 # la partida arranca con %Warmup.finished
[+] ui/loading/loading_screen.tscn          # heredada de warmup_screen.tscn: el look del juego
[~] ui/menu/menu.gd                         # Play → WarmupScreen.change_scene(get_tree(), level_path, loading_screen)
```

Con MpKit: `[~]` el script del mundo conecta `progressed` → `report_world_progress` y `finished` → `report_world_loaded`, y el flow lleva `world_reports_loaded`.

Arrancá desde `addons/warmup_kit/examples/minimal/menu.tscn`.

## 3. Implementar

Seguí [godot-warmup-kit](../skills/godot-warmup-kit/SKILL.md) y `addons/warmup_kit/README.md`.

- Un `Warmup` por nivel, en el nivel. `scan` prendido; apretá **List what it warms** y comparalo con lo que trababa; listá en `scenes` / `materials` / `environments` lo que falte.
- Un material que el juego asigna en `_ready`: guardalo en la escena o listalo.
- La partida, el reloj, la IA y los spawns del nivel arrancan con `finished`.
- El menú nombra el nivel por ruta (`@export_file`), nunca con un export `PackedScene` ni un `preload`; con `failed` devuelve el botón.
- El look de la pantalla en una escena heredada; sus textos como claves de traducción.
- Con MpKit: los dos Callables de arriba; dejá `screen` vacío si la pantalla del juego ya escucha `world_load_progressed`.
- Decile a la persona cómo revisarlo: jugar desde el menú en el destino más lento; la primera ráfaga, disparo o enemigo no tiene que trabar.

## 4. Listo cuando

- El `Warmup` no muestra avisos y su lista tiene todo lo que trababa.
- Desde el menú: una sola pantalla tapa todo el cambio y la barra se llena; nada traba la primera vez que aparece.
- El build web (sin hilos) se probó en un navegador, si el juego tiene uno.
- Nada de reglas del juego, menús ni red dentro de `addons/warmup_kit`.

## Antipatrones

- Precalentar en el menú o en una escena vacía: las variantes dependen de las luces y el environment del nivel.
- Instanciar las escenas de verdad fuera de pantalla para precalentarlas: corren sus scripts.
- Un export `PackedScene` del nivel en el menú: carga con el menú.
- Arrancar la partida en `_ready` en vez de con `finished`.
- Dos pantallas de carga una encima de otra.
