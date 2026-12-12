extends "res://addons/mp_kit/tests/mp_test.gd"

## MpOrders on this machine (solo: the server and the only seat): moves judged, numbered and applied, refused with the
## judge's reason, moves for another seat (a bot), a new match, a hash that differs from the server's, the history a
## client gets (caught_up when it has it all), a move the tunnel did not take (rejected with its reason), facts the
## server publishes, a log only the server adds to, and what is asked while a move is being applied (it goes after it).


func _orders() -> MpOrders:
	var orders := MpOrders.new()
	tree.root.add_child(orders)
	return orders


func test_moves_are_judged_numbered_and_applied() -> void:
	var orders := _orders()
	var log: Array = []
	orders.began.connect(func(start: Dictionary) -> void: log.append("began %s" % start.get("seed")))
	orders.applied.connect(
		func(seq: int, slot: int, move: StringName, args: Array) -> void:
			log.append("%d %d %s %s" % [seq, slot, move, args])
	)
	orders.rejected.connect(
		func(move: StringName, _args: Array, reason: String) -> void: log.append("no %s: %s" % [move, reason])
	)
	orders.judge = func(slot: int, move: StringName, args: Array) -> String:
		if move == &"place" and args.size() == 1 and int(args[0]) < 9:
			return ""
		return "not a cell" if move == &"place" else "unknown move (seat %d)" % slot
	orders.begin({"seed": 7})
	orders.submit(&"place", [4])
	orders.submit(&"place", [12])
	orders.submit(&"fly", [])
	orders.submit_as(2, &"place", [0])
	check(
		log == ["began 7", "1 1 place [4]", "no place: not a cell", "no fly: unknown move (seat 1)", "2 2 place [0]"],
		"in order, refusals only to the seat (%s)" % [log]
	)
	check(orders.last_seq() == 2 and orders.start() == {"seed": 7}, "two moves since the start")
	var moves := orders.moves()
	check(
		moves.size() == 2 and moves[1] == {"slot": 2, "name": &"place", "args": [0]},
		"the moves, to save (%s)" % [moves]
	)
	orders.begin({"seed": 8})
	check(orders.last_seq() == 0 and log[-1] == "began 8", "a new match starts the moves again")
	orders.free()


func test_no_judge_takes_every_move() -> void:
	var orders := _orders()
	var count := [0]
	orders.applied.connect(func(_s: int, _p: int, _m: StringName, _a: Array) -> void: count[0] += 1)
	orders.submit(&"anything", [1, "two", Vector2i(3, 4)])
	check(count[0] == 1 and orders.moves()[0]["args"] == [1, "two", Vector2i(3, 4)], "taken, args as sent")
	orders.free()


func test_a_hash_that_differs_says_desynced_once() -> void:
	var orders := _orders()
	var mine := [10]
	orders.state_hash = func() -> int: return mine[0]
	var seen: Array = []
	orders.desynced.connect(func(seq: int) -> void: seen.append(seq))
	# What a client does with the server's moves (the server's hash rides with each one).
	orders._apply(1, 2, &"place", [1], 10)
	orders._apply(2, 1, &"place", [2], 11)
	orders._apply(3, 2, &"place", [3], 12)
	check(seen == [2], "the first move whose hash differs, once (%s)" % [seen])
	orders._apply(5, 1, &"place", [5], 10)
	check(orders.last_seq() == 3, "a move out of order is not applied")
	orders.free()


func test_a_client_says_caught_up_after_the_last_part_of_the_history() -> void:
	var orders := _orders()
	var log: Array = []
	orders.began.connect(func(start: Dictionary) -> void: log.append("began %s" % start.get("seed")))
	orders.applied.connect(
		func(seq: int, _slot: int, _move: StringName, _args: Array) -> void:
			log.append("%d%s" % [seq, " replay" if orders.is_replaying() else ""])
	)
	orders.caught_up.connect(func(seq: int) -> void: log.append("caught up %d %s" % [seq, orders.is_replaying()]))
	# What a client gets when it loads late: the history in parts, the first with the start.
	var first := {"k": "history", "from": 1, "start": {"seed": 3}, "o": [[1, 2, "place", [1], null]], "last": false}
	orders._from_server(first)
	check(log == ["began 3", "1 replay"] and orders.is_replaying(), "the first part: not caught up yet (%s)" % [log])
	orders._from_server({"k": "history", "from": 2, "o": [[2, 1, "place", [2], null]], "last": true})
	var all := ["began 3", "1 replay", "2 replay", "caught up 2 false"]
	check(log == all, "the last part: caught_up(2), once (%s)" % [log])
	orders._from_server({"k": "applied", "s": 3, "p": 2, "n": "place", "a": [3], "h": null})
	check(log[-1] == "3", "a move after it is live (%s)" % [log])
	log.clear()
	orders._from_server({"k": "history", "from": 1, "start": {"seed": 4}, "o": [], "last": true})
	check(log == ["began 4", "caught up 0 false"], "a history with no move yet: caught_up(0) (%s)" % [log])
	orders.free()


func test_a_move_the_tunnel_did_not_take_comes_back_rejected() -> void:
	var orders := _orders()
	var seen: Array = []
	orders.rejected.connect(
		func(move: StringName, args: Array, reason: String) -> void: seen.append([move, args, reason])
	)
	var sent := {"k": "submit", "n": "place", "a": [5]}
	orders._on_refused(&"mp_orders", sent, MpKit.CUSTOM_RATE_LIMITED)
	orders._on_refused(&"other_channel", sent, MpKit.CUSTOM_RATE_LIMITED)
	orders._on_refused(&"mp_orders", {}, MpKit.CUSTOM_TOO_BIG)
	check(seen == [[&"place", [5], "rate_limited"]], "only its own channel's move, with the reason (%s)" % [seen])
	orders.free()


