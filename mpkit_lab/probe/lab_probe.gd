extends Node

## Lab-only player robot for the arena_2d example. Inert without `--probe=`. It presses keys like a person and checks
## what comes back over the network, printing `PASS …` / `FAIL …` and a last `PROBE <role> PASS|FAIL` line.
## Roles: solo | client (the first player; `--probe-rejoin`: then it leaves and joins again, same slot) | basic (any game: move and score
## only, e.g. one the wizard wrote) | late (joins after the match started: the start gate turns it away, `--probe-reason=`) | watch (server or host:
## waits for a remote player to move and score) | lag (own player under a bad network: response and corrections) |
## observe (another player, `--probe-watch-slot=N`: how evenly it moves on screen) | pusher (server: pushes P1 sideways
## every half second, a move its owner cannot predict) | correct (own player, pushed by the server: the corrections
## must not show as jumps; `--probe-expect-jump` for the control with `--correction-smoothing-s=0`) | teleporter (server:
## teleports P2 every 0.8 s with only `net.snap()` after it; `--probe-no-snap`: without it, the control) | teleported /
## seeteleport (the owner / another player: each teleport is one jump on screen, never a slide; `--probe-expect-slide`
## for the control) | lobby (online rooms through the
## lobby screen: `--probe-lobby=host:port --probe-name=X`, `--probe-create=Room` makes the room and scores to win) |
## private (MpLocalServer on this PC; writes "port code" to `--probe-code-file`, plays and wins) | invited (joins
## with "ip:port#CODE" from that file) | badcode (same address, a wrong code: must be turned away) | flood (sends 500
## tunnel messages and 500 to_server calls at once) | floodwatch (server: only what the limits allow gets through) |
## online_host (an online room through the issuer, MpOnline: `--probe-players=N`, `--online-mode=listen|dedicated`;
## writes its code to `--probe-code-file`, waits for everyone, wins; `--probe-wait-file=F`: not before F exists;
## `--probe-ticket=JSON`: the game's match ticket for host_online) |
## online_join (joins with that code, typed "abc-def"; `--probe-expect-silence`: the host freezes meanwhile and comes
## back; after the end, back in the menu, the game's transport is untouched) | online_list (finds the room in
## the issuer's list, then joins it; `--probe-find-name=X`: the room named X,
## for a host that cannot write the code file, a browser) | online_refused (tries the code, or
## `--probe-room=`, and expects the issuer's `--probe-expect=` word) | online_stop (opens a room and closes it on
## purpose: no `failed`, `ended`, the match process gone, the issuer forgot it; `--probe-stop-early`: before the room is
## up, from the boot: the scene stays) | online_starter (opens an online room and starts it itself with the HUD's Start button
## once the start gate allows it, past the load timeout with `--start-on-timeout=false`; `--probe-start-by=timeout`: it waits
## for the start by time instead, and `--probe-expect-closed` then checks the issuer hands out no more seats) | online_late
## (finds the room in the list once its match runs and takes a bot's seat with late join: the pawn as the bot left it, and
## its own keys move it) | botseat (server, a match process through `--match-args`: once the match starts a bot walks every
## vacant seat right with MpInput.bot_press; a player who takes one is heard, joined_late) | online_keep (opens a room and
## keeps it until `--probe-wait-file` exists) | online_hold (takes a seat, writes "slot ticket" to `--probe-seat-file` and
## stays until the script kills it) | online_peek (asks the issuer for a seat in that room: never the held one) |
## online_back (the killed player's game again, same install: its own seat and ticket back) | lobbywalk (a player who loaded
## while the match waits for another seat: with the server's `--pause-while-waiting=false` its world runs and its pawn walks,
## predicted, before the start; it prints `LOBBY WAITED`, then plays once the match started; `--probe-expect-hold`: the control
## with the pause, the world holds) | lobbywatch (server: that pawn walks here while the match waits and nothing is paused, or,
## `--probe-expect-hold`, the tree holds; then the match starts as always, every seat loaded) | finish_host (a private match on
## this PC, played to the win; `--probe-finish=quit|leave|again`: with stay_after_finish_s 0 it closes after the result; with
## `--stay-after-finish-s=` it stays while the friend is in and closes once the friend left, or gives way when the host opens a
## new one; online: the same through an issuer room, MpOnline) | finish_friend (joins it with the code and keeps its end
## screen up like a game that waits for a click: the
## match process closing is the normal end, never «server lost»). `--probe-no-quit`: a server
## role keeps its process running when it is done; `--probe-copy-file=F`: every PASS / FAIL line also goes to F (a match process
## whose folder is gone when the match ends). `--probe-linger-s=N` keeps a
## passing process alive N seconds. lag and observe print `METRIC name=value` lines.

## Seconds each check may wait (`--probe-timeout-s=N` for a person opening a browser by hand).
var step_timeout_s := 20.0

var _role := ""
var _fails := 0
## What the network told this process (session cases read them).
var _join_failed := false
var _server_lost := false
var _server_closed := false
var _rejected := ""
var _ever_slot := 0
var _last_status := ""
## Stand-in while the current scene has no MpState (between scenes).
var _empty_state: MpState


func _ready() -> void:
	_role = MpBoot.user_value("probe", "")
	step_timeout_s = float(MpBoot.user_value("probe-timeout-s", "20"))
	MpKit.join_failed.connect(func() -> void: _join_failed = true)
	MpKit.server_lost.connect(func() -> void: _server_lost = true)
	MpKit.server_closed.connect(func() -> void: _server_closed = true)
	MpKit.admission_rejected.connect(func(reason: String) -> void: _rejected = reason)
	MpKit.slot_assigned.connect(func(slot: int) -> void: _ever_slot = slot)
	## `--probe-report-after=S` (with `--world-reports-loaded`): every world reports itself loaded S seconds after it enters, like
	## a loading screen warming shaders up; until then the start gate must hold this peer's world.
	if not MpBoot.user_value("probe-report-after", "").is_empty():
		get_tree().scene_changed.connect(_report_world_later)
	## `--probe-keep-pawns` (server): a player who drops keeps its pawn for its rejoin (despawn_on_leave off), as a game
	## whose avatar waits in the world during the grace.
	if MpBoot.user_flag("probe-keep-pawns"):
		get_tree().scene_changed.connect(_keep_pawns)
	## `--probe-physics-interpolation`: the engine's physics interpolation on, as a game with it in Project Settings.
	if MpBoot.user_flag("probe-physics-interpolation"):
		get_tree().physics_interpolation = true
	if _role.is_empty():
		return
	print("probe %s start" % _role)
	_run.call_deferred()


func _run() -> void:
	## `--probe-join=host:port`: join the way a person does, through the address field of the flow.
	var address := MpBoot.user_value("probe-join", "")
	if not address.is_empty():
		await _until(func() -> bool: return MpFlow.find_in_tree(self) != null, "the boot scene has a flow")
		MpFlow.find_in_tree(self).status_changed.connect(func(text: String) -> void: _last_status = text)
		_check(MpFlow.find_in_tree(self).join_address(address) == OK, "join_address(%s) started" % address)
	match _role:
		"solo":
			await _until(func() -> bool: return MpFlow.find_in_tree(self) != null, "the boot scene has a flow")
			MpFlow.find_in_tree(self).play_solo()
			await _play_as(1)
		"client":
			await _until(_networked_slot, "the server gave this client a slot")
			var slot := MpKit.local_slot()
			await _play_as(slot)
			if MpBoot.user_flag("probe-rejoin"):
				await _rejoin(slot)
		"basic":
			await _until(_networked_slot, "the server gave this client a slot")
			await _play_basic(MpKit.local_slot())
		"late":
			await _check_late()
		"watch":
			await _check_watch()
		"lag":
			await _measure_own_lag()
		"observe":
			await _measure_proxy_jitter()
		"pusher":
			await _push_player()
		"correct":
			await _measure_correction()
		"teleporter":
			await _teleport_player()
		"teleported":
			await _measure_teleports(0, true)
		"seeteleport":
			await _measure_teleports(int(MpBoot.user_value("probe-watch-slot", "2")), false)
		"lobby":
			await _play_online()
		"private":
			await _host_private()
		"flood":
			await _flood()
		"failjoin":
			await _check_fail_join()
		"refused":
			await _check_refused()
		"leaver":
			await _leave_and_return()
		"rejoinwatch":
			await _watch_leave_and_return()
		"lost":
			await _check_server_lost()
		"browse":
			await _browse_lan()
		"floodwatch":
			await _watch_flood()
		"lagtarget":
			await _walk_as_target()
		"lagshooter":
			await _shoot_moving_target()
		"private_other":
			await _other_private_server()
		"invited":
			await _join_private(true)
		"badcode":
			await _join_private(false)
		"online_host":
			await _host_online()
		"online_join":
			await _join_online(false)
		"online_list":
			await _join_online(true)
		"online_refused":
			await _refused_online()
		"online_stop":
			await _stop_online()
		"online_starter":
			await _start_online()
		"online_late":
			await _join_late_online()
		"botseat":
			await _bot_seats()
		"online_keep":
			await _keep_online()
		"online_hold":
			await _hold_online_seat()
		"online_peek":
			await _peek_online_seat()
		"online_back":
			await _back_to_online_seat()
		"lobbywalk":
			await _walk_while_waiting()
		"lobbywatch":
			await _watch_walk_while_waiting()
		"respawner":
			await _respawn_pawn()
		"respawned":
			await _see_respawn()
		"finish_host":
			await _finish_host()
		"finish_friend":
			await _finish_friend()
		"sports_carrier":
			await _carry_the_ball()
		"sports_tackler":
			await _tackle_the_carrier()
		"turns_player":
			await _play_turns()
		"cards_player":
			await _play_cards()
		_:
			_check(false, "known role %s" % _role)
	_echo("PROBE %s %s" % [_role, "PASS" if _fails == 0 else "FAIL"])
	if MpBoot.user_flag("probe-no-quit"):
		return
	var linger := float(MpBoot.user_value("probe-linger-s", "0"))
	if _fails == 0 and linger > 0.0:
		await get_tree().create_timer(linger).timeout
	get_tree().quit(0 if _fails == 0 else 1)


## Move right, score once, recolor once; every result must come back from the server.
func _play_as(slot: int) -> void:
	var pawn := await _pawn(slot)
	if pawn == null:
		return
	var start_x: float = pawn.position.x
	Input.action_press(&"ui_right")
	await _until(func() -> bool: return pawn.position.x > start_x + 60.0, "P%d moved right (server simulated, synced back)" % slot)
	Input.action_release(&"ui_right")
	await _tap(&"ui_accept")
	var key := StringName("p%d" % slot)
	await _until(func() -> bool: return int(_state().get_value(key, 0)) == 1, "score %s reached 1 (MpState)" % key)
	await _until(func() -> bool: return pawn.flashes == 1, "the flash event arrived (to_all)")
	await _tap(&"ui_focus_next")
	await _until(func() -> bool: return pawn.color_index == 1, "recolor went to the server and back (to_server + sync)")
	var shots := get_tree().current_scene.get_node("Projectiles")
	await _tap(&"ui_select")
	await _until(func() -> bool: return shots.get_child_count() > 0, "a shot the server spawned (spawn_actor) reached this peer")
	await _until(func() -> bool: return shots.get_child_count() == 0, "the shot was removed everywhere (despawn)")
	var bell := get_tree().get_first_node_in_group(&"bell")
	await _tap(&"ui_cancel")
	await _until(func() -> bool: return bell.rings == 1, "the bell (no owner) rang through to_server")
	await _until(func() -> bool: return int(_state().get_value(&"bell_by", -1)) == _who_rang(slot), "the server knew who rang it (sender_slot)")


## Only what every MpKit game has: the arrows move the own player (server simulated) and Enter scores.
func _play_basic(slot: int) -> void:
	var pawn := await _pawn(slot)
	if pawn == null:
		return
	_check(Mp.player(Mp.me()) == pawn, "Mp.player(Mp.me()) is this client's pawn")
	var start_x: float = pawn.position.x
	Input.action_press(&"ui_right")
	await _until(func() -> bool: return pawn.position.x > start_x + 1.0, "P%d moved right" % slot)
	Input.action_release(&"ui_right")
	await _tap(&"ui_accept")
	await _until(func() -> bool: return int(_state().get_value(StringName("p%d" % slot), 0)) == 1, "the score reached 1")
	## `--probe-win`: play to the end (the arena's first to 3), then the flow leaves after the result.
	if MpBoot.user_flag("probe-win"):
		var finished: Array[Dictionary] = []
		MpFlow.find_in_tree(self).match_finished.connect(func(result: Dictionary) -> void: finished.append(result))
		await _tap(&"ui_accept")
		await _tap(&"ui_accept")
		await _until(func() -> bool: return not finished.is_empty(), "the match finished (first to 3)")
		await _until(func() -> bool: return not MpKit.is_networked(), "the player left after the result")


## A player who loaded while the match waits for the rest: with the server's `--pause-while-waiting=false` its world runs and its
## own pawn walks, predicted, before the start (a lobby room); `--probe-expect-hold`, the control: the world holds and the pawn
## stays. Prints `LOBBY WAITED` (the runner then brings the second player in), and plays once the match started.
func _walk_while_waiting() -> void:
	await _until(_networked_slot, "the server gave this client a slot")
	var slot := MpKit.local_slot()
	var pawn := await _pawn(slot)
	if pawn == null:
		return
	await _until(func() -> bool: return MpKit.gate.is_waiting(), "the match waits for the rest")
	var start_x: float = pawn.position.x
	Input.action_press(&"ui_right")
	if MpBoot.user_flag("probe-expect-hold"):
		await get_tree().create_timer(1.0).timeout
		_check(get_tree().paused and MpKit.gate.is_waiting(), "the world holds while the match waits")
		_check(absf(pawn.position.x - start_x) < 1.0, "P%d stays put while it waits" % slot)
	else:
		await _until(func() -> bool: return pawn.position.x > start_x + 60.0 and MpKit.gate.is_waiting(),
			"P%d walks while the match waits (predicted, nothing paused)" % slot)
		_check(not get_tree().paused, "nothing paused this world")
	Input.action_release(&"ui_right")
	print("LOBBY WAITED")
	await _until(func() -> bool: return not MpKit.gate.is_waiting(), "the match started once the second player came in")
	await _play_basic(slot)


