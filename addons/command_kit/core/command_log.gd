class_name CommandLog
extends RefCounted

## Runs your game's moves as named commands, as plain data: no nodes, no scene. A command is a function of your game
## object: `do_place(seat, cell)` does it, `can_place(seat, cell)` says why not (`""` = it can) and
## `undo_place(seat, cell)` takes it back. The log runs only the valid ones and keeps the accepted ones as
## `{name, seat, args}`, enough to save a match, send it, take back the last moves (`undo`) or play it all again on a
## fresh state (`replay`). Rejected commands leave no trace. A game keeps one in its rules (`CommandLog.new(self)`);
## `GameCommands` shows one in the editor. The log does not keep `game` alive.

## `name` ran and is in the history (when `keep_history` is on).
signal done(seat: int, name: StringName, args: Array)
## `name` did not run: `reason` is what the game said (`can_run`, `can_<name>`) or one of the codes below.
signal rejected(seat: int, name: StringName, args: Array, reason: String)
## `name` was taken back and left the history.
signal undone(seat: int, name: StringName, args: Array)

## There is no `do_<name>` in the game (or there is no game).
const UNKNOWN_COMMAND := "unknown_command"
## The number or the types of the arguments do not match `do_<name>`.
const BAD_ARGUMENTS := "bad_arguments"
## A `can_` function answered `false` (or something that is not a text).
const NOT_ALLOWED := "not_allowed"
## `run`, `undo` or `replay` was called from inside a `can_`, `do_` or `undo_` function of the game.
const BUSY := "busy"

const Scan := preload("res://addons/command_kit/core/command_scan.gd")
# The axes of a vector JSON gives as an object, and how many each vector kind has.
const _AXES: Array[String] = ["x", "y", "z", "w"]
const _SIZES := {
	TYPE_VECTOR2: 2, TYPE_VECTOR2I: 2, TYPE_VECTOR3: 3, TYPE_VECTOR3I: 3, TYPE_VECTOR4: 4, TYPE_VECTOR4I: 4
}

## Off: commands still run and emit, but nothing is kept (no undo, no history).
var keep_history := true
## The object with the `do_` / `can_` / `undo_` functions (a Node, or the RefCounted that holds your rules). Changing it
## reads its commands again and keeps the history.
var game: Object:
	get:
		return _game.get_ref() as Object if _game != null else null
	set(value):
		_game = weakref(value) if value != null else null

var _game: WeakRef
var _warned_gone := false
var _scan: Scan
var _scanned: Script
var _replaying := false
var _inside := ""
var _done: Array[_Entry] = []
var _returned: Variant = null


func _init(game_object: Object = null) -> void:
	game = game_object


## The names of the commands the game has (every `do_<name>`), sorted.
func commands() -> Array[StringName]:
	var list: Array[StringName] = []
	list.assign(_index().commands.keys())
	list.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return list


func has_command(command_name: StringName) -> bool:
	return _index().commands.has(command_name)


## `""` when `name` can run now, else the reason. Changes nothing and emits nothing.
func can_run(seat: int, command_name: StringName, args: Array = []) -> String:
	return _check(seat, command_name, args, [])


## Runs `do_<name>(seat, args...)` when the checks allow it. Returns `""` when it ran, else the reason. The checks, in
## order: the command exists, the arguments fit `do_<name>`, the game's `can_run`, the game's `can_<name>`. Emits
## `done` (after it is in the history) or `rejected`.
func run(seat: int, command_name: StringName, args: Array = []) -> String:
	if _inside != "":
		return _busy("run")
	_returned = null
	var ready: Array = []
	var reason := _check(seat, command_name, args, ready)
	if reason != "":
		rejected.emit(seat, command_name, args, reason)
		return reason
	var kept := args.duplicate(true)
	var result: Variant = _call(&"do_%s" % command_name, ready)
	_returned = result
	if keep_history:
		var entry := _Entry.new()
		entry.name = command_name
		entry.seat = seat
		entry.args = kept
		entry.returned = result
		_done.append(entry)
	done.emit(seat, command_name, kept.duplicate(true))
	# A listener may have run another move: right after `run` it is this one's again.
	_returned = result
	return ""


## What `do_<name>` returned in the last `run` (what happened: events to show or send, a roll, a new id); null when
## that `run` was rejected, `do_` returns nothing or after `clear()`; `undo()` leaves it. Read it right after `run`, or
## in a `done` listener before that listener runs another move: `done` comes after it is set, so in a `replay` it is
## each command's in turn, but a move run from a listener has its own, and the listeners after that one read it. The
## same value `undo_<name>` gets, not a copy: do not change it.
func last_returned() -> Variant:
	return _returned


