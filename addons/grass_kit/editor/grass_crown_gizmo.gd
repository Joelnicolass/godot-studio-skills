@tool
extends EditorNode3DGizmoPlugin

## Editor only: the crown of leaves drawn with a crown material, as three rings of the ball that
## lights it (in the model's space, so it scales and turns with the node): on a MeshInstance3D, and
## on each tree of a MultiMeshInstance3D (the first MAX_INSTANCES). Only while the node, or a node
## above it (the tree's instance, a node of trees), is selected: a forest shows no rings. Every
## MeshInstance3D gets this gizmo (a material can become a crown one at any time); the ones that
## draw no crown draw nothing. The rings have a material of their own, in front of the leaves: the
## editor's materials for gizmos grey out the ones inside an instance (a .glb's leaves), and these
## should read the same there.

const SEGMENTS := 48
## Trees of a MultiMesh that get rings, at most.
const MAX_INSTANCES := 64
const COLOR := Color(0.62, 0.9, 0.45)

var _selected: Array[Node] = []
var _rings := StandardMaterial3D.new()


func _init() -> void:
	_rings.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_rings.albedo_color = COLOR
	_rings.disable_fog = true
	# On top: the ball is inside the leaves, which would hide it.
	_rings.no_depth_test = true
	_rings.render_priority = Material.RENDER_PRIORITY_MAX
	var selection := EditorInterface.get_selection()
	selection.selection_changed.connect(_on_selection_changed)


func _get_gizmo_name() -> String:
	return "GrassKit crown"


func _has_gizmo(node: Node3D) -> bool:
	return node is MeshInstance3D or node is MultiMeshInstance3D


func _redraw(gizmo: EditorNode3DGizmo) -> void:
	gizmo.clear()
	var lines := lines_of(gizmo.get_node_3d())
	if not lines.is_empty():
		gizmo.add_lines(lines, _rings)


## The rings `node` draws now, in its own space: none unless it, or a node above it, is selected.
func lines_of(node: Node3D) -> PackedVector3Array:
	var lines := PackedVector3Array()
	if not shows(node) or not (node is GeometryInstance3D):
		return lines
	var places: Array[Transform3D] = [Transform3D.IDENTITY]
	if node is MultiMeshInstance3D:
		places.clear()
		var multimesh := (node as MultiMeshInstance3D).multimesh
		if multimesh != null and multimesh.transform_format == MultiMesh.TRANSFORM_3D:
			var count := multimesh.visible_instance_count
			if count < 0:
				count = multimesh.instance_count
			for i in mini(count, MAX_INSTANCES):
				places.append(multimesh.get_instance_transform(i))
	for material in GrassCrown.materials_of(node as GeometryInstance3D):
		var crown := GrassCrown.box_of(material)
		if crown.size == Vector3.ZERO:
			continue
		var center := crown.get_center()
		var half := crown.size * 0.5
		for place in places:
			# A ring in each plane through the centre: (x, z), (x, y), (z, y).
			for axes: Array in [[Vector3.RIGHT, Vector3.BACK], [Vector3.RIGHT, Vector3.UP], [Vector3.BACK, Vector3.UP]]:
				var u: Vector3 = axes[0] * half
				var v: Vector3 = axes[1] * half
				for k in SEGMENTS:
					var a := TAU * k / SEGMENTS
					var b := TAU * (k + 1) / SEGMENTS
					lines.append(place * (center + u * cos(a) + v * sin(a)))
					lines.append(place * (center + u * cos(b) + v * sin(b)))
	return lines


## True when `node`'s crown is drawn: it, or a node above it, is selected.
func shows(node: Node) -> bool:
	for selected in _selected:
		if is_instance_valid(selected) and (selected == node or selected.is_ancestor_of(node)):
			return true
	return false


## Redraws the crowns under the selection (the plugin calls it when the history moves: a crown
## fitted, undone, or typed in a material).
func refresh() -> void:
	_redraw_under(_selected)


func _on_selection_changed() -> void:
	var before := _selected
	_selected = EditorInterface.get_selection().get_selected_nodes()
	_redraw_under(before + _selected)


func _redraw_under(nodes: Array[Node]) -> void:
	for node in nodes:
		if not is_instance_valid(node):
			continue
		for leaves in GrassCrown.crown_nodes(node):
			leaves.update_gizmos()
