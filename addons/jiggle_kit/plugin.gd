@tool
extends EditorPlugin

## JiggleKit in the editor: select a Jiggle3D to see its lattice over the meshes in the 3D view (the
## held layer orange), a JiggleSphere3D to see its ball (editor/jiggle_gizmo_3d.gd). Selecting a
## Jiggle3D draws its lattice and checks its warnings again (a mesh under it may have moved or
## changed material). The nodes and their Wobble button work without the plugin.

var _gizmos: EditorNode3DGizmoPlugin


func _enter_tree() -> void:
	_gizmos = preload("editor/jiggle_gizmo_3d.gd").new()
	add_node_3d_gizmo_plugin(_gizmos)
	EditorInterface.get_selection().selection_changed.connect(_on_selection_changed)


func _exit_tree() -> void:
	EditorInterface.get_selection().selection_changed.disconnect(_on_selection_changed)
	remove_node_3d_gizmo_plugin(_gizmos)


func _on_selection_changed() -> void:
	for node in EditorInterface.get_selection().get_selected_nodes():
		if node is Jiggle3D:
			(node as Jiggle3D).update_gizmos()
			node.update_configuration_warnings()
