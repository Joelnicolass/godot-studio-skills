@tool
extends EditorInspectorPlugin

## Editor only: a TreeScan with its small sheet, and a TreeRecipe with what its program is doing.

const BranchPicker := preload("branch_picker.gd")
const MakerStatus := preload("maker_status.gd")


func _can_handle(object: Object) -> bool:
	return object is TreeScan or object is TreeRecipe


func _parse_begin(object: Object) -> void:
	if object is TreeRecipe:
		add_custom_control(MakerStatus.new(object as TreeRecipe))


func _parse_end(object: Object) -> void:
	if object is TreeScan:
		add_custom_control(BranchPicker.new(object as TreeScan))
