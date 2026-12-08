extends Node3D

## The game: the meadow with the doll to play (DollPlayer). This makes its grass shorter, thicker and
## nearer than the meadow's, so the doll is not lost in it: the meadow's own look and quality,
## copied, with their numbers scaled here (the meadow's scene is not touched). And the doll's candle
## leans with the grass's wind.

@export var grass: GrassField3D
## The candle the doll holds: its flame leans with the grass's wind, as the meadow's candles do.
@export var candle: CandleHolder
## The grass's height in the game, a share of the meadow's (its look's height_range).
@export_range(0.1, 1.0, 0.05) var grass_height := 0.4
## How many blades near the camera, times the meadow's (its quality's density).
@export_range(0.25, 8.0, 0.05) var grass_density := 2.5
## How far the grass is drawn, a share of the meadow's (its quality's radius and near radius).
@export_range(0.1, 1.0, 0.05) var grass_reach := 0.5


func _ready() -> void:
	var look := grass.look.duplicate() as GrassLook
	look.height_range *= grass_height
	grass.look = look
	var quality := grass.quality.duplicate() as GrassQuality
	quality.density *= grass_density
	quality.radius *= grass_reach
	quality.near_radius *= grass_reach
	grass.quality = quality


func _process(_delta: float) -> void:
	if candle != null:
		candle.wind = grass.wind.current_direction * maxf(grass.wind.current_strength, 0.0)
