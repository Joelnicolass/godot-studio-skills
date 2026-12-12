extends "res://addons/turn_kit/tests/turn_test.gd"

## Shared turns: seats that play one turn together, each with its own actions, and pass; the turn ends after the last
## one. In TurnCycle alone, through a save, and on TurnClock with each TurnSeat's shared_turn.


## A round of four seats where 1, 2 and 3 share their turn (the party) and 0 plays alone (the dungeon master).
func _party() -> TurnCycle:
	var turns := TurnCycle.new(4, 2)
	turns.set_shared_turns([[1, 2, 3]])
	return turns


func test_a_shared_turn_ends_when_every_seat_passed() -> void:
	var turns := _party()
	var heard: Array[String] = []
	turns.turn_started.connect(func(seat: int) -> void: heard.append("start %d" % seat))
	turns.seat_passed.connect(func(seat: int) -> void: heard.append("passed %d" % seat))
	turns.turn_ended.connect(func(seat: int) -> void: heard.append("end %d" % seat))
	turns.round_ended.connect(func(n: int) -> void: heard.append("round %d" % n))
	turns.start()
	check(turns.turn_seats() == ([0] as Array[int]) and turns.is_playing(0), "0 plays alone first")
	check(turns.pass_turn(0), "passing alone ends the turn")
	check(turns.turn_seats() == ([1, 2, 3] as Array[int]) and turns.current_seat == 1, "then 1, 2 and 3 together")
	check(turns.is_playing(2) and turns.is_playing(3) and not turns.is_playing(0), "the party plays, 0 does not")
	check(turns.pass_turn(2) and turns.has_passed(2) and not turns.is_playing(2), "2 passed: it waits")
	check(not turns.pass_turn(2) and not turns.pass_turn(0), "no second pass, no pass out of the turn")
	turns.pass_turn(1)
	check(turns.current_seat == 1 and turns.round_number == 1, "3 has not passed yet: the turn goes on")
	turns.pass_turn(3)
	var expected: Array[String] = [
		"start 0", "passed 0", "end 0", "start 1", "passed 2", "passed 1", "passed 3", "end 1", "round 1", "start 0"
	]
	check(heard == expected, "the party's turn ends after the last pass, then the round (%s)" % [heard])
	check(turns.turn_seats() == ([0] as Array[int]) and turns.round_number == 2, "round 2 opens at 0 again")
	check(turns.round_order() == ([0, 1, 2, 3] as Array[int]), "the round order still lists every seat")


func test_each_seat_of_a_shared_turn_has_its_own_actions() -> void:
	var turns := _party()
	turns.start()
	turns.end_turn()
	check(turns.actions_left_of(1) == 2 and turns.actions_left_of(3) == 2, "two each")
	var left: Array[int] = []
	turns.action_spent.connect(func(n: int) -> void: left.append(n))
	check(turns.spend_action(1, 3) and turns.actions_left_of(3) == 1, "3 spends one of its own")
	check(turns.actions_left == 2 and turns.actions_left_of(1) == 2, "1 (current_seat) still has two")
	check(turns.spend_action(2) and turns.actions_left == 0, "-1 is current_seat")
	check(not turns.spend_action(1, 1) and not turns.spend_action(1, 0), "none left; 0 is not in this turn")
	turns.pass_turn(2)
	check(not turns.spend_action(1, 2), "a seat that passed spends nothing")
	check(left == ([1, 0] as Array[int]), "action_spent gives what the spender has left (%s)" % [left])
	check(turns.actions_left_of(0) == 0, "a seat out of the turn has none")


func test_end_turn_ends_it_for_everyone() -> void:
	var turns := _party()
	turns.start()
	turns.end_turn()
	turns.pass_turn(2)
	turns.end_turn()
	check(turns.current_seat == 0 and turns.round_number == 2, "1 and 3 had not passed: the turn ends all the same")
	check(not turns.has_passed(2) and turns.turn_seats() == ([0] as Array[int]), "a new turn: nobody passed")


