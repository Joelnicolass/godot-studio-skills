# Cambios de GraphKit

## 0.2.0

- **El azar lo da tu juego.** El kit ya no crea un `RandomNumberGenerator` por su cuenta:
  - `LinkGraph.organic(count, spacing, rng)` recibe el generador, y el grafo sigue con él.
  - `grid(columns, rows, spacing)` y `from_positions(positions)` ya no piden semilla.
  - `close_some` y `change_one` necesitan `graph.rng`. Sin él avisan con un error y no cambian nada.
  - `to_dict()` no guarda el generador; `from_dict(saved, rng)` lo recibe.
- `LinkGraph2D` y `LinkGraph3D`: `graph_seed` pasa a llamarse `rng_seed` (0: una semilla propia, distinta cada vez) y se suma `rng`, para darles el de la partida.
- Los colores de `LinkGraphMap` explican en el inspector para qué son.
- **Tests:** 43.

Qué actualizar: `LinkGraph.organic(20, 10.0, 7)` pasa a `LinkGraph.organic(20, 10.0, rng)` y `graph_seed` a `rng_seed`, también en las escenas. La misma semilla puede dar otro grafo que en 0.1.1.

## 0.1.1

- Arreglado: con conexiones anchas (casi la mitad del radio de un punto, o más), dos que salían juntas del mismo punto se tocaban en la boca. Ahora salen separadas siempre que el punto sea grande. Cambian las curvas que da una misma semilla.

## 0.1.0

- Primera versión: `LinkGraph` (el grafo), `LinkCurves` (conexiones curvas), `LinkGraph2D` y `LinkGraph3D` (el grafo en una escena), `LinkGraphMap` (el mapa), un ejemplo mínimo y tests con varios tipos de grafo.
