extends Node3D

## GrassKit's wind on more than grass: the field, a grove of trees and bushes (grove.gd) and the wind
## particles under the camera all move with the field's one GrassWind. Space: a breeze or a storm (the
## wind reaches it over its blend_time, with no jump).

## The wind's strength for a breeze, and for a storm.
@export var strengths := Vector2(0.45, 1.2)

@onready var field: GrassField3D = %GrassField3D


func _ready() -> void:
	# A collider is in the physics space one frame after it enters the tree.
	await get_tree().physics_frame
	field.bake_ground()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_accept") and field.wind != null:
		var storm := field.wind.strength < strengths.y
		field.wind.strength = strengths.y if storm else strengths.x