func test_the_group_plays_where_its_first_seat_comes() -> void:
	var turns := TurnCycle.new(4, 1)
	turns.set_shared_turns([[3, 1]])
	turns.set_round_order([2, 3, 0, 1])
	turns.start()
	var seen: Array = []
	for i in 3:
		seen.append(turns.turn_seats())
		turns.end_turn()
	check(
		str(seen) == "[[2], [3, 1], [0]]",
		"3 comes first in the order, 1 joins it and does not play again (%s)" % [seen]
	)
	check(turns.round_number == 2, "three turns made the round")


func test_inactive_and_absent_seats_do_not_join() -> void:
	var turns := _party()
	turns.set_seat_active(2, false)
	turns.start()
	turns.end_turn()
	check(turns.turn_seats() == ([1, 3] as Array[int]), "2 is out: 1 and 3 share it (%s)" % [turns.turn_seats()])
	turns.set_seat_active(3, false)
	check(turns.is_playing(3), "made inactive during the turn, 3 still has to pass")
	turns.pass_turn(1)
	turns.pass_turn(3)
	check(turns.current_seat == 0, "passed for it, the turn ends")
	var alone := _party()
	alone.set_seat_active(2, false)
	alone.set_seat_active(3, false)
	alone.start()
	alone.end_turn()
	check(alone.turn_seats() == ([1] as Array[int]), "the only one of its group left plays alone")


func test_a_change_counts_from_the_next_turn() -> void:
	var turns := TurnCycle.new(3, 1)
	turns.start()
	turns.set_shared_turns([[0, 1]])
	check(turns.turn_seats() == ([0] as Array[int]), "the turn being played stays as it is")
	turns.end_turn()
	check(turns.turn_seats() == ([1] as Array[int]), "0 already played this round: 1 plays alone")
	turns.end_turn()
	turns.end_turn()
	check(turns.turn_seats() == ([0, 1] as Array[int]) and turns.round_number == 2, "next round: 0 and 1 together")
	turns.set_shared_turns([])
	turns.end_turn()
	check(turns.turn_seats() == ([2] as Array[int]), "the group asked for before still had its turn")
	turns.end_turn()
	turns.end_turn()
	check(turns.turn_seats() == ([1] as Array[int]), "an empty list: each one alone again")


func test_bad_groups_change_nothing() -> void:
	var turns := _party()
	turns.set_shared_turns([[0, 9]])
	turns.set_shared_turns([[0, 1], [1, 2]])
	turns.set_shared_turns(["0, 1"])
	var groups := turns.shared_turns()
	check(groups.size() == 1 and groups[0] == PackedInt32Array([1, 2, 3]), "still 1, 2 and 3 (%s)" % [groups])
	turns.set_shared_turns([[2], [0, 1]])
	groups = turns.shared_turns()
	check(groups.size() == 1 and groups[0] == PackedInt32Array([0, 1]), "a group of one is no group (%s)" % [groups])
	turns.set_shared_turns([PackedInt32Array([2, 3])])
	check(turns.shared_turns()[0] == PackedInt32Array([2, 3]), "a PackedInt32Array works too")


func test_a_shared_turn_comes_back_from_a_save() -> void:
	var turns := _party()
	turns.start()
	turns.end_turn()
	turns.spend_action(1, 2)
	turns.pass_turn(3)
	var data := turns.to_dict()
	var back := TurnCycle.from_dict(JSON.parse_string(JSON.stringify(data)))
	check(back.turn_seats() == ([1, 2, 3] as Array[int]) and back.has_passed(3), "the same seats, 3 passed")
	check(back.actions_left_of(2) == 1 and back.actions_left_of(1) == 2, "the same actions left")
	check(back.shared_turns().size() == 1 and back.shared_turns()[0] == PackedInt32Array([1, 2, 3]), "the groups")
	back.pass_turn(1)
	back.pass_turn(2)
	check(back.current_seat == 0 and back.round_number == 2, "the last passes end it, and 2 and 3 do not play again")
	var old := TurnCycle.new(3, 1)
	old.start()
	var plain := old.to_dict()
	for key in ["shared_turns", "turn_seats", "passed", "seat_actions", "played"]:
		plain.erase(key)
	var loaded := TurnCycle.from_dict(plain)
	check(loaded.is_playing(0) and loaded.pass_turn(0) and loaded.current_seat == 1, "a 0.3 save plays on")


