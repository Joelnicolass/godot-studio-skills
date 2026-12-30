@tool
@icon("res://addons/grass_kit/icons/grass_wind_ticker.svg")
class_name GrassWindTicker
extends Node

## Moves a GrassWind on every frame, for a world whose trees, plants or particles sway in it with no
## GrassField3D (a field already ticks its own wind). It moves once a frame however many tickers and
## fields share it. In the editor too, so the sway shows without running the game. The wind is
## global (shader globals): a ticker and a field with different winds would both write it, and the
## last one each frame wins; give them the same GrassWind.

## The world's wind. Null: calm.
@export var wind: GrassWind:
	set(value):
		wind = value
		update_configuration_warnings()
		if is_inside_tree():
			_write()


func _ready() -> void:
	_write()


func _process(delta: float) -> void:
	GrassWind.forget_wave()
	if wind != null:
		wind.tick(delta)


func _get_configuration_warnings() -> PackedStringArray:
	if wind == null:
		return PackedStringArray(["No wind: the world is calm. Assign the GrassWind its field (if any) uses."])
	return PackedStringArray()


func _write() -> void:
	if wind == null:
		GrassWind.write_calm()
	else:
		wind.write()
