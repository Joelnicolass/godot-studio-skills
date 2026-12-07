@tool
@icon("res://addons/mist_kit/icons/mist_push.svg")
class_name MistPush
extends Resource
## What something does to the mist where it is: clears it, thickens it, lifts it, drags it along,
## pushes it out, turns it around, and, while it moves through the mist (or the wind blows the mist
## past it), heaps the mist it pushed aside and leaves eddies behind. One resource is one effect
## (a step, a sword's sweep, a gust, a whirl); tune it in
## the inspector and save it as a .tres. A MistStirrer3D applies its effect while it moves, and once
## with [method MistStirrer3D.play]; code applies one with [method MistField3D.stir] (one frame) or
## [method MistField3D.play] (for [member seconds]).
##
## The numbers are rates, a second, at the middle of the effect; they fade out to its edge
## ([member radius]) and with the strength it is applied with.

## How far the effect reaches, in metres (the mist pushed aside, the eddies and the heaps reach
## about twice as far).
@export_range(0.05, 20.0, 0.01, "or_greater", "suffix:m") var radius := 0.6

@export_group("Mist")
## How fast it clears the mist where it is (a second; 20: about two thirds of it in a twentieth of a
## second; 0 leaves it).
@export_range(0.0, 60.0, 0.1, "or_greater") var clear := 0.0
## How much mist it adds where it is, a second (0.5 at rest: 1 doubles it in half a second).
@export_range(0.0, 10.0, 0.01, "or_greater") var thicken := 0.0
## How fast it lifts the mist where it is, a second (1: all the way to the field's lift in a second).
@export_range(0.0, 10.0, 0.01, "or_greater") var lift := 0.0

@export_group("Motion")
## How much of its own velocity the mist where it is takes (0: none, 1: all of it, at once).
@export_range(0.0, 1.0, 0.01) var drag := 0.0
## Pushes the mist away from its middle, in metres a second (less than 0 pulls it in).
@export_range(-10.0, 10.0, 0.01, "or_less", "or_greater", "suffix:m/s") var outward := 0.0
## Turns the mist around its middle, in metres a second (less than 0 the other way).
@export_range(-10.0, 10.0, 0.01, "or_less", "or_greater", "suffix:m/s") var swirl := 0.0

@export_group("While moving")
## How much of the mist it pushes aside piles up at its sides and ahead of it, and moves away (0:
## none). Scales with its speed through the mist: its own less the field's wind.
@export_range(0.0, 4.0, 0.01, "or_greater") var heap := 0.0
## How much it leaves a pair of eddies behind it, one each side, turning toward its wake (0: none).
## Scales with its speed through the mist.
@export_range(0.0, 4.0, 0.01, "or_greater") var wake := 0.0

@export_group("Played")
## Seconds the effect lasts when it is played once ([method MistField3D.play]), fading out.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var seconds := 0.3


## The effect packed for the simulation, at `uv` of the patch, moving with `velocity` (metres a
## second, the patch's x and z), at `strength`: [where (x, y, radius, strength), motion (velocity
## x, y, outward, swirl), change (clear, thicken, lift, drag), trail (heap, wake, 0, 0)].
func packed(uv: Vector2, velocity: Vector2, strength: float) -> Array[Vector4]:
	return [
		Vector4(uv.x, uv.y, radius, strength),
		Vector4(velocity.x, velocity.y, outward, swirl),
		Vector4(clear, thicken, lift, drag),
		Vector4(heap, wake, 0.0, 0.0),
	]
