class_name HairWind
extends Node

## The meadow's wind in the doll's hair: each frame it gives the hair's locks (HairLocks3D) the
## grass's wind as it blows now (its direction and strength on the ground), times `scale`, so the
## hair streams the way the grass bends. The grass is the scene's: set it where the doll is placed.

@export var grass: GrassField3D
@export var hair: HairLocks3D
## The hair's wind (m/s, against its gravity) for each unit of the grass's strength.
@export_range(0.0, 4.0, 0.01, "suffix:m/s") var scale := 0.4


func _process(_delta: float) -> void:
	if grass == null or hair == null or grass.wind == null:
		return
	var wind := grass.wind
	var blowing := wind.current_direction if wind.current_strength >= 0.0 else wind.direction.normalized()
	var strength := wind.current_strength if wind.current_strength >= 0.0 else wind.strength
	hair.wind = Vector3(blowing.x, 0.0, blowing.y) * maxf(strength, 0.0) * scale
