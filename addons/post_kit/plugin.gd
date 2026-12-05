@tool
extends EditorPlugin

## PostKit in the editor: PostStack, PostPreset and PostKick are classes with their icons, so they
## show in Create Node and in the FileSystem without the plugin. Selecting a PostStack checks its
## warnings again (its sun or its look may have changed). A PostStack shows its effects in the 3D
## view and fires a kick from the inspector on its own.


func _enter_tree() -> void:
	EditorInterface.get_selection().selection_changed.connect(_on_selection_changed)


func _exit_tree() -> void:
	EditorInterface.get_selection().selection_changed.disconnect(_on_selection_changed)


func _on_selection_changed() -> void:
	for node in EditorInterface.get_selection().get_selected_nodes():
		if node is PostStack:
			node.update_configuration_warnings()
