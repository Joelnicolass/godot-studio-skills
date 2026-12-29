@tool
extends EditorPlugin

## MistKit in the editor. Select a MistField3D and the 3D view gets the «MistKit» menu and the
## «Mask» brush on top, its settings under it (editor/mist_paint_tool.gd): paint where the mist can
## lie, and it fills in or clears as you paint. The 3D view also shows a field's window over the
## ground it read, how high the mist (and a MistBanks3D) reaches, its mask's area, and a MistStirrer3D's effect radius
## (editor/mist_gizmo_3d.gd). The mist moves in the 3D view, and the nodes and their buttons (Read
## ground, Try, Play) work without the plugin. The masks are saved in their own files when the scene
## is saved.

var _gizmos: EditorNode3DGizmoPlugin
var _tool: Node


func _enter_tree() -> void:
	_tool = preload("editor/mist_paint_tool.gd").new()
	add_child(_tool)
	var bars: Array[Control] = _tool.call(&"bars")
	add_control_to_container(CONTAINER_SPATIAL_EDITOR_MENU, bars[0])
	add_control_to_container(CONTAINER_SPATIAL_EDITOR_BOTTOM, bars[1])
	_gizmos = preload("editor/mist_gizmo_3d.gd").new()
	add_node_3d_gizmo_plugin(_gizmos)


func _exit_tree() -> void:
	remove_node_3d_gizmo_plugin(_gizmos)
	var bars: Array[Control] = _tool.call(&"bars")
	remove_control_from_container(CONTAINER_SPATIAL_EDITOR_MENU, bars[0])
	remove_control_from_container(CONTAINER_SPATIAL_EDITOR_BOTTOM, bars[1])
	for bar in bars:
		bar.queue_free()
	_tool.queue_free()


func _handles(object: Object) -> bool:
	return object is MistField3D


func _edit(object: Object) -> void:
	_tool.call(&"edit", object as MistField3D)


func _make_visible(visible: bool) -> void:
	_tool.call(&"set_visible", visible)


func _forward_3d_gui_input(camera: Camera3D, event: InputEvent) -> int:
	return _tool.call(&"input", camera, event)


func _save_external_data() -> void:
	_tool.call(&"save_painted")
