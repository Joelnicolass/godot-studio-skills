@tool
extends RefCounted
## The kit's own files in a game's scene. A recipe, a palette or a puffs profile of the kit's, used as
## it is, is shared by every game that uses it, and the editor saves what the inspector changes there
## into the kit's file. SkyComposer, SkyDayCycle and SkyCloudPuffs3D warn with [method warning].

## The kit's folder: a resource in it is the kit's own.
const KIT_DIR := "res://addons/sky_kit/"


## The warning for `node` in a game's scene whose `resource` (`what`: "recipe", "palette",
## "profile") is one of the kit's files, or holds a part of one (a copy made unique without its
## parts: its layers or curves are still the kit's). Empty for a whole copy and in the kit's own
## scenes (its examples).
static func warning(node: Node, resource: Resource, what: String) -> String:
	var scene := node.owner if node.owner != null else node
	if scene.scene_file_path.begins_with(KIT_DIR):
		return ""
	var file := file_in(resource)
	if file.is_empty():
		return ""
	var problem := "The %s is the kit's %s, or shares its parts: " % [what, file]
	var why := "a change in the inspector changes the kit's file, in every game. "
	return problem + why + "In the inspector, its menu: Make Unique (Recursive), and change the copy."


## The name of the kit's file `resource` is, or is a part of, or "". Its parts are looked through,
## but not a file of their own that a part uses as it is (a texture). A copy made unique without its
## parts is found until its scene is saved: the editor then gives the parts paths of the scene's
## (they are the scene's own on disk; in memory the kit's recipe shares them until the editor
## restarts).
static func file_in(resource: Resource) -> String:
	return _file_in(resource, true, {})


static func _file_in(resource: Resource, top: bool, seen: Dictionary) -> String:
	if resource == null or seen.has(resource):
		return ""
	seen[resource] = true
	var path := resource.resource_path
	var part_of_a_file := path.contains("::")
	if path.begins_with(KIT_DIR) and (top or part_of_a_file):
		return path.get_slice("::", 0).get_file()
	if not top and not path.is_empty() and not part_of_a_file:
		return ""
	for property in resource.get_property_list():
		var kind: int = property["type"]
		if property["usage"] & PROPERTY_USAGE_STORAGE == 0 or (kind != TYPE_OBJECT and kind != TYPE_ARRAY):
			continue
		var value: Variant = resource.get(property["name"])
		var parts: Array = value if value is Array else [value]
		for part: Variant in parts:
			if part is Resource:
				var file := _file_in(part as Resource, false, seen)
				if not file.is_empty():
					return file
	return ""
