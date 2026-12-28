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
##
## The same nodes, and the ones that draw leaves with a StandardMaterial3D, get «Bake crown» too, with
## the size of a clump of leaves beside it: each mesh of leaves is baked (GrassCrown.bake) into a file
## next to the scene and takes the place of the one the node had, and its material reads it
## (`crown_baked`), as one step of the history. Baking it again writes the same file. The imported
## mesh is never touched. A mesh this scene would not keep (it lives inside a model or another scene)
## is left alone, and it says why.

const FIT := "Fit crown"
const BAKE := "Bake crown"
const ICON := preload("res://addons/grass_kit/icons/grass_kit.svg")
const IMPORT_SCRIPT := "res://addons/grass_kit/editor/grass_crown_import.gd"
## Lines the inspector shows at most, for a node that holds many kinds of trees.
const MAX_LINES := 6

## The editor's history (the plugin sets it).
var undo: EditorUndoRedoManager


func _can_handle(object: Object) -> bool:
	for node in _nodes_of(object):
		if not GrassCrown.crown_nodes(node, 1).is_empty() or not GrassCrown.leaf_nodes(node, 1).is_empty():
			return true
	return false


func _parse_begin(object: Object) -> void:
	var nodes := _nodes_of(object)
	var fits := func(node: Node) -> bool: return not GrassCrown.crown_nodes(node, 1).is_empty()
	var bakes := func(node: Node) -> bool: return not GrassCrown.leaf_nodes(node, 1).is_empty()
	if nodes.any(fits):
		_add_fit(nodes)
	if nodes.any(bakes):
		_add_bake(nodes)


func _add_fit(nodes: Array[Node]) -> void:
	var box := VBoxContainer.new()
	box.name = "GrassKitCrown"
	var button := Button.new()
	button.text = FIT
	button.icon = ICON
	button.expand_icon = false
	button.tooltip_text = (
		"Measures the box of the leaves drawn with each crown material, on this node and below it, and"
		+ " writes it to the material (crown_center, crown_size): the crown is lit as one volume."
		+ " Ctrl+Z undoes it."
	)
	box.add_child(button)
	box.add_child(
		_about(
			button,
			func() -> PackedStringArray: return fit(nodes),
			func() -> String: return describe(nodes, _scene_path())
		)
	)
	add_custom_control(box)


func _add_bake(nodes: Array[Node]) -> void:
	var box := VBoxContainer.new()
	box.name = "GrassKitBake"
	var row := HBoxContainer.new()
	var button := Button.new()
	button.text = BAKE
	button.icon = ICON
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.tooltip_text = (
		"Bakes the crown in the leaves' mesh: each clump of leaves gets its own lit and shaded side, and"
		+ " the inside of the crown gets less light. The new mesh goes in a file next to the scene."
		+ " sway_leaves_backlit.gdshader shows it best. Ctrl+Z undoes it."
	)
	var size := SpinBox.new()
	size.min_value = 0.1
	size.max_value = 50.0
	size.step = 0.05
	size.suffix = "m"
	size.value = _clump_shown(nodes)
	size.tooltip_text = "How wide a clump of leaves is: the leaves around the tip of one branch."
	row.add_child(button)
	row.add_child(size)
	box.add_child(row)
	box.add_child(
		_about(
			button,
			func() -> PackedStringArray:
				bake(nodes, size.value)
				return PackedStringArray(),
			func() -> String: return describe_baked(nodes)
		)
	)
	add_custom_control(box)