## The arguments of `name` as plain JSON gives them (`JSON.parse_string`: a web client, a tool call), turned into the
## types `do_<name>` declares, for `run` or `can_run`: a whole number into an `int`; `[x, y]` or `{"x": x, "y": y}` into
## a `Vector2` or `Vector2i` (and the 3 and 4 kinds); `[r, g, b]`, `[r, g, b, a]` or `"#rrggbb"` into a `Color`; the
## items of a typed `Array` and the keys and values of a typed `Dictionary` (`"3"` into 3) one by one. What does not
## fit stays as it was, for `run` to reject with `bad_arguments`: a number past 2^53 for an `int` or past 32 bits for a
## `Vector2i`, a `Packed*Array`, a `Rect2`, a `Color` written `{"r": …}`. Untyped parameters, `...rest` and an unknown
## `name` are left alone. A new array, without the seat (the game sets it, not the message), as `run` takes it. What
## `JSON.from_native` wrote goes back with `JSON.to_native` instead.
func args_from_json(command_name: StringName, args: Array) -> Array:
	var command: Scan.Command = _index().commands.get(command_name)
	var list: Array = []
	for i in args.size():
		# The parameter after the seat.
		var param: Scan.Param = command.params[i + 1] if command != null and i + 1 < command.params.size() else null
		list.append(_from_json(param, args[i]) if param != null else args[i])
	return list


## True when the last command of the history has an `undo_<name>`.
func can_undo() -> bool:
	if _done.is_empty():
		return false
	var command: Scan.Command = _index().commands.get(_done[-1].name)
	return command != null and command.has_undo


## Takes back the last command: calls `undo_<name>` and removes it from the history. False when there is none or it has
## no `undo_`. Only the last: when it cannot be undone, the ones before it cannot either. Emits `undone`.
func undo() -> bool:
	if _inside != "":
		_busy("undo")
		return false
	if not can_undo():
		return false
	var entry: _Entry = _done.pop_back()
	var command: Scan.Command = _index().commands[entry.name]
	var arguments: Array = []
	if not _prepare(command, entry.seat, entry.args, arguments):
		arguments = _with_seat(entry.seat, entry.args.duplicate(true))
	if command.undo_takes_data:
		arguments.append(entry.returned)
	_call(&"undo_%s" % entry.name, arguments)
	undone.emit(entry.seat, entry.name, entry.args.duplicate(true))
	return true


## A copy of the history, oldest first: one `{"name": StringName, "seat": int, "args": Array}` per accepted command.
func history() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for entry in _done:
		list.append({"name": entry.name, "seat": entry.seat, "args": entry.args.duplicate(true)})
	return list


## Runs every entry of `entries` (what `history()` gave, usually on a fresh state built with the same seed). Returns
## `""` when all of them ran, else the reason of the first that did not: the ones before it already ran. The ones that
## ran are added at the end of the history: on an empty one (`clear()` first) a full replay leaves it equal to
## `entries`.
## While it runs, `is_replaying()` is true: a listener that sends commands of its own (a bot, an automatic effect)
## must not send them then, because they are in the history already.
func replay(entries: Array) -> String:
	if _inside != "":
		return _busy("replay")
	var was_replaying := _replaying
	_replaying = true
	var result := ""
	for entry: Variant in entries:
		var problem := _entry_problem(entry)
		if problem != "":
			_returned = null
			result = problem
			break
		var line := entry as Dictionary
		result = run(int(line["seat"]), StringName(line["name"]), line["args"] as Array)
		if result != "":
			break
	_replaying = was_replaying
	return result


## True while `replay` runs: commands come from the history, not from a player.
func is_replaying() -> bool:
	return _replaying


## How many commands are in the history.
func size() -> int:
	return _done.size()


## Empties the history (the commands stay) and lets go of `last_returned()`.
func clear() -> void:
	_done.clear()
	_returned = null


func _index() -> Scan:
	var target := game
	var script := target.get_script() as Script if target != null else null
	if _scan == null or script != _scanned:
		_scanned = script
		_scan = Scan.new(script)
	return _scan


## `""` when `command_name` can run now, else the reason. Fills `ready` with the arguments to call `do_` with.
func _check(seat: int, command_name: StringName, args: Array, ready: Array) -> String:
	var scan := _index()
	var command: Scan.Command = scan.commands.get(command_name)
	if command == null or game == null:
		if game == null and _game != null and not _warned_gone:
			_warned_gone = true
			push_error("CommandLog: the game object is gone: keep a reference to it (the log does not keep it alive)")
		return UNKNOWN_COMMAND
	if not _prepare(command, seat, args, ready):
		return BAD_ARGUMENTS
	if scan.has_general:
		var reason := _ask(&"can_run", [seat, command_name, args.duplicate(true)])
		if reason != "":
			return reason
	if command.has_can:
		return _ask(&"can_%s" % command_name, ready.duplicate(true))
	return ""


