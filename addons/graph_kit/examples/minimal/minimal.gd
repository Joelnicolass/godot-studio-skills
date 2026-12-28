extends Node3D

## A `LinkGraph3D` with no scenes, so it draws lines, and the same graph in the corner. **New** goes to the next seed,
## **Change** closes a link and opens another, and the yellow way is the shortest from the first point to the last.

@onready var world: LinkGraph3D = %World
@onready var map: LinkGraphMap = %Map


func _ready() -> void:
	world.rebuilt.connect(_show)
	_show()


func _on_new_pressed() -> void:
	world.rng_seed += 1


func _on_change_pressed() -> void:
	world.graph.change_one()
	_show()


func _show() -> void:
	var graph := world.graph
	map.graph = graph
	if graph == null:
		return
	map.path = graph.find_path(graph.points()[0], graph.points()[-1], graph.length_of)