func test_the_clock_reads_shared_turn_from_its_seats() -> void:
	var clock := TurnClock.new()
	clock.autostart = false
	for name in ["Master", "Ana", "Beto", "Caro"]:
		var seat := TurnSeat.new()
		seat.name = name
		seat.shared_turn = 0 if name == "Master" else 1
		clock.add_child(seat)
	tree.root.add_child(clock)
	var heard: Array[String] = []
	for seat in clock.seat_nodes():
		var seat_name := String(seat.name)
		seat.turn_started.connect(func() -> void: heard.append("%s start" % seat_name))
		seat.passed.connect(func() -> void: heard.append("%s passed" % seat_name))
		seat.turn_ended.connect(func() -> void: heard.append("%s end" % seat_name))
	clock.seat_passed.connect(func(seat: int) -> void: heard.append("clock passed %d" % seat))
	clock.start()
	clock.end_turn()
	heard.clear()
	check((clock.get_node(^"Caro") as TurnSeat).is_current(), "Caro is in the party's turn")
	clock.pass_turn(3)
	clock.pass_turn(1)
	clock.pass_turn(2)
	var expected: Array[String] = [
		"clock passed 3",
		"Caro passed",
		"clock passed 1",
		"Ana passed",
		"clock passed 2",
		"Beto passed",
		"Ana end",
		"Beto end",
		"Caro end",
		"Master start",
	]
	check(heard == expected, "each seat of the party hears its own signals (%s)" % [heard])
	(clock.get_node(^"Caro") as TurnSeat).shared_turn = 0
	clock.end_turn()
	check(clock.turn_cycle.turn_seats() == ([1, 2] as Array[int]), "Caro left the party: it plays alone next")
	check(clock._get_configuration_warnings().is_empty(), "no warning with two in the party")
	(clock.get_node(^"Beto") as TurnSeat).shared_turn = 2
	var warned: PackedStringArray = clock._get_configuration_warnings()
	check(
		warned.size() == 2 and warned[0].contains("shared_turn 1"), "one seat alone in a number: warned (%s)" % [warned]
	)
	clock.free()


func test_time_and_phases_belong_to_the_shared_turn() -> void:
	var turns := _party()
	turns.phases = [&"move", &"act"]
	turns.turn_seconds = 5.0
	turns.start()
	turns.end_turn()
	turns.pass_turn(2)
	check(turns.next_phase() and turns.current_phase == &"act", "next_phase moves the whole party's turn")
	check(turns.turn_seats() == ([1, 2, 3] as Array[int]) and turns.has_passed(2), "the same seats, 2 still passed")
	turns.tick(5.0)
	check(turns.current_seat == 0 and turns.round_number == 2, "the time runs out for all: the master plays")
	check(turns.current_phase == &"move", "and its turn starts in the first phase")


func test_the_match_can_end_in_a_shared_turn() -> void:
	var turns := TurnCycle.new(3, 1, 1, 1)
	turns.set_shared_turns([[1, 2]])
	var ended := [false]
	turns.finished.connect(func() -> void: ended[0] = true)
	turns.start()
	turns.end_turn()
	turns.pass_turn(2)
	check(not turns.is_finished, "1 has not passed yet")
	turns.pass_turn(1)
	check(
		ended[0] and turns.is_finished and turns.current_seat == -1, "the last pass ends the last round and the match"
	)
	check(turns.turn_seats().is_empty() and not turns.is_playing(1), "nobody plays after the end")