## Checks `seat` and `args` against the parameters of `do_<name>` and fills `ready` with what to call it with (a plain
## `Array` goes into an `Array[X]` parameter, as a client of the network would send it). False: they do not fit.
func _prepare(command: Scan.Command, seat: int, args: Array, ready: Array) -> bool:
	var given := args.size() + 1
	if given < command.required or (not command.variadic and given > command.params.size()):
		return false
	var values: Array = [seat]
	values.append_array(args)
	for i in values.size():
		if i >= command.params.size():
			ready.append(values[i])
		elif not _convert(command.params[i], values[i], ready):
			return false
	return true


func _convert(param: Scan.Param, value: Variant, ready: Array) -> bool:
	if param.typed and typeof(value) == param.type:
		var typed: Variant = _typed(param, value)
		ready.append(typed)
		return typed != null
	ready.append(value)
	return _accepts(param.type, value)


## `value` (an Array or a Dictionary) as the typed collection `param` asks for, or null when it does not fit.
func _typed(param: Scan.Param, value: Variant) -> Variant:
	return (
		_typed_array(param, value as Array)
		if param.type == TYPE_ARRAY
		else _typed_dictionary(param, value as Dictionary)
	)


func _typed_array(param: Scan.Param, items: Array) -> Variant:
	if items.is_typed():
		return items if items.get_typed_builtin() == param.value_type else null
	if param.value_type == TYPE_OBJECT:
		return null
	for item: Variant in items:
		if not _same(param.value_type, item):
			return null
	return Array(items, param.value_type, &"", null)


func _typed_dictionary(param: Scan.Param, map: Dictionary) -> Variant:
	if map.get_typed_key_builtin() != TYPE_NIL or map.get_typed_value_builtin() != TYPE_NIL:
		var same := map.get_typed_key_builtin() == param.key_type and map.get_typed_value_builtin() == param.value_type
		return map if same else null
	if param.key_type == TYPE_OBJECT or param.value_type == TYPE_OBJECT:
		return null
	for key: Variant in map:
		if not _same(param.key_type, key) or not _same(param.value_type, map[key]):
			return null
	return Dictionary(map, param.key_type, &"", null, param.value_type, &"", null)


static func _same(expected: int, value: Variant) -> bool:
	return expected == TYPE_NIL or typeof(value) == expected or (expected == TYPE_FLOAT and typeof(value) == TYPE_INT)


static func _accepts(expected: int, value: Variant) -> bool:
	var actual := typeof(value)
	if expected == TYPE_NIL or expected == actual:
		return true
	if expected == TYPE_OBJECT:
		return value == null
	if expected == TYPE_FLOAT:
		return actual == TYPE_INT
	if expected == TYPE_STRING or expected == TYPE_STRING_NAME:
		return actual == TYPE_STRING or actual == TYPE_STRING_NAME
	return false


func _from_json(param: Scan.Param, value: Variant) -> Variant:
	if param.typed and param.type == TYPE_ARRAY and value is Array and not (value as Array).is_typed():
		var items: Array = []
		for item: Variant in value as Array:
			items.append(_json_value(param.value_type, item))
		return items
	if param.typed and param.type == TYPE_DICTIONARY and value is Dictionary and not (value as Dictionary).is_typed():
		var map := {}
		var source := value as Dictionary
		for key: Variant in source:
			map[_json_key(param.key_type, key)] = _json_value(param.value_type, source[key])
		# Two keys that became the same one ("1.5" and "1.50"): as it was, for `run` to reject.
		return map if map.size() == source.size() else value
	return _json_value(param.type, value)


## `value` as `type` when JSON gave it in another shape (see `args_from_json`); else `value` as it was.
static func _json_value(type: int, value: Variant) -> Variant:
	match type:
		TYPE_INT:
			return _whole(value) if _is_whole(value) else value
		TYPE_FLOAT:
			return float(value) if typeof(value) == TYPE_INT else value
		TYPE_STRING_NAME:
			return StringName(value) if typeof(value) == TYPE_STRING else value
		TYPE_VECTOR2, TYPE_VECTOR2I, TYPE_VECTOR3, TYPE_VECTOR3I, TYPE_VECTOR4, TYPE_VECTOR4I:
			return _vector(type, value)
		TYPE_COLOR:
			return _color(value)
	return value


## A JSON object's key (always text) as `type`: `"3"` for an `int` key, `"1.5"` for a `float` one.
static func _json_key(type: int, key: Variant) -> Variant:
	if typeof(key) != TYPE_STRING:
		return _json_value(type, key)
	var text := key as String
	# Only the number's own text: "01", "+1" or a number too long for an int stay text.
	if type == TYPE_INT and text.is_valid_int() and text.length() <= 18 and str(text.to_int()) == text:
		return text.to_int()
	if type == TYPE_FLOAT and text.is_valid_float() and text.length() <= 32 and is_finite(text.to_float()):
		return text.to_float()
	if type == TYPE_STRING_NAME:
		return StringName(text)
	return key


