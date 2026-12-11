extends "res://addons/command_kit/tests/command_test.gd"

## args_from_json: moves that come as plain JSON turned into the types their do_ function declares.

const JSON_GAME := preload("res://addons/command_kit/tests/fixture_json.gd")


func _args(text: String) -> Array:
	return JSON.parse_string(text) as Array


func test_vectors_colors_and_whole_numbers() -> void:
	var game := JSON_GAME.new()
	var commands := CommandLog.new(game)
	var sent := _args('[[1, 2], {"x": 1.5, "y": 0, "z": -2}, "#ff0000", 3]')
	check(commands.run(0, &"move", sent) == CommandLog.BAD_ARGUMENTS, "as JSON gives them they do not fit")
	var args := commands.args_from_json(&"move", sent)
	check(commands.run(0, &"move", args) == "", "turned, they run")
	check(game.got == [Vector2i(1, 2), Vector3(1.5, 0, -2), Color(1, 0, 0), 3], "into their types: %s" % [game.got])
	check(typeof(game.got[0]) == TYPE_VECTOR2I and typeof(game.got[3]) == TYPE_INT, "Vector2i and int, not floats")
	check(sent == _args('[[1, 2], {"x": 1.5, "y": 0, "z": -2}, "#ff0000", 3]'), "what it was given is not changed")
	var grey := commands.args_from_json(&"move", _args("[[0, 0], [0, 0, 0], [0.5, 0.5, 0.5], 1]"))
	check(grey[2] == Color(0.5, 0.5, 0.5, 1.0), "[r, g, b] is a Color with alpha 1")
	var aim := commands.args_from_json(&"aim", _args('[[1, 2.5], {"x": 1, "y": 2, "z": 3, "w": 4}]'))
	check(aim == [Vector2(1, 2.5), Vector4i(1, 2, 3, 4)], "the 2 and 4 kinds: %s" % [aim])


func test_typed_collections() -> void:
	var game := JSON_GAME.new()
	var commands := CommandLog.new(game)
	var path := commands.args_from_json(&"path", _args("[[[1, 2], [3, 4]]]"))
	check(commands.run(0, &"path", path) == "", "an array of pairs into Array[Vector2i]")
	check(game.got[0] == ([Vector2i(1, 2), Vector2i(3, 4)] as Array[Vector2i]), "its items: %s" % [game.got])
	var counts := commands.args_from_json(&"counts", _args('[{"1": 0.5, "2": 2}]'))
	check(commands.run(0, &"counts", counts) == "", "an object into Dictionary[int, float]")
	var got: Dictionary = game.got[0]
	check(got.keys() == [1, 2] and got[1] == 0.5 and typeof(got[2]) == TYPE_FLOAT, "keys from text: %s" % [got])


func test_the_other_kinds() -> void:
	var game := JSON_GAME.new()
	var commands := CommandLog.new(game)
	var more := commands.args_from_json(
		&"more", _args('[[1, -2, 3], [0.5, 1, 2, 3], ["fire"], {"1.5": "slow", "-2": "x"}]')
	)
	check(commands.run(0, &"more", more) == "", "Vector3i, Vector4, Array[StringName], Dictionary[float, StringName]")
	check(game.got[0] == Vector3i(1, -2, 3) and game.got[1] == Vector4(0.5, 1, 2, 3), "3i and 4: %s" % [game.got])
	check(typeof((game.got[2] as Array)[0]) == TYPE_STRING_NAME, "StringName items")
	var weights: Dictionary = game.got[3]
	var floats := weights.keys().all(func(key: Variant) -> bool: return typeof(key) == TYPE_FLOAT)
	check(floats and weights.get(1.5) == &"slow" and weights.get(-2.0) == &"x", "float keys: %s" % [weights])
	var named := commands.args_from_json(&"named", _args('[{"gold": 3}]'))
	check(commands.run(0, &"named", named) == "", "Dictionary[StringName, int]")
	var key: Variant = (game.got[0] as Dictionary).keys()[0]
	check(typeof(key) == TYPE_STRING_NAME and typeof(game.got[0][key]) == TYPE_INT, "StringName keys: %s" % [game.got])
	var tint := commands.args_from_json(&"move", _args("[[0, 0], [0, 0, 0], [1, 0, 0, 0.5], 1]"))
	check(tint[2] == Color(1, 0, 0, 0.5), "[r, g, b, a] keeps its alpha")
	var aim := commands.args_from_json(&"aim", _args('[{"x": 1, "y": 2.5}, [1, 2, 3, 4]]'))
	check(aim == [Vector2(1, 2.5), Vector4i(1, 2, 3, 4)], "a Vector2 from an object: %s" % [aim])
	var rest := commands.args_from_json(&"rest", _args("[1, 2, [3, 4]]"))
	check(typeof(rest[0]) == TYPE_INT and typeof(rest[1]) == TYPE_FLOAT, "...rest is left alone: %s" % [rest])
	check(commands.run(0, &"rest", rest) == "" and game.got == [1, [2.0, [3.0, 4.0]]], "and runs: %s" % [game.got])


