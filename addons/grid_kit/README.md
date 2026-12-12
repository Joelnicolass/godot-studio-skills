# <img src="icons/grid_kit.svg" width="32" height="32" alt=""> GridKit

Tableros de hexágonos **o de cuadrados** para juegos de estrategia, tácticos, de mesa o puzzles, con la misma API para las dos formas. Hay cuatro niveles:

- **`CellGrid`** (`HexGrid` y `SquareGrid`): el tablero como datos puros (`RefCounted`, sin nodos ni escena). Guarda valores por casilla y responde vecinos, distancia, rango, caminos y flood. Las reglas de tu juego lo usan directo y se testea headless.
- **`GridLayout`**: el mapa (la forma y los valores de cada casilla) como un `Resource` que se guarda en un `.tres`.
- **`CellFog`**: la niebla de guerra como datos puros. Para cada jugador, cada casilla está oculta (nunca la vio), explorada (la vio antes) o visible (la ve ahora).
- **Nodos para verlo y pintarlo**:
  - `GridBoard` arma o muestra una grilla, desde el inspector o desde un `GridLayout`.
  - `GridView3D` la dibuja con una escena por casilla y reporta clics y hover.
  - `GridCursor` marca casillas. `GridPathCursor` muestra un camino en orden: una flecha en cada paso hacia la casilla siguiente y una marca en el final.
  - `GridOutline` dibuja una escena en cada casilla alrededor del tablero: las paredes de una habitación, un cerco, una costa.
  - `GridFog` dibuja la niebla de un jugador: oculta las losetas que no conoce y oscurece las que vio antes.
  - Un **pincel en la vista 3D del editor** pinta los valores de las casillas, sube y baja sus alturas y agrega o quita casillas.

GridKit **no tiene** reglas de juego, unidades ni red, y no tiene autoload. La niebla sabe qué conoce cada jugador; qué ve cada unidad (el alcance, lo que tapa la vista) lo decide tu juego.

## Instalar

```bash
./install.sh --addon /path/to/godot-project grid_kit
```

Habilitá el plugin **GridKit** (tipos `GridBoard`, `GridView3D`, `GridCursor`, `GridPathCursor`, `GridOutline` y `GridFog` en Create Node, y la barra del pincel en la vista 3D).

## En 3 pasos

**Por el editor**

1. Agregá un `GridBoard` y elegí la forma en el inspector: `shape` (Hexagons o Squares), `columns` × `rows`, o `radius`. Elegí también `cell_size`.
2. Agregale un hijo `GridView3D`. En `tiles` poné una escena por valor (por ejemplo `plain`, `forest`, `water`) y en `value_key` la clave que elige la escena (por defecto `terrain`).
3. Seleccioná el `GridBoard` y pintá con la barra **GridKit** de la vista 3D. Guardá la escena: el mapa queda adentro. Si lo querés en su propio archivo, guardalo como `.tres` desde el inspector.

**Por código**

Al hacer clic en una casilla se marcan sus vecinas, y la casilla (2, 3) pasa a ser bosque. Los tres `@export` se asignan en el inspector:

```gdscript
@export var board: GridBoard
@export var view: GridView3D
@export var moves: GridCursor


func _ready() -> void:
	board.set_value(Vector2i(2, 3), &"terrain", &"forest")
	view.cell_clicked.connect(_on_cell_clicked)


func _on_cell_clicked(cell: Vector2i) -> void:
	moves.highlight(board.neighbors(cell))
```

## Pintar el mapa en el editor

Seleccioná un `GridBoard` (o su `GridView3D`) y arriba de la vista 3D aparece la barra **GridKit**:

| Botón | Qué hace |
| --- | --- |
| Un botón por cada clave de `tiles` (por ejemplo `plain`, `water`) | Pinta esa loseta: escribe esa clave en el valor `value_key` de la casilla |
| **Erase** | Borra el valor: la casilla vuelve a `default_tile` |
| **Add cells** | Agrega casillas, también pegadas al borde del tablero |
| **Remove cells** | Quita casillas y todos sus valores |
| **Raise** y **Lower**, con su paso (`±`) | Suben o bajan un paso cada casilla del trazo. Con Shift hacen lo contrario |
| **Set height**, con su número | Escribe esa altura en cada casilla del trazo (para aplanar una meseta) |
| **Save shape as layout** | (No es una herramienta: es un botón.) Crea un `GridLayout` desde la forma actual y lo asigna a `layout`, sin pintar. Solo está habilitado si el tablero no tiene `layout`. Es un paso de deshacer |

