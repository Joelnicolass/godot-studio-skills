@tool
class_name TreeImports
extends RefCounted

## What a tree needs in the game besides its file: how its textures are imported, and its two materials. A TreeRecipe
## uses it after it grows; a game does not need to.

# The leaves and the bark that the kit brings, for a recipe with no scans.
const OWN_LEAVES := "res://addons/tree_kit/examples/minimal/trees"
const BARK := preload("res://addons/tree_kit/shaders/bark.gdshader")
const LEAVES := preload("res://addons/tree_kit/shaders/leaves.gdshader")
# How many times to look, ten per second, before giving up on the editor.
const _MOST_WAITS := 600
# How each texture has to be imported. The editor would guess the most of it the first time that it sees them in 3D.
const _COLOR := {"compress/mode": 2, "mipmaps/generate": true, "detect_3d/compress_to": 0}
const _NORMAL := {"compress/mode": 2, "compress/normal_map": 1, "mipmaps/generate": true, "detect_3d/compress_to": 0}
const _LEAVES := {
	"compress/mode": 2,
	"mipmaps/generate": true,
	"mipmaps/preserve_alpha_test_coverage": true,
	"detect_3d/compress_to": 0
}


## Puts the leaves of the kit in a folder that has none, to start with no scans. Only the files that the program reads:
## with their imports and materials they would still be the ones of the example.
static func borrow_leaves(folder: String) -> void:
	if FileAccess.file_exists(folder.path_join("leaves.json")) or not DirAccess.dir_exists_absolute(OWN_LEAVES):
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	for file in ["leaves.json"] + Array(textures_in(OWN_LEAVES)):
		if not FileAccess.file_exists(folder.path_join(file)):
			DirAccess.copy_absolute(
				ProjectSettings.globalize_path(OWN_LEAVES.path_join(file)),
				ProjectSettings.globalize_path(folder.path_join(file))
			)


## Writes the materials that are missing and how each file is imported. The materials that are there stay as they are.
static func prepare(folder: String, species: Array[TreeSpecies]) -> void:
	for texture in textures_in(folder):
		_set_import(folder.path_join(texture), "texture", "CompressedTexture2D", wanted_for(texture))
	var groups: Dictionary[String, float] = {}
	for each in species:
		groups[each.group] = maxf(groups.get(each.group, 0.0), each.tall)
	for group in groups:
		_make_materials(folder, group, groups[group])
	for each in species:
		var outside := {}
		for part: String in ["bark", "leaves"]:
			outside[part] = {"use_external/enabled": true, "use_external/path": material_path(folder, each.group, part)}
		_set_import(
			folder.path_join(each.title + ".glb"), "scene", "PackedScene", {"_subresources": {"materials": outside}}
		)


## Where the material of the `bark` or the `leaves` of a group of trees is.
static func material_path(folder: String, group: String, part: String) -> String:
	return folder.path_join("%s_%s.tres" % [group, part])


## In the editor: imports what is new or has changed, and waits for it.
static func import_now(folder: String, species: Array[TreeSpecies]) -> void:
	var paths := PackedStringArray()
	for texture in textures_in(folder):
		paths.append(folder.path_join(texture))
	for each in species:
		var path := folder.path_join(each.title + ".glb")
		if FileAccess.file_exists(path):
			paths.append(path)
	var files: Object = Engine.get_singleton(&"EditorInterface").call(&"get_resource_filesystem")
	var is_known := func(path: String) -> bool: return not str(files.call(&"get_file_type", path)).is_empty()
	# What the editor sees for the first time it imports on its own.
	var known := Array(paths).filter(is_known)
	var tree := Engine.get_main_loop() as SceneTree
	for i in _MOST_WAITS:
		if not files.call(&"is_scanning"):
			if Array(paths).all(is_known) and Array(paths).all(ResourceLoader.exists):
				break
			files.call(&"scan")
		await tree.create_timer(0.1, true, false, true).timeout
	if not known.is_empty():
		files.call(&"reimport_files", PackedStringArray(known))


