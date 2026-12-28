---
name: godot-grid-kit
description: >-
  Tableros de hexágonos o de cuadrados en un juego Godot 4 3D, con el addon
  GridKit: la grilla como datos puros (CellGrid: HexGrid y SquareGrid, con
  valores por casilla, vecinos, distancia, rango, caminos con costo y flood), el
  mapa como un recurso que se guarda (GridLayout), un GridBoard que lo muestra,
  un GridView3D que dibuja una escena por casilla y reporta clics y hover sin
  colliders, GridCursor para marcar casillas, GridPathCursor para mostrar un
  camino con flechas, GridOutline para dibujar paredes o un cerco alrededor del
  tablero, niebla de guerra por jugador
  (CellFog y GridFog: oculta, explorada, visible) y un pincel en la vista 3D
  del editor para pintar el terreno, subir y bajar la altura de cada casilla y
  agregar o quitar casillas con deshacer. Usar
  cuando el usuario quiere un tablero, una grilla de hexágonos o de cuadrados,
  un juego de estrategia por turnos, táctico, de mesa o un puzzle sobre una
  grilla, pintar un mapa en el editor, caminos o rangos de movimiento sobre una
  grilla, niebla de guerra o casillas exploradas, o /add-grid. No son las reglas
  del juego, las unidades, los turnos ni la red.
---

# Godot — tableros de hexágonos o de cuadrados (GridKit)

Addon `addons/grid_kit/` en el proyecto del **juego**. Referencia: `addons/grid_kit/README.md`.

Si el addon no está:

```bash
./install.sh --addon /path/to/godot-project grid_kit
```

Habilitá el plugin **GridKit** (la barra del pincel en la vista 3D; los nodos andan sin él). Pedido acotado: `/add-grid`. Composición: [godot-composition-first](../godot-composition-first/SKILL.md).

## Reglas

- **Dos formas, una API.** `HexGrid` (pointy-top, odd-r) y `SquareGrid` (`diagonals` apagado: 4 vecinas y Manhattan; encendido: 8 y Chebyshev). Se elige con `shape` en el `GridBoard`. El código del juego no pregunta la forma: usa `grid.neighbors`, `grid.distance`, `grid.cells_in_range`.
- **Las reglas usan la grilla, no los nodos.** El estado de la partida guarda un `CellGrid` y el tablero lo muestra con `board.use_grid(state.grid)`. Las reglas corren headless y la vista se actualiza sola con `value_changed`.
- **El mapa es un `GridLayout`.** La forma y el terreno que se arman a mano van en un layout (`GridBoard.layout`), no en un `_ready` que pinta casilla por casilla ni en un diccionario del juego. El juego juega una copia: el `.tres` no se toca al jugar.
- **Pintar en el editor.** Seleccionar el `GridBoard` muestra la barra **GridKit** en la vista 3D: un botón por cada clave de `tiles`, **Erase**, **Add cells**, **Remove cells**, y para las alturas **Raise**, **Lower** y **Set height**. Un trazo es un paso de deshacer. Si no hay layout, el primer trazo crea uno.
- **Las alturas son un valor de la casilla.** `height_key` en el `GridBoard` (por ejemplo `height`; vacía: plano) y `height_scale`. `cell_to_position` ya trae la altura en Y: las losetas, los cursores y las fichas del juego se ubican con ella y no calculan alturas. Los clics eligen la casilla que se ve (una alta tapa a la baja de atrás). Se pintan con la barra, no en un `_ready`.
- **Los valores por casilla son claves.** `board.set_value(cell, &"terrain", &"forest")`; qué loseta se dibuja la elige `value_key` de la vista. Otras claves (dueño, costo) las lee el juego.
- **Caminos y rangos.** `find_path(from, to, cost)` con `cost` como `func(from, to) -> float` (`INF` es intransitable); `cells_in_range`, `flood`. Todo en orden fijo (fila, después columna): el mismo resultado en cada corrida.
- **Clics sin colliders.** `GridView3D.cell_clicked` / `cell_right_clicked` / `cell_hovered` (elegir con el izquierdo, ordenar con el derecho); un arrastre de cámara no es un clic (`click_max_drag_px`).
- **Un cursor por significado.** Un `GridCursor` para los movimientos válidos, otro para la selección, otro para el hover. Una ruta en orden (por dónde va a caminar una unidad) es un `GridPathCursor`: `route.show_path(board.find_path(from, to))`.
- **Paredes alrededor del tablero.** Un `GridOutline` con la escena de pared en `tile`: sigue al tablero mientras se pinta. Las casillas del tablero siguen siendo el piso.
- **La niebla es de las reglas.** El estado guarda un `CellFog` (oculta, explorada, visible por asiento) y lo recalcula después de cada orden con `fog.see(seat, grid.cells_near(own_cells, radius))`, o con `grid.cells_visible_from(center, radius, blocks)` si el terreno tapa la vista; la escena lo dibuja con un `GridFog` hijo del `GridView3D` (`use_fog(state.fog)`, `shown_observer` = el asiento de esta máquina, `fade_time` para que cambie de a poco). Las unidades del juego se muestran con `fog.sees(seat, cell)`, y los clics sobre casillas ocultas se filtran igual. En red, a cada cliente solo lo suyo: `fog.observer_to_dict(seat)`.
- **Ningún kit depende de otro.** GridKit no tiene reglas, unidades, turnos ni red: el juego conecta.

