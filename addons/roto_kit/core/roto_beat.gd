@tool
@icon("res://addons/roto_kit/icons/roto_beat.svg")
class_name RotoBeat
extends Resource

## The beat of a rotoscoped look: the motion moves in steps, `fps` a second, and each pose holds for
## one step or more, by chance (RANDOM) or by a pattern in turn (PATTERN); `jitter` moves each step
## a little earlier or later. Film is 24 frames a second, so 24 fps with every pose held for 2 steps
## is animation «on twos» (12 poses a second), the defaults. The kit's presets/ has a few beats.
## Changing a number shows from the next pose, also while it runs. Several Rotoscope nodes can share
## one beat.

## How long each pose holds: by chance, or by a pattern in turn.
enum Holds { RANDOM, PATTERN }

## Steps a second. 24 is film: held for 2 steps, «on twos»; for 3, «on threes». 8 to 12 with holds of
## 1 is rougher.
@export_range(1.0, 60.0, 0.5, "or_greater", "suffix:fps") var fps := 24.0:
	set(value):
		fps = maxf(value, 0.01)
		emit_changed()
## How long each pose holds: by chance (hold_chance, max_hold) or by a pattern in turn (pattern).
@export var holds := Holds.PATTERN:
	set(value):
		holds = value
		notify_property_list_changed()
		emit_changed()
## RANDOM: the chance that a pose holds one more step, up to max_hold.
@export_range(0.0, 1.0, 0.05) var hold_chance := 0.35:
	set(value):
		hold_chance = clampf(value, 0.0, 1.0)
		emit_changed()
## RANDOM: the most steps a pose holds.
@export_range(1, 8, 1, "or_greater") var max_hold := 2:
	set(value):
		max_hold = maxi(value, 1)
		emit_changed()
## PATTERN: how many steps each pose holds, in turn: [2] is on twos, [2, 2, 1, 3] on twos with a
## jolt. A hold below 1 counts as 1; empty, every pose holds 1 step.
@export var pattern := PackedInt32Array([2]):
	set(value):
		pattern = value
		emit_changed()
## Moves each step up to this share of its hold earlier or later: an uneven, hand-made beat.
@export_range(0.0, 0.5, 0.01) var jitter := 0.0:
	set(value):
		jitter = clampf(value, 0.0, 0.5)
		emit_changed()


## Steps a pose holds on average: the pattern's mean, or what hold_chance and max_hold give.
func average_hold() -> float:
	if holds == Holds.PATTERN:
		if pattern.is_empty():
			return 1.0
		var total := 0
		for steps in pattern:
			total += maxi(steps, 1)
		return float(total) / pattern.size()
	# One step, plus one more with hold_chance, plus another with hold_chance² ...
	var average := 0.0
	var reach := 1.0
	for i in max_hold:
		average += reach
		reach *= hold_chance
	return average


## Poses a second on average: fps over average_hold(). On twos at 24 fps: 12.
func poses_per_second() -> float:
	return fps / average_hold()


## Whether it draws random numbers (random holds, jitter): then a RotoClock needs an rng.
func is_random() -> bool:
	return jitter > 0.0 or (holds == Holds.RANDOM and hold_chance > 0.0 and max_hold > 1)


func _validate_property(property: Dictionary) -> void:
	var name: StringName = property["name"]
	var random_only := name in [&"hold_chance", &"max_hold"]
	if (random_only and holds != Holds.RANDOM) or (name == &"pattern" and holds != Holds.PATTERN):
		property["usage"] = PROPERTY_USAGE_NO_EDITOR
