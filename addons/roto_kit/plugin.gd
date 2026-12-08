@tool
extends EditorPlugin

## RotoKit in the editor: a Rotoscope or a RotoBeat shows the poses of its beat over the next two
## seconds on top of its inspector, and a Rotoscope «Preview in steps» (editor/roto_inspector.gd).
## The node works without the plugin; its preview_in_editor can be set by code too.

var _inspector: EditorInspectorPlugin


func _enter_tree() -> void:
	_inspector = preload("editor/roto_inspector.gd").new()
	add_inspector_plugin(_inspector)


func _exit_tree() -> void:
	remove_inspector_plugin(_inspector)