## Server, a match that waits for two seats: the first player's pawn walks here while it waits and nothing is paused, or,
## `--probe-expect-hold`, the tree holds; then the match starts as always, once both seats loaded.
func _watch_walk_while_waiting() -> void:
	var started: Array[String] = []
	MpKit.gate.started.connect(func(why: String) -> void: started.append(why))
	await _until(func() -> bool: return MpKit.is_server() and MpKit.gate.is_waiting(), "the match waits for its seats")
	if MpBoot.user_flag("probe-expect-hold"):
		await _until(func() -> bool: return get_tree().paused, "the server's tree holds while the match waits")
	else:
		var slot := 2 if MpKit.is_listen_host() else 1
		var pawn := await _pawn(slot)
		if pawn == null:
			return
		var start_x: float = pawn.position.x
		await _until(func() -> bool: return pawn.position.x > start_x + 30.0 and MpKit.gate.is_waiting(),
			"P%d walked here while the match waited" % slot)
		_check(not get_tree().paused, "nothing paused the server")
	await _until(func() -> bool: return not started.is_empty(), "the match started")
	_check(started == ["all_loaded"], "it started as always: every seat loaded (%s)" % [started])
	_check(not get_tree().paused, "and it runs")


## The slot that rang the bell: the player, or 1 in solo / for the host (local_slot of the authority).
func _who_rang(slot: int) -> int:
	return slot


## A player who joins after the match started: the start gate turns it away (`--probe-reason=`, default match_started). It never
## gets a slot nor the world, ends offline, and the flow shows the reason (MpFlow.rejection_text).
func _check_late() -> void:
	var reason := MpBoot.user_value("probe-reason", MpMatchGate.MATCH_STARTED)
	if not await _until(func() -> bool: return _rejected != "", "the late client was turned away"):
		return
	_check(_rejected == reason, "the reason is %s (got %s)" % [reason, _rejected])
	_check(_ever_slot == 0, "the late client never got a slot")
	await _until(func() -> bool: return not MpKit.is_networked(), "the late client ends offline")
	_check(_in_world("Actors") == null, "the late client never loaded the world")
	var flow := MpFlow.find_in_tree(self)
	_check(flow != null and _last_status == flow.rejection_text(reason), "the flow shows the reason (%s)" % _last_status)


## The first player leaves (the Leave path: back to the menu, offline) and joins the same address again: the server gives it the
## same slot (its seat credential), MpMatch counts the comeback, and what it made before is still there.
func _rejoin(slot: int) -> void:
	var flow := MpFlow.find_in_tree(self)
	var address := "127.0.0.1:%d" % MpKit.port
	## `--probe-pawn-kept` (the server keeps the pawn): leave while walking, holding the key.
	var kept := MpBoot.user_flag("probe-pawn-kept")
	var left_x := 0.0
	if kept:
		var walking := await _pawn(slot)
		Input.action_press(&"ui_left")
		await get_tree().create_timer(0.4).timeout
		left_x = MpActor.of(walking).net_position.x
	flow.return_to_boot()
	Input.action_release(&"ui_left")
	await _until(func() -> bool: return get_tree().current_scene.name == "Boot" and not MpKit.is_networked(), "rejoin: left to the menu, offline")
	await get_tree().create_timer(1.0).timeout
	_ever_slot = 0
	_check(flow.join_address(address) == OK, "rejoin: join_address(%s) started" % address)
	await _until(func() -> bool: return _networked_slot() and _ever_slot != 0, "rejoin: the server let the seat back in")
	_check(MpKit.local_slot() == slot, "rejoin: the same slot (%d, got %d)" % [slot, MpKit.local_slot()])
	var back_pawn := await _pawn(slot)
	if back_pawn == null:
		return
	## The new connection's input counts from 1 again: the server must take it (it moves the pawn it kept).
	await get_tree().create_timer(0.5).timeout
	var back_net := MpActor.of(back_pawn)
	if kept:
		## Until the server knows the connection is gone it repeats the last frame (MpInputQueue: at most MAX_GUESSES
		## ticks, then no keys), plus the frames on the way: a few dozen px. With the key held on for the second or
		## more it was away, it would have gone 220 px or more.
		var went := absf(back_net.net_position.x - left_x)
		_check(went < 150.0, "rejoin: without a connection the kept pawn stopped (it went %.0f px after the leave, not on with the held key)" % went)
	var server_x := back_net.net_position.x
	Input.action_press(&"ui_right")
	await get_tree().create_timer(1.0).timeout
	Input.action_release(&"ui_right")
	_check(back_net.net_position.x - server_x > 100.0, "rejoin: the server moves the pawn with the new connection's keys (%.0f px)" % (back_net.net_position.x - server_x))
	await _until(func() -> bool: return int(_state().get_value(StringName("p%d" % slot), 0)) == 1, "rejoin: the score made before leaving is still there")
	await _until(func() -> bool: return int(_state().get_value(StringName("back_%d" % slot), 0)) == 1, "rejoin: the server counted the comeback (MpMatch.player_back)")
	var bell := get_tree().get_first_node_in_group(&"bell")
	await _until(func() -> bool: return bell.rings == 1, "rejoin: the bell rung before leaving shows (a static actor)")
	_check(get_tree().current_scene.get_node("Projectiles").get_child_count() == 0, "rejoin: no leftover shots reached the peer")
	var host_pawn := _in_world("Actors/Pawn_1") if slot != 1 else null
	if host_pawn == null:
		return
	## Bypass the client-side guard: send the routed call by hand for an actor this peer does not own.
	var color: int = host_pawn.color_index
	MpKit.rpc_actor_call.rpc_id(1, MpKit.route_key(MpActor.of(host_pawn)), &"recolor", [], 0.0)
	await get_tree().create_timer(1.0).timeout
	_check(host_pawn.color_index == color, "the server refused a to_server call from a peer that does not own the actor")


## Server or host: a remote player's input moves its pawn here and its score counts here.
func _check_watch() -> void:
	await _until(func() -> bool: return MpKit.is_server(), "this process is the server")
	var slot := 2 if MpKit.is_listen_host() else 1
	var pawn := await _pawn(slot)
	if pawn == null:
		return
	if MpBoot.user_flag("probe-server-node"):
		## A server-only node added by hand in a spawn_path (an effect the engine does not replicate): clients must not
		## be affected (no gate, nothing held for it).
		var fx := Node2D.new()
		fx.name = "ServerOnlyFx"
		get_tree().current_scene.get_node("Projectiles").add_child(fx)
		_check(fx.get_node_or_null(MpSpawner.GATE_NAME) == null, "a server-only node in spawn_path got no gate")
	var start_x: float = pawn.position.x
	var min_move := float(MpBoot.user_value("probe-min-move", "60"))
	await _until(func() -> bool: return pawn.position.x > start_x + min_move, "the remote P%d input moved it on the server" % slot)
	await _until(func() -> bool: return int(_state().get_value(StringName("p%d" % slot), 0)) >= 1, "the remote P%d scored on the server" % slot)
	_check(MpKit.ready_peers().has(MpKit.peer_id_for(slot)), "P%d, playing, is in MpKit.ready_peers()" % slot)
	if pawn.has_node("MpInput") and MpBoot.user_value("probe-min-move", "60") == "60":
		await _until(func() -> bool: return pawn.get_node("MpInput").get_value(&"aim") is Vector2, "the owner's aim (MpInput.set_value) reached the server")


## Own player, predicted: it must answer the key on the next ticks whatever the lag, and the server's corrections
## must stay small while it walks.
func _measure_own_lag() -> void:
	await _until(_networked_slot, "the lag client got a slot")
	var pawn := await _pawn(MpKit.local_slot())
	if pawn == null:
		return
	await get_tree().create_timer(1.0).timeout
	var net := MpActor.of(pawn)
	var start_x: float = pawn.position.x
	## Right: away from the other player (walking into it would push the two apart and spoil the measure).
	Input.action_press(&"ui_right")
	## The moment of the key, on the machine's wall clock: an observer on the same PC measures when it sees the move.
	var press_file := MpBoot.user_value("probe-press-file", "")
	if not press_file.is_empty():
		var pf := FileAccess.open(press_file, FileAccess.WRITE)
		pf.store_string("%d" % int(Time.get_unix_time_from_system() * 1000.0))
		pf.close()
	var frames := 0
	while pawn.position.x == start_x and frames < 120:
		await get_tree().physics_frame
		frames += 1
	print("METRIC response_ticks=%d" % frames)
	_check(frames <= 2, "the own player answered the key within 2 ticks (prediction)")
	var worst := 0.0
	var t0 := Time.get_ticks_msec()
	## Long enough for the observer's 3 s window (a blip a few times a minute shows in it).
	var end := t0 + 5000
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame
		if not is_instance_valid(net):
			break
		worst = maxf(worst, net.last_correction())
	var walking: Vector2 = net.motion_velocity()
	Input.action_release(&"ui_right")
	var ticks := 0
	while net.motion_speed() > 0.01 and ticks < 60:
		await get_tree().physics_frame
		ticks += 1
	print("METRIC walking_velocity_px_s=%.1f stop_ticks=%d" % [walking.x, ticks])
	_check(walking.x > 150.0 and absf(walking.y) < 1.0, "motion_velocity: walking right at its speed (%.0f px/s)" % walking.x)
	## The key is read on the next tick (as when it went down: response_ticks), and that tick's step is the still one.
	_check(ticks <= 3, "motion_velocity: still within 3 ticks of the key going up, whatever the lag (%d)" % ticks)
	await get_tree().create_timer(1.0).timeout
	print("METRIC max_correction_px=%.2f settled_correction_px=%.2f" % [worst, net.last_correction()])
	_check(worst < float(MpBoot.user_value("probe-max-correction", "2")), "server corrections stayed small while walking")
	_check(net.last_correction() < 0.5, "once stopped, the prediction and the server agree")


## Server: pushes slot 1's player sideways by --probe-push-px (40) every 0.5 s, `--probe-pushes` (6) times, from the
## moment it walks. Its owner cannot predict that: each push reaches it as a correction.
func _push_player() -> void:
	await _until(func() -> bool: return MpKit.is_server(), "this process is the server")
	var pawn := await _pawn(1)
	if pawn == null:
		return
	var start_x: float = pawn.position.x
	await _until(func() -> bool: return absf(pawn.position.x - start_x) > 20.0, "P1 started walking")
	var push := float(MpBoot.user_value("probe-push-px", "40"))
	var pushes := int(MpBoot.user_value("probe-pushes", "6"))
	for i in pushes:
		await get_tree().create_timer(0.5).timeout
		pawn.position.y += push if i % 2 == 0 else -push
	_check(true, "pushed P1 %d times by %.0f px" % [pushes, push])


## Server: teleports P2 by TELEPORT_PX (up, then down) TELEPORTS times, 0.8 s apart, from the moment it walks; the
## only network call is `net.snap()` right after moving it, as a game does.
const TELEPORT_PX := 150.0
const TELEPORTS := 4


func _teleport_player() -> void:
	await _until(func() -> bool: return MpKit.is_server(), "this process is the server")
	var pawn := await _pawn(2)
	if pawn == null:
		return
	var start_x: float = pawn.position.x
	await _until(func() -> bool: return absf(pawn.position.x - start_x) > 60.0, "P2 is walking")
	for i in TELEPORTS:
		await get_tree().create_timer(0.8).timeout
		pawn.position.y += TELEPORT_PX if i % 2 == 0 else -TELEPORT_PX
		if not MpBoot.user_flag("probe-no-snap"):
			MpActor.of(pawn).snap()
		print("METRIC teleport_%d_y=%d stamp=%.3f" % [i, roundi(pawn.position.y), MpNetClock.stamp()])
	_check(true, "teleported P2 %d times by %.0f px" % [TELEPORTS, TELEPORT_PX])


## Each of the server's teleports (teleporter) shows here as ONE frame that jumps the whole way: no frame in between
## (a slide, or a correction fading). `own`: this is the teleported player itself (predicted), walking; its slot is
## read once the server gave it one.
func _measure_teleports(slot: int, own: bool) -> void:
	await _until(_networked_slot, "this client got a slot")
	if own:
		slot = MpKit.local_slot()
	var pawn := await _pawn(slot)
	if pawn == null:
		return
	if own:
		await get_tree().create_timer(1.0).timeout
		Input.action_press(&"ui_left")
	else:
		var start_x: float = pawn.position.x
		await _until(func() -> bool: return absf(pawn.position.x - start_x) > 20.0, "P%d started walking" % slot)
	var sampler := _Sampler.new()
	sampler.target = pawn
	sampler.process_priority = 20000
	add_child(sampler)
	## Until every teleport showed (a jump of nearly TELEPORT_PX in one frame), plus a margin; at most the whole run.
	var slide := MpBoot.user_flag("probe-expect-slide")
	var end := Time.get_ticks_msec() + int((0.8 * TELEPORTS + 4.0) * 1000.0)
	while Time.get_ticks_msec() < end and (slide or _jumps_in(sampler.ys) < TELEPORTS):
		await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout
	if own:
		Input.action_release(&"ui_left")
	sampler.queue_free()
	var jumps := 0
	var partial := 0
	var levels: Array[int] = []
	if not sampler.ys.is_empty():
		levels.append(roundi(sampler.ys[0]))
	for i in range(1, sampler.ys.size()):
		var dy := absf(sampler.ys[i] - sampler.ys[i - 1])
		if dy > TELEPORT_PX * 0.8:
			jumps += 1
			levels.append(roundi(sampler.ys[i]))
		elif dy > 10.0:
			partial += 1
	print("METRIC teleport_jumps=%d teleport_partial_frames=%d frames=%d y_levels=%s" % [jumps, partial, sampler.ys.size(), levels])
	if slide:
		_check(partial >= TELEPORTS, "control: without net.snap() the moves are drawn partway (%d frames)" % partial)
		return
	_check(jumps == TELEPORTS, "each teleport showed as one jump (%d of %d)" % [jumps, TELEPORTS])
	_check(partial == 0, "no frame drew it partway (%d frames did)" % partial)


func _jumps_in(ys: PackedFloat64Array) -> int:
	var jumps := 0
	for i in range(1, ys.size()):
		if absf(ys[i] - ys[i - 1]) > TELEPORT_PX * 0.8:
			jumps += 1
	return jumps


