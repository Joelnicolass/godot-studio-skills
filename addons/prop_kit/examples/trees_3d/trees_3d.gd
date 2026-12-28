extends Node3D

## The trees of the kit, planted by a PropScatter3D: each scene of `trees/` is a variant, the giants the rarest. Space
## plants another forest.

@onready var scatter: PropScatter3D = %Forest


func _ready() -> void:
	if scatter.get_child_count() == 0:
		scatter.scatter()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_accept"):
		scatter.rules.random_seed += 1
		scatter.scatter()
