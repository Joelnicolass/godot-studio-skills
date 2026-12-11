# Cambios de CommandKit

## 0.3.0

- **Lo que hizo una jugada:** `last_returned()` en `CommandLog` y en `GameCommands` da lo que devolvió `do_<nombre>` en el último `run` (los eventos a mostrar o mandar, una tirada, el id de una unidad nueva); null si fue rechazado. `done` llega después de guardarlo, así que un listener de `done` lee el de su propia jugada, también en un `replay`, hasta que corre otra jugada. `clear()` lo suelta. Las señales conservan sus parámetros.
- **Jugadas como JSON plano:** `args_from_json(name, args)` en `CommandLog` y en `GameCommands` lleva los argumentos de una jugada que llegó como JSON (un cliente web, la llamada a una tool) a los tipos que declara `do_<nombre>`: números enteros a `int`, `[x, y]` o `{"x", "y"}` a vectores, `[r, g, b(, a)]` o `"#rrggbb"` a `Color`, arrays y diccionarios tipados elemento por elemento. Lo que no entra queda igual, para que `run` lo rechace con `bad_arguments`.

Nada que actualizar en tu proyecto. Un buffer propio con lo que hizo el último `do_` puede irse (leé `last_returned()`), y también convertir a mano los argumentos de un JSON (`args_from_json`).

## 0.2.1

- **Iconos propios en el editor:** cada nodo y recurso del kit tiene el suyo, del color del kit: se ven en el árbol de escena, en «Agregar nodo» y en el FileSystem.

Nada que actualizar en tu proyecto.

## 0.2.0

Se rehace para que no haya que escribir una clase por orden. **Rompe la API de 0.1** (tabla en «Migrar desde 0.1» del README).

- Una jugada es una función de tu juego con nombre: `do_<nombre>(seat, args…)`, y opcionalmente `can_<nombre>` (`""` = se puede, o el motivo) y `undo_<nombre>`. `can_run(seat, command, args)` es el chequeo general, antes del propio. Si `undo_<nombre>` tiene un parámetro más, recibe lo que devolvió `do_<nombre>`.
- `CommandLog.new(game)`: `run(seat, name, args)`, `can_run`, `undo`, `history()` (copia profunda de `{name, seat, args}`), `replay(history)`, `is_replaying()`, `commands()`, `has_command()`, `keep_history`. Señales `done`, `rejected` y `undone` con `seat, name, args`.
- Solo corren las funciones `do_*` del script del juego (`run(0, &"queue_free")` da `unknown_command`). Los argumentos se validan contra la firma (`bad_arguments`, sin errores de script): cantidad, valores por defecto, tipos, `int` en `float`, `String` y `StringName` intercambiables, `Array` y `Dictionary` planos en parámetros tipados.
- Un `can_` sin tipar que devuelve `false` o algo que no es texto rechaza con `not_allowed`. Si el juego se libera, `run` avisa una vez.
- Una jugada no corre otra: `run`, `undo` o `replay` desde un `can_`, `do_` o `undo_` dan `busy`. `replay` corta con `unknown_command` o `bad_arguments` en una entrada mal formada.
- `GameCommands` (Node) reemplaza a `CommandBus`: `game` (vacío = el padre), `keep_history`, `found_commands` en el inspector, `use_log`, `use_own_log`, `owns_log` y `rebuilt`. Avisos del editor para un juego sin script, sin `do_*`, un `do_` sin `seat`, un `can_` o `undo_` sin su `do_` y firmas que no coinciden.
- Se borran `GameCommand` y `CommandBus`.
- Ejemplo `examples/minimal` rehecho (`stones.gd` es el juego, `minimal.gd` solo la pantalla), tests propios y skill `godot-command-kit` con `/add-commands`.

## 0.1.0

Primera versión:

- `GameCommand`: la base de una orden. Tipo, `from_args`, `args`, `can_run` (`&""` = puede), `run`, deshacer opcional, `seat` y `to_dict` (`{type, seat, args}`).
- `CommandLog`: corre solo las órdenes válidas, registra las aceptadas, deshace la última, repite un registro (cortando en la primera que no corre, con `is_replaying()` para que un listener no mande órdenes dos veces) y arma órdenes desde sus entradas.
- `CommandBus`: los tipos de orden desde el inspector, un `context` por defecto, `use_log` y `rebuilt`.
- Ejemplo `examples/minimal` (fichas en un tablero con Undo y Replay), tests propios y `commandkit_lab/`.
