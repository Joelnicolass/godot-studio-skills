extends "res://addons/tree_kit/tests/tree_test.gd"

## How the files of the program get into a game.


func test_prepare_writes_imports_and_materials() -> void:
	var folder := new_folder("prepare")
	for file: String in [
		"leaves_color.png", "leaves_normal.png", "bark_color.jpg", "bark_normal.jpg", "oak.glb", "fern.glb"
	]:
		_touch(folder.path_join(file))
	var kinds: Array[TreeSpecies] = [species("oak", 20.0), species("elm", 24.0), species("fern", 1.0, "low")]
	TreeImports.prepare(folder, kinds)
	var color := _import_of(folder, "leaves_color.png")
	check(color.get_value("remap", "importer") == "texture", "the sheet comes in as a texture")
	check(color.get_value("params", "mipmaps/preserve_alpha_test_coverage", false), "and its leaves stay from afar")
	check(_import_of(folder, "bark_normal.jpg").get_value("params", "compress/normal_map", 0) == 1, "normals as such")
	var outside: Dictionary = _import_of(folder, "oak.glb").get_value("params", "_subresources").materials
	check(outside.leaves["use_external/path"] == folder.path_join("tree_leaves.tres"), "a tree has its material")
	outside = _import_of(folder, "fern.glb").get_value("params", "_subresources").materials
	check(outside.bark["use_external/path"] == folder.path_join("low_bark.tres"), "and another group its own")
	check(not FileAccess.file_exists(folder.path_join("elm.glb.import")), "nothing for a tree that is not there")
	var text := FileAccess.get_file_as_string(folder.path_join("tree_leaves.tres"))
	check(text.contains("leaf_color") and text.contains("leaf_normal"), "the leaves have their sheet")
	check(text.contains("tall_m = 24.0"), "they lean as the tallest of the group")
	drop_folder(folder)


func test_prepare_keeps_what_the_game_changed() -> void:
	var folder := new_folder("keep")
	_touch(folder.path_join("leaves_color.png"))
	_touch(folder.path_join("oak.glb"))
	var kinds: Array[TreeSpecies] = [species("oak")]
	TreeImports.prepare(folder, kinds)
	var path := folder.path_join("tree_leaves.tres")
	var mine := FileAccess.get_file_as_string(path) + "shader_parameter/night = 0.5\n"
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(mine)
	file.close()
	var config := _import_of(folder, "oak.glb")
	config.set_value("params", "nodes/root_scale", 2.0)
	config.set_value("params", "_subresources", {"meshes": {"Wood": {"a": 1}}})
	config.save(folder.path_join("oak.glb.import"))
	TreeImports.prepare(folder, kinds)
	check(FileAccess.get_file_as_string(path) == mine, "its material")
	config = _import_of(folder, "oak.glb")
	check(config.get_value("params", "nodes/root_scale") == 2.0, "its own import settings")
	var inside: Dictionary = config.get_value("params", "_subresources")
	check(inside.has("meshes") and inside.has("materials"), "also the ones inside of the file: %s" % inside)
	drop_folder(folder)


func test_a_recipe_with_no_scans_starts_with_the_leaves_of_the_kit() -> void:
	var folder := new_folder("borrow")
	TreeImports.borrow_leaves(folder)
	check(TreeImports.textures_in(folder).size() == 4, "the sheet and the bark: %s" % [TreeImports.textures_in(folder)])
	check(FileAccess.file_exists(folder.path_join("leaves.json")), "and how big each branch is")
	check(DirAccess.get_files_at(folder).size() == 5, "and nothing else: %s" % [DirAccess.get_files_at(folder)])
	var mine := folder.path_join("bark_color.jpg")
	_touch(mine)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder.path_join("leaves.json")))
	TreeImports.borrow_leaves(folder)
	check(FileAccess.get_file_as_bytes(mine).size() == 1, "what the game has there stays")
	drop_folder(folder)


func test_materials_copied_from_the_example_get_their_own_leaves() -> void:
	var folder := new_folder("copied")
	var from := EXAMPLE + "trees/"
	for file in DirAccess.get_files_at(from):
		DirAccess.copy_absolute(
			ProjectSettings.globalize_path(from + file), ProjectSettings.globalize_path(folder.path_join(file))
		)
	TreeImports.prepare(folder, [species("round")] as Array[TreeSpecies])
	var text := FileAccess.get_file_as_string(folder.path_join("tree_leaves.tres"))
	check(text.contains(folder.path_join("leaves_color.png")), "the leaves are the ones next to it")
	check(not text.contains(TreeImports.OWN_LEAVES), "and nothing is left of the example")
	var lines := Array(text.split("\n")).filter(func(line: String) -> bool: return line.contains("Texture2D"))
	check(not lines.any(func(line: String) -> bool: return line.contains("uid=")), "nor by its number: %s" % [lines])
	text = FileAccess.get_file_as_string(EXAMPLE + "trees/tree_leaves.tres")
	check(text.contains(TreeImports.OWN_LEAVES), "the example keeps its own")
	drop_folder(folder)


func test_problems() -> void:
	var folder := new_folder("problems")
	_touch(folder.path_join("leaves_color.png"))
	check(TreeImports.problems(folder).size() == 1, "a sheet that is not imported: %s" % TreeImports.problems(folder))
	TreeImports.prepare(folder, [] as Array[TreeSpecies])
	check(TreeImports.problems(folder).is_empty(), "as the kit leaves it there is none")
	var config := _import_of(folder, "leaves_color.png")
	config.set_value("params", "mipmaps/generate", false)
	config.save(folder.path_join("leaves_color.png.import"))
	var found := TreeImports.problems(folder)
	check(found.size() == 1 and found[0].contains("mipmaps/generate"), "with no mipmaps it flickers: %s" % found)
	drop_folder(folder)


func _touch(path: String) -> void:
	FileAccess.open(path, FileAccess.WRITE).store_8(0)


func _import_of(folder: String, file: String) -> ConfigFile:
	var config := ConfigFile.new()
	config.load(folder.path_join(file + ".import"))
	return config
