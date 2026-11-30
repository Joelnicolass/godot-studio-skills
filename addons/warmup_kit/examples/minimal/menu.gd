extends Control

## WarmupKit's menu: Play covers the change to the level with the loading screen, loads the level on a thread and
## lets the level's Warmup finish the bar.

## The level, by path: a PackedScene export would load it with the menu, before the screen could show.
@export_file("*.tscn") var level := "res://addons/warmup_kit/examples/minimal/minimal.tscn"
## The loading screen. Empty: the kit's.
@export var screen: PackedScene

@onready var _play: Button = %Play


func _ready() -> void:
	_play.pressed.connect(_on_play_pressed)
	_play.grab_focus()


func _on_play_pressed() -> void:
	_play.disabled = true
	var cover := WarmupScreen.change_scene(get_tree(), level, screen)
	if cover != null:
		cover.failed.connect(func(_path: String) -> void: _play.disabled = false)