## Own player pushed by the server (pusher): the corrections it gets are as big as the pushes, and on screen no frame
## jumps by much more than a walking step (they fade, MpCorrectionSmoother). With --probe-expect-jump (the control,
## --correction-smoothing-s=0) the same pushes must show as jumps: the measure sees what it is meant to.
func _measure_correction() -> void:
	await _until(_networked_slot, "the pushed client got a slot")
	var pawn := await _pawn(MpKit.local_slot())
	if pawn == null:
		return
	await get_tree().create_timer(1.0).timeout
	var net := MpActor.of(pawn)
	var push := float(MpBoot.user_value("probe-push-px", "40"))
	var sampler := _Sampler.new()
	sampler.target = pawn
	sampler.process_priority = 20000
	add_child(sampler)
	Input.action_press(&"ui_left")
	var worst := 0.0
	var sideways := 0.0
	var end := Time.get_ticks_msec() + 3500
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame
		if not is_instance_valid(net):
			break
		worst = maxf(worst, net.last_correction())
		if net.correction_offset() > 1.0:
			sideways = maxf(sideways, absf(net.motion_velocity().y))
	Input.action_release(&"ui_left")
	sampler.queue_free()
	var steps: Array = []
	for i in range(1, sampler.xs.size()):
		steps.append(Vector2(sampler.xs[i] - sampler.xs[i - 1], sampler.ys[i] - sampler.ys[i - 1]).length())
	steps.sort()
	var median: float = steps[steps.size() / 2] if not steps.is_empty() else 0.0
	var biggest: float = steps.back() if not steps.is_empty() else 0.0
	print("METRIC max_correction_px=%.1f max_step_px=%.1f median_step_px=%.2f frames=%d sideways_velocity_px_s=%.1f" % [worst, biggest, median, steps.size(), sideways])
	_check(sideways < 1.0, "motion_velocity: a fading correction is not motion (sideways %.1f px/s while pushes fade)" % sideways)
	_check(worst > push * 0.5, "the server's pushes reached the owner as corrections (%.1f px)" % worst)
	if MpBoot.user_flag("probe-expect-jump"):
		_check(biggest > push * 0.6, "control: without smoothing a correction shows as one jump (%.1f px)" % biggest)
	else:
		_check(biggest < median + push * 0.25, "no frame jumps much more than a walking step (%.1f px, a step %.1f)" % [biggest, median])


## Another player walking at a steady speed must look steady here: low spread of its on-screen speed.
func _measure_proxy_jitter() -> void:
	var slot := int(MpBoot.user_value("probe-watch-slot", "2"))
	await _until(_networked_slot, "the observer got a slot")
	var pawn := await _pawn(slot)
	if pawn == null:
		return
	var start_x: float = pawn.position.x
	var press_file := MpBoot.user_value("probe-press-file", "")
	if not press_file.is_empty():
		## From the other player's key to the first frame its move shows here.
		await _until(func() -> bool: return absf(pawn.position.x - start_x) > 0.5, "P%d started moving here" % slot)
		var seen_ms := int(Time.get_unix_time_from_system() * 1000.0)
		await _until(func() -> bool: return FileAccess.file_exists(press_file), "the walker wrote when it pressed")
		var delay_ms := seen_ms - int(FileAccess.get_file_as_string(press_file))
		print("METRIC remote_delay_ms=%d" % delay_ms)
		var max_delay := float(MpBoot.user_value("probe-max-remote-delay-ms", "0"))
		if max_delay > 0.0:
			_check(delay_ms <= max_delay, "another player's move shows here within %d ms (took %d)" % [max_delay, delay_ms])
	await _until(func() -> bool: return absf(pawn.position.x - start_x) > 20.0, "P%d started walking" % slot)
	await get_tree().create_timer(0.3).timeout
	## Sample after MpActor drew this frame (higher process_priority), with this frame's time.
	var sampler := _Sampler.new()
	sampler.target = pawn
	sampler.process_priority = 20000
	add_child(sampler)
	await get_tree().create_timer(3.0).timeout
	sampler.queue_free()
	var animated := PackedFloat64Array()
	for v in sampler.velocities:
		animated.append(absf(v.x))
	var animated_sorted := Array(animated)
	animated_sorted.sort()
	var animated_median: float = animated_sorted[animated_sorted.size() / 2] if not animated_sorted.is_empty() else 0.0
	var still := 0
	for v in animated:
		if v < animated_median * 0.5:
			still += 1
	print("METRIC proxy_motion_velocity_median=%.1f proxy_motion_velocity_still_frames=%d" % [animated_median, still])
	## A state late past the extrapolation holds the proxy (and its velocity) for a frame: a few on a lossy network.
	_check(animated_median > 150.0 and still <= animated.size() / 20, "motion_velocity of another player: its walking speed, steady (%d still frames of %d)" % [still, animated.size()])
	var speeds := PackedFloat64Array()
	for i in range(1, sampler.xs.size()):
		var dt := (sampler.ts[i] - sampler.ts[i - 1]) / 1000000.0
		if dt > 0.0:
			speeds.append(absf(sampler.xs[i] - sampler.xs[i - 1]) / dt)
	var mean := 0.0
	for v in speeds:
		mean += v
	mean /= maxf(speeds.size(), 1)
	var spread := 0.0
	for v in speeds:
		spread += (v - mean) * (v - mean)
	var cv := sqrt(spread / maxf(speeds.size(), 1)) / maxf(mean, 0.001)
	## Robust spread: median of |speed - median| / median. Jitter on every frame raises it; one stall of a process
	## (the walker paused, then caught up: correct behaviour) does not. cv shows both.
	var sorted := Array(speeds)
	sorted.sort()
	var median: float = sorted[sorted.size() / 2] if not sorted.is_empty() else 0.0
	var deviations := sorted.map(func(v: float) -> float: return absf(v - median))
	deviations.sort()
	var mad: float = deviations[deviations.size() / 2] / maxf(median, 0.001) if not deviations.is_empty() else 1.0
	## The 95th percentile over the median: how much faster than usual the worst frames move (1 = perfectly even).
	var p95: float = sorted[mini(int(sorted.size() * 0.95), sorted.size() - 1)] / maxf(median, 0.001) if not sorted.is_empty() else 0.0
	## Blips: frames that move more than half again (a hitch forward) or less than half (a stall) of the usual speed.
	var blips := 0
	for v in speeds:
		if v > median * 1.5 or v < median * 0.5:
			blips += 1
	print("METRIC proxy_speed_px_s=%.1f proxy_speed_median=%.1f proxy_speed_mad=%.3f proxy_speed_cv=%.3f proxy_speed_p95_over_median=%.2f proxy_blips=%d frames=%d" % [mean, median, mad, cv, p95, blips, speeds.size()])
	_check(median > 150.0, "P%d moved at about its real speed on screen" % slot)
	var q := Mp.net_quality()
	print("METRIC net_rtt_ms=%.0f net_jitter_ms=%.1f net_loss=%.3f grade=%s samples=%d" % [q["rtt_ms"], q["jitter_ms"], q["loss"], q["grade_name"], q["samples"]])
	var rtt_min := float(MpBoot.user_value("probe-rtt-min-ms", "-1"))
	var rtt_max := float(MpBoot.user_value("probe-rtt-max-ms", "-1"))
	if rtt_min >= 0.0:
		_check(q["rtt_ms"] >= rtt_min and q["rtt_ms"] <= rtt_max, "the measured round trip matches the simulated network (%.0f ms in %.0f..%.0f)" % [q["rtt_ms"], rtt_min, rtt_max])
	var loss_expected := float(MpBoot.user_value("probe-loss-expected", "-1"))
	if loss_expected >= 0.0:
		## A few pings measure loss coarsely: allow three standard deviations for that many.
		var n := maxf(float(q["samples"]), 1.0)
		var loss_max := loss_expected + 3.0 * sqrt(loss_expected * (1.0 - loss_expected) / n) + 1.0 / n
		_check(q["loss"] <= loss_max, "the measured loss fits the simulated one (%.3f <= %.3f for %d pings)" % [q["loss"], loss_max, q["samples"]])
	if MpBoot.user_flag("probe-expect-jitter"):
		_check(q["jitter_ms"] > 1.0, "jitter on the simulated network is seen (%.1f ms)" % q["jitter_ms"])
	_check(mad < float(MpBoot.user_value("probe-max-mad", "0.05")), "its on-screen speed was steady frame to frame (low jitter)")


## The whole online path as a person does it, through MpLobbyScreen's buttons: connect, create or join, ready, play
## the match the room server starts, and come back to the lobby with the result. Options:
##   --probe-create=Room [--probe-private]       make the room (private: its code goes to --probe-code-file)
##   --probe-join-room=Room | --probe-join-code   join by name from the list, or with the code from the file
##   --probe-chat=text / --probe-expect-chat=text say something / wait to read it
##   --probe-leave-room-once                      leave the room once after sitting, and come back
##   --probe-leave-to-boot                        in the match: Mp.leave() to the lobby, then the lobby's Back to the boot
##   --probe-drop=rejoin|abandon                  in the match: leave it, and come back with the same ticket (or not)
##   --probe-delay-join-s=N                       join the match N seconds after the room server started it
##   --probe-check-paused                         the world must not move until every seat loaded
##   --probe-score=N (default 3 for the creator, 0 for the rest)  points this player scores (3 wins)
##   --probe-hold-s=N                             stay in the match N seconds before scoring
##   --probe-expect-back=N                        wait for MpState back_N before scoring
##   --probe-expect-error=code                    the lobby must answer this error instead of a match
##   --probe-expect-result=key:value              the room's result must have it (default winner present)
func _play_online() -> void:
	var flow_ok := await _until(func() -> bool: return MpFlow.find_in_tree(self) != null, "the boot scene has a flow")
	if not flow_ok:
		return
	await _until(func() -> bool: return _scene_has_button("Online rooms"), "the menu offers Online rooms")
	get_tree().change_scene_to_file(MpFlow.find_in_tree(self).lobby_path)
	var screens: Array[MpLobbyScreen] = []
	await _until(func() -> bool:
		if get_tree().current_scene is MpLobbyScreen:
			screens.append(get_tree().current_scene)
		return not screens.is_empty(), "the lobby screen opened")
	if screens.is_empty():
		return
	var screen := screens[0]
	await get_tree().process_frame
	_check(MpFlow.find_in_tree(self) != null, "the flow survived the scene change (it lives under the root)")
	var client := MpLobbyLink.client(get_tree())
	var errors: Array[String] = []
	client.error_received.connect(func(code: String) -> void: errors.append(code))
	var chat: Array[String] = []
	client.chat_received.connect(func(_seat: int, _who: String, text: String) -> void: chat.append(text))
	var delay := float(MpBoot.user_value("probe-delay-join-s", "0"))
	if delay > 0.0:
		screen.auto_join_match = false
		screen.match_found.connect(func(_h: String, _p: int, _t: String) -> void:
			await get_tree().create_timer(delay).timeout
			screen.join_found())
	screen.connect_lobby(MpBoot.user_value("probe-lobby", "127.0.0.1:7700"), MpBoot.user_value("probe-name", "Bot"))
	if not await _until(client.is_online, "connected to the lobby"):
		return
	await _enter_room(screen, client)
	if client.my_seat() < 0:
		return
	if MpBoot.user_flag("probe-leave-room-once"):
		screen.leave_room()
		await _until(func() -> bool: return client.my_seat() < 0, "left the room (back to the list)")
		await _enter_room(screen, client)
	var say := MpBoot.user_value("probe-chat", "")
	if not say.is_empty():
		await _until(func() -> bool: return _seated(client) >= 2, "the room is full before chatting")
		screen.send_chat(say)
	var expect_chat := MpBoot.user_value("probe-expect-chat", "")
	if not expect_chat.is_empty():
		await _until(func() -> bool: return chat.has(expect_chat), "the chat line arrived (%s)" % expect_chat)
	screen.set_ready(true)
	var expect_error := MpBoot.user_value("probe-expect-error", "")
	if not expect_error.is_empty():
		await _until(func() -> bool: return errors.has(expect_error), "the lobby answered %s" % expect_error)
		return
	await _until(_networked_slot, "the room server started the match and this client got in")
	var pawn := await _pawn(MpKit.local_slot())
	if pawn == null:
		return
	if MpBoot.user_flag("probe-leave-to-boot"):
		await _leave_to_boot()
		return
	if MpBoot.user_flag("probe-check-paused"):
		var start_x: float = pawn.position.x
		Input.action_press(&"ui_right")
		await get_tree().create_timer(1.0).timeout
		_check(absf(pawn.position.x - start_x) < 1.0, "the world waits (paused) until every seat loaded")
		var leave_buttons := get_tree().current_scene.find_children("*", "Button", true, false).filter(func(b: Node) -> bool: return b is MpLeaveButton)
		_check(not leave_buttons.is_empty() and (leave_buttons[0] as Node).can_process(), "the Leave button works while the world waits")
		Input.action_release(&"ui_right")
		await _pawn(2 if MpKit.local_slot() == 1 else 1)
		Input.action_press(&"ui_right")
		await _until(func() -> bool: return is_instance_valid(pawn) and pawn.position.x > start_x + 20.0, "once everyone loaded the match runs")
		Input.action_release(&"ui_right")
	var drop := MpBoot.user_value("probe-drop", "")
	if not drop.is_empty():
		await get_tree().create_timer(0.5).timeout
		MpKit.leave()
		_check(not MpKit.is_networked(), "left the match on purpose")
		if drop == "abandon":
			return
		## What a dropped connection does (MpKit emits server_lost): the flow takes the player back to the lobby,
		## which offers "Back to the match".
		MpKit.server_lost.emit()
		var back_screens: Array[MpLobbyScreen] = []
		await _until(func() -> bool:
			if get_tree().current_scene is MpLobbyScreen:
				back_screens.append(get_tree().current_scene)
			return not back_screens.is_empty(), "after the drop the player is back in the lobby")
		if back_screens.is_empty():
			return
		await _until(func() -> bool: return back_screens[0].can_rejoin(), "the lobby offers Back to the match")
		back_screens[0].rejoin_match()
		await _until(_networked_slot, "came back to the match with the same ticket")
		await _pawn(MpKit.local_slot())
	var back := MpBoot.user_value("probe-expect-back", "")
	if not back.is_empty():
		await _until(func() -> bool: return int(_state().get_value(StringName("back_%s" % back), 0)) >= 1, "the match saw P%s come back (player_back)" % back)
	await get_tree().create_timer(float(MpBoot.user_value("probe-hold-s", "0"))).timeout
	var creator := not MpBoot.user_value("probe-create", "").is_empty()
	## Like a person: score once the match runs (MpMatch keeps the world paused until every seat loaded, and a key
	## pressed while paused does nothing).
	await _until(func() -> bool:
		var match_node := Mp.current_match()
		return match_node != null and not match_node.waiting, "the match runs (every seat loaded)")
	for i in int(MpBoot.user_value("probe-score", "3" if creator else "0")):
		await _tap(&"ui_accept")
		await get_tree().create_timer(0.2).timeout
	await _until(func() -> bool: return get_tree().current_scene is MpLobbyScreen, "back in the lobby after the match")
	var want := MpBoot.user_value("probe-expect-result", "winner")
	await _until(func() -> bool:
		var result: Variant = client.room.get("last_result", {})
		if not result is Dictionary:
			return false
		var key := want.get_slice(":", 0)
		if not (result as Dictionary).has(key):
			return false
		return want.count(":") == 0 or str((result as Dictionary)[key]) == want.get_slice(":", 1), "the room shows the match result (%s)" % want)
	print("METRIC result=%s" % JSON.stringify(client.room.get("last_result", {})))


