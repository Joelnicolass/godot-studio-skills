@tool
extends EditorPlugin

## TreeKit in the editor: the inspector of a TreeScan shows its small sheet, to choose the branches with a click
## (editor/tree_inspector.gd), and that of a TreeRecipe says what the program is doing. The resources and their buttons
## work without the plugin.

var _inspector: EditorInspectorPlugin


func _enter_tree() -> void:
	_inspector = preload("editor/tree_inspector.gd").new()
	add_inspector_plugin(_inspector)


func _exit_tree() -> void:
	remove_inspector_plugin(_inspector)
