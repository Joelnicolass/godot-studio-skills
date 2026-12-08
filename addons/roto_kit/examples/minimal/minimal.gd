extends Node3D

## RotoKit's smallest example. A puppet dances (an AnimationPlayer with smooth keys) and a ball
## circles it (code turns its orbit every frame): the puppet's Rotoscope moves both in steps, while
## the windmill on the right spins smooth. Space turns the Rotoscope off and on; 1 to 5 pick its beat.

## The beats keys 1 to 5 pick.
const BEATS: Array[RotoBeat] = [
	preload("res://addons/roto_kit/presets/on_ones.tres"),
	preload("res://addons/roto_kit/presets/on_twos.tres"),
	preload("res://addons/roto_kit/presets/on_threes.tres"),
	preload("res://addons/roto_kit/presets/hand_drawn.tres"),
	preload("res://addons/roto_kit/presets/stop_motion.tres"),
]
const BEAT_NAMES: Array[String] = ["on ones", "on twos", "on threes", "hand drawn", "stop motion"]

## Turns a second of the ball's orbit, smooth: the Rotoscope holds the ball between steps.
@export var orbit_turns_s := 0.35
## Turns a second of the windmill, smooth, never stepped.
@export var windmill_turns_s := 0.3

@onready var _rotoscope: Rotoscope = %Rotoscope
@onready var _orbit: Node3D = %Orbit
@onready var _blades: Node3D = %Blades
@onready var _help: Label = %Help


func _ready() -> void:
	(%Camera3D as Camera3D).look_at(Vector3(0.0, 0.8, 0.0))
	_show()


func _process(delta: float) -> void:
	_orbit.rotate_y(TAU * orbit_turns_s * delta)
	_blades.rotate_z(TAU * windmill_turns_s * delta)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_SPACE:
		_rotoscope.enabled = not _rotoscope.enabled
	elif key.keycode >= KEY_1 and key.keycode < KEY_1 + BEATS.size():
		_rotoscope.beat = BEATS[key.keycode - KEY_1]
	else:
		return
	_show()


func _show() -> void:
	var beat := BEATS.find(_rotoscope.beat)
	var now := "off" if not _rotoscope.enabled else (BEAT_NAMES[beat] if beat >= 0 else "its own beat")
	_help.text = ("Rotoscope: %s. Space: off / on. 1 to 5: on ones, on twos, on threes, hand drawn, stop motion." % now)