## What is off in the imports: with these, leaves flicker from afar or take the light wrong. Empty: nothing.
static func problems(folder: String) -> PackedStringArray:
	var found := PackedStringArray()
	for texture in textures_in(folder):
		var path := folder.path_join(texture)
		var config := ConfigFile.new()
		if config.load(path + ".import") != OK:
			found.append("%s is not imported" % texture)
			continue
		var wanted := wanted_for(texture)
		for key: String in wanted:
			# The size on disk is the game's choice; what is seen is not.
			if key.begins_with("mipmaps") or key == "compress/normal_map":
				if config.get_value("params", key, null) != wanted[key]:
					found.append("%s: %s has to be %s" % [texture, key, wanted[key]])
	return found


## The textures that the program leaves in the folder of a recipe.
static func textures_in(folder: String) -> PackedStringArray:
	var found := PackedStringArray()
	for file in DirAccess.get_files_at(folder):
		if file.get_basename() in ["leaves_color", "leaves_normal", "bark_color", "bark_normal"]:
			if file.get_extension() in ["png", "jpg", "jpeg", "webp"]:
				found.append(file)
	return found


static func wanted_for(texture: String) -> Dictionary:
	if texture.begins_with("leaves_color"):
		return _LEAVES
	return _NORMAL if texture.contains("_normal") else _COLOR


static func _make_materials(folder: String, group: String, tall: float) -> void:
	for part: String in ["bark", "leaves"]:
		var path := material_path(folder, group, part)
		if FileAccess.file_exists(path):
			_make_its_own(path, folder)
			continue
		var numbers := {"tall_m": tall, "lean_m": snappedf(tall * 0.045, 0.01), "night": 0.0, "wind_strength": 0.6}
		if part == "leaves":
			numbers["branch_flex"] = snappedf(clampf(0.05 + tall * 0.005, 0.06, 0.16), 0.01)
		_write_material(path, BARK if part == "bark" else LEAVES, _textures_for(folder, part), numbers)


# A material that was copied from the example still has the example's leaves: it gets the ones next to it.
static func _make_its_own(path: String, folder: String) -> void:
	var text := FileAccess.get_file_as_string(path)
	if folder.simplify_path() == OWN_LEAVES or not text.contains(OWN_LEAVES):
		return
	# The uid goes first for Godot, and it is the example's.
	var with_uid := RegEx.create_from_string(' uid="[^"]*"(?= path="%s)' % OWN_LEAVES)
	text = with_uid.sub(text, "", true).replace(OWN_LEAVES, folder)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)


static func _textures_for(folder: String, part: String) -> Dictionary[String, String]:
	var found: Dictionary[String, String] = {}
	var names := {"bark_color": "bark_color", "bark_normal": "bark_normal"}
	if part == "leaves":
		names = {"leaves_color": "leaf_color", "leaves_normal": "leaf_normal"}
	for texture in textures_in(folder):
		if texture.get_basename() in names:
			found[names[texture.get_basename()]] = folder.path_join(texture)
	return found


# As text: the textures may not be imported yet, and then they can't be loaded to be put in a material.
static func _write_material(
	path: String, shader: Shader, textures: Dictionary[String, String], numbers: Dictionary
) -> void:
	var lines: Array[String] = ['[gd_resource type="ShaderMaterial" format=3]', ""]
	lines.append('[ext_resource type="Shader" path="%s" id="1"]' % shader.resource_path)
	var set_up: Array[String] = ["", "[resource]", "render_priority = 0", 'shader = ExtResource("1")']
	var id := 2
	for uniform in textures:
		lines.append('[ext_resource type="Texture2D" path="%s" id="%d"]' % [textures[uniform], id])
		set_up.append('shader_parameter/%s = ExtResource("%d")' % [uniform, id])
		id += 1
	for uniform: String in numbers:
		set_up.append("shader_parameter/%s = %s" % [uniform, var_to_str(numbers[uniform])])
	lines.append_array(set_up)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("\n".join(lines) + "\n")


# Changes only these settings: the rest of the file, if it is there, is the game's. Godot fills in what is missing.
static func _set_import(path: String, importer: String, type: String, params: Dictionary) -> void:
	if not FileAccess.file_exists(path):
		return
	var config := ConfigFile.new()
	if config.load(path + ".import") != OK:
		config.set_value("remap", "importer", importer)
		config.set_value("remap", "type", type)
	for key: String in params:
		var value: Variant = params[key]
		if value is Dictionary:
			var before: Dictionary = config.get_value("params", key, {})
			value = before.duplicate(true).merged(value as Dictionary, true)
		config.set_value("params", key, value)
	config.save(path + ".import")
