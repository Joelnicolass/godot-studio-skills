extends Node3D
## MistKit's tall mist: a MistBanks3D under the field, a lamp behind, and figures that show in parts as the wind carries
## the banks. It is written into the volumetric fog, so only Forward+ draws it: run it with
## `--rendering-method forward_plus` in a project that uses another renderer (there, only the carpet shows).
## B: the tall banks on and off.

## How fast the walker goes, in metres a second.
@export var walk_speed := 1.4
## How far it goes to each side before it turns back, in metres.
@export var walk_reach := 7.0

var _way := 1.0

@onready var _walker: CharacterBody3D = %Walker
@onready var _banks: MistBanks3D = %MistBanks3D


func _physics_process(_delta: float) -> void:
	if absf(_walker.position.x) > walk_reach:
		_way = -signf(_walker.position.x)
	_walker.velocity = Vector3(_way * walk_speed, 0.0, 0.0)
	_walker.move_and_slide()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key.pressed and not key.echo and key.physical_keycode == KEY_B:
		_banks.visible = not _banks.visible