## Árbol

```
Level
├── Camera, Sun
└── Board (GridBoard)              # layout = res://maps/level_1.tres, o shape + columns × rows
    └── View (GridView3D)          # tiles = {plain, forest, water}; value_key = terrain
        ├── Moves (GridCursor)     # los movimientos válidos
        ├── Hover (GridCursor)     # la casilla bajo el puntero
        ├── Route (GridPathCursor) # opcional: el camino que va a recorrer una unidad
        ├── Walls (GridOutline)    # opcional: una escena de pared en cada casilla alrededor del tablero
        └── Fog (GridFog)          # opcional: la niebla del jugador de esta máquina
```

Arrancá desde `addons/grid_kit/examples/minimal_3d/minimal_3d.tscn` (hexágonos, mapa en un `GridLayout`), `squares_3d` (cuadrados 8 × 8, rango, un camino con flechas y paredes) o `fog_3d` (niebla de dos jugadores).

## Qué va dónde

| Kit | Juego |
|---|---|
| La grilla: casillas, valores, vecinos, distancia, rango, caminos, flood | Qué significa cada valor (terreno, dueño, costo) y las reglas que los usan |
| `GridLayout`: el mapa guardado, y el pincel que lo pinta | Qué mapas hay y cuál se carga; el estado de la partida |
| Una escena por casilla y la señal de clic y de hover | Las escenas de las losetas, las unidades sobre el tablero, qué hace un clic |
| Marcar casillas (`GridCursor`), un camino (`GridPathCursor`), lo que rodea al tablero (`GridOutline`) | Cuáles marcar y cuándo; qué camino; las escenas de pared |
| Qué sabe cada jugador de cada casilla (`CellFog`) y la niebla dibujada (`GridFog`) | Qué ve cada unidad (alcance, lo que tapa), cuándo se recalcula, qué piezas del juego se esconden |

## API esencial

Al hacer clic en una casilla se marcan las que quedan a 2 pasos, y la casilla (2, 3) pasa a ser bosque. Los tres `@export` se asignan en el inspector:

```gdscript
@export var board: GridBoard
@export var view: GridView3D
@export var moves: GridCursor

func _ready() -> void:
	board.set_value(Vector2i(2, 3), &"terrain", &"forest")
	view.cell_clicked.connect(_on_cell_clicked)

func _on_cell_clicked(cell: Vector2i) -> void:
	moves.highlight(board.cells_in_range(cell, 2))
```

