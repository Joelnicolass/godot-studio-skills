@tool
extends Label

## What the program of a TreeRecipe is doing, in its inspector.

var _recipe: TreeRecipe


func _init(recipe: TreeRecipe = null) -> void:
	_recipe = recipe
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if recipe == null:
		return
	recipe.said.connect(_on_said)
	recipe.state_changed.connect(_on_state_changed)
	_on_state_changed()


func _on_said(line: String) -> void:
	text = line


func _on_state_changed() -> void:
	if _recipe.is_busy:
		text = "Working in Blender…"
	elif TreeMaker.blender_path().is_empty():
		text = (
			"Blender is not found: it is what makes the trees. Its path goes in Editor Settings > %s."
			% TreeMaker.SETTING
		)
	elif text.begins_with("Working") or text.is_empty():
		text = "Ready."