func test_what_does_not_fit_stays() -> void:
	var game := JSON_GAME.new()
	var commands := CommandLog.new(game)
	var sent := _args('[[1.5, 2], [0, 0], "red", 2.5]')
	var args := commands.args_from_json(&"move", sent)
	check(
		args == sent, "not whole for a Vector2i, two numbers for a Vector3, a colour name, 2.5 for an int: as they were"
	)
	check(commands.run(0, &"move", args) == CommandLog.BAD_ARGUMENTS and game.got.is_empty(), "and run rejects them")
	check(commands.args_from_json(&"move", _args("[[1, 2, 3]]")) == [[1.0, 2.0, 3.0]], "three for a Vector2i stay")
	check(commands.args_from_json(&"move", _args('[{"x": 1}]')) == [{"x": 1.0}], "an object without y stays")
	var any := commands.args_from_json(&"any", _args("[2]"))
	check(typeof(any[0]) == TYPE_FLOAT, "an untyped parameter is left alone")
	check(commands.args_from_json(&"fly", _args("[[1, 2]]")) == [[1.0, 2.0]], "an unknown move too")
	check(
		commands.args_from_json(&"move", _args("[[1, 2], [0, 0, 0], [1, 1, 1], 4, 5]")).size() == 5, "extra ones stay"
	)


func test_the_edges() -> void:
	var game := JSON_GAME.new()
	var commands := CommandLog.new(game)
	var edge := commands.args_from_json(&"move", _args('[[2147483648, 0], [0, 0, 0], "#zz", 9007199254740992]'))
	check(typeof(edge[0]) == TYPE_ARRAY, "past 32 bits for a Vector2i stays: it would wrap around")
	check(typeof(edge[2]) == TYPE_STRING, "a # that is not a colour stays text")
	check(typeof(edge[3]) == TYPE_FLOAT, "2^53 stays a float: past it JSON has lost the units")
	var fits := commands.args_from_json(
		&"move", _args("[[2147483647, -2147483648], [0, 0, 0], [1, 1, 1], 9007199254740991]")
	)
	check(fits[0] == Vector2i(2147483647, -2147483648) and fits[3] == 9007199254740991, "the last ones that fit")
	var long_key := commands.args_from_json(&"counts", _args('[{"12345678901234567890": 1}]'))
	check(typeof((long_key[0] as Dictionary).keys()[0]) == TYPE_STRING, "a key too long for an int stays text")
	check(commands.run(0, &"counts", long_key) == CommandLog.BAD_ARGUMENTS, "and run rejects it")
	var same := commands.args_from_json(&"more", _args('[[0, 0, 0], [0, 0, 0, 0], [], {"1.5": "a", "1.50": "b"}]'))
	check(typeof((same[3] as Dictionary).keys()[0]) == TYPE_STRING, "two keys that are the same number: as they were")
	check(commands.run(0, &"more", same) == CommandLog.BAD_ARGUMENTS, "and run rejects them")


func test_the_readme_snippet() -> void:
	var game := JSON_GAME.new()
	var commands := CommandLog.new(game)
	for garbage: String in ["", "nope", "[1, 2]", "3", '{"args": []}', '{"name": 3, "args": []}', '{"name": "move"}']:
		check(_from_text(commands, garbage) == "not a move", "%s: not a move, no errors" % garbage)
	check(_from_text(commands, '{"name": "move", "args": "x"}') == "not a move", "args that are not a list")
	check(
		_from_text(commands, '{"name": "fly", "args": []}') == CommandLog.UNKNOWN_COMMAND, "a move that does not exist"
	)
	var sent := '{"name": "move", "args": [[1, 2], [0, 0, 0], "#00ff00", 2]}'
	check(_from_text(commands, sent) == "" and game.got[0] == Vector2i(1, 2), "a move runs: %s" % [game.got])


## The README's network snippet, as it is written there.
func _from_text(commands: CommandLog, text: String) -> String:
	var seat := 0
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return "not a move"  # not JSON or not an object: nothing runs
	var move: Dictionary = json.data
	if not move.get("name") is String or not move.get("args") is Array:
		return "not a move"  # not a move: nothing runs
	var command := StringName(move["name"])
	return commands.run(seat, command, commands.args_from_json(command, move["args"]))


func test_through_the_node() -> void:
	var holder := Node.new()
	var game := Node.new()
	game.set_script(load("res://addons/command_kit/tests/fixture_game.gd"))
	var commands := GameCommands.new()
	holder.add_child(game)
	game.add_child(commands)
	tree.root.add_child(holder)
	var args := commands.args_from_json(&"add", _args("[3]"))
	check(typeof(args[0]) == TYPE_INT and commands.run(0, &"add", args) == "", "the node turns them too")
	holder.free()
