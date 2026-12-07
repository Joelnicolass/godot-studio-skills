@tool
extends EditorInspectorPlugin

## Editor only: a node that draws leaves with a crown material (`sway_leaves.gdshader`, or the
## game's own shader with `grass_crown.gdshaderinc`), or holds such leaves below it (a tree's
## instance, a .glb or a scene, or a node that groups trees), gets a «Fit crown» button on top of its
## inspector; so do several such nodes selected together. It measures the box of the leaves each
## such material draws and writes it to the material (`crown_center`, `crown_size`), as one step of
## the history, and says what each crown is. It leaves alone a material it cannot fit well: one whose
## leaves need different crowns (two models, or one model's leaves in objects with different
## origins), and one that lives inside an imported model or another scene, where saving this scene
## would not keep it; it says why. The crown shows in the 3D view (grass_crown_gizmo.gd).

const FIT := "Fit crown"
## Lines the inspector shows at most, for a node that holds many kinds of trees.
const MAX_LINES := 6

## The editor's history (the plugin sets it).
var undo: EditorUndoRedoManager


func _can_handle(object: Object) -> bool:
	for node in _nodes_of(object):
		if not GrassCrown.crown_nodes(node, 1).is_empty():
			return true
	return false


func _parse_begin(object: Object) -> void:
	var nodes := _nodes_of(object)
	var box := VBoxContainer.new()
	box.name = "GrassKitCrown"
	var button := Button.new()
	button.text = FIT
	button.icon = preload("res://addons/grass_kit/icons/grass_kit.svg")
	button.expand_icon = false
	button.tooltip_text = (
		"Measures the box of the leaves drawn with each crown material, on this node and below it, and"
		+ " writes it to the material (crown_center, crown_size): the crown is lit as one volume."
		+ " Ctrl+Z undoes it."
	)
	var about := Label.new()
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.add_theme_color_override(&"font_color", Color(0.7, 0.7, 0.7))
	# What the last press left alone, kept until the next one.
	var notes: Array[PackedStringArray] = [PackedStringArray()]
	var refresh := func() -> void:
		if is_instance_valid(about):
			about.text = "\n".join(PackedStringArray([describe(nodes, _scene_path())]) + notes[0])
	button.pressed.connect(
		func() -> void:
			notes[0] = fit(nodes)
			refresh.call()
	)
	# A crown typed in the material (a new step), Ctrl+Z or Ctrl+Shift+Z: the lines say what is there
	# now.
	if undo != null:
		undo.history_changed.connect(refresh)
		undo.version_changed.connect(refresh)
		about.tree_exiting.connect(
			func() -> void:
				for moved: Signal in [undo.history_changed, undo.version_changed]:
					if moved.is_connected(refresh):
						moved.disconnect(refresh)
		)
	refresh.call()
	box.add_child(button)
	box.add_child(about)
	add_custom_control(box)


## Fits every crown material on `nodes` and below them to the leaves drawn with it, as one step of
## the history, but for the ones a crown would not be kept in (`describe` says why). Returns a line
## for each material whose leaves need different crowns, which it leaves alone too.
func fit(nodes: Array[Node]) -> PackedStringArray:
	var boxes: Dictionary[ShaderMaterial, AABB] = {}
	var shared: Array[ShaderMaterial] = []
	for node in nodes:
		for material in GrassCrown.shared_materials(node):
			if not shared.has(material):
				shared.append(material)
		var measured := GrassCrown.measure_node(node)
		for material in measured:
			if (
				boxes.has(material)
				and not boxes[material].is_equal_approx(measured[material])
				and not shared.has(material)
			):
				shared.append(material)
			boxes[material] = measured[material]
	var notes := PackedStringArray()
	for material in shared:
		boxes.erase(material)
		notes.append(
			(
				(
					"%s: left alone, its leaves need different crowns (two models, or one model's leaves in"
					+ " objects with different origins): give each its own leaf material, or join the leaves"
					+ " into one object"
				)
				% name_of(material)
			)
		)
	var kept: Dictionary[ShaderMaterial, AABB] = {}
	for material in boxes:
		if not_kept(material, _scene_path()).is_empty():
			kept[material] = boxes[material]
	if kept.is_empty() or undo == null:
		return notes
	undo.create_action("GrassKit: fit crown", UndoRedo.MERGE_DISABLE, nodes[0])
	for material in kept:
		# What GrassCrown.write stores: a flat crown gets a depth.
		var crown := GrassCrown.as_crown(kept[material])
		for uniform: Array in [[GrassCrown.CENTER, crown.get_center()], [GrassCrown.SIZE, crown.size]]:
			var key := "shader_parameter/%s" % uniform[0]
			undo.add_do_property(material, key, uniform[1])
			undo.add_undo_property(material, key, material.get_shader_parameter(uniform[0]))
	undo.commit_action()
	return notes


