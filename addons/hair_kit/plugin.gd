@tool
extends EditorPlugin

## HairKit in the editor: selecting a HairLocks3D finds its locks again (the skeleton's bones may
## have been renamed or added) and checks its warnings, and its inspector leaves out the settings it
## makes (editor/hair_inspector.gd); selecting a HairShells3D makes its copies again from its
## parent's mesh. The resources, nodes and their buttons (Bake, Shake, Find locks) work without the
## plugin.

var _inspector: EditorInspectorPlugin


func _enter_tree() -> void:
	_inspector = preload("editor/hair_inspector.gd").new()
	add_inspector_plugin(_inspector)
	EditorInterface.get_selection().selection_changed.connect(_on_selection_changed)


func _exit_tree() -> void:
	EditorInterface.get_selection().selection_changed.disconnect(_on_selection_changed)
	remove_inspector_plugin(_inspector)


func _on_selection_changed() -> void:
	for node in EditorInterface.get_selection().get_selected_nodes():
		if node is HairLocks3D:
			_find_if_changed(node as HairLocks3D)
		elif node is HairShells3D:
			(node as HairShells3D).rebuild()


# Finds the locks again only when the skeleton's chains changed: a click keeps the swinging hair as
# it is.
func _find_if_changed(locks: HairLocks3D) -> void:
	var skeleton := locks.get_skeleton()
	if skeleton == null:
		locks.update_configuration_warnings()
		return
	var now := HairLockSet.new()
	now.find_in(skeleton, locks.prefix, null)
	if now.chains != locks.locks.chains or now.names != locks.locks.names:
		locks.find_locks()
	else:
		locks.update_configuration_warnings()
