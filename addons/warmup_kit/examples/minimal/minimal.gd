extends Node3D

## WarmupKit's smallest level. Its Warmup finds `burst` (scan) and draws it once behind the loading screen, so the
## first burst you fire does not hitch while its shaders compile. Space (ui_accept) fires one.

## The effect it fires. The Warmup finds it here, in this export, and warms it before play.
@export var burst: PackedScene
## Where the bursts appear, one after the other.
@export var spots: Array[Vector3] = [Vector3(-1.5, 0.6, 0.0), Vector3(0.0, 0.6, 0.0), Vector3(1.5, 0.6, 0.0)]

var _can_fire := false
var _next := 0

@onready var _warmup: Warmup = %Warmup
@onready var _hint: Label = %Hint


func _ready() -> void:
	_hint.text = "Warming up"
	_warmup.finished.connect(_on_warmed)


func _unhandled_input(event: InputEvent) -> void:
	if _can_fire and event.is_action_pressed(&"ui_accept"):
		_fire()


func _on_warmed() -> void:
	_can_fire = true
	_hint.text = "Space: burst"


func _fire() -> void:
	var effect := burst.instantiate() as Node3D
	effect.position = spots[_next % spots.size()]
	_next += 1
	add_child(effect)
