class_name CrawlJolts
extends Node

## The camera's unease while the doll crawls: a tremor held while it crawls (more as it hurries), a
## stumble now and then that jolts the camera and the lens, and the lens bent a little all along.
## It reads DollPlayer and drives a CameraShake and a LensJolt; standing still, both settle.

@export var player: DollPlayer
@export var shake: CameraShake
@export var lens: LensJolt
## The tremor while it crawls, and while it hurries (trauma 0 to 1: the shake grows with its square).
@export var tremor := Vector2(0.5, 0.75)
## The lens bent while it crawls, and while it hurries (0 to 1).
@export var bend := Vector2(0.15, 0.3)
## A stumble every so often while it crawls, between these many seconds at random (twice as often
## hurrying).
@export var stumble_every_s := Vector2(0.8, 2.6)
## How hard a stumble jolts the camera and the lens (0 to 1), at random between the two.
@export var stumble := Vector2(0.25, 0.6)

var _rng := RandomNumberGenerator.new()
var _next_s := 0.0


func _ready() -> void:
	_rng.randomize()
	_next_s = _rng.randf_range(stumble_every_s.x, stumble_every_s.y)


func _process(delta: float) -> void:
	if not player.crawling:
		shake.hold = 0.0
		lens.hold = 0.0
		return
	var hurry := 1.0 if player.hurrying else 0.0
	shake.hold = lerpf(tremor.x, tremor.y, hurry)
	lens.hold = lerpf(bend.x, bend.y, hurry)
	_next_s -= delta * (1.0 + hurry)
	if _next_s <= 0.0:
		_next_s = _rng.randf_range(stumble_every_s.x, stumble_every_s.y)
		var amount := _rng.randf_range(stumble.x, stumble.y)
		shake.kick(amount)
		lens.kick(amount)
