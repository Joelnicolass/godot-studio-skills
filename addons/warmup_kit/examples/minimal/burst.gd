extends Node3D

## One burst: sparks, a flash and a light, gone after `life_s`. Its Warmup copy never runs this script.

## How long it stays.
@export_range(0.1, 5.0, 0.1, "suffix:s") var life_s := 1.2

var _left_s := 0.0


func _ready() -> void:
	_left_s = life_s


func _process(delta: float) -> void:
	_left_s -= delta
	if _left_s <= 0.0:
		queue_free()