## Create or join a room the way the options say, and take a seat.
func _enter_room(screen: MpLobbyScreen, client: MpLobbyClient) -> void:
	var room_name := MpBoot.user_value("probe-create", "")
	var code_file := MpBoot.user_value("probe-code-file", "user://probe_room_code.txt")
	if not room_name.is_empty() and client.room.is_empty():
		screen.create_room(room_name, MpBoot.user_flag("probe-private"))
		await _until(func() -> bool: return client.my_seat() >= 0, "took a seat")
		if MpBoot.user_flag("probe-private"):
			await _until(func() -> bool: return client.room.has("code"), "the private room has a code")
			var f := FileAccess.open(code_file, FileAccess.WRITE)
			f.store_string(str(client.room["code"]))
			f.close()
		return
	if MpBoot.user_flag("probe-join-code"):
		await _until(func() -> bool: return FileAccess.file_exists(code_file), "the room's code was published")
		screen.join_code(FileAccess.get_file_as_string(code_file).to_lower())
	else:
		var wanted := MpBoot.user_value("probe-join-room", "")
		if not await _until(func() -> bool: return _listed_index(client, wanted) >= 0, "the room shows in the list"):
			return
		screen.join_room(str(client.rooms[_listed_index(client, wanted)]["id"]))
	await _until(func() -> bool: return client.my_seat() >= 0, "took a seat")


func _listed_index(client: MpLobbyClient, room_name: String) -> int:
	for i in client.rooms.size():
		if room_name.is_empty() or str(client.rooms[i]["name"]) == room_name:
			return i
	return -1


func _seated(client: MpLobbyClient) -> int:
	var n := 0
	for seat: Dictionary in client.room.get("seats", []):
		if not bool(seat["free"]):
			n += 1
	return n


func _host_private() -> void:
	await _until(func() -> bool: return MpFlow.find_in_tree(self) != null, "the boot scene has a flow")
	var server := MpLocalServer.start_on(get_tree(), 2)
	var info: Array = []
	server.server_ready.connect(func(_address: String, p_port: int, codes: Dictionary) -> void: info.append([p_port, codes[2]]))
	if not await _until(func() -> bool: return not info.is_empty(), "the private match process listens"):
		return
	var f := FileAccess.open(MpBoot.user_value("probe-code-file", "user://probe_code.txt"), FileAccess.WRITE)
	f.store_string("%d %s" % info[0])
	f.close()
	await _until(_networked_slot, "the host joined its own private match")
	_check(MpLocalServer.start_on(get_tree(), 2) == server, "a second Private server gives the running one back")
	var code: String = info[0][1]
	await _until(func() -> bool:
		var labels := get_tree().current_scene.find_children("*", "Label", true, false).filter(func(l: Node) -> bool: return l is MpInviteLabel)
		return not labels.is_empty() and (labels[0] as Label).visible and (labels[0] as Label).text.contains("%d#%s" % [info[0][0], code]), "the match HUD shows the invite (port and code)")
	var other := await _pawn(2)
	if other == null:
		return
	for i in 3:
		await _tap(&"ui_accept")
		await get_tree().create_timer(0.2).timeout
	await _until(func() -> bool: return not MpKit.is_networked(), "after the win the host left the match")
	await _until(func() -> bool: return get_tree().root.get_node_or_null("MpLocalServer") == null, "the private server cleaned up")


## An online room this process hosts through the issuer: the code goes to the code file, every seat fills, the host wins
## and the room closes.
func _host_online() -> void:
	await _until(func() -> bool: return MpFlow.find_in_tree(self) != null, "the boot scene has a flow")
	var flow := MpFlow.find_in_tree(self)
	var players := int(MpBoot.user_value("probe-players", "2"))
	var ticket: Variant = JSON.parse_string(MpBoot.user_value("probe-ticket", "{}"))
	var online := flow.host_online(players, MpBoot.user_value("probe-room-name", "Lab room"), true, ticket if ticket is Dictionary else {})
	_check(online != null, "host_online opened a room")
	if online == null:
		return
	if ticket is Dictionary and not (ticket as Dictionary).is_empty():
		_check(online.ticket == ticket, "the room keeps the game's ticket (MpOnline.ticket)")
	var codes: Array = []
	online.room_ready.connect(func(c: String) -> void: codes.append(c))
	online.failed.connect(func(reason: String) -> void: print("online failed: ", reason))
	if not await _until(func() -> bool: return not codes.is_empty(), "the online room is up (%s)" % online.mode):
		return
	var code: String = codes[0]
	_check(flow.host_online(players) == online, "a second host_online gives the running room back")
	var f := FileAccess.open(MpBoot.user_value("probe-code-file", "user://probe_code.txt"), FileAccess.WRITE)
	f.store_string(code)
	f.close()
	await _until(func() -> bool: return MpKit.is_networked() and MpKit.has_local_slot(), "the host plays in its own room")
	await _until(func() -> bool:
		var labels := get_tree().current_scene.find_children("*", "Label", true, false).filter(func(l: Node) -> bool: return l is MpInviteLabel)
		return not labels.is_empty() and (labels[0] as Label).visible and (labels[0] as Label).text.contains(code), "the match HUD shows the room code")
	for slot in range(2, players + 1):
		if await _pawn(slot) == null:
			return
	var wait_file := MpBoot.user_value("probe-wait-file", "")
	if not wait_file.is_empty():
		await _until(func() -> bool: return FileAccess.file_exists(wait_file), "the script let the match go on")
	## Score until the win, as a person would: a press before the match started (the gate waits for the other world
	## to load) counts for nothing.
	var taps := 0
	while MpKit.is_networked() and taps < 80:
		await _tap(&"ui_accept")
		await get_tree().create_timer(0.25).timeout
		taps += 1
	_check(not MpKit.is_networked(), "the host won and left the match (%d presses)" % taps)
	await _until(func() -> bool: return MpOnline.running(get_tree()) == null, "the room closed on the issuer once the match ended")


## A friend: the code from the host's file (as a person types it: lower case, a dash), or the room found in the list.
func _join_online(from_list: bool) -> void:
	var transport_before := MpKit.transport
	var path := MpBoot.user_value("probe-code-file", "user://probe_code.txt")
	var by_name := MpBoot.user_value("probe-find-name", "")
	var code := ""
	if by_name.is_empty():
		if not await _until(func() -> bool: return FileAccess.file_exists(path), "the host published its code"):
			return
		code = FileAccess.get_file_as_string(path).strip_edges()
	await _until(func() -> bool: return MpFlow.find_in_tree(self) != null, "the boot scene has a flow")
	var flow := MpFlow.find_in_tree(self)
	var finished: Array = []
	flow.match_finished.connect(func(result: Dictionary) -> void: finished.append(result))
	var statuses: Array = []
	flow.status_changed.connect(func(text: String) -> void: statuses.append(text))
	var silent: Array = []
	MpKit.host_silent.connect(func(seconds: float) -> void: silent.append(seconds))
	MpKit.host_back.connect(func() -> void: silent.append(-1.0))
	var typed := code
	if from_list:
		var rows: Array = []
		var found: Array = []
		while found.is_empty() and rows.size() < 160:
			var listed: Array = await flow.online_rooms()
			found = listed.filter(func(r: Dictionary) -> bool: return r.get("code", "") == code if by_name.is_empty() else r.get("name", "") == by_name)
			rows.append(listed.size())
			if found.is_empty():
				await get_tree().create_timer(0.25).timeout
		_check(not found.is_empty(), "the room is in the issuer's list")
		if found.is_empty():
			return
		_check(found[0].get("name", "") == (by_name if not by_name.is_empty() else "Lab room") and int(found[0].get("max_players", 0)) >= 2, "the list shows its name and seats")
		code = str(found[0].get("code", ""))
		print("PROBE online_list host %s" % found[0].get("platform", "?"))
		typed = code
	else:
		typed = (code.substr(0, 3) + "-" + code.substr(3)).to_lower()
	var err: Error = await flow.join_online(typed)
	_check(err == OK, "join_online(%s) connects" % typed)
	await _until(_networked_slot, "the friend got a seat in the online room")
	await _pawn(MpKit.local_slot())
	if MpBoot.user_flag("probe-expect-silence"):
		print("PROBE online_join seated")
		await _until(func() -> bool: return silent.has(-1.0) and silent.any(func(s: float) -> bool: return s > 0.0), "the host froze (host_silent) and came back (host_back)")
		_check(statuses.has(flow.host_silent_status), "the menu said it waits for the host")
		_check(MpKit.is_networked(), "the friend stayed in the match through the freeze")
	await _until(func() -> bool: return not finished.is_empty(), "the friend saw the match end")
	flow.return_to_boot()
	await _until(func() -> bool: return MpKit.transport == transport_before, "back in the menu the game's transport is still %s (the online room used the relay for its own connection)" % transport_before)


## A host opens a room and stops it on purpose (a Close button): it ends, never fails, and leaves nothing behind.
func _stop_online() -> void:
	await _until(func() -> bool: return MpFlow.find_in_tree(self) != null, "the boot scene has a flow")
	var flow := MpFlow.find_in_tree(self)
	var online := flow.host_online(2, "Closing room")
	var codes: Array = []
	var failed: Array = []
	var ended: Array = []
	online.room_ready.connect(func(c: String) -> void: codes.append(c))
	online.failed.connect(func(reason: String) -> void: failed.append(reason))
	online.ended.connect(func() -> void: ended.append(true))
	if MpBoot.user_flag("probe-stop-early"):
		## The game's own room screen: Back before the match (here the boot scene stands in for it).
		await _until(func() -> bool: return not online.code.is_empty(), "the issuer gave the room a code")
		var early_code := online.code
		var scene := get_tree().current_scene
		online.stop()
		await _until(func() -> bool: return not ended.is_empty(), "stop() ends the room before its match started")
		await get_tree().create_timer(1.0).timeout
		_check(get_tree().current_scene == scene and not flow.in_world(), "the scene stays where the game was (no trip to the world or the boot)")
		_check(failed.is_empty(), "stop() is not a failure (failed: %s)" % [failed])
		await _until(func() -> bool: return MpLocalServer.running(get_tree()) == null and MpOnline.running(get_tree()) == null, "no private server or online room left")
		var early: Dictionary = await MpIssuer.join_room(get_tree(), early_code)
		_check(str(early.get("error", "")) == "no_such_room", "the issuer forgot the room (%s)" % early.get("error", "joined"))
		return
	if not await _until(func() -> bool: return not codes.is_empty(), "the room is up (%s)" % online.mode):
		return
	await _until(func() -> bool: return flow.in_world() and MpKit.has_local_slot(), "the host is in its match world (MpFlow.in_world)")
	online.stop()
	await _until(func() -> bool: return not ended.is_empty(), "stop() ends the room")
	await _until(func() -> bool: return not MpKit.is_networked() and get_tree().current_scene.name == "Boot" and not flow.in_world(), "from the match world the host is back in the menu, offline")
	_check(failed.is_empty(), "stop() is not a failure (failed: %s)" % [failed])
	await _until(func() -> bool: return MpLocalServer.running(get_tree()) == null and MpOnline.running(get_tree()) == null, "no private server or online room left")
	var gone: Dictionary = await MpIssuer.join_room(get_tree(), str(codes[0]))
	_check(str(gone.get("error", "")) == "no_such_room", "the issuer forgot the room (%s)" % gone.get("error", "joined"))


## A host who starts its own online room (MpStartButton, the start gate's starter seat) instead of waiting for every seat. With
## `--start-on-timeout=false` the match still waits past the load timeout; with late join the host may start alone. Then a
## bot plays each free seat (botseat, in the match process) and the host scores to win once `--probe-wait-file` exists.
## `--probe-start-by=timeout`: the match starts by time instead (no button), and with `--probe-expect-closed` the room leaves
## the issuer's list and its free seats are no longer handed out (no late join).
func _start_online() -> void:
	await _until(func() -> bool: return MpFlow.find_in_tree(self) != null, "the boot scene has a flow")
	var flow := MpFlow.find_in_tree(self)
	var players := int(MpBoot.user_value("probe-players", "3"))
	var online := flow.host_online(players, MpBoot.user_value("probe-room-name", "Lab room"))
	var codes: Array = []
	online.room_ready.connect(func(c: String) -> void: codes.append(c))
	if not await _until(func() -> bool: return not codes.is_empty(), "the online room is up (%s)" % online.mode):
		return
	var code: String = codes[0]
	var f := FileAccess.open(MpBoot.user_value("probe-code-file", "user://probe_code.txt"), FileAccess.WRITE)
	f.store_string(code)
	f.close()
	await _until(func() -> bool: return MpKit.is_networked() and MpKit.has_local_slot() and _in_world("Actors") != null, "the host is in its own room's world")
	var gate := MpKit.gate
	await _until(func() -> bool: return gate.is_waiting(), "the match waits for its seats")
	if MpBoot.user_value("probe-start-by", "") == "timeout":
		await _until(func() -> bool: return not gate.is_waiting(), "the match started by time (the load timeout)")
		if MpBoot.user_flag("probe-expect-closed"):
			await _expect_closed(code)
		return
	var load_timeout := float(MpBoot.user_value("load-timeout-s", "2"))
	await get_tree().create_timer(load_timeout + 2.0, true).timeout
	_check(gate.is_waiting(), "%.0f s past the load timeout it still waits (start_on_timeout off)" % (load_timeout + 2.0))
	var buttons: Array[MpStartButton] = []
	await _until(func() -> bool:
		buttons.assign(get_tree().current_scene.find_children("*", "MpStartButton", true, false))
		return not buttons.is_empty() and buttons[0].visible, "the host sees the Start button (alone, with late join)")
	if buttons.is_empty():
		return
	buttons[0].pressed.emit()
	await _until(func() -> bool: return not gate.is_waiting() and not get_tree().paused, "the host started the match: it runs")
	for slot in range(2, players + 1):
		var bot := await _pawn(slot)
		if bot == null:
			return
	var wait_file := MpBoot.user_value("probe-wait-file", "")
	if not wait_file.is_empty():
		await _until(func() -> bool: return FileAccess.file_exists(wait_file), "the script let the match go on")
	var taps := 0
	while MpKit.is_networked() and taps < 80:
		await _tap(&"ui_accept")
		await get_tree().create_timer(0.25).timeout
		taps += 1
	_check(not MpKit.is_networked(), "the host won and left the match (%d presses)" % taps)
	await _until(func() -> bool: return MpOnline.running(get_tree()) == null, "the room closed on the issuer once the match ended")


