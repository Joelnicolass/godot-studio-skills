@tool
class_name TreeMaker
extends RefCounted

## Runs the program of the kit (blender/tree_maker.py) in Blender, which is not part of the game: it has to be in the
## machine. The game goes on meanwhile. A TreeRecipe uses it; a game does not need to.

signal said(line: String)

const PROGRAM := "res://addons/tree_kit/blender/tree_maker.py"
const SETTING := "filesystem/import/blender/blender_path"
const PLACES: Array[String] = [
	"/Applications/Blender.app/Contents/MacOS/Blender",
	"/usr/bin/blender",
	"/usr/local/bin/blender",
	"/snap/bin/blender",
	"C:/Program Files/Blender Foundation/Blender 5.2/blender.exe",
	"C:/Program Files/Blender Foundation/Blender 5.1/blender.exe",
	"C:/Program Files/Blender Foundation/Blender 5.0/blender.exe",
	"C:/Program Files/Blender Foundation/Blender 4.5/blender.exe",
	"C:/Program Files/Blender Foundation/Blender 4.2/blender.exe",
]


## Where Blender is: what the variable BLENDER says, then Godot's own setting for importing .blend files, then where
## it tends to be. Empty if it is nowhere.
static func blender_path() -> String:
	var tried: Array[String] = [OS.get_environment("BLENDER")]
	if Engine.is_editor_hint():
		var settings: Object = Engine.get_singleton(&"EditorInterface").call(&"get_editor_settings")
		if settings.call(&"has_setting", SETTING):
			tried.append(str(settings.call(&"get_setting", SETTING)))
	tried.append_array(PLACES)
	for path in tried:
		if not path.is_empty() and FileAccess.file_exists(path):
			return path
	return ""


## Runs a step (`leaves`, `grow` or `check`) of a recipe, all of it or only some trees. Returns what it made, or an
## empty dictionary if it failed, with an error that says why.
func run(step: String, recipe: Dictionary, some: PackedStringArray = []) -> Dictionary:
	var blender := blender_path()
	if blender.is_empty():
		push_error("TreeKit: Blender is not found. Install it, or say where it is in Editor Settings > %s." % SETTING)
		return {}
	var folder := OS.get_cache_dir().path_join("tree_kit")
	DirAccess.make_dir_recursive_absolute(folder)
	var path := folder.path_join("recipe_%d_%d.json" % [OS.get_process_id(), get_instance_id()])
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(recipe, "\t"))
	file.close()
	var program := ProjectSettings.globalize_path(PROGRAM)
	var words := ["-b", "--factory-startup", "-P", program, "--", step, path]
	words.append_array(some)
	var process := OS.execute_with_pipe(blender, PackedStringArray(words), false)
	if process.is_empty():
		push_error("TreeKit: %s does not start." % blender)
		return {}
	var result := await _listen(process)
	DirAccess.remove_absolute(path)
	return result


func _listen(process: Dictionary) -> Dictionary:
	var pipe: FileAccess = process.stdio
	var tree := Engine.get_main_loop() as SceneTree
	var heard := PackedByteArray()
	var result := {}
	var wrong := ""
	while true:
		var is_running := OS.is_process_running(process.pid)
		var more := pipe.get_buffer(65536)
		while not more.is_empty():
			heard.append_array(more)
			more = pipe.get_buffer(65536)
		var end := heard.find(10)
		while end >= 0:
			var line := heard.slice(0, end).get_string_from_utf8().strip_edges(false)
			heard = heard.slice(end + 1)
			end = heard.find(10)
			if line.begins_with("TREES "):
				said.emit(line.trim_prefix("TREES "))
			elif line.begins_with("RESULT "):
				result = JSON.parse_string(line.trim_prefix("RESULT "))
			elif line.begins_with("ERROR: ") or line.contains("Error: "):
				wrong = line.trim_prefix("ERROR: ")
		if not is_running:
			break
		await tree.create_timer(0.05, true, false, true).timeout
	pipe.close()
	if result.is_empty():
		push_error("TreeKit: %s" % (wrong if not wrong.is_empty() else "the program ended without saying why"))
	return result