func test_a_rotating_first_seat_still_joins_the_group() -> void:
	var turns := TurnCycle.new(4, 1)
	turns.first_seat_rotates = true
	turns.set_shared_turns([[1, 2, 3]])
	turns.start()
	var rounds: Array = []
	for i in 4:
		var seen: Array = []
		var round_now := turns.round_number
		while turns.round_number == round_now:
			seen.append(turns.turn_seats())
			turns.end_turn()
		rounds.append(seen)
	check(
		str(rounds) == "[[[0], [1, 2, 3]], [[1, 2, 3], [0]], [[2, 3, 1], [0]], [[3, 1, 2], [0]]]",
		"whoever of the party opens the round, the others join it (%s)" % [rounds]
	)


func _party_clock(names: Array) -> TurnClock:
	var clock := TurnClock.new()
	clock.autostart = false
	for name: String in names:
		var seat := TurnSeat.new()
		seat.name = name
		seat.shared_turn = 0 if name == "Master" else 1
		clock.add_child(seat)
	tree.root.add_child(clock)
	return clock


func test_every_seat_hears_its_end_after_a_cycle_from_a_save() -> void:
	var clock := _party_clock(["Master", "Ana", "Beto", "Caro"])
	var saved := _party()
	saved.start()
	saved.end_turn()
	saved.pass_turn(2)
	var heard: Array[String] = []
	for seat in clock.seat_nodes():
		var seat_name := String(seat.name)
		seat.turn_ended.connect(func() -> void: heard.append("%s end" % seat_name))
	clock.use_cycle(TurnCycle.from_dict(saved.to_dict()))
	check((clock.get_node(^"Caro") as TurnSeat).is_current(), "Caro is in the loaded turn")
	clock.pass_turn(1)
	clock.pass_turn(3)
	check(
		heard == (["Ana end", "Beto end", "Caro end"] as Array[String]), "the whole party hears the end (%s)" % [heard]
	)
	clock.free()


func test_a_turn_a_handler_ends_at_once_sends_no_late_start() -> void:
	var clock := _party_clock(["Master", "Ana", "Beto", "Caro"])
	var heard: Array[String] = []
	for seat in clock.seat_nodes():
		var seat_name := String(seat.name)
		seat.turn_started.connect(func() -> void: heard.append("%s start" % seat_name))
	clock.start()
	var once := [true]
	clock.turn_started.connect(
		func(seat: int) -> void:
			if seat == 1 and once[0]:
				once[0] = false
				clock.end_turn()
	)
	heard.clear()
	clock.end_turn()
	check(
		heard == (["Master start"] as Array[String]),
		"the party's turn ended at once: no seat of it starts (%s)" % [heard]
	)
	clock.free()


func test_seats_added_after_the_cycle_was_built_count_at_start() -> void:
	var clock := TurnClock.new()
	clock.autostart = false
	for i in 2:
		clock.add_child(TurnSeat.new())
	tree.root.add_child(clock)
	check(clock.turn_cycle.seats == 2, "the cycle was built with two seats")
	var third := TurnSeat.new()
	clock.add_child(third)
	third.shared_turn = 1
	third.active = false
	(clock.seat_nodes()[1] as TurnSeat).shared_turn = 1
	check(clock.turn_cycle.shared_turns().is_empty(), "the stale cycle is left alone")
	third.active = true
	clock.start()
	check(clock.turn_cycle.seats == 3 and clock.turn_cycle.shared_turns().size() == 1, "start reads the three seats")
	clock.end_turn()
	check(clock.turn_cycle.turn_seats() == ([1, 2] as Array[int]), "1 and 2 share the turn")
	(clock.seat_nodes()[0] as TurnSeat).active = false
	clock.pass_turn(1)
	clock.pass_turn(2)
	check(clock.turn_cycle.turn_seats() == ([1, 2] as Array[int]), "seat 0 went out on the live cycle: the party again")
	clock.free()