## The match started without late join: once the host told the issuer (a heartbeat), the room leaves the list and a join is full.
func _expect_closed(code: String) -> void:
	var flow := MpFlow.find_in_tree(self)
	var end := Time.get_ticks_msec() + int(step_timeout_s * 1000.0)
	var gone := false
	while Time.get_ticks_msec() < end and not gone:
		var rows: Array = await flow.online_rooms()
		gone = rows.filter(func(r: Dictionary) -> bool: return r.get("code", "") == code).is_empty()
		if not gone:
			await get_tree().create_timer(0.5).timeout
	_check(gone, "the started room left the issuer's list (no late join)")
	var seat: Dictionary = await MpIssuer.join_room(get_tree(), code)
	_check(str(seat.get("error", "")) == "room_full", "a join of the started room is full (%s)" % seat.get("error", "a seat was handed out"))
	MpOnline.running(get_tree()).stop()
	await _until(func() -> bool: return MpOnline.running(get_tree()) == null and not MpKit.is_networked(), "the host closed the room")


## A late player: finds the room in the list once its match runs ("playing", still listed: late join) and takes a seat a bot
## plays. Its pawn is the bot's, where the bot left it (not at the spawn point), and its own keys move it from then on.
func _join_late_online() -> void:
	var path := MpBoot.user_value("probe-code-file", "user://probe_code.txt")
	if not await _until(func() -> bool: return FileAccess.file_exists(path), "the host published its code"):
		return
	var code := FileAccess.get_file_as_string(path).strip_edges()
	await _until(func() -> bool: return MpFlow.find_in_tree(self) != null, "the boot scene has a flow")
	var flow := MpFlow.find_in_tree(self)
	var finished: Array = []
	flow.match_finished.connect(func(result: Dictionary) -> void: finished.append(result))
	var found: Array = []
	var end := Time.get_ticks_msec() + int(step_timeout_s * 1000.0)
	while found.is_empty() and Time.get_ticks_msec() < end:
		var rows: Array = await flow.online_rooms()
		found = rows.filter(func(r: Dictionary) -> bool: return r.get("code", "") == code and r.get("state", "") == "playing")
		if found.is_empty():
			await get_tree().create_timer(0.25).timeout
	_check(not found.is_empty(), "the running room is still in the list, as playing (late join)")
	if found.is_empty():
		return
	var err: Error = await flow.join_online(code)
	_check(err == OK, "join_online connects after the start")
	await _until(_networked_slot, "the late player got a seat")
	_check(_rejected.is_empty(), "the match let it in (not turned away: %s)" % _rejected)
	var slot := MpKit.local_slot()
	var pawn := await _pawn(slot)
	if pawn == null:
		return
	await _until(func() -> bool: return MpActor.of(pawn).is_local(), "the bot's pawn is this player's now (P%d)" % slot)
	var points := _in_world("SpawnPoints")
	var spawn_x: float = (points.get_child((slot - 1) % points.get_child_count()) as Node2D).global_position.x
	_check(pawn.global_position.x > spawn_x + 40.0, "the pawn is where the bot walked it (x %.0f, spawned at %.0f)" % [pawn.global_position.x, spawn_x])
	var from_x: float = pawn.position.x
	Input.action_press(&"ui_left")
	await get_tree().create_timer(1.0).timeout
	Input.action_release(&"ui_left")
	_check(pawn.position.x < from_x - 40.0, "its own keys move it left (%.0f -> %.0f): the bot let go" % [from_x, pawn.position.x])
	var go := MpBoot.user_value("probe-go-file", "")
	if not go.is_empty():
		var g := FileAccess.open(go, FileAccess.WRITE)
		g.store_string("go")
		g.close()
	await _until(func() -> bool: return not finished.is_empty(), "the late player saw the match end")


## Server, a match process (`--match-args`): once the match starts, a bot plays every vacant seat (the slot's pawn, walking
## right with MpInput.bot_press); a player who takes one is heard (joined_late) and that pawn's input is the player's.
func _bot_seats() -> void:
	await _until(func() -> bool: return MpKit.is_server() and MpKit.gate.is_armed(), "this process is the match's server")
	var gate := MpKit.gate
	var started: Array = []
	gate.started.connect(func(why: String) -> void: started.append(why))
	var late: Array = []
	gate.joined_late.connect(func(slot: int) -> void: late.append(slot))
	await _until(func() -> bool: return gate.phase == MpMatchGate.Phase.RUNNING, "the match started")
	var spawners := get_tree().current_scene.find_children("*", "MpSlotSpawner", true, false)
	if not _until_ok(not spawners.is_empty(), "the world has an MpSlotSpawner"):
		return
	var bots := {}
	for slot in gate.vacant_slots():
		var pawn: Node = (spawners[0] as MpSlotSpawner).spawn_slot(slot)
		var input := pawn.get_node("MpInput") as MpInput
		input.bot_press(&"ui_right")
		bots[slot] = input
	_check(bots.size() > 0, "bots play the vacant seats %s (started: %s)" % [bots.keys(), started])
	await _until(func() -> bool: return not late.is_empty(), "a player took a bot's seat (joined_late)")
	if late.is_empty():
		return
	var taken: MpInput = bots.get(int(late[0]))
	await _until(func() -> bool: return taken != null and taken.has_player(), "seat %d's input is the player's now (has_player)" % int(late[0]))


## A host that opens a room for `--probe-players` and keeps it until `--probe-wait-file` exists, then closes it.
func _keep_online() -> void:
	await _until(func() -> bool: return MpFlow.find_in_tree(self) != null, "the boot scene has a flow")
	var online := MpFlow.find_in_tree(self).host_online(int(MpBoot.user_value("probe-players", "3")), "Held room")
	var codes: Array = []
	online.room_ready.connect(func(c: String) -> void: codes.append(c))
	if not await _until(func() -> bool: return not codes.is_empty(), "the online room is up (%s)" % online.mode):
		return
	var f := FileAccess.open(MpBoot.user_value("probe-code-file", "user://probe_code.txt"), FileAccess.WRITE)
	f.store_string(str(codes[0]))
	f.close()
	var wait_file := MpBoot.user_value("probe-wait-file", "")
	var end := Time.get_ticks_msec() + 150000
	while not FileAccess.file_exists(wait_file) and Time.get_ticks_msec() < end:
		await get_tree().create_timer(0.25).timeout
	_check(FileAccess.file_exists(wait_file), "the script let the room close")
	online.stop()
	await _until(func() -> bool: return MpOnline.running(get_tree()) == null, "the room closed")


func _code_from_file() -> String:
	var path := MpBoot.user_value("probe-code-file", "user://probe_code.txt")
	if not await _until(func() -> bool: return FileAccess.file_exists(path), "the host published its code"):
		return ""
	return FileAccess.get_file_as_string(path).strip_edges()


## Takes a seat in the room and writes "slot ticket" to `--probe-seat-file`; then stays until the script kills it (a crash).
func _hold_online_seat() -> void:
	var code := await _code_from_file()
	await _until(func() -> bool: return MpFlow.find_in_tree(self) != null, "the boot scene has a flow")
	_check(await MpFlow.find_in_tree(self).join_online(code) == OK, "join_online connects")
	if not await _until(_networked_slot, "the player got a seat"):
		return
	var ticket := MpIssuer.seat_ticket(code)
	_check(not ticket.is_empty(), "the issuer gave this player its own ticket")
	var f := FileAccess.open(MpBoot.user_value("probe-seat-file", "user://probe_seat.txt"), FileAccess.WRITE)
	f.store_string("%d %s" % [MpKit.local_slot(), ticket])
	f.close()
	print("PROBE online_hold seated")
	while true:
		await get_tree().create_timer(1.0).timeout


## Another player asks the issuer for a seat in the room while the first one is away: it never gets that player's ticket.
func _peek_online_seat() -> void:
	var code := await _code_from_file()
	var held := FileAccess.get_file_as_string(MpBoot.user_value("probe-seat-file", "user://probe_seat.txt")).strip_edges().split(" ")
	var seat: Dictionary = await MpIssuer.join_room(get_tree(), code)
	_check(seat["ok"], "the issuer gave a seat (%s)" % seat.get("error", "ok"))
	var got := str(seat["data"].get("ticket", ""))
	_check(held.size() == 2 and not got.is_empty() and got != held[1], "it is not the seat of the player who is away (%s, held %s)" % [got, held[1] if held.size() == 2 else "?"])


## The killed player's game again (same install, a new process): the issuer gives it its own seat, and the match lets it back.
func _back_to_online_seat() -> void:
	var code := await _code_from_file()
	var held := FileAccess.get_file_as_string(MpBoot.user_value("probe-seat-file", "user://probe_seat.txt")).strip_edges().split(" ")
	await _until(func() -> bool: return MpFlow.find_in_tree(self) != null, "the boot scene has a flow")
	_check(await MpFlow.find_in_tree(self).join_online(code) == OK, "join_online connects again")
	if not await _until(_networked_slot, "back in the room"):
		return
	_check(held.size() == 2 and MpIssuer.seat_ticket(code) == held[1], "the issuer gave back its own ticket (%s)" % MpIssuer.seat_ticket(code))
	_check(held.size() == 2 and MpKit.local_slot() == int(held[0]), "the same seat (P%d)" % MpKit.local_slot())
	_check(_rejected.is_empty(), "the match let it back (not turned away: %s)" % _rejected)
	var go := MpBoot.user_value("probe-go-file", "")
	if not go.is_empty():
		var g := FileAccess.open(go, FileAccess.WRITE)
		g.store_string("go")
		g.close()


func _until_ok(ok: bool, what: String) -> bool:
	_check(ok, what)
	return ok


## The issuer turns this join away with `--probe-expect=` (room_full, no_such_room…), and nothing connects.
func _refused_online() -> void:
	var path := MpBoot.user_value("probe-code-file", "user://probe_code.txt")
	var code := MpBoot.user_value("probe-room", "")
	if code.is_empty():
		if not await _until(func() -> bool: return FileAccess.file_exists(path), "the host published its code"):
			return
		code = FileAccess.get_file_as_string(path).strip_edges()
	var word := MpBoot.user_value("probe-expect", "room_full")
	await _until(func() -> bool: return MpFlow.find_in_tree(self) != null, "the boot scene has a flow")
	var flow := MpFlow.find_in_tree(self)
	var statuses: Array = []
	flow.status_changed.connect(func(text: String) -> void: statuses.append(text))
	var err: Error = await flow.join_online(code)
	_check(err != OK and not MpKit.is_networked(), "the join of %s was turned away" % code)
	_check(statuses.has(flow.online_text(word)), "the menu said why: %s" % flow.online_text(word))


## Walks down and up at a steady speed, in legs of LEG_S: the lag shooter's moving target.
## Card example (examples/cards_2d): plays its seat's cards until `--probe-moves` moves (18: two rounds) with a bot in
## the third seat. Its hand is its own: the other seats' hands are never here. Once, a card that is not in its hand: the
## server refuses it. `--probe-rejoin`: after its second card it leaves and joins again, and gets the same hand and every
## move back. Prints `CARDS TRICKS <tricks at the last move> <moves>` to compare the processes.
func _play_cards() -> void:
	await _until(func() -> bool: return MpKit.is_networked() and MpKit.has_local_slot(), "this peer has a seat")
	var slot := MpKit.local_slot()
	var target := int(MpBoot.user_value("probe-moves", "18"))
	if not await _until(_cards_world_ready, "the card world is up, with this seat's hand"):
		return
	var world := get_tree().current_scene
	var seats := world.get_node(^"%SeatState") as MpSeatState
	var hand_size := (seats.get_value(&"hand", []) as Array).size()
	_check(hand_size == 3 or MpBoot.user_flag("probe-late"), "a hand of three (%s)" % [seats.get_value(&"hand")])
	if MpKit.is_server():
		var bots := world.get_node(^"SeatBots") as MpSeatBots
		if MpBoot.user_flag("probe-start-alone"):
			## The host starts alone: bots in seats 2 and 3. It plays on once a late player took one of them.
			_check(Mp.gate().start_now(), "the host started the match alone")
			await _until(func() -> bool: return bots.bot_of(2) != null and bots.bot_of(3) != null, "bots in seats 2 and 3")
			var late: Array[int] = []
			Mp.gate().joined_late.connect(func(taken: int) -> void:
				late.append(taken)
				_echo("CARDS LATE HAND %d %s" % [taken, seats.value_of(taken, &"hand", [])]))
			if not await _until(func() -> bool: return not late.is_empty(), "a late player took a bot's seat"):
				return
			await get_tree().process_frame
			_check(bots.bot_of(late[0]) == null, "its bot left the seat (%d)" % late[0])
		else:
			await _until(func() -> bool: return bots.bot_of(3) != null, "the server put a bot in the free seat 3")
	else:
		if MpBoot.user_flag("probe-late"):
			_echo("CARDS LATE HAND %d %s" % [slot, seats.get_value(&"hand", [])])
		var others_hidden := true
		for other in [1, 2, 3]:
			if other != slot:
				others_hidden = others_hidden and (seats.value_of(other, &"hand", []) as Array).is_empty()
		_check(others_hidden, "the other seats' hands never reach this machine")
	var snapshot: Array = []
	var refused: Array[String] = []
	_watch_cards(world, target, snapshot, refused)
	var orders := world.get_node(^"%Orders") as MpOrders
	world.call(&"play", 100)
	await _until(func() -> bool: return not refused.is_empty(), "a card that is not in the hand was refused")
	var played := 0
	var end := Time.get_ticks_msec() + int(step_timeout_s * 4000.0)
	while Time.get_ticks_msec() < end and snapshot.is_empty():
		var rules: Object = world.get(&"rules")
		var hand: Array = seats.get_value(&"hand", [])
		if int(rules.get(&"turn")) == slot and not hand.is_empty() and orders.last_seq() < target:
			var before := orders.last_seq()
			world.call(&"play", hand[0])
			await _until(func() -> bool: return orders.last_seq() > before, "card %d taken" % (played + 1))
			played += 1
			if played == 2 and MpBoot.user_flag("probe-rejoin"):
				var hand_before: Array = seats.get_value(&"hand", [])
				var seq_before := orders.last_seq()
				if not await _leave_and_join_cards(slot):
					return
				world = get_tree().current_scene
				seats = world.get_node(^"%SeatState") as MpSeatState
				orders = world.get_node(^"%Orders") as MpOrders
				_watch_cards(world, target, snapshot, refused)
				await _until(func() -> bool: return orders.last_seq() >= seq_before, "back: every move came again")
				var hand_now: Array = seats.get_value(&"hand", [])
				_check(hand_now == hand_before or orders.last_seq() > seq_before, "back: the same hand (%s, was %s)" % [hand_now, hand_before])
		await get_tree().process_frame
	_check(not snapshot.is_empty(), "%d moves were played, the bot playing seat 3" % target)
	if not snapshot.is_empty():
		_echo("CARDS TRICKS %s %d" % [snapshot[0], target])


