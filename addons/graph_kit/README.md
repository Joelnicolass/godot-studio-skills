# <img src="icons/graph_kit.svg" width="32" height="32" alt=""> GraphKit

Puntos unidos por conexiones, para cualquier juego: habitaciones y puertas, ciudades y rutas, las líneas de un diálogo. Las conexiones van en los dos sentidos o en uno solo, y se abren y se cierran durante la partida.

GraphKit **no tiene** reglas de juego, red ni autoload: qué significa cada punto y cuándo se cierra algo lo decide tu juego.

## Instalar

```bash
./install.sh --addon /path/to/godot-project graph_kit
```

No hay nada que configurar.

## Con un nodo

1. Agregá un `LinkGraph3D` (o un `LinkGraph2D`) a tu escena.
2. Asignale tu escena para los puntos y tu escena para las conexiones. No necesitan script. Sin escenas, dibuja líneas.
3. Elegí en el inspector cuántos puntos, la separación, la semilla (`rng_seed`) y, si querés, el ancho de las curvas.

Cuando tu juego lo decida, cambiá algo: `$LinkGraph3D.graph.change_one()`.

## Con una función

```gdscript
var graph := LinkGraph.organic(20, 10.0, rng)  # 20 puntos, a 10 o más de distancia
var graph := LinkGraph.grid(5, 4, 10.0)        # 5 columnas y 4 filas
```

`rng` es el `RandomNumberGenerator` de tu partida. El kit no crea ninguno: así, con la misma semilla, la partida entera se repite igual.

O a mano, un punto y una conexión por vez:

```gdscript
var graph := LinkGraph.new()
var inn := graph.add_point(Vector2(0, 0))
var port := graph.add_point(Vector2(50, 0))
var road := graph.add_link(inn, port)

graph.find_path(inn, port)  # [inn, port]
graph.close(road)
graph.find_path(inn, port)  # []
```

## Ejemplos

**Un diálogo.** No hacen falta posiciones, y cada conexión va en un solo sentido:

```gdscript
var talk := LinkGraph.new()
var hello := talk.add_point(Vector2.ZERO, "Hola.")
var secret := talk.add_point(Vector2.ZERO, "¡Más bajo!")
var ask := talk.add_link(hello, secret, true, "Sé quién sos.")
talk.close(ask)       # hasta que el jugador lo averigüe
talk.exits_of(hello)  # las respuestas que hay ahora; su texto está en talk.link_data
```

**Rutas con peaje.** Vos decís cuánto cuesta cada conexión:

```gdscript
roads.find_path(a, b)                   # la de menos conexiones
roads.find_path(a, b, roads.length_of)  # la más corta
roads.find_path(a, b, func(link): return roads.link_data[link]["toll"])  # la más barata
```

**Un laberinto que cambia.** Nada queda aislado:

```gdscript
graph.close_some(6)   # cierra 6 al azar
graph.change_one()    # cierra una y abre otra
```

El azar sale de `graph.rng`: `organic` deja ahí el que le diste. En un grafo hecho a mano o con `grid`, asignalo antes (`graph.rng = rng`).

**Senderos curvos.** Una llamada, y desde un punto no se ve el siguiente:

```gdscript
LinkCurves.bend(graph, 5.0, 2.0)                 # puntos de radio 5, senderos de 2 de ancho
LinkCurves.sides(graph.line_of(link), 2.0, 5.0)  # dónde van las dos paredes
```

`examples/minimal/minimal.tscn` (F6): 20 puntos con sus conexiones curvas y el mapa en la esquina. **New** arma otro y **Change** cierra una conexión y abre otra.

## Lo que conviene saber

