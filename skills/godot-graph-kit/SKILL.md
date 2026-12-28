---
name: godot-graph-kit
description: >-
  Laberintos que cambian, mapas de nodos, rutas entre ciudades, salas
  conectadas y diálogos con ramas en un juego Godot 4, con el addon GraphKit:
  un LinkGraph guarda puntos y conexiones, en los dos sentidos o en uno,
  que se abren y se cierran durante la partida sin dejar a nadie aislado. Un
  mapa orgánico o una grilla con una llamada, caminos por cantidad, largo o
  costo propio, a dónde se llega, guardar y cargar, y el azar siempre del rng
  de la partida. LinkGraph2D y LinkGraph3D ponen una escena tuya en cada punto
  y en cada conexión, LinkCurves hace senderos curvos que no se tocan, y
  LinkGraphMap dibuja el mapa. Usar cuando el usuario quiere un grafo, un
  laberinto, un mapa de nodos (estilo roguelike), rutas entre ciudades,
  habitaciones conectadas, senderos generados, un diálogo con ramas, puertas
  que se abren y se cierran sin cortar el paso, un minimapa, o /add-graph. No es un tablero de celdas (GridKit), ni un árbol
  de compras con requisitos (UnlockKit), ni el movimiento por el mundo.
---

# Godot — grafos (GraphKit)

Addon `addons/graph_kit/` en el proyecto del **juego**. Referencia: `addons/graph_kit/README.md`.

Si el addon no está:

```bash
./install.sh --addon /path/to/godot-project graph_kit
```

No hay nada que habilitar. Pedido acotado: `/add-graph`. Composición: [godot-composition-first](../godot-composition-first/SKILL.md).

## Reglas

- **Elegí la pieza más chica que alcance.** Solo datos (un diálogo, una red de rutas): `LinkGraph`. Un mundo que se arma con escenas: `LinkGraph3D` o `LinkGraph2D`. Un minimapa: `LinkGraphMap` con el mismo `graph`.
- **El grafo no sabe qué significa nada.** Cada punto y cada conexión es un número que no se reutiliza. Lo del juego (el texto, el peaje, el tipo de sala) va en `point_data` y `link_data`, con datos que aguanten JSON si se guarda la partida.
- **El azar es de la partida.** `LinkGraph.organic(count, spacing, rng)` recibe el generador y el grafo sigue con él. En un grafo hecho a mano o con `grid`, asigná `graph.rng` antes de `close_some` o `change_one`. En los nodos: `rng_seed` (0: una semilla propia, distinta cada vez) o `rng` con el de la partida.
- **Cerrar sin cortar el paso.** `close(link)` hace lo que le piden aunque aísle un punto. Si importa, preguntá `can_close(link)`, o usá `close_some(count, weight)` y `change_one(weight)`, que ya preguntan. `min_exits` es cuántas salidas conserva cada punto.
- **`weight` protege lo que el jugador está mirando.** Es un `func(link: int) -> float`: 0 es nunca. Devolvé 0 para la conexión donde está el jugador.
- **Un costo es una función.** `find_path(a, b)` da la de menos conexiones; `find_path(a, b, graph.length_of)`, la más corta; con una función propia, la más barata.
- **Las copias se rehacen.** Los nodos vuelven a crear sus escenas cuando se agrega, se saca o se mueve algo (abrir y cerrar no). No guardes estado en ellas: va en `point_data` y `link_data`.
- **La escena de una conexión va sin script si alcanza.** Se pone en el medio, con su X hacia el segundo punto. Con `func build(map, number)` recibe su número, y con `is_open` sigue a la conexión.
- **Curvas:** `LinkCurves.bend(graph, radius, width)` devuelve las conexiones donde no entró ninguna curva. Decidí qué hacer con ellas: sacarlas, o dejarlas rectas.
- **Ningún kit depende de otro.** En red, el host decide y manda qué conexión se abrió o se cerró, o cada peer hace lo mismo con el mismo rng.

## Árbol

```
Level (Node3D)
├── LinkGraph3D            # points, spacing, rng_seed; point_scene = room.tscn, link_scene = trail.tscn
├── Player
└── Hud (CanvasLayer)
    └── LinkGraphMap       # graph = el del LinkGraph3D; set_marker(at, angle)
```

Arrancá desde `addons/graph_kit/examples/minimal/minimal.tscn` (**New** arma otro, **Change** cierra una conexión y abre otra).

## Qué va dónde

| Kit | Juego |
|---|---|
| Qué une qué, qué está abierto, caminos, a dónde se llega | Qué es un punto (una sala, una ciudad, una línea de diálogo) |
| Armar un mapa orgánico o una grilla, y sus curvas | Las escenas de cada punto y de cada conexión |
| Cerrar y abrir sin aislar a nadie | Cuándo cambia, y qué conexiones no se tocan (`weight`) |
| Dibujar el mapa | Qué se ve del mapa y dónde está el jugador (`to_graph(position)`) |

## Listo cuando

- La misma semilla da el mismo mapa y los mismos cambios.
- Después de cada cambio, `graph.is_whole()` sigue en `true` (si el juego lo necesita).
- Ninguna conexión donde está el jugador se cierra.
- Guardar y cargar da lo mismo: `LinkGraph.from_dict(saved, rng)` con el `seed` y el `state` del rng.
- `godot --headless --path graphkit_lab --script res://addons/graph_kit/tests/graph_test_runner.gd` da `GRAPHKIT TESTS PASS` (en el repo del kit).

## Antipatrones

- Un `RandomNumberGenerator` nuevo en cada llamada: la partida no se repite con su semilla.
- Guardar el estado de una sala en su escena: se pierde cuando el nodo la rehace.
- Cerrar con `close` una conexión al azar sin preguntar `can_close`.
- Usarlo para un tablero de celdas con distancias y alcance: es GridKit.
- Usarlo para un árbol de mejoras con costos y requisitos: es UnlockKit.