## Keeps the tricks as they are right after move `target` (the processes compare that), and this seat's refusals.
func _watch_cards(world: Node, target: int, snapshot: Array, refused: Array[String]) -> void:
	var orders := world.get_node(^"%Orders") as MpOrders
	orders.applied.connect(func(seq: int, _p: int, _m: StringName, _a: Array) -> void:
		if seq == target and snapshot.is_empty():
			snapshot.append(str(world.get(&"rules").get(&"tricks"))))
	orders.rejected.connect(func(_m: StringName, _a: Array, reason: String) -> void: refused.append(reason))


func _cards_world_ready() -> bool:
	var world := get_tree().current_scene
	if world == null or world.name != "World" or world.get_node_or_null(^"%SeatState") == null:
		return false
	return not ((world.get_node(^"%SeatState") as MpSeatState).get_value(&"hand", []) as Array).is_empty()


func _leave_and_join_cards(slot: int) -> bool:
	var flow := MpFlow.find_in_tree(self)
	var address := "127.0.0.1:%d" % MpKit.port
	flow.return_to_boot()
	await _until(func() -> bool: return get_tree().current_scene.name == "Boot" and not MpKit.is_networked(), "left to the menu")
	await get_tree().create_timer(0.5).timeout
	_ever_slot = 0
	_check(flow.join_address(address) == OK, "join_address(%s) again" % address)
	if not await _until(func() -> bool: return _networked_slot() and _ever_slot != 0, "the server let the seat back in"):
		return false
	_check(MpKit.local_slot() == slot, "the same seat (%d)" % MpKit.local_slot())
	return await _until(_cards_world_ready, "back in the card world, with this seat's hand")


## Turn-based example (examples/turns_2d): plays its seat until the game is over, on its turn the first free cell. Once,
## a move that is never legal (no such cell): the server refuses it to this seat only. `--probe-rejoin`: after its
## second move it leaves and joins again, and gets every move back (the same board, then the game goes on). Prints
## `TURNS BOARD <cells> <hash> <moves>` at the end, to compare the processes.
func _play_turns() -> void:
	await _until(func() -> bool: return MpKit.is_networked() and MpKit.has_local_slot(), "this peer has a seat")
	var slot := MpKit.local_slot()
	## `--probe-expect-seat=N`: a game opened again with its remembered credential is back in its own seat.
	var expected := int(MpBoot.user_value("probe-expect-seat", "0"))
	if expected > 0:
		_check(slot == expected, "back in its own seat %d (got %d)" % [expected, slot])
	if not await _until(_turns_world_ready, "the turn-based world is up and its game began"):
		return
	var world := get_tree().current_scene
	var orders := world.get_node(^"%Orders") as MpOrders
	var refused: Array[String] = []
	orders.rejected.connect(func(_m: StringName, _a: Array, reason: String) -> void: refused.append(reason))
	## A move that arrives out of order makes the client ask for every move again: began comes again.
	var restarts: Array[int] = [0]
	orders.began.connect(func(_s: Dictionary) -> void: restarts[0] += 1)
	var moved := 0
	var tried_wrong := false
	var rejoined := false
	## `--probe-burst=N`: N moves that are never legal at once, after the first one.
	var burst := int(MpBoot.user_value("probe-burst", "0"))
	var caught: Array[int] = []
	var end := Time.get_ticks_msec() + int(step_timeout_s * 3000.0)
	while Time.get_ticks_msec() < end:
		var rules: Object = world.get(&"rules")
		if int(rules.get(&"winner")) != 0:
			break
		if not tried_wrong:
			tried_wrong = true
			world.call(&"play", 99)
			await _until(func() -> bool: return not refused.is_empty(), "a move that is never legal was refused")
			_check(refused[0] in ["There is no such cell.", "It is not your turn."], "the judge's reason came back (%s)" % refused[0])
			if burst > 0:
				## More moves at once than MpKit.custom_limit lets through (30 a second, 60 at once): none is lost.
				for i in burst:
					world.call(&"play", 99)
				await _until(func() -> bool: return refused.size() >= 1 + burst, "all %d moves of the burst answered" % burst)
				var reasons := ["There is no such cell.", "It is not your turn."]
				var judged := refused.filter(func(r: String) -> bool: return r in reasons)
				_check(judged.size() == refused.size(), "every one reached the judge (%d of %d)" % [judged.size(), refused.size()])
		elif int(rules.get(&"turn")) == slot:
			var before := orders.last_seq()
			world.call(&"play", (rules.get(&"cells") as PackedInt32Array).find(0))
			await _until(func() -> bool: return orders.last_seq() > before, "move %d taken" % (moved + 1))
			moved += 1
			if moved == 1 and MpBoot.user_flag("probe-announce-move"):
				## Says it moved and plays no more: the runner kills this copy now.
				_echo("TURNS MOVED %d" % slot)
				while true:
					await get_tree().process_frame
			if moved == 2 and MpBoot.user_flag("probe-rejoin") and not rejoined:
				rejoined = true
				var cells_before: PackedInt32Array = (rules.get(&"cells") as PackedInt32Array).duplicate()
				var seq_before := orders.last_seq()
				## The new world's MpOrders, as it enters: its caught_up comes with the history, before the world is up.
				var watch := func(node: Node) -> void:
					if node is MpOrders:
						(node as MpOrders).caught_up.connect(
							func(seq: int) -> void: caught.append(seq if not (node as MpOrders).is_replaying() else -1)
						)
				get_tree().node_added.connect(watch)
				if not await _leave_and_join_turns(slot):
					return
				get_tree().node_added.disconnect(watch)
				world = get_tree().current_scene
				orders = world.get_node(^"%Orders") as MpOrders
				orders.rejected.connect(func(_m: StringName, _a: Array, reason: String) -> void: refused.append(reason))
				orders.began.connect(func(_s: Dictionary) -> void: restarts[0] += 1)
				await _until(func() -> bool: return orders.last_seq() >= seq_before, "back: every move came again")
				_check(
					caught.size() == 1 and caught[0] >= seq_before,
					"back: caught_up once, with every move and is_replaying() false (%s, had %d)" % [caught, seq_before]
				)
				var cells_now := world.get(&"rules").get(&"cells") as PackedInt32Array
				var same := true
				for i in cells_before.size():
					same = same and (cells_before[i] == 0 or cells_now[i] == cells_before[i])
				_check(same, "back: the same board (%s, was %s)" % [cells_now, cells_before])
		await get_tree().process_frame
	var rules_end: Object = world.get(&"rules")
	_check(int(rules_end.get(&"winner")) != 0, "the game ended")
	## The server publishes the end from inside its own `applied` (MpOrders.publish): it comes right after the last move.
	var has_end := func() -> bool: return not orders.moves().is_empty() and orders.moves()[-1]["slot"] == 0
	await _until(has_end, "the server's end")
	var last: Dictionary = orders.moves()[-1] if not orders.moves().is_empty() else {}
	var winner := int(rules_end.get(&"winner"))
	_check(
		last.get("slot") == 0 and last.get("name") == &"over" and last.get("args") == [winner],
		"the server's fact came last, with the winner (%s)" % [last]
	)
	_check(restarts[0] == 0, "no move came out of order (began again %d times)" % restarts[0])
	_check(refused.size() == 1 + burst, "only this seat's own refusals reached it (%d)" % refused.size())
	_check(orders.moves().size() == orders.last_seq(), "every move kept here (%d)" % orders.last_seq())
	_echo("TURNS BOARD %s %d %d" % [rules_end.get(&"cells"), rules_end.call(&"hash_value"), orders.last_seq()])


func _turns_world_ready() -> bool:
	var world := get_tree().current_scene
	if world == null or world.name != "World" or world.get_node_or_null(^"%Orders") == null:
		return false
	return (world.get_node(^"%Orders") as MpOrders).start().has("first")


func _leave_and_join_turns(slot: int) -> bool:
	var flow := MpFlow.find_in_tree(self)
	var address := "127.0.0.1:%d" % MpKit.port
	flow.return_to_boot()
	await _until(func() -> bool: return get_tree().current_scene.name == "Boot" and not MpKit.is_networked(), "left to the menu")
	await get_tree().create_timer(0.5).timeout
	_ever_slot = 0
	_check(flow.join_address(address) == OK, "join_address(%s) again" % address)
	if not await _until(func() -> bool: return _networked_slot() and _ever_slot != 0, "the server let the seat back in"):
		return false
	_check(MpKit.local_slot() == slot, "the same seat (%d)" % MpKit.local_slot())
	return await _until(_turns_world_ready, "back in the turn-based world")


## Sports example (examples/sports_2d), the carrier: takes the ball and runs up and down with it. Its own running is
## predicted, so while nothing knocks it its own corrections stay small; a tackle knocks it (the server's word, replayed).
func _carry_the_ball() -> void:
	await _until(_networked_slot, "the carrier got a slot")
	var me := await _pawn(MpKit.local_slot()) as Node2D
	var ball := get_tree().current_scene.get_node_or_null(^"Ball") as Node2D
	if me == null or ball == null:
		_check(false, "the pitch has the carrier and the ball")
		return
	var actor := MpActor.of(me)
	var seconds := float(MpBoot.user_value("probe-seconds", "40"))
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	var free_frames := 0
	var worst := 0.0
	var knocks := 0
	var was_down := false
	var leg_s := 0.0
	var up := true
	while Time.get_ticks_msec() < end:
		await get_tree().physics_frame
		var down := int(me.get(&"stun_ticks")) > 20
		if down and not was_down:
			knocks += 1
		was_down = down
		## Measured while it runs with the ball, nothing knocking it, a second after it first took it (the start aside).
		var free := int(me.get(&"stun_ticks")) == 0 and int(me.get(&"slide_ticks")) == 0
		var holding := int(ball.get(&"holder")) == MpKit.local_slot()
		free_frames = free_frames + 1 if free and holding else 0
		if free_frames > 60:
			worst = maxf(worst, actor.last_correction())
		if int(ball.get(&"holder")) != MpKit.local_slot():
			_steer(me.position, ball.position)
			continue
		leg_s += get_physics_process_delta_time()
		if leg_s > 1.0 or (up and me.position.y < 110.0) or (not up and me.position.y > 430.0):
			leg_s = 0.0
			up = not up
		_steer(me.position, me.position + Vector2(0, -100 if up else 100))
	_steer(Vector2.ZERO, Vector2.ZERO)
	print("METRIC carrier_knocks=%d carrier_free_correction_px=%.2f" % [knocks, worst])
	## At most about two ticks of its running (230 px/s, 3.8 px a tick): a frame the server had to guess (late under
	## jitter) or the pacing's extra or missing one, at a turn; smoothed on screen. The old send was 35 px on average.
	_check(worst < float(MpBoot.user_value("probe-max-correction-px", "8")), "its own running, predicted, is barely corrected (%.2f px)" % worst)