- **Son números.** Cada punto y cada conexión es un número que no se vuelve a usar. Lo que tu juego quiera guardar de cada uno va en `point_data` y `link_data`.
- **`close` hace lo que le pedís**, aunque corte el paso. Si te importa, preguntá antes `can_close`: dice que no cuando no queda otro camino o cuando un punto quedaría con menos salidas que `min_exits`. `close_some` y `change_one` ya preguntan.
- **`weight` dice qué es más probable** en `close_some` y `change_one`: un `func(link: int) -> float` donde 2 es el doble que 1, y 0 es nunca. Sirve para no tocar la conexión donde está el jugador.
- **La misma semilla da siempre lo mismo**, el grafo y los cambios. El nodo arma su generador con `rng_seed` (0: una semilla propia, distinta cada vez). Para usar el de tu partida, asignalo en `rng`: desde ahí, `rng_seed` no lo toca.
- **Al guardar**, `to_dict()` no incluye el `rng`, porque es de tu partida: guardá su `seed` y su `state` con lo demás, y pasalo al cargar, `LinkGraph.from_dict(saved, rng)`. En JSON guardalos como texto (`str(rng.state)`): son números muy largos y JSON los redondea.
- **Curvas.** `bend` usa la curva más suave que tape la vista sin acercarse a otro punto ni a otra conexión. Si ninguna la tapa, usa la más suave que entre. Devuelve las conexiones donde no entró ninguna: quedan rectas aunque toquen algo, y vos decidís si las sacás. El nodo las deja.
- **La copia de una conexión** va en el medio de ella, con su X hacia el segundo punto. Si su script tiene `func build(map, number)`, recibe su número; con `map.sides_of(number)` tiene las paredes vistas desde ahí. Si tiene `is_open`, sigue a la conexión.
- **Las copias se rehacen** cuando se agrega, se saca o se mueve un punto o una conexión: lo que guardes en ellas se pierde, así que guardalo en `point_data` y `link_data`. Abrir y cerrar no las rehace.
- **Tu grafo le gana al inspector.** Desde que asignás `graph`, los números del inspector ya no arman otro.
- **Tamaño.** Está pensado para mapas de hasta unos cientos de puntos.

## API

| `LinkGraph` | |
| --- | --- |
| `organic(count, spacing, rng)`, `grid(columns, rows, spacing)`, `from_positions(positions)` | Un grafo con una llamada |
| `add_point(at, data)`, `add_link(from, to, one_way, data)`, `remove_point`, `remove_link`, `move_point`, `set_line` | Armarlo a mano |
| `open(link)`, `close(link)`, `can_close(link)`, `close_some(count, weight)`, `change_one(weight)` | Abrir y cerrar |
| `points()`, `links()`, `open_links()`, `closed_links()` | Recorrerlo |
| `exits_of(point)`, `neighbors_of(point)`, `links_of(point)`, `link_between(from, to, cost)`, `ends_of(link)`, `other_end(link, point)` | Qué une qué |
| `has_point`, `position_of`, `line_of(link, from)`, `length_of`, `is_open`, `is_one_way` | Cómo es cada uno |
| `find_path(from, to, cost)`, `distances_from(from, cost)`, `can_reach(from, to)`, `is_whole()` | Caminos |
| `nearest_point(at)`, `nearest_link(at)` | Dónde está el jugador |
| `to_dict()`, `from_dict(saved, rng)` | Guardar |
| `point_data`, `link_data`, `min_exits`, `rng` | Propiedades |
| `link_opened(link)`, `link_closed(link)`, `changed` | Señales |

| Lo demás | |
| --- | --- |
| `LinkGraph2D`, `LinkGraph3D` | `graph`, `rng_seed`, `rng`, `rebuild()`, `to_graph(world_position)`, `line_of(link)`, `sides_of(link)`, señal `rebuilt` |
| `LinkGraphMap` (Control) | Dibuja un grafo: `graph`, `path`, `point_colors`, `set_marker(at, angle)`, `to_map(at)` |
| `LinkCurves` | `bend(graph, radius, width)`, `sides(line, width, radius)`, `hides(line, width, radius)` |
| `LinkLayout` | `scatter(count, spacing, rng)`, `neighbors(positions)`: las posiciones y los pares de `organic` por separado |

## Tests

```bash
godot --headless --path <project> --script res://addons/graph_kit/tests/graph_test_runner.gd
```
