@tool
@icon("res://addons/mist_kit/icons/mist_stirrer_3d.svg")
class_name MistStirrer3D
extends Node3D
## Applies its [member effect] to the mist of every MistField3D it moves through: put it under a
## body, at its feet (the walk effect: a furrow, heaps at its sides, eddies behind), or on a sword's
## blade (a sweep), a wheel, a broom. [method play] applies its effect once where it is (a spin
## attack on an animation's frame, a stomp).
##
## It measures its own velocity from how it moves each physics frame, so it works under any body (a
## CharacterBody3D, a RigidBody3D, an animated prop or bone) with no code. A field reads it each step.
## Standing still in the field's wind it stirs too: the mist flows around it and leaves a wake.

## The group every MistStirrer3D in the tree is in.
const GROUP := MistField3D.STIRRERS

## What it does to the mist as it moves through it, and when it plays. A walking body by default
## (and when empty); make your own (a MistPush .tres) for a sword, a vehicle, a spell.
@export var effect: MistPush = preload("res://addons/mist_kit/presets/walk.tres"):
	set(value):
		effect = value
		update_gizmos()
## How much it moves the mist, 0 to 1.
@export_range(0.0, 1.0, 0.01) var strength := 1.0
## Applies its effect while it moves through the mist faster than min_speed. Off: only when it plays.
@export var stir_while_moving := true
## Counts the field's wind as moving through the mist: standing still in the wind, the mist flows
## around it. Off: only its own motion counts. Each stirring stirrer takes one of a step's
## MAX_PUSHES.
@export var stir_in_wind := true
## The speed through the mist, in metres a second, below which it leaves the mist alone.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:m/s") var min_speed := 0.2
## Plays its effect once where it is (in the editor too).
@export_tool_button("Play", "Play") var play_button: Callable = play

## Its velocity in metres a second (the world's), from its last physics frame.
var velocity := Vector3.ZERO

var _was := Vector3.ZERO
var _placed := false


func _enter_tree() -> void:
	add_to_group(GROUP)
	_placed = false
	velocity = Vector3.ZERO


func _exit_tree() -> void:
	remove_from_group(GROUP)


func _physics_process(delta: float) -> void:
	var now := global_position
	if not _placed or delta <= 0.0:
		_was = now
		_placed = true
		return
	velocity = (now - _was) / delta
	_was = now


## Plays its effect once in every field it is over, for the effect's seconds, carried along with its
## velocity now. `strength` 0 to 1 (times its own).
func play(play_strength := 1.0) -> void:
	if not is_inside_tree():
		return
	var used := effect if effect != null else MistField3D.WALK
	for node in get_tree().get_nodes_in_group(MistField3D.GROUP):
		var field := node as MistField3D
		if field != null:
			field.play(used, global_position, velocity, strength * play_strength)