- **Una herramienta a la vez.** Con ninguna activa, el editor se comporta como siempre: la selección y los gizmos no cambian. Escape suelta la herramienta.
- **Un trazo** es apretar el botón izquierdo, arrastrar y soltar. Se ve en vivo mientras arrastrás, y es **un solo paso** de deshacer y rehacer (Ctrl+Z) del editor. Repetir una casilla en el mismo trazo no cuenta dos veces. La cámara del editor (botón del medio o derecho) sigue andando.
- **Dónde queda guardado.** Lo pintado se escribe en un `GridLayout`. Si el `GridBoard` no tenía `layout`, el primer trazo crea uno desde su forma actual y lo asigna (deshacer también lo saca). Así queda como sub-recurso dentro de la escena. Para guardarlo en su propio archivo: en el inspector, clic derecho sobre `layout` → *Save*.
- **Guardar el mapa.** Un layout que es un archivo `.tres` se guarda en su archivo cuando guardás la escena (Ctrl+S), con Guardar todo o al correr el juego (F5, F6). Un layout que está dentro de la escena se guarda con ella. Si cerrás con un mapa pintado sin guardar, el editor pregunta. Solo se escribe un `.tres` que el pincel cambió de verdad: pintar y deshacer hasta el estado original no lo toca.
- **Con `layout`, manda el layout.** `shape`, `diagonals`, `columns`, `rows` y `radius` quedan de solo lectura. Para pasar la forma actual a un layout sin pintar, usá el botón **Save shape as layout** de la barra.
- **La barra se rearma** cuando cambian las losetas de `tiles`.
- **Las alturas** se escriben en la clave `height_key` del tablero y quedan en el layout como cualquier otro valor. Si el tablero no tiene `height_key`, el primer trazo de alturas le pone `height` (deshacer también la saca). La loseta sube mientras arrastrás, y el pincel elige la casilla por donde se la ve: por arriba o por el costado. Ver [Alturas](#alturas).
- **Al jugar, el layout no se toca.** El `GridBoard` juega una copia: lo que el juego cambia con `set_value` no vuelve al `.tres`.

## Alturas

Cada casilla puede tener su altura: una meseta, un pozo, un marco de piedras más alto. La altura es un valor más de la casilla (un número, int o float) y el `GridBoard` dice cuál con dos propiedades:

| Propiedad | Qué hace |
| --- | --- |
| `height_key` | La clave del valor que es la altura, por ejemplo `height`. Vacía (por defecto): el tablero es plano |
| `height_scale` | Cuántas unidades de mundo vale una altura de 1 (por defecto 1): una casilla con altura 2 queda en Y = 2 × `height_scale` |

- **Todo sube junto.** `cell_to_position(cell)` devuelve el centro de la casilla con su altura en Y. Las losetas de `GridView3D`, las marcas de `GridCursor` y lo que tu juego ubica con `cell_to_position` quedan a la misma altura sin saber nada de alturas.
- **Se pinta en el editor** con **Raise**, **Lower** y **Set height** de la barra GridKit, y la vista 3D muestra el mapa con sus alturas.
- **Cuando cambia una altura** (`set_value`, `paint`, deshacer), la loseta y la marca de esa casilla se mueven; no se crean de nuevo. Cambiar `height_key` o `height_scale` reubica todo, igual que `cell_size`.
- **Los clics eligen lo que se ve.** Cada casilla es una columna que llega hasta su altura, y el rayo de la cámara elige la primera columna que toca, por arriba o por el costado: una casilla alta tapa a la baja que tiene detrás. Una casilla fuera del tablero cuenta con altura 0.
- **`position_to_cell` ignora la altura.** Solo cuentan X y Z: un punto arriba, abajo o adentro de una columna es esa casilla.
- **Un valor que no es un número** (un texto, un `bool`) cuenta como altura 0, con un aviso por tablero.
- **Las losetas, macizas.** Como los clics tratan cada casilla como una columna, conviene que la escena de la loseta tenga cuerpo hacia abajo (un prisma, no una lámina), o se ve el hueco bajo las casillas altas.

Una ficha se ubica sobre la casilla (2, 3) y sube con ella si la casilla cambia de altura. Los dos `@export` se asignan en el inspector:

```gdscript
@export var board: GridBoard
@export var piece: Node3D

var cell := Vector2i(2, 3)


func _ready() -> void:
	piece.position = board.cell_to_position(cell)
	board.cell_changed.connect(_on_cell_changed)


func _on_cell_changed(changed: Vector2i, key: StringName, _value: Variant) -> void:
	if changed == cell and key == board.height_key:
		piece.position = board.cell_to_position(cell)
```

## Niebla de guerra

Un `GridFog` hijo del `GridView3D` guarda lo que sabe cada jugador y dibuja la niebla de uno. El jugador es un número desde 0, el mismo que tu juego usa para el asiento o el equipo.

| Estado | Qué sabe el jugador | Cómo se dibuja |
| --- | --- | --- |
| `HIDDEN` | Nada: nunca la vio | La loseta no se dibuja; queda una tapa de `hidden_color` |
| `EXPLORED` | El terreno: la vio antes, no ahora | La loseta, oscurecida con `explored_color` |
| `VISIBLE` | Todo: la ve ahora | La loseta como es |

Después de cada movimiento, el jugador 0 ve 2 casillas alrededor de sus unidades, y lo que deja de ver queda explorado. Una unidad enemiga se muestra solo si el jugador la ve:

```gdscript
@export var fog: GridFog


func _after_move(my_units: Array[Vector2i], enemy: Node3D, enemy_cell: Vector2i) -> void:
	fog.see_around(0, my_units, 2)
	enemy.visible = fog.sees(0, enemy_cell)
```

- **`see(observer, cells)`** deja visibles exactamente esas casillas: las que se veían y ya no pasan a exploradas. Es la llamada de siempre, una vez por turno o después de cada orden. `see_around(observer, cells, radius)` hace lo mismo con las casillas a `radius` pasos (`board.cells_near(cells, radius)`).
- **Lo que tapa la vista.** `see_around(observer, cells, radius, blocks)` recibe `func(cell) -> bool`: una casilla que tapa (una montaña, un bosque) se ve, pero esconde lo que hay detrás. Por dentro usa `board.cells_visible_from(center, radius, blocks)`, que traza una línea (`board.line(a, b)`) a cada casilla del rango.
- **`reveal(observer, cells)`** suma casillas visibles sin quitar las otras (una bengala, un explorador que se adelanta). `clear_visible(observer)` deja todo lo visible en explorado.
- **`explore(observer, cells)`** hace conocer el terreno sin verlo ahora: una región que se da vuelta en la mesa, un mapa comprado. Para todos los jugadores, llamala una vez por jugador.
- **Volver a empezar.** `clear()` deja todo oculto para todos; `clear_observer(observer)`, para uno solo.
- **`shown_observer`** elige qué niebla se dibuja (en una partida en red, la del jugador de esa máquina). Con -1 no se dibuja ninguna: un espectador o un replay ven todo el tablero.
- **Que cambie de a poco.** `fade_time` (segundos) hace que el velo aparezca y se vaya de a poco, y que una casilla revelada salga de la oscuridad. Ocultar y cambiar de `shown_observer` es siempre al instante. `tile_shown(cell, tile)` avisa cuando una loseta que la niebla escondía se ve otra vez, para animarla.
- **Los clics siguen llegando.** `GridView3D` reporta clics y hover también sobre casillas ocultas (no usa colliders). Si una casilla oculta no se puede elegir, filtrá con `fog.sees(...)` o `fog.knows(...)`, como el ejemplo.
- Lo que el juego pone sobre el tablero (unidades, ciudades, marcas) lo muestra u oculta el juego con `sees(observer, cell)` y `knows(observer, cell)`: el kit no sabe qué es de quién.
- **Las reglas usan `CellFog`, no el nodo.** El estado de la partida guarda un `CellFog` (con `to_dict` para el guardado y el replay), y la escena lo muestra con `fog.use_fog(state.fog)`. Las reglas calculan lo visible con la grilla: `state.fog.see(seat, state.grid.cells_near(own_cells, 1))`.
- **En red, a cada uno lo suyo.** `to_dict` trae lo que sabe cada jugador: mandárselo a un rival es regalarle el mapa. A cada cliente mandale `fog.observer_to_dict(seat)`, y del otro lado `fog.set_observer_from_dict(seat, data)`.
- **El oscurecido usa `material_overlay`.** Mientras una loseta está explorada, sus mallas llevan el velo de la niebla en `material_overlay`, y cuando se vuelve a ver se les devuelve el que tenían. Si tu juego resalta losetas, hacelo con `material_override` o con un nodo hijo, no con `material_overlay`.
- **En el editor la niebla no se dibuja**, así que el mapa se ve y se pinta. El botón **Preview** del inspector la muestra 4 segundos (el centro visible, un anillo explorado, el resto oculto) para ajustar los colores.

## Ejemplos

- `examples/minimal_3d/minimal_3d.tscn` (F6): un hexágono de radio 4 con agua en el borde, llanura, bosque y montaña, que sale de `map.tres` (un `GridLayout`). Un clic marca la casilla y sus 6 vecinas, y el puntero marca la casilla de abajo.

```
Minimal3D                 # minimal_3d.gd: solo conecta las señales; sus @export (board, view, selection, hover) apuntan a los nodos de abajo
├── Camera, Sun
└── Board                 # GridBoard: layout = map.tres
    └── View              # GridView3D: tiles = {plain, forest, mountain, water}
        ├── Selection     # GridCursor amarillo
        └── Hover         # GridCursor blanco
```

- `examples/squares_3d/squares_3d.tscn` (F6): un tablero de cuadrados de 8 × 8 con dos losetas y paredes alrededor (`GridOutline`). Un clic marca las casillas a 2 pasos (`cells_in_range`) y muestra con flechas el camino desde el clic anterior (`find_path` en un `GridPathCursor`).

```
Squares3D                 # squares_3d.gd: sus @export (board, view, reach, route) apuntan a los nodos de abajo
├── Camera, Sun
└── Board                 # GridBoard: cuadrados, 8 × 8
    └── View              # GridView3D: tiles = {light, dark}
        ├── Reach         # GridCursor: las casillas a 2 pasos
        ├── Route         # GridPathCursor: flechas desde el clic anterior hasta este
        └── Walls         # GridOutline: tile = wall.tscn
```
- `examples/fog_3d/fog_3d.tscn` (F6): el mapa de `minimal_3d` con dos jugadores, cada uno con una exploradora. Cada jugador ve `sight` casillas alrededor de la suya; lo que vio antes queda oscurecido y el resto, tapado. Un clic en una casilla que ves mueve tu exploradora. **Switch player** dibuja la niebla del otro jugador, y la exploradora rival se ve solo donde la ves.

```
Fog3D                     # fog_3d.gd: sight = 2 y las casillas de inicio, en el inspector; mueve las exploradoras
├── Camera, Sun
├── Board                 # GridBoard: layout = minimal_3d/map.tres
│   └── View              # GridView3D: las losetas de minimal_3d
│       ├── %Fog          # GridFog: shown_observer = 0
│       ├── Scout1        # GridCursor rojo: la exploradora del jugador 1
│       └── Scout2        # GridCursor azul: la del jugador 2
└── UI                    # cuántas casillas ve, exploró y no conoce; Switch player, Reset
```

## Coordenadas

**Hexágonos**

- **Pointy-top** en coordenadas **offset odd-r**: `Vector2i(columna, fila)`, con las filas impares corridas media casilla a la derecha.
- Por dentro se calcula en coordenadas cúbicas (`HexGrid.to_cube` / `from_cube`).
- Vecinos, en orden fijo: este, noreste, noroeste, oeste, suroeste, sureste (`HexGrid.CUBE_DIRECTIONS`).
- Distancia: pasos entre casillas (cúbica). `cell_size` es el ancho de lado a lado.

**Cuadrados**

- `Vector2i(columna, fila)`; el norte es la fila anterior (`fila - 1`).
- Vecinos, en orden fijo: este, norte, oeste, sur y, con `diagonals`, después noreste, noroeste, suroeste, sureste.
- Distancia: sin diagonales, **Manhattan** (4 vecinas); con diagonales, **Chebyshev** (8 vecinas, un paso en diagonal vale 1). `cells_in_range` usa la misma distancia. `cell_size` es el lado.

**Las dos**

- En 3D el tablero está en el plano XZ: la columna avanza en X y la fila en Z. El centro de la casilla (0, 0) está en el origen. Con `height_key`, la altura de cada casilla va en Y.
- `CellGrid.NO_CELL` significa "ninguna casilla", por ejemplo un clic fuera del tablero.
- Las listas siempre vuelven en el mismo orden: por fila y después por columna. Así los resultados no dependen del orden de un diccionario, y una partida con semilla se repite igual.

## API

### `CellGrid` (RefCounted): lo común a las dos formas

| Miembro | Qué hace |
| --- | --- |
| `add_cell`, `remove_cell`, `has_cell`, `size()`, `cells()` | Las casillas del tablero. Agregar o quitar una emite `cells_changed` |
| `add_cells(list)` / `remove_cells(list)` | Lo mismo para muchas casillas, con **un solo** `cells_changed` |
| `set_value(cell, key, value)`, `get_value(cell, key, default)`, `values(cell)` | Valores por casilla y clave (`StringName`) |
| `erase_value(cell, key)` | Saca un valor. Emite `value_changed` con `null` |
| `neighbors(cell, on_board_only := true)` | Las vecinas, en el orden de las direcciones. Con `on_board_only` apagado también las que quedan fuera del tablero: siempre `direction_count()` casillas, y el índice es la dirección |
| `direction_count()`, `neighbor(cell, direction)` | Cuántas vecinas tiene una casilla (6 en hexágonos; 4, u 8 con diagonales) y la casilla a un paso en esa dirección, esté o no en el tablero |
| `direction_to(a, b)` | Hacia qué lado de `a` está `b` (la dirección), o -1 si no es vecina |
| `outline(rings := 1)` | Las casillas que rodean el tablero, a `rings` de profundidad (en cuadrados alcanza con tocar una esquina). Para un marco, una niebla o una costa |
| `cells_with(key, value)` | Las casillas con ese valor (las de inicio: `cells_with(&"start", seat)`). Un `String` y un `StringName` con el mismo texto coinciden, y también un int y un float con el mismo número |
| `center_cell()` | La casilla más cercana al centro de la forma (el promedio de los centros), o `NO_CELL` si el tablero está vacío |
| `distance(a, b)` | Pasos entre dos casillas (método de la grilla: depende de la forma) |
| `cells_in_range(cell, radius)` | Las casillas a `radius` pasos o menos, incluida `cell` |
| `cells_near(centers, radius)` | Las casillas a `radius` pasos o menos de cualquiera de `centers`, cada una una vez: lo que ve un grupo de unidades, la tierra alrededor de cada ciudad |
| `line(a, b)` | Las casillas que cruza una línea recta del centro de `a` al de `b`, las dos incluidas: una por paso. Para la línea de visión y para apuntar |
| `cells_visible_from(center, radius, blocks)` | Las casillas del rango que `center` ve: `blocks` es `func(cell) -> bool`; una casilla que tapa se ve, pero esconde lo de atrás. Sin `blocks`, es `cells_in_range` |
| `find_path(from, to, cost)` | El camino más barato (A*). `cost` es `func(from, to) -> float`; `INF` o un valor negativo es intransitable. Sin `cost`, cada paso vale 1 |
| `flood(cell, accepts)` | Las casillas conectadas a `cell` que cumplen `accepts(cell) -> bool` |
| `cell_to_local(cell, cell_size)` / `local_to_cell(point, cell_size)` | Del centro de una casilla al plano y del plano a una casilla |
| `cell_outline(cell_size)` | Las esquinas de una casilla alrededor de su centro |
| `shape_name()` | `&"hex"` o `&"square"` |
| `to_dict()` / `CellGrid.from_dict(data)` | Datos planos para guardar o mandar por red. `from_dict` devuelve un `HexGrid` o un `SquareGrid` según `"shape"` y también lee el formato de 0.2 |
| `CellGrid.NO_CELL` | "Ninguna casilla" |
| señal `value_changed(cell, key, value)` | Cambió o se borró (`null`) un valor |
| señal `cells_changed` | Se agregaron o se quitaron casillas |

`to_dict()` devuelve `{"shape": "hex" | "square", "diagonals": bool (solo cuadrados), "cells": [[columna, fila, {clave: valor}], …]}`.

### `HexGrid` (extiende `CellGrid`)

| Miembro | Qué hace |
| --- | --- |
| `HexGrid.rect(columns, rows)` / `HexGrid.hexagon(radius)` | Tablero rectangular, o hexagonal centrado en (0, 0) |
| `HexGrid.to_cube(cell)` / `from_cube(cube)` | Coordenadas cúbicas (estáticas) |
| `HexGrid.CUBE_DIRECTIONS` | Las seis direcciones, en el orden de los vecinos |

### `SquareGrid` (extiende `CellGrid`)

| Miembro | Qué hace |
| --- | --- |
| `SquareGrid.rect(columns, rows, diagonals := false)` | Tablero rectangular, de (0, 0) a (columns - 1, rows - 1) |
| `SquareGrid.disc(radius, diagonals := false)` | Todas las casillas a `radius` pasos de (0, 0): un rombo, o un cuadrado con diagonales |
| `diagonals` | Apagado: 4 vecinas y distancia Manhattan. Encendido: 8 vecinas y distancia Chebyshev |

### `GridLayout` (Resource)

| Miembro | Qué hace |
| --- | --- |
| `shape` (`HEX` o `SQUARE`), `diagonals` | La forma (las diagonales solo para cuadrados) |
| `cells` | `Dictionary[Vector2i, Dictionary]`: cada casilla y sus valores. La forma del mapa son sus claves |
| `make_grid()` | Una grilla **nueva** con estas casillas y valores. Es una copia: el juego la cambia sin tocar el recurso. Devuelve un `CellGrid`; si tu estado tipa la forma, `layout.make_grid() as HexGrid` (o `as SquareGrid`) |
| `read_grid(grid)` / `GridLayout.from_grid(grid)` | Copia la forma y los valores de una grilla al recurso |
| `has_cell`, `add_cell`, `remove_cell` | Editan las casillas |
| `set_value(cell, key, value)`, `erase_value(cell, key)`, `get_value(cell, key, default)` | Editan los valores (`set_value` agrega la casilla si no está) |
| señal `changed` | Cada edición la emite (la del `Resource`) |

### `GridBoard` (Node)

- **Inspector:** `layout`, `shape` (Hexagons o Squares), `diagonals` (solo cuadrados), `columns`, `rows`, `radius` (si es mayor a 0: todas las casillas a `radius` pasos de (0, 0), en las dos formas), `cell_size`, `height_key` (la clave de la altura; vacía: tablero plano) y `height_scale` (unidades de mundo por altura 1). Con `layout`, la grilla sale del layout y la forma del inspector no aplica. `save_shape_as_layout()` crea un layout desde la forma actual (en el editor, el botón de la barra GridKit hace lo mismo con deshacer).
- **Grilla:** `grid` es la `CellGrid` que muestra. `use_grid(grid)` muestra la grilla de tus reglas en vez de la propia y `use_own_grid()` vuelve a la del layout o el inspector.
- **Consultas:** `has_cell`, `cells`, `set_value`, `get_value`, `neighbors`, `neighbor`, `direction_to`, `distance`, `cells_in_range`, `cells_near`, `line`, `cells_visible_from`, `find_path`, `flood`, `outline`, `cells_with` y `center_cell`, más `cell_to_position(cell) -> Vector3` (el centro de la casilla, con su altura en Y), `cell_height(cell) -> float` (la altura en unidades de mundo; 0 sin `height_key`), `position_to_cell(point) -> Vector2i` (`NO_CELL` fuera del tablero) y `position_to_any_cell(point)` (la casilla bajo el punto aunque no esté en el tablero). Estas dos solo miran X y Z: la altura no cambia la respuesta. Lo demás (`values`, `size`, `add_cell`, `erase_value`, `to_dict`) va por `board.grid`.
- **Editar de a muchas:** `paint(key, {casilla: valor})` (un valor `null` borra la clave) y `set_cells(add, remove, values)` (`values` es `{casilla: {clave: valor}}` para las casillas nuevas). En el editor, con `layout`, escriben también en el layout; al jugar, solo en la grilla.
- **Señales:** `cell_changed(cell, key, value)` y `rebuilt` (otra grilla, otra forma, `cell_size`, `height_key` o `height_scale`, o casillas agregadas o quitadas). Las vistas y los cursores se actualizan solos con ella.

### `GridView3D` (Node3D, hijo de un `GridBoard`)

- **Inspector:**
  - `tiles`: `Dictionary[StringName, PackedScene]`.
  - `default_tile` y `value_key`.
  - `input_enabled`.
  - `click_max_drag_px`: si el puntero se mueve más que esto entre apretar y soltar, es un arrastre y no un clic.
  - `camera`: si queda vacía, usa la cámara actual.
- **Métodos:** `redraw()`, `tile_at(cell)`, `cell_at_screen(point)`, `cell_at_ray(origin, direction, on_board_only := true)` y `board()`.
- **Señales:** `cell_clicked(cell)` (mouse o toque), `cell_right_clicked(cell)` (el botón derecho, con la misma regla: arrastrar no es un clic) y `cell_hovered(cell)` (`NO_CELL` al salir del tablero); `tile_created(cell, tile)` cuando arma una loseta, y `drawn` cuando todas las losetas están en su lugar.
- **Cada loseta sabe su casilla.** La loseta ya está en el centro de su casilla cuando sale `tile_created`, y todavía no entró al árbol: lo que le pongas ahí (su casilla, sus datos) ya está en su `_ready`. `drawn` sale después de un `rebuilt`, de cambiar `tiles`, `default_tile` o `value_key`, o de `redraw()`; una casilla que cambia de valor solo emite `tile_created`.
- **Clics sin colliders:** el rayo de la cámara se cruza con el plano del tablero. En un tablero con alturas (`height_key`), elige la primera casilla que el rayo toca, por arriba o por el costado; `cell_at_ray`, `cell_at_screen`, `cell_clicked` y `cell_hovered` responden así. Sin `height_key`, todo sigue como antes y cuesta lo mismo.
- Cuando el tablero gana o pierde casillas, solo se dibujan o se liberan esas losetas. Al borrar un valor (`erase_value`), la casilla vuelve a `default_tile`. Cuando cambia la altura de una casilla, su loseta se mueve (no se crea de nuevo).

### `GridCursor` (Node3D, hijo de un `GridView3D`)

- **Inspector:**
  - `marker`: la escena del marcador. Si queda vacía, dibuja un hexágono o un cuadrado plano (según la forma del tablero) del `color` elegido.
  - `color`, `lift` y `fill`.
- **Métodos:** `highlight(cells)` (reemplaza la marca anterior), `clear()` y `highlighted()`.
- Si el tablero cambia (`rebuilt`), el cursor lo atiende **una vez por cuadro**: las marcas sobre casillas que ya no están se liberan y las demás se mueven a su lugar (no se recrean). El marcador por defecto comparte una malla y un material entre todas las marcas.
- En un tablero con alturas, cada marca queda `lift` por encima de su casilla y la sigue cuando cambia de altura.
- Usá un cursor por significado: movimientos válidos, selección, hover.

### `GridPathCursor` (Node3D, hijo de un `GridView3D`)

- **Inspector:**
  - `step`: la escena en cada casilla menos la última, girada para que su frente (-Z) mire a la casilla siguiente. Si está vacío, una flecha plana de `color`.
  - `end`: la escena en la última casilla. Si está vacío, un hexágono o un cuadrado plano de `color`.
  - `color`, `lift` y `fill`, como en `GridCursor`.
- **Métodos:** `show_path(cells)` (las casillas en orden, como las devuelve `find_path`; reemplaza el camino anterior), `clear()` y `path()`.
- **Señal:** `mark_created(index, cell, mark)`: cada marca antes de entrar al árbol, para numerarla o pintarla.
- Un camino de una casilla muestra solo el final. Cuando el tablero cambia o cambia una altura, o el cursor pasa a otro tablero, las marcas se mueven a sus casillas. Un `step` o un `end` cuya raíz no es un `Node3D` no muestra nada (con un error).

```gdscript
@export var route: GridPathCursor

func _show_route(from: Vector2i, to: Vector2i) -> void:
	route.show_path(board.find_path(from, to))
```

### `GridOutline` (Node3D, hijo de un `GridView3D`)

- **Inspector:** `tile` (la escena en cada casilla alrededor del tablero; vacío: no se dibuja nada) y `rings` (cuántas casillas de grosor; 1 son las casillas que tocan el tablero, en cuadrados alcanza con una esquina).
- **Métodos:** `redraw()`, `tile_at(cell)` y `cells()`.
- **Señales:** `tile_created(cell, tile)` (antes de entrar al árbol: girala hacia la habitación o cambiá la pieza; `board.neighbors(cell)` lista las casillas del tablero que tiene al lado) y `drawn`.
- Sigue al tablero, también en el editor: pintá o sacá casillas y el borde se dibuja de nuevo, conservando las losetas que quedan. Sus losetas no se guardan en la escena, y una copia del nodo (Ctrl+D) dibuja las suyas. Un `tile` cuya raíz no es un `Node3D` no dibuja nada y avisa. Las casillas del borde están fuera del tablero, así que quedan a altura 0.

### `CellFog` (RefCounted): lo que sabe cada jugador

| Miembro | Qué hace |
| --- | --- |
| `state(observer, cell)` | `CellFog.State.HIDDEN`, `EXPLORED` o `VISIBLE` |
| `sees(observer, cell)` / `knows(observer, cell)` | La ve ahora / la vio alguna vez o la ve ahora |
| `see(observer, cells)` | Exactamente esas casillas quedan visibles; las que se veían y ya no, exploradas |
| `reveal(observer, cells)` | Suma casillas visibles |
| `explore(observer, cells)` | Las ocultas pasan a exploradas sin verlas (las visibles siguen visibles) |
| `clear_visible(observer)` | Todo lo visible pasa a explorado |
| `clear()` / `clear_observer(observer)` | Todo vuelve a oculto, para todos o para un jugador |
| `visible_cells(observer)` / `explored_cells(observer)` | Las listas, ordenadas por fila y columna. Las ocultas no se listan: la niebla no conoce el tablero |
| `observers()` | Los jugadores que conocen alguna casilla |
| `to_dict()` / `CellFog.from_dict(data)` | Lo de todos los jugadores, para guardar o comparar un replay; vuelve igual después de pasar por JSON |
| `observer_to_dict(observer)` / `set_observer_from_dict(observer, data)` | Lo de un solo jugador, para mandárselo a su máquina sin mostrarle lo de los otros |
| señales `revealed(observer, cells)`, `faded(observer, cells)`, `explored(observer, cells)`, `cleared(observer)` | Solo las casillas que cambiaron de estado, ordenadas por fila y columna. `explored` sale con toda casilla que pasa a explorada: por `explore` o porque se dejó de ver (entonces también sale `faded`). `see` emite `faded`, `explored` y después `revealed` |

Un observador es un entero desde 0: un asiento, un equipo. No hace falta declararlos.

### `GridFog` (Node3D, hijo de un `GridView3D`)

- **Inspector:** `shown_observer` (la niebla que se dibuja; -1: ninguna), `hidden_color` (la tapa de las casillas ocultas; transparente: sin tapa, pero la loseta sigue oculta), `explored_color` (lo que oscurece las losetas exploradas), `fade_time`, `lift` y el botón **Preview**.
- **Niebla:** `fog` es el `CellFog` que muestra. `use_fog(fog)` muestra el de tus reglas y `use_own_fog()` vuelve a uno propio, todo oculto. Las dos emiten `rebuilt`.
- **Métodos:** los de `CellFog` (`state`, `sees`, `knows`, `see`, `reveal`, `explore`, `clear_visible`, `clear`, `clear_observer`, `visible_cells`, `explored_cells`, `to_dict`) más `see_around(observer, cells, radius := 1, blocks := Callable())`. Lo demás va por `fog.fog`.
- **Señales:** las de `CellFog`, también cuando cambian en el `CellFog` de tus reglas, `tile_shown(cell, tile)` y `rebuilt`.
- Redibuja una vez por cuadro y solo las casillas que cambiaron; todo el tablero cuando la vista se redibuja, cambia el tablero o cambia `shown_observer`. Oscurece una loseta con `material_overlay` sobre sus mallas y la devuelve como estaba cuando se ve, cuando cambia `shown_observer` o cuando el nodo sale del árbol.

## Tips

- **Las reglas usan `CellGrid`, no los nodos.** Guardá la grilla en el estado de tu partida y mostrala con `board.use_grid(state.grid)`. Así las reglas corren headless y la vista se actualiza sola con `value_changed`. Sin ningún nodo: `layout.make_grid()` o `HexGrid.rect(…)` / `SquareGrid.rect(…)`.
- **Ver el tablero en el editor aunque la grilla llegue al correr.** Dejá un `layout` (o las columnas y filas) en el `GridBoard`: es lo que muestra el editor, y `use_grid` lo reemplaza al correr.
- **Elegir con el izquierdo, ordenar con el derecho** (como en Civilization). El clic izquierdo elige una unidad y el derecho la manda a la casilla:

  ```gdscript
  @export var view: GridView3D

  var selected := CellGrid.NO_CELL


  func _ready() -> void:
  	view.cell_clicked.connect(func(cell: Vector2i) -> void: selected = cell)
  	view.cell_right_clicked.connect(_order_to)


  func _order_to(cell: Vector2i) -> void:
  	if selected != CellGrid.NO_CELL:
  		print("move from ", selected, " to ", cell)
  ```

  El botón del medio queda para la cámara. En un teléfono no hay clic derecho: si tu juego lo necesita, mapealo vos (un toque largo, un botón de «mover»).
- **El arrastre de la cámara no es un clic.** Ajustá `click_max_drag_px`. Si tu cámara tiene su propio estado de arrastre, apagá `input_enabled` mientras arrastra.
- **Losetas de otros packs.** Si vienen flat-top, rotalas 90° en su escena. En hexágonos `cell_size` es el ancho de lado a lado; en cuadrados, el lado.
- **Muchas casillas de golpe.** `add_cells` y `remove_cells` emiten una sola señal; `add_cell` en un bucle emite una por casilla (igual la vista y los cursores agrupan lo que dibujan en un cuadro).
- **El costo de subir.** La altura es un valor más: en el `cost` de `find_path`, compará `get_value(to, &"height", 0)` con el de `from` y devolvé `INF` si el escalón es muy alto.
- **Un mapa tuyo.** Cargá el layout con `ResourceLoader.load` o asignalo en el inspector; para armar uno por código: `layout.set_value(cell, &"terrain", &"forest")`, o `GridLayout.from_grid(grid)` y `ResourceSaver.save(layout, "res://map.tres")`.

## Migrar desde 0.2

| Antes (0.2) | Ahora (0.3) |
| --- | --- |
| `HexGrid.distance(a, b)` (estático) | `grid.distance(a, b)` (de la grilla; el tablero también: `board.distance(a, b)`) |
| `HexGrid.cell_to_local(cell, size)` / `local_to_cell(point, size)` (estáticos) | `grid.cell_to_local(cell, size)` / `grid.local_to_cell(point, size)` |
| `GridBoard.grid` es un `HexGrid` | Es un `CellGrid` (un `HexGrid` o un `SquareGrid`) |
| `to_dict()` con `"shape": 0` | `"shape": "hex"` (o `"square"`). `CellGrid.from_dict` lee el formato viejo |
| `HexGrid.from_dict(data)` | `CellGrid.from_dict(data)` (devuelve lo que diga el dato; `HexGrid.from_dict` sigue andando) |
| `HexGrid.NO_CELL`, `HexGrid.Shape` | `CellGrid.NO_CELL` (`HexGrid.NO_CELL` también anda); `shape_name()` reemplaza a `Shape` |
| Un mapa propio (filas de letras, un diccionario) que se pinta en `_ready` | Un `GridLayout`: `layout.set_value(cell, &"terrain", …)` una vez, o `GridLayout.from_grid(grid)` y `ResourceSaver.save`; se asigna en `GridBoard.layout` |
| `GridBoard.radius` solo hexágonos | Vale para las dos formas |
| `GridView3D.cell_at_screen` | Sigue igual; `cell_at_ray(origin, direction)` es lo que usa por dentro |

## Tests

```bash
godot --headless --path gridkit_lab --script res://addons/grid_kit/tests/grid_test_runner.gd
```

Sale `GRIDKIT TESTS PASS (n)`. Los tests cubren:

- Hexágonos y cuadrados: formas y coordenadas, vecinos (4 y 8, en orden), distancia, rango, caminos con costo, con y sin diagonales, flood, ida y vuelta casilla ↔ punto, direcciones (`direction_to`, `neighbor`), vecinas fuera del tablero, `outline` (con las esquinas en cuadrados), `cells_with` (texto y números de distinto tipo) y `center_cell`.
- `CellGrid`: `from_dict` elige la clase y lee el formato de 0.2, `add_cells` emite una vez, `erase_value`.
- `GridLayout`: `make_grid`, `read_grid`, `from_grid`, `changed` y guardar y cargar un `.tres`.
- Los nodos: forma desde el inspector, `radius` en cuadrados, el layout manda, rearmado agrupado, `paint` y `set_cells` (con y sin layout), `position_to_any_cell`, losetas por casilla, `tile_created` y `drawn`, redibujo, `use_grid`, `cell_at_ray`, clic izquierdo y derecho, arrastre y avisos del editor.
- `GridPathCursor`: flechas giradas hacia la casilla siguiente en cuadrados y hexágonos, la marca del final, un camino de una casilla, `mark_created`, `clear`, y marcas que siguen un cambio de altura. `GridPathCursor` y `GridOutline` además: una copia del nodo, una escena cuya raíz no es un `Node3D`, y (el cursor) otro tablero, su tamaño de casilla y `lift`. `GridOutline`: las losetas alrededor de un tablero y `rings`, losetas conservadas al agregar casillas, `tile_created`, un `tile` vacío y los avisos.
- `GridCursor`: los mismos nodos tras 1000 `add_cell`, que solo se libera la marca de la casilla quitada, `cell_size` mueve sin recrear, marcador cuadrado.
- Las alturas: `cell_to_position` con y sin `height_key`, con int y float, un valor que no es número; que la loseta y la marca se mueven sin recrearse; que `height_scale` y `height_key` reubican todo; la vista previa de un layout; los clics sobre una casilla alta que tapa a una baja y sobre una baja descubierta, en hexágonos y en cuadrados, con la vista movida, girada y escalada, fuera del tablero y después de cada cambio; y que sin `height_key` nada cambia.
- El trazo del pincel (sin editor): pintar, repetir, borrar, agregar y quitar casillas con sus valores, subir, bajar y fijar alturas, crear el layout y la clave de altura, y que el resultado deshace todo.
- La herramienta del pincel con un historial de deshacer de prueba: los botones de la barra, un trazo de alturas como un solo paso que se deshace y se rehace, Shift, los números de la barra y que el pincel encuentra una casilla alta por arriba.
- La niebla: revelar, limpiar lo visible, `see` (solo los cambios, en orden), explorar, olvidar por jugador o a todos, las señales ordenadas, un observador negativo, la niebla de un solo jugador ida y vuelta por JSON, guardar y cargar, `cells_near`, `line` y `cells_visible_from` en hexágonos y cuadrados, `see_around` con lo que tapa; el nodo que tapa, oscurece y devuelve las losetas, una loseta con su propio `material_overlay`, la tapa a la altura de la casilla y con `lift`, sin tapa con `hidden_color` transparente, `fade_time` y `tile_shown`, una loseta redibujada que vuelve a quedar tapada, `use_fog` con las señales de las reglas y el aviso fuera de una vista.
- Los tres ejemplos jugados con eventos de mouse.
- Que el addon no nombre a ningún otro kit.

El chequeo del editor (`godot --headless --editor --path gridkit_lab -- --gridkit-editor-check`) pasa por el editor real: la barra, los trazos de losetas y de alturas con el deshacer del editor, elegir una casilla alta desde la cámara de la vista 3D, lo que queda guardado en disco, la niebla (no tapa el mapa en el editor, **Preview** la muestra y devuelve las losetas, y nada de eso se guarda) y el borde (se dibuja en el editor, no se guarda, sigue a una casilla pintada, se deshace con ella y se copia con Ctrl+D).

Lo que **no** cubre ninguno de los dos (necesita una ventana y un mouse de verdad): cómo se ve la barra, el arrastre real y el marcador del pincel sobre una casilla alta.
