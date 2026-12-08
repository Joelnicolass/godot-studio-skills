extends Node3D

## The game: the meadow with the doll to play (DollPlayer). This only makes its grass shorter than
## the meadow's, so the doll is not lost in it: the meadow's own look, with its heights by
## `grass_height`. The meadow's scene is not touched.

@export var grass: GrassField3D
## The grass's height in the game, a share of the meadow's (its look's height_range).
@export_range(0.1, 1.0, 0.05) var grass_height := 0.4


func _ready() -> void:
	var look := grass.look.duplicate() as GrassLook
	look.height_range *= grass_height
	grass.look = look
