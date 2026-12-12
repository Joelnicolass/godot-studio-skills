@tool
@icon("res://addons/turn_kit/icons/turn_seat.svg")
class_name TurnSeat
extends Node

## One player of its parent `TurnClock`: the seat number is its place among the clock's `TurnSeat` children (the first
## is 0). Listen to its own signals when a piece of the game cares only about one player (a bot, a player's HUD).

## It is this seat's turn now (alone or shared).
signal turn_started
## This seat passed (`TurnClock.pass_turn`): it is done with this turn.
signal passed
## This seat's turn is over.
signal turn_ended

## The name a HUD shows.
@export var display_name := ""
## For the game: a bot plays this seat. TurnKit only stores it.
@export var is_bot := false
## Seats with the same number above 0 play one turn together (the players' party against the dungeon master), each
## with its own actions; the turn ends once each one passed (`TurnClock.pass_turn(seat)`). 0: this seat plays alone.
## Only for the clock's own cycle, from its next turn.
@export_range(0, 64) var shared_turn := 0:
	set(value):
		shared_turn = value
		var clock := get_parent() as TurnClock
		if clock != null and is_inside_tree():
			clock._on_seat_changed(self)
## Off: the clock skips this seat (eliminated, disconnected). It plays again from the next round once back on.
## Only for the clock's own cycle: with `use_cycle`, your rules decide who is active.
@export var active := true:
	set(value):
		active = value
		var clock := get_parent() as TurnClock
		if clock != null and is_inside_tree():
			clock._on_seat_changed(self)


## This seat's number in the clock (-1 when its parent is not a `TurnClock`).
func index() -> int:
	var clock := get_parent() as TurnClock
	return clock.seat_nodes().find(self) if clock != null else -1


## True while it is this seat's turn (alone or shared, passed or not).
func is_current() -> bool:
	var clock := get_parent() as TurnClock
	return clock != null and index() >= 0 and clock.turn_cycle.turn_seats().has(index())


func _get_configuration_warnings() -> PackedStringArray:
	if not get_parent() is TurnClock:
		return PackedStringArray(["TurnSeat is a player of its parent: make it a child of a TurnClock."])
	return PackedStringArray()