## One line per crown material on `nodes` and below them: its crown, or that it has none yet, and
## why «Fit crown» would leave it alone when the scene `scene_path` is saved.
static func describe(nodes: Array[Node], scene_path: String) -> String:
	var materials: Array[ShaderMaterial] = []
	for node in nodes:
		if not is_instance_valid(node):
			continue
		for leaves in GrassCrown.crown_nodes(node):
			for material in GrassCrown.materials_of(leaves):
				if not materials.has(material):
					materials.append(material)
	var lines := PackedStringArray()
	for material in materials.slice(0, MAX_LINES):
		var crown := GrassCrown.box_of(material)
		var line := "%s: no crown yet, each card lit on its own" % name_of(material)
		if crown.size != Vector3.ZERO:
			line = (
				"%s: crown %.2f × %.2f × %.2f m around (%.2f, %.2f, %.2f)"
				% [
					name_of(material),
					crown.size.x,
					crown.size.y,
					crown.size.z,
					crown.get_center().x,
					crown.get_center().y,
					crown.get_center().z
				]
			)
		var why := not_kept(material, scene_path)
		if not why.is_empty():
			line += " (left alone: %s)" % why
		lines.append(line)
	if materials.size() > MAX_LINES:
		lines.append("and %d more leaf materials" % (materials.size() - MAX_LINES))
	return "\n".join(lines)


## Why a crown written to `material` would not be kept when the scene `scene_path` is saved: the
## material lives inside an imported model or inside another scene. Empty when it is kept: its own
## file, a resource file it is built into (a mesh's .tres), or this scene.
static func not_kept(material: Resource, scene_path: String) -> String:
	var path := material.resource_path
	if not path.contains("::"):
		return ""
	var file := path.get_slice("::", 0)
	if file == scene_path:
		return ""
	if FileAccess.file_exists(file + ".import"):
		return (
			(
				"it lives inside the imported %s: give its leaves a material file of their own (the model's"
				+ " import settings: the material, Use External)"
			)
			% file.get_file()
		)
	if file.get_extension() in ["tscn", "scn"]:
		return "it lives inside %s: open that scene and fit it there" % file.get_file()
	return ""


## A material's name for a person: its name, else its file's, else «Leaves».
static func name_of(material: Resource) -> String:
	if not material.resource_name.is_empty():
		return material.resource_name
	var path := material.resource_path
	if path.is_absolute_path() and not path.contains("::"):
		return path.get_file()
	return "Leaves"


## The node the inspector shows, or each node of a selection of several.
func _nodes_of(object: Object) -> Array[Node]:
	var nodes: Array[Node] = []
	if object is Node3D:
		nodes.append(object as Node)
	elif object != null and object.get_class() == "MultiNodeEdit":
		for node in EditorInterface.get_selection().get_selected_nodes():
			if node is Node3D:
				nodes.append(node)
	return nodes


func _scene_path() -> String:
	var root := EditorInterface.get_edited_scene_root()
	return root.scene_file_path if root != null else ""
