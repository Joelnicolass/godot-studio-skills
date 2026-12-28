---
description: "Laberintos, mapas de nodos, rutas y diálogos con ramas (addon GraphKit): puntos unidos por conexiones que se abren y se cierran durante la partida sin aislar a nadie; un mapa orgánico o una grilla con una llamada, caminos, senderos curvos, un minimapa y guardar, con el rng de la partida."
---

Agregá un **grafo** al **proyecto Godot del juego** con el addon GraphKit:
- los puntos y sus conexiones, armados con una llamada (`organic`, `grid`) o a mano;
- si hay un mundo que armar, un `LinkGraph3D` o `LinkGraph2D` con las escenas del juego para cada punto y cada conexión;
- lo que cambia durante la partida, decidido por el juego y con su rng.

**No** es un tablero de celdas (`/add-grid`), ni un árbol de compras (`/add-unlocks`), ni el movimiento del personaje.

Cargar: `godot-graph-kit`, `godot-composition-first`.

Si falta `addons/graph_kit/`:

```bash
./install.sh --addon /ABS/GODOT_ROOT graph_kit
```

Si está cargada `godot-studio-workflow`: orquestador → árbol (este chat si son 1–3 archivos; si no, `studio-tech-lead`) → OK → `studio-developer`. Sin subagente extra.

## 1. Alcance

Si falta, preguntá en un solo lote:

1. ¿Qué es un punto y qué es una conexión (sala y puerta, ciudad y ruta, línea y respuesta)?
2. ¿Generado o hecho a mano? Si es generado, cuántos puntos y a qué distancia.
3. ¿Cambia durante la partida? ¿Cuándo, y qué no se puede cerrar (donde está el jugador, la única salida)?
4. ¿Se ve en el mundo (2D o 3D, con qué escenas), en un mapa, o son solo datos?
5. ¿Se guarda la partida? ¿Hay un rng de la partida, o red?

## 2. Plan

Mostrá el árbol de archivos antes de tocar el juego (`[+]` nuevo, `[~]` cambia, `[-]` se borra), por ejemplo:

```
[~] levels/maze/maze.tscn          # LinkGraph3D: points, spacing, link_width, las dos escenas
[+] levels/maze/clearing.tscn      # lo que va en cada punto
[+] levels/maze/trail.tscn         # lo que va en cada conexión (build(map, number) si necesita las paredes)
[~] levels/maze/maze.gd            # rng de la partida; cuándo change_one(weight)
[~] ui/hud/hud.tscn                # LinkGraphMap, si hay mapa
```

Arrancá desde `addons/graph_kit/examples/minimal/minimal.tscn`.

## 3. Implementar

Seguí [godot-graph-kit](../skills/godot-graph-kit/SKILL.md) y `addons/graph_kit/README.md`.

- El rng es el de la partida: `LinkGraph.organic(count, spacing, rng)`, o `rng` en el nodo.
- Lo del juego va en `point_data` y `link_data`, no en las escenas de las copias.
- Para cambiar: `change_one(weight)` o `close_some(count, weight)`; `weight` devuelve 0 en lo que no se toca.
- Para guardar: `graph.to_dict()` más el `seed` y el `state` del rng.
- Decile a la persona cómo revisarlo: cambiar `rng_seed` en el inspector y mirar el mapa en el editor.

## 4. Listo cuando

- La misma semilla da el mismo mapa y los mismos cambios.
- Ningún cambio deja un punto aislado ni cierra donde está el jugador.
- Nada de reglas del juego dentro de `addons/graph_kit`.

## Antipatrones

- Un rng nuevo en cada llamada.
- Estado guardado en las copias, que se rehacen.
- `close` al azar sin `can_close`.