func test_the_server_publishes_facts_no_seat_sent() -> void:
	var orders := _orders()
	var log: Array = []
	orders.applied.connect(
		func(seq: int, slot: int, move: StringName, args: Array) -> void:
			log.append("%d %d %s %s" % [seq, slot, move, args])
	)
	orders.judge = func(_slot: int, _move: StringName, _args: Array) -> String: return "no moves today"
	var args := [6, 2]
	orders.publish(&"rolled", args)
	args.append(9)
	orders.submit(&"place", [1])
	check(
		log == ["1 0 rolled [6, 2]"], "no judge, slot 0, the args as they were; a seat's move still judged (%s)" % [log]
	)
	check(
		orders.moves() == [{"slot": 0, "name": &"rolled", "args": [6, 2]}],
		"kept in the history (%s)" % [orders.moves()]
	)
	orders.free()


func test_server_only_takes_nothing_from_the_seats() -> void:
	var orders := _orders()
	orders.server_only = true
	var judged: Array[int] = [0]
	orders.judge = func(_slot: int, _move: StringName, _args: Array) -> String:
		judged[0] += 1
		return ""
	var seen: Array = []
	orders.rejected.connect(func(move: StringName, _args: Array, reason: String) -> void: seen.append([move, reason]))
	orders.applied.connect(
		func(seq: int, slot: int, move: StringName, _args: Array) -> void: seen.append([seq, slot, move])
	)
	orders.submit(&"place", [1])
	orders.submit_as(2, &"timeout")
	orders.publish(&"night")
	var want := [[&"place", MpOrders.SERVER_ONLY], [1, 2, &"timeout"], [2, 0, &"night"]]
	check(seen == want, "a seat's submit refused; submit_as and publish taken (%s)" % [seen])
	check(judged[0] == 1, "only submit_as reached the judge (%d)" % judged[0])
	# A seat's move that reaches the server anyway (a client whose MpOrders has server_only off).
	orders._on_custom(&"mp_orders", {"k": "submit", "n": "place", "a": [1]}, 1)
	check(seen[-1] == [&"place", MpOrders.SERVER_ONLY] and judged[0] == 1, "refused there too (%s)" % [seen])
	orders.free()


func test_what_is_asked_inside_a_move_goes_after_it() -> void:
	var orders := _orders()
	var state: Array[int] = [0]
	orders.state_hash = func() -> int: return state[0]
	var log: Array = []
	orders.applied.connect(
		func(seq: int, slot: int, move: StringName, _args: Array) -> void:
			state[0] += 1
			log.append("%d %d %s" % [seq, slot, move])
			if move == &"attack":
				orders.publish(&"hit")
				orders.submit_as(2, &"counter")
				log.append("asked")
	)
	orders.judge = func(_slot: int, move: StringName, _args: Array) -> String:
		if move == &"counter":
			orders.publish(&"judged")
		return ""
	orders.submit(&"attack")
	var want := ["1 1 attack", "asked", "2 0 hit", "3 2 counter", "4 0 judged"]
	check(log == want, "each one after the move that asked for it, in the order asked (%s)" % [log])
	var hashes: Array = []
	for row: Array in orders._moves:
		hashes.append(row[3])
	check(hashes == [1, 2, 3, 4], "each hash is the state right after its own move (%s)" % [hashes])
	orders.free()


func test_a_seat_move_and_a_fact_asked_inside_go_after_too() -> void:
	var orders := _orders()
	var log: Array = []
	orders.began.connect(
		func(_start: Dictionary) -> void:
			log.append("began")
			orders.publish(&"setup")
	)
	orders.applied.connect(
		func(seq: int, slot: int, move: StringName, _args: Array) -> void:
			log.append("%d %d %s" % [seq, slot, move])
			if move == &"draw":
				orders.submit(&"play")
				log.append("asked")
	)
	orders.begin({})
	orders.submit(&"draw")
	var want := ["began", "1 0 setup", "2 1 draw", "asked", "3 1 play"]
	check(log == want, "a fact from began and the host's own submit from applied wait their turn (%s)" % [log])
	orders.free()


func test_a_handler_that_always_asks_again_stops() -> void:
	var orders := _orders()
	var count: Array[int] = [0]
	var always := func(_seq: int, _slot: int, _move: StringName, _args: Array) -> void:
		count[0] += 1
		orders.publish(&"again")  # also for its own fact: it would never end
	orders.applied.connect(always)
	orders.submit(&"start")
	check(count[0] == MpOrders.CHAIN_MAX, "it stops after CHAIN_MAX moves (%d)" % count[0])
	check(orders.last_seq() == MpOrders.CHAIN_MAX, "every move it took is in the history")
	orders.applied.disconnect(always)
	orders.submit(&"later")
	check(orders.last_seq() == MpOrders.CHAIN_MAX + 1, "the next submit is taken at once: nothing is left stuck")
	orders.free()


func test_a_new_match_asked_inside_a_move_starts_after_it() -> void:
	var orders := _orders()
	var log: Array = []
	orders.began.connect(func(start: Dictionary) -> void: log.append("began %s" % start.get("seed")))
	orders.applied.connect(
		func(seq: int, slot: int, move: StringName, _args: Array) -> void:
			log.append("%d %d %s" % [seq, slot, move])
			if move == &"win":
				orders.begin({"seed": 2})
				orders.publish(&"deal")
	)
	orders.begin({"seed": 1})
	orders.submit(&"win")
	check(log == ["began 1", "1 1 win", "began 2", "1 0 deal"], "the move first, then the new match (%s)" % [log])
	check(orders.last_seq() == 1 and orders.start() == {"seed": 2}, "the new match has the fact asked after it")
	orders.free()