## The lines under a button: what `says` tells, and what the last press of the button (`press`) left
## alone.
func _about(button: Button, press: Callable, says: Callable) -> Label:
	var about := Label.new()
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.add_theme_color_override(&"font_color", Color(0.7, 0.7, 0.7))
	# What the last press left alone, kept until the next one.
	var notes: Array[PackedStringArray] = [PackedStringArray()]
	var refresh := func() -> void:
		if is_instance_valid(about):
			about.text = "\n".join(PackedStringArray([says.call()]) + notes[0])
	button.pressed.connect(
		func() -> void:
			notes[0] = press.call()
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
	return about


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
			_set_uniform(material, uniform[0], uniform[1])
		if GrassCrown.reads_baked(material):
			_set_uniform(material, GrassCrown.BAKED, false)
	undo.commit_action()
	return notes


# Part of a step of the history: a uniform of `material`, and what it was.
func _set_uniform(material: ShaderMaterial, uniform: StringName, value: Variant) -> void:
	var key := "shader_parameter/%s" % uniform
	undo.add_do_property(material, key, value)
	undo.add_undo_property(material, key, material.get_shader_parameter(uniform))


## Bakes every mesh of leaves on `nodes` and below them, in clumps `clump_m` wide, into a file next to
## the scene, and gives it to the nodes that drew it, as one step of the history, but for the ones this
## scene would not keep (`describe_baked` says why).
func bake(nodes: Array[Node], clump_m: float) -> void:
	var scene := EditorInterface.get_edited_scene_root()
	if undo == null or scene == null:
		return
	# The nodes that draw each mesh with leaves on the same surfaces.
	var drawn: Dictionary[Array, Array] = {}
	for node in nodes:
		for leaves in GrassCrown.leaf_nodes(node):
			if mesh_not_kept(leaves, scene).is_empty():
				var with: Array = drawn.get_or_add([GrassCrown.mesh_of(leaves), GrassCrown.leaf_surfaces(leaves)], [])
				if not with.has(leaves):
					with.append(leaves)
	if drawn.is_empty():
		return
	undo.create_action("GrassKit: bake crown", UndoRedo.MERGE_DISABLE, nodes[0])
	var files := PackedStringArray()
	for key in drawn:
		var with := drawn[key]
		var baked := GrassCrown.bake(key[0], clump_m, key[1])
		if baked == null:
			continue
		var path := _file_for(key[0], baked, with[0], files)
		files.append(path)
		undo.add_do_method(self, &"_keep", baked, path)
		if ResourceLoader.exists(path):
			var before := load(path) as Mesh
			undo.add_undo_method(self, &"_keep", before, path)
			# The other nodes of the scene that draw that file get the new one too.
			for leaves in GrassCrown.leaf_nodes(scene):
				if GrassCrown.mesh_of(leaves) == before and not with.has(leaves):
					with.append(leaves)
		for leaves: GeometryInstance3D in with:
			var holder: Object = leaves
			if leaves is MultiMeshInstance3D:
				holder = (leaves as MultiMeshInstance3D).multimesh
			undo.add_do_property(holder, &"mesh", baked)
			undo.add_undo_property(holder, &"mesh", GrassCrown.mesh_of(leaves))
			for material in GrassCrown.materials_of(leaves):
				if not GrassCrown.reads_baked(material) and not_kept(material, scene.scene_file_path).is_empty():
					_set_uniform(material, GrassCrown.BAKED, true)
	undo.commit_action()


# Saves a baked mesh in its file (a step of the history does it, and undoes it with the one before).
func _keep(mesh: Mesh, path: String) -> void:
	var error := ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
	if error != OK:
		push_error("GrassKit: could not save %s (%s)" % [path, error_string(error)])
		return
	mesh.take_over_path(path)
	EditorInterface.get_resource_filesystem().update_file(path)


# Where a baked mesh goes: the file `mesh` has if it is a baked one, else `<scene>_<node>_crown.res`,
# unless there is one there of another model.
func _file_for(mesh: Mesh, baked: Mesh, node: Node, taken: PackedStringArray) -> String:
	if GrassCrown.clump_of(mesh) > 0.0 and mesh.resource_path.get_extension() == "res":
		return mesh.resource_path
	var source: String = baked.get_meta(GrassCrown.SOURCE_META, "")
	var base := "%s_%s" % [_scene_path().get_basename(), String(node.name).to_snake_case()]
	var path := base + "_crown.res"
	var n := 1
	while path in taken or FileAccess.file_exists(path):
		var there := load(path) as Mesh if not path in taken else null
		if there != null and not source.is_empty() and there.get_meta(GrassCrown.SOURCE_META, "") == source:
			break
		n += 1
		path = "%s_%d_crown.res" % [base, n]
	return path


## Why a mesh given to `node` would not be kept when `scene` (the edited one) is saved: the node lives
## inside a model or another scene, or a script made it. Empty when it is kept.
static func mesh_not_kept(node: Node, scene: Node) -> String:
	if scene.scene_file_path.is_empty():
		return "save the scene first, the baked crown goes in a file next to it"
	if node is MultiMeshInstance3D:
		var why := not_kept((node as MultiMeshInstance3D).multimesh, scene.scene_file_path)
		if not why.is_empty():
			return why
	var at := node
	while at != scene and at.owner != scene:
		at = at.owner
		if at == null:
			return "a script made it, and the scene does not save it: bake it there, with GrassCrown.bake_node"
		if not scene.is_editable_instance(at):
			var file := at.scene_file_path
			if FileAccess.file_exists(file + ".import"):
				return (
					(
						"it lives inside the imported %s: put %s in the model's import settings (Import Script) and"
						+ " reimport it, which bakes it for every copy; or turn on Editable Children on this one"
					)
					% [file.get_file(), IMPORT_SCRIPT]
				)
			return "it lives inside %s: open that scene and bake it there" % file.get_file()
	return ""


## One line per mesh of leaves on `nodes` and below them: whether its crown is baked, and why «Bake
## crown» would leave it alone.
static func describe_baked(nodes: Array[Node]) -> String:
	var scene := EditorInterface.get_edited_scene_root()
	var lines := PackedStringArray()
	for node in nodes:
		if not is_instance_valid(node):
			continue
		for leaves in GrassCrown.leaf_nodes(node):
			var clump_m := GrassCrown.clump_of(GrassCrown.mesh_of(leaves))
			var line := "%s: not baked" % leaves.name
			if clump_m > 0.0:
				line = "%s: crown baked in clumps of %.2f m" % [leaves.name, clump_m]
				for material in GrassCrown.materials_of(leaves):
					if not GrassCrown.reads_baked(material):
						line += "; %s does not read it, turn on its crown_baked" % name_of(material)
			var why := mesh_not_kept(leaves, scene) if scene != null else ""
			if not why.is_empty():
				line += " (left alone: %s)" % why
			if not lines.has(line):
				lines.append(line)
	if lines.size() > MAX_LINES:
		var more := lines.size() - MAX_LINES
		lines = lines.slice(0, MAX_LINES)
		lines.append("and %d more" % more)
	return "\n".join(lines)


# The size of a clump to start from: the one baked, or the one that suits the crown.
func _clump_shown(nodes: Array[Node]) -> float:
	for node in nodes:
		for leaves in GrassCrown.leaf_nodes(node, 1):
			var mesh := GrassCrown.mesh_of(leaves)
			if GrassCrown.clump_of(mesh) > 0.0:
				return GrassCrown.clump_of(mesh)
			return GrassCrown.Bake.clump_for(GrassCrown.measure(mesh, GrassCrown.leaf_surfaces(leaves)[0]))
	return 1.0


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
		if GrassCrown.reads_baked(material):
			line = "%s: its crown is baked in the mesh" % name_of(material)
		elif crown.size != Vector3.ZERO:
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
