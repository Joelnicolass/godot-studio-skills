extends Node3D

## Stays where its place under its parent puts it, but upright: what a turning hand holds (a candle
## in a fist) does not tip with the hand.

var _offset := Vector3.ZERO


func _ready() -> void:
	_offset = position
	top_level = true
	_follow()


func _process(_delta: float) -> void:
	_follow()


func _follow() -> void:
	global_transform = Transform3D(Basis.IDENTITY, (get_parent() as Node3D).global_transform * _offset)
