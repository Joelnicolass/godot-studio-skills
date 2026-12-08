@tool
class_name ClockHands
extends Node3D

## The grandfather clock: turns its hands to `hour`, in the editor too. The model's hands rest at
## twelve and turn about the face's axis (the face looks down +z), so each hand is its rest pose
## turned clockwise as seen from the front. The hands live inside the model's instance, so the turn
## is never saved. The meadow sets `hour` from the day's hour.
## Each time the whole hour it shows changes it plays `tick`, at a pitch of its own each time; never
## in the editor.

## The hour the hands show (0 to 24: a clock face shows the same at 3 and at 15).
@export_range(0.0, 24.0, 0.01, "suffix:h") var hour := 10.15:
	set(value):
		hour = value
		_turn()
		_count_hour()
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

@export_group("Tick")
## Plays each time the whole hour changes (the floor of `hour`), in the game only. The first hour
## the clock is given once in the tree is where it starts: it ticks from the next change.
@export var tick: AudioStreamPlayer3D
## The tick's pitch, at random between x and y each time and never close to the last one: a
## quarter to three quarters of the range away (below 1 it is lower and slower).
@export var tick_pitch := Vector2(0.5, 0.8)
## How far the hand has to go back before the hour before counts (a share of an hour), so a hand
## that draws back before it swings, or bounces about the hour after it, ticks once.
@export_range(0.0, 1.0, 0.05) var tick_slack := 0.5

var _rest_hour := Basis.IDENTITY
var _rest_minute := Basis.IDENTITY
# The whole hour it last ticked for (0 to 23); -1 until it is first given an hour in the tree.
var _shown := -1
var _pitch := 0.0


func _turn() -> void:
	var on_face := fposmod(hour, 12.0)
	if hour_hand != null:
		hour_hand.basis = Basis(Vector3.BACK, -on_face / 12.0 * TAU) * _rest_hour
	if minute_hand != null:
		var minutes := 0.0 if hours_only else fposmod(on_face, 1.0)
		minute_hand.basis = Basis(Vector3.BACK, -minutes * TAU) * _rest_minute


func _count_hour() -> void:
	if Engine.is_editor_hint() or not is_inside_tree():
		return
	var whole := floori(fposmod(hour, 24.0))
	if _shown < 0:
		_shown = whole
		return
	# How far the hand is past the hour it last ticked for, the short way round the day.
	var past := wrapf(hour - _shown, -12.0, 12.0)
	if (past >= 0.0 and past < 1.0) or (past < 0.0 and past >= -tick_slack):
		return
	_shown = whole
	_tick()


func _tick() -> void:
	if tick == null or tick.stream == null:
		return
	var low := minf(tick_pitch.x, tick_pitch.y)
	var span := absf(tick_pitch.y - tick_pitch.x)
	if span <= 0.0 or _pitch < low or _pitch >= low + span:
		_pitch = low + span * randf()
	else:
		# A quarter to three quarters of the range on from the last pitch, round the range.
		_pitch = low + fposmod(_pitch - low + span * randf_range(0.25, 0.75), span)
	tick.pitch_scale = maxf(_pitch, 0.01)
	tick.play()