## Sports example, the tackler: chases the carrier it sees on its screen and slides into it. The server checks the
## slide against where this player SAW the carrier (lag compensation), so a slide that touched on this screen wins the
## ball. Its own slide is predicted with its state in the pose's packet: barely corrected.
## `--probe-tackles=N` attempts; `--probe-expect-misses`: the server runs without lag compensation (report only).
func _tackle_the_carrier() -> void:
	await _until(_networked_slot, "the tackler got a slot")
	var me := await _pawn(MpKit.local_slot()) as Node2D
	var carrier := await _pawn(2 if MpKit.local_slot() == 1 else 1) as Node2D
	var ball := get_tree().current_scene.get_node_or_null(^"Ball") as Node2D
	if me == null or carrier == null or ball == null:
		_check(false, "the pitch has both players and the ball")
		return
	var actor := MpActor.of(me)
	var other := MpActor.of(carrier).owner_slot
	await _until(func() -> bool: return int(ball.get(&"holder")) == other, "the carrier took the ball")
	var tries := int(MpBoot.user_value("probe-tackles", "6"))
	var won := 0
	var made := 0
	var worst := 0.0
	var end := Time.get_ticks_msec() + int(float(MpBoot.user_value("probe-seconds", "40")) * 1000.0)
	while made < tries and Time.get_ticks_msec() < end:
		await get_tree().physics_frame
		var holder := int(ball.get(&"holder"))
		if holder == MpKit.local_slot():
			## It has the ball: kick it back toward the carrier's side, then get out of the way.
			Input.action_press(&"ui_accept")
			await get_tree().physics_frame
			await get_tree().physics_frame
			Input.action_release(&"ui_accept")
			await _walk_off(me)
			continue
		if holder != other or int(me.get(&"stun_ticks")) > 0 or int(me.get(&"slide_ticks")) > 0:
			_steer(Vector2.ZERO, Vector2.ZERO)
			continue
		var aim: Vector2 = carrier.position + (MpActor.of(carrier).motion_velocity() as Vector2) * 0.08
		_steer(me.position, aim)
		if me.position.distance_to(carrier.position) > 26.0:
			continue
		made += 1
		_steer(Vector2.ZERO, Vector2.ZERO)
		Input.action_press(&"ui_select")
		var took := false
		for i in 36:
			await get_tree().physics_frame
			if i == 2:
				Input.action_release(&"ui_select")
			if int(me.get(&"slide_ticks")) > 0:
				worst = maxf(worst, actor.last_correction())
			took = took or int(ball.get(&"holder")) != other
		if took:
			won += 1
		await _walk_off(me)
	_steer(Vector2.ZERO, Vector2.ZERO)
	var apart := absf(MpActor.of(ball).draw_delay() - MpActor.of(carrier).draw_delay())
	print("METRIC tackles_won=%d tackles_made=%d slide_correction_px=%.2f ball_delay_s=%.3f carrier_delay_s=%.3f" % [
		won, made, worst, MpActor.of(ball).draw_delay(), MpActor.of(carrier).draw_delay()])
	_check(MpActor.of(ball).draw_delay() > 0.0 and apart < 0.002, "the ball and the carrier are drawn at one moment (shared_timeline, %.4f s apart)" % apart)
	_check(made >= tries, "it slid into the carrier %d times" % made)
	## At most about two ticks of its slide (520 px/s braking, about 6 px a tick on average): a guessed or paced frame,
	## smoothed on screen. With the old send of its state it was 70 px.
	_check(worst < float(MpBoot.user_value("probe-max-correction-px", "12")), "its own slide, predicted, is barely corrected (%.2f px)" % worst)
	if not MpBoot.user_flag("probe-expect-misses"):
		_check(won * 10 >= made * 6, "the slides that touched on its screen won the ball (%d of %d)" % [won, made])


## Presses the arrows that walk from `from` toward `to` (none closer than a few pixels; Vector2.ZERO twice: none).
func _steer(from: Vector2, to: Vector2) -> void:
	var d := to - from
	for pair: Array in [[&"ui_left", &"ui_right", d.x], [&"ui_up", &"ui_down", d.y]]:
		var amount: float = pair[2]
		if amount < -4.0:
			Input.action_press(pair[0])
			Input.action_release(pair[1])
		elif amount > 4.0:
			Input.action_press(pair[1])
			Input.action_release(pair[0])
		else:
			Input.action_release(pair[0])
			Input.action_release(pair[1])


## Walks back toward its own goal for a second, so the carrier takes the ball again.
func _walk_off(me: Node2D) -> void:
	var back := Vector2(160, me.position.y)
	var end := Time.get_ticks_msec() + 1200
	while Time.get_ticks_msec() < end:
		_steer(me.position, back)
		await get_tree().physics_frame
	_steer(Vector2.ZERO, Vector2.ZERO)


func _walk_as_target() -> void:
	await _until(_networked_slot, "the target got a slot")
	var pawn := await _pawn(MpKit.local_slot())
	if pawn == null:
		return
	await get_tree().create_timer(1.0).timeout
	var legs := int(MpBoot.user_value("probe-legs", "8"))
	for i in legs:
		var key := &"ui_down" if i % 2 == 0 else &"ui_up"
		Input.action_press(key)
		await get_tree().create_timer(1.0 if i == 0 else 2.0).timeout
		Input.action_release(key)
	print("METRIC target_hits=%d" % pawn.hits)


## Shoots, with a lead, at another player walking past (as a person aims at what is on the screen). With lag
## compensation the server checks against what this player saw, so the shots hit; `--probe-expect-hits=N` / with
## `--probe-expect-misses` the server runs without it and most shots must miss.
func _shoot_moving_target() -> void:
	await _until(_networked_slot, "the shooter got a slot")
	var me := await _pawn(MpKit.local_slot())
	var target := await _pawn(2 if MpKit.local_slot() == 1 else 1)
	if me == null or target == null:
		return
	## Closer first, so every shot reaches it within its life.
	Input.action_press(&"ui_right")
	await _until(func() -> bool: return absf(target.position.x - me.position.x) < 180.0, "the shooter walked near the target")
	Input.action_release(&"ui_right")
	var start_y: float = target.position.y
	await _until(func() -> bool: return absf(target.position.y - start_y) > 30.0, "the target walks")
	var aimer := _Aimer.new()
	aimer.process_priority = 30000
	add_child(aimer)
	aimer.input = me.get_node("MpInput") as MpInput
	var shots := int(MpBoot.user_value("probe-shots", "4"))
	var hits_before: int = target.hits
	for i in shots:
		## Mid-leg (after it turns, as a person waits for a steady target): its velocity on screen, then lead it.
		var y0: float = target.position.y
		await get_tree().create_timer(0.05).timeout
		var dir0 := signf(target.position.y - y0)
		var last := [target.position.y]
		await _until(func() -> bool:
			var moved: float = target.position.y - float(last[0])
			last[0] = target.position.y
			return absf(moved) > 0.5 and signf(moved) == -dir0, "the target turned (shot %d)" % (i + 1))
		await get_tree().create_timer(0.35).timeout
		var p0: Vector2 = target.position
		await get_tree().create_timer(0.1).timeout
		var velocity: Vector2 = (target.position - p0) / 0.1
		var aim_at: Vector2 = target.position
		for _iter in 3:
			aim_at = target.position + velocity * (me.position.distance_to(aim_at) / 600.0)
		aimer.aim = (aim_at - me.position).normalized()
		print("LAGSHOT me=%s target=%s v=%s aim=%s" % [me.position, target.position, velocity, aimer.aim])
		await get_tree().create_timer(0.05).timeout
		await _tap(&"ui_select")

		await get_tree().create_timer(0.9).timeout
	var hits: int = target.hits - hits_before
	print("METRIC lag_shots=%d lag_hits=%d view_delay_ms=%.0f" % [shots, hits, MpNetClock.view_delay * 1000.0])
	aimer.queue_free()
	if MpBoot.user_flag("probe-expect-misses"):
		_check(hits <= 1, "without lag compensation most led shots miss (%d of %d hit)" % [hits, shots])
	else:
		_check(hits >= int(MpBoot.user_value("probe-expect-hits", str(shots - 1))), "with lag compensation the led shots hit (%d of %d)" % [hits, shots])


## Another process of this PC runs its own private server for a moment: the first one's match must survive it.
func _other_private_server() -> void:
	await _until(func() -> bool: return MpFlow.find_in_tree(self) != null, "the boot scene has a flow")
	var server := MpLocalServer.start_on(get_tree(), 2, {}, false)
	var ready: Array = []
	server.server_ready.connect(func(_a: String, _p: int, _c: Dictionary) -> void: ready.append(true))
	await _until(func() -> bool: return not ready.is_empty(), "a second private server on the same PC listens too")
	server.stop()


func _join_private(right_code: bool) -> void:
	var path := MpBoot.user_value("probe-code-file", "user://probe_code.txt")
	if not await _until(func() -> bool: return FileAccess.file_exists(path), "the host published its code"):
		return
	var parts := FileAccess.get_file_as_string(path).split(" ")
	var code := parts[1] if right_code else "WRONG9"
	var rejected: Array = []
	MpKit.admission_rejected.connect(func(reason: String) -> void: rejected.append(reason))
	await _until(func() -> bool: return MpFlow.find_in_tree(self) != null, "the boot scene has a flow")
	var flow := MpFlow.find_in_tree(self)
	var finished: Array = []
	flow.match_finished.connect(func(result: Dictionary) -> void: finished.append(result))
	flow.join_address("127.0.0.1:%s#%s" % [parts[0], code.to_lower()])
	if not right_code:
		await _until(func() -> bool: return not rejected.is_empty(), "a wrong code is turned away")
		return
	await _until(_networked_slot, "the friend got in with the code (typed in lower case)")
	await _pawn(2)
	await _until(func() -> bool: return not finished.is_empty(), "the friend saw the match end")
	await _until(func() -> bool: return not MpKit.is_networked(), "the friend left the finished match")
	_check(not _server_lost, "the match process closing after the result is no «server lost»")


## Joining an address nobody serves fails cleanly: the failure is reported and the menu still plays solo.
func _check_fail_join() -> void:
	await _until(func() -> bool: return _join_failed or _server_lost, "joining a dead address is reported as failed")
	await _until(func() -> bool: return not MpKit.is_networked(), "after the failure this process is offline again")
	MpFlow.find_in_tree(self).play_solo()
	await _pawn(1)


## A peer the server turns away (full, wrong transport) never gets a slot and ends offline.
func _check_refused() -> void:
	var waited := Time.get_ticks_msec()
	await _until(func() -> bool: return _join_failed or _server_lost or _rejected != "" or Time.get_ticks_msec() - waited > 6000, "the connection ended or timed out")
	_check(not (MpKit.is_networked() and MpKit.has_local_slot()), "the refused peer never got a slot")
	await _until(func() -> bool: return not MpKit.is_networked() or Time.get_ticks_msec() - waited > 15000, "the refused peer ends offline (or still waiting, harmless)")


## Leave to the menu (the Leave button) and come back: a new pawn, the server forgot the old one.
func _leave_and_return() -> void:
	await _until(_networked_slot, "the leaver got a slot")
	var pawn := await _pawn(MpKit.local_slot())
	if pawn == null:
		return
	var flow := MpFlow.find_in_tree(self)
	flow.return_to_boot()
	await _until(func() -> bool: return get_tree().current_scene.name == "Boot" and not MpKit.is_networked(), "Leave goes back to the menu, offline")
	await get_tree().create_timer(1.0).timeout
	flow.join_address("127.0.0.1:%s" % MpBoot.user_value("mp-port", "7777"))
	await _until(_networked_slot, "joining again gets a slot")
	await _pawn(MpKit.local_slot())


## Server side of the leaver: the pawn goes when its player leaves and comes back when it joins again.
func _watch_leave_and_return() -> void:
	await _until(func() -> bool: return MpKit.is_server(), "this process is the server")
	await _pawn(1)
	await _until(func() -> bool: return _in_world("Actors/Pawn_1") == null, "the pawn of a player who left is removed")
	await _pawn(1)


## A private match on this PC, played to the win (the example leaves 2 s after the result). `--probe-finish=`: quit (the match
## closes result_quit_delay_s after the result), leave (with `--stay-after-finish-s=` it is still up past that while the friend
## reads its end screen, and closes once the friend left, long before stay_after_finish_s), again (the host opens a new private
## match while the friend still reads: the finished one gives way), online (again, through an issuer room: MpOnline).
func _finish_host() -> void:
	var mode := MpBoot.user_value("probe-finish", "quit")
	await _until(func() -> bool: return MpFlow.find_in_tree(self) != null, "the boot scene has a flow")
	var flow := MpFlow.find_in_tree(self)
	var online: MpOnline = null
	var server: MpLocalServer = null
	var f := FileAccess.open(MpBoot.user_value("probe-code-file", "user://probe_code.txt"), FileAccess.WRITE)
	if mode == "online":
		online = flow.host_online(2, "Finish room", false)
		var codes: Array = []
		online.room_ready.connect(func(c: String) -> void: codes.append(c))
		if not await _until(func() -> bool: return not codes.is_empty(), "the online room is up"):
			return
		f.store_string(codes[0])
		f.close()
		await _until(func() -> bool: return MpKit.is_networked() and MpKit.has_local_slot(), "the host plays in its own room")
		server = MpLocalServer.running(get_tree())
	else:
		server = MpLocalServer.start_on(get_tree(), 2)
		var info: Array = []
		server.server_ready.connect(func(_address: String, p_port: int, codes: Dictionary) -> void: info.append([p_port, codes[2]]))
		if not await _until(func() -> bool: return not info.is_empty(), "the private match process listens"):
			return
		f.store_string("%d %s" % info[0])
		f.close()
		await _until(_networked_slot, "the host joined its own private match")
	if await _pawn(2) == null:
		return
	var finished: Array = []
	flow.match_finished.connect(func(_result: Dictionary) -> void: finished.append(Time.get_ticks_msec()))
	for i in 3:
		await _tap(&"ui_accept")
		await get_tree().create_timer(0.2).timeout
	if not await _until(func() -> bool: return not finished.is_empty(), "the host won: the match finished"):
		return
	var ended_ms: int = finished[0]
	if mode == "quit":
		await _until(func() -> bool: return not MpKit.is_networked(), "the host left the finished match")
		_check(not _server_lost, "the end is no «server lost» for the host")
		await _until(func() -> bool: return get_tree().root.get_node_or_null("MpLocalServer") == null, "the private server cleaned up")
		return
	await get_tree().create_timer(1.5).timeout
	_check(MpKit.is_networked(), "1.5 s after the result (result_quit_delay_s is 1) the match is still up for its players")
	await _until(func() -> bool: return not MpKit.is_networked(), "the host left on its own (the example's 2 s)")
	_check(not _server_lost and not _server_closed, "the host left by itself: no «server lost», no closed server")
	_check(is_instance_valid(server) and not server.is_queued_for_deletion() and server.is_finished(),
		"its private server is still up (the friend reads the end screen) and says its match finished")
	_check(MpLocalServer.running(get_tree()) == null, "a finished private server is not a running one")
	_check(server.invites().is_empty(), "nobody is invited to a finished match")
	## By id: the server frees itself once its match process is gone.
	var server_id := server.get_instance_id()
	var server_gone := func() -> bool:
		var node := instance_from_id(server_id)
		return node == null or node.is_queued_for_deletion()
	if mode == "leave":
		await _until(server_gone, "the match process closed once the friend left")
		var after_s := float(Time.get_ticks_msec() - ended_ms) / 1000.0
		print("METRIC closed_after_result_s=%.1f" % after_s)
		_check(after_s < 15.0, "it closed when the last player left (%.1f s after the result), not at stay_after_finish_s (30 s)" % after_s)
		return
	if mode == "online":
		_check(online.is_finished() and online.invite_text().is_empty(), "its online room says its match finished and invites nobody")
		_check(MpOnline.running(get_tree()) == online, "it is still this player's room until its match process is gone")
		var online_id := online.get_instance_id()
		var next := flow.host_online(2, "Finish room 2", false)
		_check(next != online, "a new room while the finished one is still up: a new room")
		await _until(func() -> bool:
			var node := instance_from_id(online_id)
			return node == null or node.is_queued_for_deletion(), "the finished room closed")
		await _until(server_gone, "its match process gave way")
		await _until(func() -> bool: return next.is_ready(), "the new room is up")
		_check(MpOnline.running(get_tree()) == next, "the new room is the running one")
		next.stop()
		await _until(func() -> bool: return MpOnline.running(get_tree()) == null and get_tree().get_nodes_in_group(MpLocalServer.GROUP).is_empty(),
			"no room and no private server left")
		return
	var again := MpLocalServer.start_on(get_tree(), 2, {}, false)
	_check(again != server, "a new private match while the finished one is still up: a new server")
	await _until(server_gone, "the finished one gave way")
	await _until(func() -> bool: return again.is_ready(), "the new private match listens")
	_check(MpLocalServer.running(get_tree()) == again, "the new one is the running one")
	again.stop()
	await _until(func() -> bool: return get_tree().get_nodes_in_group(MpLocalServer.GROUP).is_empty(), "no private server left")


