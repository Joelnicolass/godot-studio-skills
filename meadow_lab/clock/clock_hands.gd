@tool
class_name ClockHands
extends Node3D

## The grandfather clock: turns its hands to `hour`, in the editor too. The model's hands rest at
## twelve and turn about the face's axis (the face looks down +z), so each hand is its rest pose
## turned clockwise as seen from the front. The hands live inside the model's instance, so the turn
## is never saved. The meadow sets `hour` from the day's hour.

## The hour the hands show (0 to 24: a clock face shows the same at 3 and at 15).
@export_range(0.0, 24.0, 0.01, "suffix:h") var hour := 10.15:
	set(value):
		hour = value
		_turn()
## The minute hand stays at twelve and the hour hand alone moves: the time goes by an hour at a
## time, the hour hand gliding to the next.
@export var hours_only := false:
	set(value):
		hours_only = value
		_turn()
@export var hour_hand: Node3D:
	set(value):
		if hour_hand != null:
			hour_hand.basis = _rest_hour
		hour_hand = value
		_rest_hour = value.basis if value != null else Basis.IDENTITY
		_turn()
@export var minute_hand: Node3D:
	set(value):
		if minute_hand != null:
			minute_hand.basis = _rest_minute
		minute_hand = value
		_rest_minute = value.basis if value != null else Basis.IDENTITY
		_turn()

var _rest_hour := Basis.IDENTITY
var _rest_minute := Basis.IDENTITY


func _turn() -> void:
	var on_face := fposmod(hour, 12.0)
	if hour_hand != null:
		hour_hand.basis = Basis(Vector3.BACK, -on_face / 12.0 * TAU) * _rest_hour
	if minute_hand != null:
		var minutes := 0.0 if hours_only else fposmod(on_face, 1.0)
		minute_hand.basis = Basis(Vector3.BACK, -minutes * TAU) * _rest_minute