| Pieza | Qué usás |
|---|---|
| `CellGrid` (`HexGrid.rect/hexagon`, `SquareGrid.rect/disc`) | `set_value`, `get_value`, `erase_value`, `neighbors(cell, on_board_only)`, `neighbor`, `direction_to`, `distance(a, b)`, `cells_in_range`, `cells_near(centers, radius)`, `line(a, b)`, `cells_visible_from(center, radius, blocks)`, `find_path`, `flood`, `outline(rings)`, `cells_with(key, value)`, `center_cell`, `add_cells`, `remove_cells`, `to_dict` / `CellGrid.from_dict`, `value_changed`, `cells_changed` |
| `GridLayout` | `make_grid()` (una copia), `GridLayout.from_grid(grid)`, `set_value`, `erase_value`, `add_cell`, `remove_cell` |
| `GridBoard` | `layout`, `shape`, `diagonals`, `columns`, `rows`, `radius`, `cell_size`, `height_key`, `height_scale`; `use_grid(grid)`, `paint(key, {cell: value})`, `set_cells(add, remove)`, `cell_to_position` (con la altura en Y), `cell_height`, `position_to_cell` (solo X y Z); `cell_changed`, `rebuilt` |
| `GridView3D` | `tiles`, `default_tile`, `value_key`; `cell_clicked`, `cell_right_clicked`, `cell_hovered`, `tile_created`, `drawn`, `tile_at`, `cell_at_screen`, `cell_at_ray` |
| `GridCursor` | `highlight(cells)`, `clear()`, `highlighted()`; `marker`, `color`, `lift`, `fill` |
| `GridPathCursor` | `show_path(cells)`, `clear()`, `path()`; `step`, `end`, `color`, `lift`, `fill`; `mark_created(index, cell, mark)` |
| `GridOutline` | `tile`, `rings`; `redraw()`, `tile_at(cell)`, `cells()`; `tile_created(cell, tile)`, `drawn` |
| `CellFog` | `state(observer, cell)` (`HIDDEN`, `EXPLORED`, `VISIBLE`), `sees`, `knows`, `see(observer, cells)`, `reveal`, `explore`, `clear_visible`, `clear()`, `clear_observer`, `visible_cells`, `explored_cells`, `to_dict` / `CellFog.from_dict`, `observer_to_dict` / `set_observer_from_dict`; `revealed`, `faded`, `explored`, `cleared` |
| `GridFog` | `shown_observer`, `hidden_color`, `explored_color`, `fade_time`; `use_fog(fog)`, `see_around(observer, cells, radius, blocks)` y lo de `CellFog`; `tile_shown`; **Preview** en el inspector |

## Listo cuando

- El `GridBoard` no muestra avisos y la persona vio la barra **GridKit** (o sabe que aparece al seleccionar el tablero).
- F6: el tablero se dibuja con sus losetas, un clic marca lo que el juego quiere y el hover sigue al puntero.
- Las reglas del juego corren sin ningún nodo (`HexGrid.rect(…)` o `layout.make_grid()`).
- `godot --headless --path gridkit_lab --script res://addons/grid_kit/tests/grid_test_runner.gd` da `GRIDKIT TESTS PASS` (en el repo del kit).

## Antipatrones

- Preguntar la forma en el código del juego (`if grid is HexGrid`): usá `neighbors`, `distance` y `cells_in_range` de la grilla.
- Calcular la distancia a mano (`abs(a.x - b.x) + …`): en hexágonos no es eso. `grid.distance(a, b)`.
- Un mapa pintado en un `_ready` casilla por casilla: va en un `GridLayout` que se pinta en el editor.
- Cambiar el `GridLayout` en juego esperando que el tablero lo siga: el tablero juega una copia. El estado de la partida va en su grilla.
- Reglas del juego (movimiento, alcance de un arma, quién es dueño) dentro de los nodos del kit: van en el juego.
- Un cursor por casilla en vez de un cursor por significado.
- Sumar la altura a mano (`position.y = height * …`) o mover las losetas desde el juego: poné `height_key` en el `GridBoard` y usá `cell_to_position`.
- Una niebla propia (un diccionario de casillas vistas por jugador, losetas escondidas a mano): usá `CellFog` en las reglas y `GridFog` en la escena.
- Llamar a `reveal` cada turno sin limpiar: lo que se dejó de ver sigue visible. `see` deja visibles solo las casillas que se ven ahora.
- Una grilla para salas, ciudades o senderos que no son casillas: es un grafo, [godot-graph-kit](../godot-graph-kit/SKILL.md).