static func _vector(type: int, value: Variant) -> Variant:
	var size: int = _SIZES[type]
	var numbers: Array = []
	if value is Array and (value as Array).size() == size:
		numbers = value as Array
	elif value is Dictionary and (value as Dictionary).size() == size:
		for axis in _AXES.slice(0, size):
			numbers.append((value as Dictionary).get(axis))
	else:
		return value
	var whole := type in [TYPE_VECTOR2I, TYPE_VECTOR3I, TYPE_VECTOR4I]
	for number: Variant in numbers:
		if not (_fits_int32(number) if whole else typeof(number) in [TYPE_INT, TYPE_FLOAT]):
			return value
	if whole:
		numbers = numbers.map(_whole)
	match type:
		TYPE_VECTOR2:
			return Vector2(numbers[0], numbers[1])
		TYPE_VECTOR2I:
			return Vector2i(numbers[0], numbers[1])
		TYPE_VECTOR3:
			return Vector3(numbers[0], numbers[1], numbers[2])
		TYPE_VECTOR3I:
			return Vector3i(numbers[0], numbers[1], numbers[2])
		TYPE_VECTOR4:
			return Vector4(numbers[0], numbers[1], numbers[2], numbers[3])
	return Vector4i(numbers[0], numbers[1], numbers[2], numbers[3])


static func _color(value: Variant) -> Variant:
	if typeof(value) == TYPE_STRING and (value as String).begins_with("#") and Color.html_is_valid(value):
		return Color.html(value)
	if not value is Array or not (value as Array).size() in [3, 4]:
		return value
	var parts := value as Array
	for number: Variant in parts:
		if not typeof(number) in [TYPE_INT, TYPE_FLOAT]:
			return value
	return Color(parts[0], parts[1], parts[2], parts[3] if parts.size() == 4 else 1.0)


## A number with nothing after the point that fits in an `int` (JSON gives every number as a `float`).
static func _is_whole(value: Variant) -> bool:
	if typeof(value) == TYPE_INT:
		return true
	if typeof(value) != TYPE_FLOAT:
		return false
	var number := value as float
	return is_finite(number) and number == floorf(number) and absf(number) < 9007199254740992.0


## A whole number that fits in the `int` of a `Vector2i` (32 bits): more would wrap around.
static func _fits_int32(value: Variant) -> bool:
	return _is_whole(value) and float(value) >= -2147483648.0 and float(value) <= 2147483647.0


static func _whole(value: Variant) -> int:
	return int(value)


func _entry_problem(entry: Variant) -> String:
	if not entry is Dictionary:
		return UNKNOWN_COMMAND
	var line := entry as Dictionary
	var entry_name: Variant = line.get("name")
	if typeof(entry_name) != TYPE_STRING and typeof(entry_name) != TYPE_STRING_NAME:
		return UNKNOWN_COMMAND
	if not line.get("args") is Array or typeof(line.get("seat")) != TYPE_INT:
		return BAD_ARGUMENTS
	return ""


## Calls a function of the game and returns what it gave. While it runs, `run`, `undo` and `replay` answer BUSY.
func _call(method: StringName, arguments: Array) -> Variant:
	var outer := _inside
	_inside = String(method)
	var result: Variant = game.callv(method, arguments)
	_inside = outer
	return result


## `can_run` and `can_<name>`: the reason they gave, `""` when they let it run. `true` or nothing (an untyped function
## that returned nothing) lets it run, `false` rejects with NOT_ALLOWED, anything else is a mistake and rejects too.
func _ask(method: StringName, arguments: Array) -> String:
	var result: Variant = _call(method, arguments)
	match typeof(result):
		TYPE_STRING, TYPE_STRING_NAME:
			return String(result)
		TYPE_NIL:
			return ""
		TYPE_BOOL:
			return "" if result else NOT_ALLOWED
	push_error('CommandLog: %s must return a String: "" when it can run, else the reason' % method)
	return NOT_ALLOWED


func _busy(called: String) -> String:
	push_error(
		"CommandLog: %s called %s(); a command cannot run another: emit a signal or do it after" % [_inside, called]
	)
	return BUSY


static func _with_seat(seat: int, args: Array) -> Array:
	var list: Array = [seat]
	list.append_array(args)
	return list


## One command in the history, with what its `do_` function returned (for `undo_`; it is not in `history()`).
class _Entry:
	extends RefCounted

	var name: StringName = &""
	var seat := 0
	var args: Array = []
	var returned: Variant = null
