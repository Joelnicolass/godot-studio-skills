extends Logger

## Counts the errors that happen while a test runs: GDScript runtime errors (SCRIPT ERROR: a null access, a bad
## call), shader compile errors (SHADER ERROR) and the engine's other errors (ERROR: a resource that does not load,
## an index out of bounds). A test that stops on a script error, or loads a shader that does not compile, fails
## instead of passing with the checks it reached. The runner adds it with OS.add_logger(). Logger exists from Godot
## 4.5 on; older, the runner goes without it and only the checks count.

var _scripts := 0
var _shaders := 0
var _others := 0
var _lock := Mutex.new()


func _log_error(
	_function: String,
	_file: String,
	_line: int,
	_code: String,
	_rationale: String,
	_editor_notify: bool,
	error_type: int,
	_script_backtraces: Array[ScriptBacktrace],
) -> void:
	_lock.lock()
	if error_type == ERROR_TYPE_SCRIPT:
		_scripts += 1
	elif error_type == ERROR_TYPE_SHADER:
		_shaders += 1
	elif error_type == ERROR_TYPE_ERROR:
		_others += 1
	_lock.unlock()


## The script errors since the last call.
func take() -> int:
	_lock.lock()
	var seen := _scripts
	_scripts = 0
	_lock.unlock()
	return seen


## The shader compile errors since the last call.
func take_shaders() -> int:
	_lock.lock()
	var seen := _shaders
	_shaders = 0
	_lock.unlock()
	return seen


## The engine's other errors (not warnings) since the last call.
func take_others() -> int:
	_lock.lock()
	var seen := _others
	_others = 0
	_lock.unlock()
	return seen