## A friend in that match who keeps its end screen up like a game that waits for a click (the example's own leave after the
## result is taken away). leave: still in 4 s after the result, then it leaves on its click; quit / again: it stays until the
## match process closes, which is the normal end (server_closed or a quiet host), never «server lost», back on the menu.
func _finish_friend() -> void:
	var mode := MpBoot.user_value("probe-finish", "quit")
	var path := MpBoot.user_value("probe-code-file", "user://probe_code.txt")
	if not await _until(func() -> bool: return FileAccess.file_exists(path), "the host published its code"):
		return
	var parts := FileAccess.get_file_as_string(path).strip_edges().split(" ")
	await _until(func() -> bool: return MpFlow.find_in_tree(self) != null, "the boot scene has a flow")
	var flow := MpFlow.find_in_tree(self)
	flow.status_changed.connect(func(text: String) -> void: _last_status = text)
	var finished: Array = []
	flow.match_finished.connect(func(_result: Dictionary) -> void: finished.append(Time.get_ticks_msec()))
	if mode == "online":
		_check(await flow.join_online(parts[0]) == OK, "join_online(%s) connects" % parts[0])
	else:
		flow.join_address("127.0.0.1:%s#%s" % [parts[0], parts[1]])
	await _until(_networked_slot, "the friend got in with the code")
	if await _pawn(2) == null:
		return
	var scene := get_tree().current_scene
	var match_node: MpMatch = scene.get_node("Match")
	for link in match_node.finished.get_connections():
		if (link["callable"] as Callable).get_object() == scene:
			match_node.finished.disconnect(link["callable"])
	if not await _until(func() -> bool: return not finished.is_empty(), "the friend saw the match end"):
		return
	var ended_ms: int = finished[0]
	if mode == "leave":
		await get_tree().create_timer(4.0).timeout
		_check(MpKit.is_networked() and not _server_closed and not _server_lost, "4 s after the result its end screen is still in the match")
		flow.leave_match()
	else:
		await _until(func() -> bool: return not MpKit.is_networked(), "the match process closed under the end screen")
		print("METRIC closed_after_result_s=%.1f" % (float(Time.get_ticks_msec() - ended_ms) / 1000.0))
		_check(not _server_lost, "that is the normal end: no «server lost» (%s)" % ("server_closed" if _server_closed else "a quiet host"))
	await _until(func() -> bool: return get_tree().current_scene != null and get_tree().current_scene.name == "Boot", "back on the menu")
	_check(_last_status != flow.server_lost_status and _last_status != flow.host_silent_status, "the menu says nothing was lost (%s)" % _last_status)


## Server (respawner): P1's pawn dies (MpActor.despawn) and the game makes it again in the same frame (MpSlotSpawner.spawn_slot):
## the new pawn enters once the old one is out, named Pawn_1. Once the player walked it, it dies for good and the seat closes
## (close_seat); the player then leaves and the spawner, which forgot the freed pawn, has nothing to free.
func _respawn_pawn() -> void:
	await _until(func() -> bool: return MpKit.is_server(), "this process is the server")
	var pawn := await _pawn(1)
	if pawn == null:
		return
	var spawner := _in_world("Players") as MpSlotSpawner
	await get_tree().create_timer(1.0).timeout
	MpActor.of(pawn).despawn()
	var again := spawner.spawn_slot(1)
	_check(again != null and again != pawn and not again.is_inside_tree() and spawner.pawn_for(1) == again,
		"despawn and spawn_slot in the same frame: a new pawn, waiting for the old one to leave")
	await _until(func() -> bool: return is_instance_valid(again) and again.is_inside_tree(), "the new pawn entered")
	_check(again.name == "Pawn_1" and _in_world("Actors").get_children().filter(func(n: Node) -> bool: return String(n.name).begins_with("Pawn_")).size() == 1,
		"it is Pawn_1, the only pawn (not Pawn_2)")
	var start_x: float = again.position.x
	## Far enough that the client saw it move too before it dies again.
	await _until(func() -> bool: return is_instance_valid(again) and again.position.x > start_x + 150.0, "its player walks the new pawn (server simulated)")
	MpActor.of(again).despawn()
	Mp.gate().close_seat(1)
	await _until(func() -> bool: return spawner.pawn_for(1) == null, "it died for good: the spawner forgot it")
	await _until(func() -> bool: return multiplayer.get_peers().is_empty(), "its player left")
	_check(spawner.pawn_for(1) == null and _in_world("Actors/Pawn_1") == null, "nothing left to free, no new pawn")


## Client (respawned): its pawn is made again by the server; the new one has the same name here, its keys move it, then it is
## gone for good and the player leaves.
func _see_respawn() -> void:
	await _until(_networked_slot, "this client got a slot")
	var first := await _pawn(1)
	if first == null:
		return
	var first_id := first.get_instance_id()
	var news: Array[Node] = []
	await _until(func() -> bool:
		var node := _in_world("Actors/Pawn_1")
		if node and node.get_instance_id() != first_id:
			news.append(node)
		return not news.is_empty(), "the server made a new Pawn_1 (same name here)")
	if news.is_empty():
		return
	var again := news[0]
	_check(_in_world("Actors").get_children().filter(func(n: Node) -> bool: return String(n.name).begins_with("Pawn_")).size() == 1,
		"only one pawn here")
	var start_x: float = again.position.x
	Input.action_press(&"ui_right")
	await _until(func() -> bool: return is_instance_valid(again) and again.position.x > start_x + 30.0, "its keys move the new pawn")
	await _until(func() -> bool: return _in_world("Actors/Pawn_1") == null, "the pawn died for good")
	Input.action_release(&"ui_right")
	await get_tree().create_timer(0.5).timeout
	MpFlow.find_in_tree(self).leave_match()
	await _until(func() -> bool: return not MpKit.is_networked(), "the player left")


## The server goes away: the client is told and lands on the menu.
func _check_server_lost() -> void:
	await _until(_networked_slot, "the client got a slot")
	await _pawn(MpKit.local_slot())
	print("READY for the server to go")
	await _until(func() -> bool: return _server_lost, "the client noticed the server went away")
	await _until(func() -> bool: return get_tree().current_scene != null and get_tree().current_scene.name == "Boot", "and is back on the menu")


## A listen host advertises on the LAN; this client finds it in the boot menu's list and joins from there.
func _browse_lan() -> void:
	var menus: Array[MpBootMenu] = []
	await _until(func() -> bool:
		var found := get_tree().get_nodes_in_group(MpBootMenu.GROUP)
		if not found.is_empty():
			menus.append(found[0])
		return not menus.is_empty(), "the boot menu is up")
	if menus.is_empty():
		return
	var menu := menus[0]
	if not await _until(func() -> bool: return not menu.lan_rooms().is_empty(), "the menu's LAN list shows the host (MpLan)"):
		return
	menu.join_lan_room(0)
	await _until(_networked_slot, "joining from the LAN list gets a slot")
	await _pawn(MpKit.local_slot())


func _flood() -> void:
	await _until(_networked_slot, "the flooding client got a slot")
	var pawn := await _pawn(MpKit.local_slot())
	if pawn == null:
		return
	var net := MpActor.of(pawn)
	for i in 500:
		MpKit.send_custom(&"spam", {"i": i})
		net.to_server(&"recolor")
	print("PASS sent 500 tunnel messages and 500 server calls")


func _watch_flood() -> void:
	await _until(func() -> bool: return MpKit.is_server(), "this process is the server")
	var got: Array[int] = [0]
	MpKit.custom_received.connect(func(_c: StringName, _d: Dictionary, from_peer: int) -> void:
		if from_peer != 1:
			got[0] += 1)
	var pawn := await _pawn(1)
	if pawn == null:
		return
	await _until(func() -> bool: return got[0] > 0, "the first tunnel messages arrived")
	await get_tree().create_timer(2.0).timeout
	print("METRIC tunnel_accepted=%d server_calls_accepted=%d (of 500 each)" % [got[0], pawn.color_index])
	_check(got[0] >= 50 and got[0] <= 60 + 30 * 4, "the tunnel let the burst in and dropped the flood")
	_check(pawn.color_index >= 100 and pawn.color_index <= 120 + 60 * 4, "to_server let the burst in and dropped the flood")


func _pawn(slot: int) -> Node:
	var found: Array[Node] = []
	var ok := await _until(func() -> bool:
		var scene := get_tree().current_scene
		var node := _in_world("Actors/Pawn_%d" % slot) if scene else null
		if node:
			found.append(node)
		return node != null, "P%d exists here" % slot)
	return found[0] if ok else null


## In a match: Mp.leave() goes back to the lobby, and the lobby's Back goes to the game's boot scene.
func _leave_to_boot() -> void:
	await _until(func() -> bool: return Mp.current_match() != null and not Mp.current_match().waiting, "the match runs (every seat loaded)")
	await get_tree().create_timer(0.5).timeout
	Mp.leave()
	var back: Array[MpLobbyScreen] = []
	await _until(func() -> bool:
		if get_tree().current_scene is MpLobbyScreen:
			back.append(get_tree().current_scene)
		return not back.is_empty(), "Mp.leave() took the player back to the lobby")
	if back.is_empty():
		return
	back[0].go_back()
	var boot := MpFlow.find_in_tree(self).boot_path
	await _until(func() -> bool: return get_tree().current_scene != null and get_tree().current_scene.scene_file_path == boot, "the lobby's Back went to the game's boot scene (%s)" % boot)


func _scene_has_button(text: String) -> bool:
	var scene := get_tree().current_scene
	if scene == null:
		return false
	return not scene.find_children("*", "Button", true, false).filter(func(b: Node) -> bool: return (b as Button).text == text).is_empty()


func _keep_pawns() -> void:
	for spawner in get_tree().current_scene.find_children("*", "MpSlotSpawner", true, false):
		spawner.despawn_on_leave = false
		if MpKit.peer_left.is_connected(spawner._on_slot_peer_left):
			MpKit.peer_left.disconnect(spawner._on_slot_peer_left)


func _report_world_later() -> void:
	if _in_world("Actors") == null:
		return
	await get_tree().create_timer(float(MpBoot.user_value("probe-report-after", "1"))).timeout
	var flow := MpFlow.find_in_tree(self)
	if flow == null or _in_world("Actors") == null:
		return
	_check(get_tree().paused, "the world held (paused) until it reported itself loaded")
	flow.report_world_loaded()
	await get_tree().process_frame
	_check(not get_tree().paused or MpKit.gate.is_waiting(), "after its report the world runs, or waits only for others")


## A node of the world by its path: under the MpWorld when the world has one, under the scene otherwise.
func _in_world(path: String) -> Node:
	var scene := get_tree().current_scene
	if scene == null:
		return null
	var world := MpWorld.of(scene)
	return world.get_node_or_null(path) if world else scene.get_node_or_null(path)


func _networked_slot() -> bool:
	return MpKit.is_networked() and not MpKit.is_server() and MpKit.has_local_slot()


func _state() -> MpState:
	var state := MpState.of(get_tree().current_scene)
	if state == null and _empty_state == null:
		_empty_state = MpState.new()
	return state if state else _empty_state


func _tap(action: StringName) -> void:
	Input.action_press(action)
	for i in 3:
		await get_tree().physics_frame
	Input.action_release(action)


func _until(cond: Callable, what: String) -> bool:
	var end := Time.get_ticks_msec() + int(step_timeout_s * 1000.0)
	while Time.get_ticks_msec() < end:
		if get_tree().current_scene != null and cond.call():
			_check(true, what)
			return true
		await get_tree().process_frame
	_check(false, what)
	return false


func _check(ok: bool, what: String) -> void:
	_echo(("PASS " if ok else "FAIL ") + what)
	if not ok:
		_fails += 1


## Prints `line`, and appends it to `--probe-copy-file` when given.
func _echo(line: String) -> void:
	print(line)
	var copy := MpBoot.user_value("probe-copy-file", "")
	if copy.is_empty():
		return
	var f := FileAccess.open(copy, FileAccess.READ_WRITE if FileAccess.file_exists(copy) else FileAccess.WRITE)
	if f:
		f.seek_end()
		f.store_line(line)
		f.close()


## Holds the owner's aim after the player script set it from the mouse (runs later in the frame).
class _Aimer extends Node:
	var input: MpInput
	var aim: Vector2 = Vector2.RIGHT

	func _process(_delta: float) -> void:
		if input:
			input.set_value(&"aim", aim)


class _Sampler extends Node:
	var target: Node2D
	var xs := PackedFloat64Array()
	var ys := PackedFloat64Array()
	var ts := PackedInt64Array()
	## MpActor.motion_velocity each frame.
	var velocities := PackedVector2Array()

	func _process(_delta: float) -> void:
		if not is_instance_valid(target):
			return
		xs.append(target.position.x)
		ys.append(target.position.y)
		ts.append(Time.get_ticks_usec())
		var net := MpActor.of(target)
		velocities.append(net.motion_velocity() if net else Vector2.ZERO)
