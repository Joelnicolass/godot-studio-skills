@tool
extends EditorPlugin

const WARMUP := preload("res://addons/warmup_kit/nodes/warmup.gd")
const WARMUP_SCREEN := preload("res://addons/warmup_kit/screen/warmup_screen.gd")


func _enter_tree() -> void:
	add_custom_type("Warmup", "Node", WARMUP, preload("res://addons/warmup_kit/icons/warmup.svg"))
	add_custom_type(
		"WarmupScreen", "CanvasLayer", WARMUP_SCREEN, preload("res://addons/warmup_kit/icons/warmup_screen.svg")
	)


func _exit_tree() -> void:
	remove_custom_type("WarmupScreen")
	remove_custom_type("Warmup")
