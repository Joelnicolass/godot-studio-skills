@tool
extends EditorPlugin

## SkyKit in the editor. Its nodes, resources and every layer are classes with their icons, so they
## show in Create Node and in the FileSystem without the plugin. A new SkyComposer added to a scene
## gets its own copy of recipes/clear_day.tres to edit, a new SkyDayCycle its own copy of
## palettes/earth.tres, a new SkyCloudPuffs3D its own cumulus profile. Selecting one of its nodes
## checks its warnings again (its sun, its environment or its deck may have changed), and so does
## saving a scene or opening another (one of the kit's files is warned about only out of the kit).
##
## Enabling the plugin, and every time the editor starts with it, adds SkyKit's global shader
## uniforms to Project Settings > Shader Globals (the time, the sun, the moon, the day's palette),
## only the ones missing and no other, so a baked sky or a game's shader that includes
## sky_globals.gdshaderinc compiles from the start. Disabling it leaves them: a game's shader may
## still read them (remove them by hand there if none does).

# The kit's nodes seen in the tree since the editor started: one seen before (an undone delete, a
# move to another parent) is not new and keeps what it has.
var _seen := {}


func _enable_plugin() -> void:
	if SkyGlobals.add_to_project():
		ProjectSettings.save()


func _enter_tree() -> void:
	# A newer SkyKit may bring a global the project lacks.
	if SkyGlobals.add_to_project():
		ProjectSettings.save()
	EditorInterface.get_selection().selection_changed.connect(_on_selection_changed)
	get_tree().node_added.connect(_on_node_added)
	scene_saved.connect(_on_scene_saved)
	scene_changed.connect(_on_scene_changed)


func _exit_tree() -> void:
	EditorInterface.get_selection().selection_changed.disconnect(_on_selection_changed)
	get_tree().node_added.disconnect(_on_node_added)
	scene_saved.disconnect(_on_scene_saved)
	scene_changed.disconnect(_on_scene_changed)


func _on_selection_changed() -> void:
	for node in EditorInterface.get_selection().get_selected_nodes():
		if _is_kit_node(node):
			node.update_configuration_warnings()


# Saved under a new path (an example saved into the game): the scene's kit nodes check again.
func _on_scene_saved(_path: String) -> void:
	_check_scene()


func _on_scene_changed(_root: Node) -> void:
	_check_scene()


func _check_scene() -> void:
	var root := EditorInterface.get_edited_scene_root()
	if root == null:
		return
	for node: Node in [root] + root.find_children("*", "", true, false):
		if _is_kit_node(node):
			node.update_configuration_warnings()


## A composer, a day cycle or puffs just made in the editor gets its own recipe, palette or profile
## to edit. Just made: never in the tree before, no owner yet (one loaded with a scene has one) and
## not the root of another scene (an instance keeps what its scene saved).
func _on_node_added(node: Node) -> void:
	var gets_one := node is SkyComposer or node is SkyDayCycle or node is SkyCloudPuffs3D
	if not gets_one or not Engine.is_editor_hint():
		return
	var id := node.get_instance_id()
	var new := not _seen.has(id)
	_seen[id] = true
	if new and node.owner == null and node.scene_file_path.is_empty():
		_set_up_new.call_deferred(node)


func _set_up_new(node: Node) -> void:
	if not is_instance_valid(node) or not node.is_inside_tree():
		return
	var root := EditorInterface.get_edited_scene_root()
	if root == null or node == root or not root.is_ancestor_of(node):
		return
	if node is SkyComposer and (node as SkyComposer).recipe == null:
		(node as SkyComposer).recipe = SkyComposer.DEFAULT_RECIPE.duplicate(true)
	elif node is SkyDayCycle and (node as SkyDayCycle).palette == null:
		(node as SkyDayCycle).palette = SkyDayCycle.DEFAULT_PALETTE.duplicate(true)
	elif node is SkyCloudPuffs3D and (node as SkyCloudPuffs3D).profile == null:
		(node as SkyCloudPuffs3D).profile = SkyPuffProfile.cumulus()


static func _is_kit_node(node: Node) -> bool:
	return (
		node is SkyComposer
		or node is SkyDayCycle
		or node is SkyWeather
		or node is SkyCloudShadows
		or node is SkyCloudPuffs3D
		or node is SkyCloudPass
	)
