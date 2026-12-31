extends RefCounted

## Base of every TreeKit test file: `check(cond, what)` records one result. The runner calls each `test_*` method.

const EXAMPLE := "res://addons/tree_kit/examples/minimal/"

var fails: int = 0
var passes: int = 0
var tree: SceneTree


func check(ok: bool, what: String) -> void:
	if ok:
		passes += 1
	else:
		fails += 1
		print("  FAIL %s" % what)


## A new empty folder for a test, in the user's data.
func new_folder(title: String) -> String:
	var folder := "user://tree_kit_tests/%s" % title
	drop_folder(folder)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	return folder


func drop_folder(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(folder)):
		return
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(folder.path_join(file)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))


func species(title: String, tall := 20.0, group := "tree") -> TreeSpecies:
	var made := TreeSpecies.new()
	made.title = title
	made.tall = tall
	made.group = group
	return made
