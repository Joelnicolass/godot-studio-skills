# MpKit changelog

Versions before 0.19.0 are in the kit repo's git history (the "MpKit 0.x.y: …" commits).

## 0.30.2

- **The Docker image and `fly.toml` start from Godot 4.8** (they said 4.7.2). `deploy/fly.sh` still takes the version from the `godot` in your PATH or from `--godot`.
- **Guide:** exporting with Godot 4.8 keeps the resources' `Packed*Array`s, which 4.7.2 emptied. The object leaked at exit by a script loaded on a thread is still there in 4.8.

What to update: nothing, if your game is on Godot 4.8. If it stays on 4.7, say so: `--godot 4.7.2` to `fly.sh` (each run writes a version into `fly.toml`: the one you pass, or the one of the `godot` in your PATH), or `--build-arg GODOT_VERSION=4.7.2` if you build the image by hand. `MpKit.VERSION` moves to 0.30.2, so server and clients must run the same build.

## 0.30.1

- **`Mp.player(slot)` works in a world with no `MpWorld`:** one you built yourself with an `MpSlotSpawner`, like the `arena_2d` example, gave null for every seat. It now asks the scene's `MpSlotSpawner`s. With an `MpWorld` nothing changes.

What to update: nothing in your project. `MpKit.VERSION` moves to 0.30.1, so server and clients must run the same build.

## 0.30.0

- **`MpOrders.publish(name, args)`:** the server adds what no seat sent (the dice it threw, what a monster did, the result of a move). No judge: every peer gets it in order as `applied(seq, 0, name, args)` (slot 0 is the server), it stays in the history for a peer that loads late or comes back, and `state_hash` checks it like any move. A game asked for it.
- **`MpOrders.server_only`:** on, only the server adds to it (`publish`, `submit_as`): a log of facts apart from the seats' moves. A seat's `submit`, the host's too, comes back as `rejected` with `MpOrders.SERVER_ONLY` and never reaches the judge.
- **What is asked while a move is being applied waits for it:** `publish`, `submit_as` and `begin` called from your `applied` handler or your judge run once that move went out to every peer, in the order they were asked. Before, a `submit_as` from `applied` went out before the move that caused it, and a client asked for every move again. A handler that always asks for another stops after `MpOrders.CHAIN_MAX` (1000) in a row, with an error.
- **The HUD's texts translate:** `MpStartButton`, `MpWaitingLabel` and `MpInviteLabel` pass their `text_format` through your translations (`atr`), and `MpWorld` writes "Leave" in the button's Text, where you can change it in the inspector (Godot translates it like any Button's).
- **Example:** `turns_2d` publishes the end of each game from its own `applied` and keeps the score with it; the score travels with the next game's `begin`. `mpkit_lab/run/turns.sh` checks that the end comes right after the last move on the client, with no resync.

What to update: nothing in your project. If you published facts with a second `MpOrders` and a judge that only took them while a flag of yours was on, use `publish` on an `MpOrders` with `server_only`. An `MpWorld` already in your scenes keeps its Leave button with empty Text ("Leave" at run time): write your text there if you want another. `MpKit.VERSION` moves to 0.30.0, so server and clients must run the same build.

## 0.29.0

- **A client that sends too fast loses nothing:** past `custom_limit` (30 a second, 60 at once), `send_custom` keeps its messages on the client and sends them in order as soon as it may. Before, the server dropped them without a word, and with `MpOrders` a dropped move left the client waiting for ever (neither `applied` nor `rejected`). Albores found it with bots on clients.
- **`MpKit.custom_refused(channel, data, reason)`:** on the client that sent it, a message that never reached `custom_received`: `CUSTOM_TOO_BIG` (over `custom_max_bytes`), `CUSTOM_NO_SEAT` (sent before `slot_assigned`) or `CUSTOM_RATE_LIMITED` (more than 256 waiting, or the server got them bunched up anyway). The server tells the client a few a second at most. `MpOrders` turns it into `rejected(name, args, reason)`: every `submit` ends in `applied` or `rejected`.
- **`MpOrders.caught_up(seq)`:** a client has every move the server had for it (after loading, coming back or `resync()`) and `is_replaying()` is false again. Albores asked for it.
- **No more `Unable to send packet on channel 0, max channels: 0` on the server:** when MpKit cut a peer (turned away, its seat taken back by its player) the server kept sending to it while ENet closed the connection. It now cuts through `SceneMultiplayer`, which stops at once; `peer_disconnected` and `peer_left` still come, now. The room server too.
- **Nor when two clients leave in the same tick** (everyone quits when a match ends): the server told the second one that the first had left while ENet was closing it. MpKit's server and the lobby now run with `server_relay` off: a client only talks to the server, as through the relay already. A client can no longer send an RPC to another client through the server (no MpKit pattern did).
- **Long rooms on a player's PC** (private or online): the match takes `rejoin_grace_s` from the game's `MpFlow` (it was always 60 s), waits for the seats as long as `load_timeout_s` says when that is longer than 60 s, and runs as long as the new `MpFlow.match_max_s` says (2 h by default, as before; 0 = no limit; `--match-max-s=`). Before, a 6 h room closed at 2 h. `MpLobbyConfig.match_max_s` = 0 is no limit too. Albores asked for it.
- **`--seat-log` on a dedicated that runs one match after another** printed each line once per match that came before: its handlers now go with their `MpMatch`.
- **Lab:** `tests/test_custom_pacing.gd` (a real server and clients in one process: 150 messages at once all arrive in order, what the server refuses comes back, a cut peer gets nothing more, two clients that leave at once get nothing sent to them); `run/turns.sh` sends 80 moves at once from the client (all reach the judge) and checks `caught_up` after coming back.

What to update: nothing in your project. If you spaced out your client's messages by hand, you can drop it; if you waited for the end of the history with `call_deferred`, `caught_up` says it. A game that kicks peers itself should use `MpKit.reject_peer`. If a client of yours sent `rpc()` to the other clients, send it to the server and have the server hand it out (`to_all`, `broadcast_custom`). `MpKit.VERSION` moves to 0.29.0, so server and clients must run the same build.

## 0.28.0

- **Trying online on your PC:** `bash addons/mp_kit/deploy/online_local.sh <game_id> [max_players]` brings up a local issuer and relay for your game (fresh keys and secret on every run, nothing written to the project) and prints how to open each copy. It replaces the scripts El Eternauta and the insults site had of their own.
- **`?issuer=` in the web build:** `?issuer=http://127.0.0.1:8891` in the page's address does what `--issuer-url=` does on desktop, to test with the local issuer. It only takes a local address (localhost, 127.0.0.1, [::1]): a page on the internet cannot point the game at another server. Intervendoom did it on its own.
- **The seats' log:** `--seat-log` on the server (or `MpMatch.log_seats`) writes one line per event: "MpKit seats: seat 2 in", "seat 2 loaded (1/2)", "match started (all_loaded)", "seat 2 away", "seat 2 back", "seat 3 abandoned (grace_over)", "seat 3 closed", "peer N turned away (match_started)". Sacrifice had it (`SeatPresence`).
- **Back in the LAN seat after closing the game:** with `MpFlow.remember_seats` (or `--remember-seats`) the client keeps its seat's credential in `user://` and comes back to it even after the game was closed, within the grace. Off by default; two copies on one PC, each with its own `--seat-file=`. Albores asked for it.
- **Lab:** `run/remember.sh` (a killed client, one with no credential turned away, one with its file back in its seat, and the host's seat log) and `run/local_online.sh` (the local script, no Godot).
- **Docs:** the shape of `version`, `kit` and `session` for the issuer (issuer/README.md).

What to update: nothing in your project; everything new is off by default. If your game had its own script for a local issuer, you can swap it for `deploy/online_local.sh`. `MpKit.VERSION` moves to 0.28.0, so server and clients must run the same build.

## 0.27.0

- **`MpSeatState`: what only one seat sees** (its hand of cards, its ammo, its secret goal), next to `MpState`'s public values. The server writes `set_value(slot, key, value)` and only that seat's machine gets it (`changed`, `watch`), again when it loads late or comes back. It belongs to the seat, not to the player: whoever takes it later (a late player, a bot) finds it there. El Eternauta asked for it (its `PrivateChannel`).
- **`MpSeatBots`: bots in the free seats.** It puts your `bot_scene` in every seat nobody holds when the match starts or one is abandoned, takes it off (letting go of its keys) when a player takes the seat, and never comes back to a closed seat. It hands the bot its `slot`, the seat's `pawn` and `input`. Solo, it fills the other seats. El Eternauta (`SquadBots`) and Intervendoom (`bot_filler`) asked for it.
- **`MpOrders.of(node)`** finds it from anywhere.
- **The `cards_2d` example:** high card for three, with no pawns, with `MpOrders`, `MpSeatState` and `MpSeatBots`. `mpkit_lab/run/cards.sh` plays it over the network: the host starts alone with bots, a client joins late, takes a bot's seat with the hand it had, leaves and comes back.
- **`bots_2d`** puts its bots with `MpSeatBots` (`bot.tscn`) instead of its own code.
- **Guide:** §7.12 (`MpSeatState`), "Bots in the free seats" with `MpSeatBots` (§7.5), and `--start-seats` on a listen host does not count the host's seat.

What to update: nothing in your project. If your game fills seats with bots by hand, you can swap that for an `MpSeatBots`. `MpKit.VERSION` moves to 0.27.0, so server and clients must run the same build.

## 0.26.0

- **`MpOrders`: the moves of a game with no pawns** (by turns, of cards, on a board, an RTS's orders). One node in the world:
  - a seat sends `submit(name, args)`;
  - the server asks your `judge` and numbers the moves it takes;
  - every peer gets `applied(seq, slot, name, args)` in the same order, the server too, and a refusal reaches only the seat that sent it (`rejected`).
  - `begin(start)` starts the match with your seed.
  - A peer that loads late, comes back or asks for `resync()` gets `began` and every move again (`is_replaying()`), in parts that fit through the relay.
  - With `state_hash`, each move carries the server's hash and a peer that differs gets `desynced(seq)`.
  - Solo and on the host it all runs at once; a bot moves from the server with `submit_as`.
- **The `turns_2d` example:** three in a row by turns with no pawns, with `MpOrders`. `mpkit_lab/run/turns.sh` plays it over the network: a host and a client that leaves mid-match, comes back and plays on.
- **An `MpWorld` with no Player Scene is a game with no pawns.** It no longer warns, no seat gets a pawn and the server still knows when each client has loaded (`client_world_ready`).
- **`MpKit.slot_of_sender(from_peer)`:** the seat that sent a tunnel message, the same solo, on the host and on a client. `slot_for_peer(1)` gives 0 when playing solo.
- **`broadcast_custom` from a `custom_received` handler** is no longer lost in silence: it goes out right after the message being handled, in the order asked. The same channel with the same data (an echo) is dropped with a warning, and a chain that never ends stops at 256 (`CUSTOM_CHAIN_MAX`).
- **A channel not in `custom_channels`** warns once instead of being lost without a word.
- **`Mp.player(slot)` and `pawn_for(slot)` on a client** find the pawn the server made; they used to give null.
- **Lag compensation** also moves the bodies and areas under the actor (a hurtbox `Area3D`), not only the actor.
- **A refused join shows in the log** of the server and of the client, with its reason.
- **`MpWorld` warns in the editor** when it is the scene's root: there it builds 2D pieces and cannot place players.
- **Example export presets:** they leave out the kit's examples, tests, deploy files and editor tools.
- **Guide:**
  - what cost other games the most, up front;
  - turn-based games (§7.9);
  - what reaches a peer that loads late or comes back (§7.10);
  - the tunnel and its caps (§7.11);
  - two windows with no clicks and the gate's flags (§8);
  - the Godot 4.7.2 bug that empties `Packed*Array`s on export, and an iframe's origin (§11);
  - what surprises about the issuer (§10).

What to update: nothing in your project. If your game did a `broadcast_custom` from `custom_received` and counted on it being ignored, it now goes out. `MpKit.VERSION` moves to 0.26.0, so server and clients must run the same build.

## 0.25.2

- **Its own icons in the editor:** every node and resource of the kit has one, in the kit's colour: they show in the scene tree, in "Add Node" and in the FileSystem.

What to update: nothing in your project. `MpKit.VERSION` goes to 0.25.2, so server and clients must run the same build.

## 0.25.1

- **The wizard generates unique names (`%`) instead of `$` paths.** `Setup game...` writes the player script with `%MpActor`, `%MpInput` and `%Visual`, and marks those nodes as unique names in the scene (`unique_name_in_owner`). `examples/minimal_2d` stays what it generates. **MpKit: New session flow...** writes `res://autoloads/session_flow.tscn` (plus its `.gd`) instead of `res://glue/`, and the kit's example paths (`main/boot.tscn`, `levels/<level>/<level>.tscn`) follow the one-folder-per-subject layout. `examples/bots_2d`: the bot no longer looks for the `MpInput` in its parent; `world.gd`, which creates it, hands it over, and keeps its own registry of pawn to bot.

What to update: nothing in your project. `MpKit.VERSION` goes to 0.25.1, so server and clients must run the same build.

## 0.25.0

- **One timeline.** `MpActor › Smoothing › shared_timeline`: every `BUFFERED` actor with it on is drawn at the same moment of the server, at the largest adaptive delay any of them needs (it rises and falls gently, as one actor's own does). Before, each actor worked out its own, and the ball could show a tick apart from the feet that touch it. Off by default. Asked for by futbolito-match.
- **No guessing.** `MpActor › Smoothing › max_extrapolate_s` (0.1 s, as before): past the newest state, how long a proxy goes on along its motion before it waits. At 0 it waits at once.
- `MpActor.draw_delay()`: how far in the past a proxy is drawn now.
- **The room list from the start.** A call to the issuer (`MpFlow.online_rooms()`, `host_online()`, `join_online()`) made from the boot scene's `_ready` never left: the kit added its `HTTPRequest` to the root while the root was still setting up its children, and it failed with `ERR_UNCONFIGURED`. Now it adds it on the next frame and waits for it to be ready. Found by futbolito-match.
- **GUIDE §7.8, "Without prediction: everything on one timeline"**: when it suits a ball game (the ping felt as key lag, with no jumps), how to set it up, and the key-to-screen lag measured at 80 ms each way with 2 % loss: 290 ms with a fixed 0.1 s buffer, 235 ms adaptive and 200 ms with no buffer. Without prediction the server applies the newest keys: there is no key queue to shorten.
- `examples/sports_2d`: the ball and the players with `shared_timeline`. Its player also works with prediction off (the server runs the same `mp_move` in `_physics_process`): turn it off in the inspector, save the scene, and it is §7.8's "Without prediction" case.
- **Tests:** 157 in the kit (the example's player without prediction runs and slides; two sharing proxies are drawn at the same delay, the one that covers the slower; one that does not share keeps its own; with `max_extrapolate_s` at 0 it waits at the newest state). `mpkit_lab/probe/issuer_at_ready.tscn` (in `all.sh`) calls the issuer from the boot scene's `_ready`, against a local stand-in issuer. `mpkit_lab/run/sports.sh` checks over the network that the ball and the carrier are drawn at the same moment (0 s apart), and now asks that its own running and slide be corrected less than two ticks of their step (more runs showed 5.4 px running and 9 px sliding: a frame the server had to guess, at a turn).

What to update: nothing; what is new is off by default. `MpKit.VERSION` goes to 0.25.0, so server and clients must run the same build.

## 0.24.0

- **Prediction is no longer corrected on every action.** In an `MpActor` with prediction, each `sync_extra` value that was not a pose or a velocity (a dash or slide counter, a stun, the direction) was sent when it changed, in another packet than the pose. The reconciliation went back to the server's pose and replayed the keys from another tick's state. Measured with a dash counted in `sync_extra`, at 40 ms with jitter: 35 px of correction on average (peaks of 133 px) over ENet and over WebSocket. Now, with prediction, all of `sync_extra` travels with the pose on every send, and the correction drops to 0.5-1.3 px. Found by futbolito-match: its slides looked late and its player was corrected all the time.
- **A real-time sports game.** New example `examples/sports_2d/`: two against two, with a server ball drawn `BUFFERED` and, on its carrier's own screen, at its feet. Running and sliding are predicted, with their state in `sync_extra`. A tackle is judged against where the slider saw the rival (`seen_position_of`), and the match starts once everyone is in. The GUIDE adds §7.8, with the case, the seven rules and what to do with a central engine.
- **Tests:** 154 in the kit:
  - with prediction, `sync_extra` rides with the pose, and an old scene no longer matches (it warns);
  - the example saved for prediction;
  - a solo match with a slide, a dribble, a kick and a goal.
- **Lab:** `mpkit_lab/run/sports.sh` plays the example with a dedicated server and two clients, at 40 ms each way with jitter, over ENet and over WebSocket:
  - the slides that touched on the slider's screen win the ball 6 out of 6 with lag compensation, and between 0 and 3 out of 6 without it;
  - its own running and slide are corrected less than one tick of their step (4 to 6 px). With the old send, its own slide was corrected 70 px.

What to update: open in the editor each scene with an `MpActor` with prediction and `sync_extra`, and save it (MpKit warns while playing: "its saved MpSync is out of date"). Until you save it, it still sends those values apart. What is sent changes, so `MpKit.VERSION` goes to 0.24.0: server and clients must run the same build.

## 0.23.0

- **Removing a connected player's pawn leaves no errors.** Until now, after `MpActor.despawn()` the server logged, per pawn, `Node not found: ".../Pawn_N/MpInput"`, `Failed to get cached node` and `Invalid packet received`. Those were the keys the client sent before it heard the pawn was gone. A host run with `--fail-on-error` (a CI, a test harness) stopped there, and the editor's debugger showed them in red each time a player died. Now `MpInput`'s input frames and `MpActor.to_server` calls travel through `MpKit`, which is always there, with a key per node (`MpKit.route_key`: its path, the same on every peer). What arrives for a node that is gone (it died) or not there yet is dropped without a word. Asked for by El Eternauta: its RFC-020A playtest runs with `--fail-on-error`.
- **Nothing changes for your game:** `to_server`, `MpInput` and how you read it stay the same, and so do who may call (`callers`), the size cap and the call limit.
- **Protocol change:** the internal RPCs `MpInput.rpc_frames` / `rpc_slack` and `MpActor.rpc_server_call` / `rpc_server_call_seen` become `MpKit.rpc_input_frames`, `rpc_input_slack` and `rpc_actor_call`. A 0.22 build and a 0.23 build do not understand each other.
- **Tests:** 151 of the kit (`test_routes.gd`: each `MpInput` and `MpActor` takes its key as it enters and gives it back as it leaves; a frame, a call or a pacing word for a pawn that is gone is dropped with no error; a pawn made again with the same name takes the same key). `mpkit_lab/run/arena.sh respawn` now removes the pawn while its player presses keys and demands zero `Node not found` on the server and the client. All of `arena.sh` passes over ENet, and `dedicated`, `respawn`, `lag` and `flood` over WebSocket and the relay; so do `rooms.sh` (public, rejoin, abandon), `private.sh`, `finish.sh`, `online.sh`, `late.sh` and `session.sh`.

What to update: `MpKit.VERSION` goes to 0.23.0, so the server and the clients must run the same build. If your game called `rpc_server_call` or `rpc_frames` by hand (they were not documented), use `to_server` and `MpInput`.

## 0.22.1

- **A pawn your game frees is forgotten.** Until now, after `MpActor.despawn()` (it died) the `MpSlotSpawner` kept the freed pawn. `pawn_for(slot)` and `spawn_slot(slot)` failed on the server (`Trying to return a previously freed instance`), and so did that player leaving (`despawn_on_leave`). Now `pawn_for` gives `null`, `spawn_slot` makes a new one and a player who leaves leaves nothing to free. A pawn that comes back in the same frame it died enters as soon as the old one is out (from the next frame) and keeps the name `Pawn_<slot>` on every peer; before, it came out `Pawn_3`. Found by El Eternauta: its dead player keeps watching and then leaves.
- **Tests:** 148 of the kit (4 new in `test_slot_spawner.gd`; the 3 that touch the freed pawn fail with the 0.22.0 spawner). `mpkit_lab/run/arena.sh respawn`: a dedicated removes P1's pawn and makes it again in the same frame; the client sees the new `Pawn_1` and moves it; then it dies for good, the seat closes and the player leaves, with no errors. It passes over ENet, WebSocket and the relay; `dedicated`, `keeppawn`, `latejoin` and `late.sh` are still green.

What to update: nothing. `MpKit.VERSION` goes to 0.22.1, so the server and the clients must run the same build.

## 0.22.0

- **A seat that closes.** `Mp.gate().close_seat(slot)` (server): nobody sits in that seat again this match. Not a newcomer (`late_join`), not a bot of yours (`vacant_slots()` no longer gives it), not its own player once it left: it is turned away with `seat_closed`, and the flow shows it with `seat_closed_status`. Call it when the seat's pawn is out of the match for good (it died, it escaped) and your game removed it. Its player, while still connected, stays: your game decides what it sees (a spectator camera, its end screen). When it leaves, the seat is abandoned at once (`player_abandoned`, reason `seat_closed`): there is no grace to wait for. Before the start, the match stops waiting for it. An online or private room stops handing it out (`closed_slots()`), and `held_slots()` no longer counts it. New signal `seat_closed(slot)`. Asked for by El Eternauta: a player who died or escaped does not come back into a seat with no pawn.
- **Ending is not "lost the server".** When the server goes away after the match ended (`MpMatch.finish`), the client no longer gets `MpKit.server_lost`: it gets the new signal `MpKit.server_closed`, and the `MpFlow` goes back to the lobby or the menu without the "Lost the server" status. The same if, after the end, the host goes quiet until `host_silent_timeout_s`. `server_lost` is kept for a real drop, with the match on.
- **The end screen waits for the player.** New knob `stay_after_finish_s` on the `MpFlow` (new **Match end** group, `--stay-after-finish-s=`), 0 by default. Above 0, a finished match on the host's PC (private or online, `MpLocalServer`) stays up while its players are still in it: they read your end screen and leave on a click (`leave_match()`, `MpLeaveButton`). The process closes once the last one left, never before `result_quit_delay_s` and at most after `stay_after_finish_s`. At 0, as before: it closes `result_quit_delay_s` (3 s) after the result and whoever is still in goes back to the lobby or the menu. A room server's match takes it from its `MpLobbyConfig.stay_after_finish_s` (in `agent_fields`). Asked for by El Eternauta: its end screen stays until the player clicks.
- **A finished match still up is not the running one.** `MpLocalServer.running()` no longer gives it back, `is_finished()` says it ended and `invites()` is empty. `MpLocalServer.start_on()` and `MpFlow.host_online()` close it and open a new one; whoever was still reading goes back to the menu without "lost the server". The online room hands out no more seats (`MpOnline.is_finished()`) and closes on the issuer once its match process is gone. `MpMatchLauncher.is_finished(id)`.
- **Tests:** 144 of the kit:
  - `close_seat`: the player stays until it leaves and is turned away after; the seat is never free again with late join; with a ticket; before the start; in the next match.
  - `server_closed` against `server_lost`.
  - `stay_after_finish_s` travels to the match.

  `mpkit_lab/run/finish.sh`: a friend with its end screen, in four modes (`quit`, `leave`, `again`, `online`). It passes over ENet; `quit`, `leave` and `again` over WebSocket and the relay too; `online` through the run's issuer and relay. `private.sh`, `online.sh`, `late.sh`, `rooms.sh public`, `session.sh lost` and `arena.sh latejoin` are still green.

What to update: `MpKit.VERSION` goes to 0.22.0, so the server and the clients must run the same build. If your game listened to `MpKit.server_lost` to know the match ended, listen to `MpMatch.finished` (or `MpKit.server_closed`). For an end screen that waits for the click, set `stay_after_finish_s` (for instance 120) and call `leave_match()` from your button.

## 0.21.0

- **A lobby you walk.** New knob `pause_while_waiting` on the `MpFlow` (**Match start** group, `--pause-while-waiting=false`), on by default. Off, nobody pauses while the match waits for its seats: the players who loaded move their pawn, predicted, as after the start, while the others come in. The gate does not change: it counts the loads (with `world_reports_loaded` too), starts on `all_loaded`, Start now or `load_timeout_s`, and whoever comes in while it waits sits and walks. Asked for by El Eternauta: its shelter, with a map on a lectern, is walked while the others come in.
- **What the game does:** hold its own systems (the day clock, the threats, the bots) until the start, with `MpMatch.waiting`, `waiting_changed` (every peer) and `all_loaded` (the server). Explained in [GUIDE 7.5](GUIDE.md#75-start-and-end-mpmatch), "A lobby you walk".
- **It travels to each match:** a match on the host's PC (private or online) takes it from the game's `MpFlow`; a room server's match, from its `MpLobbyConfig` (`pause_while_waiting`, in `agent_fields`). `MpMatchGate.pause_while_waiting`; `pause_clients` only counts with the pause on.
- **Tests:** 136 of the kit (the gate without the pause: it waits, starts by load, by the host and by time, solo; a client pauses only if the server asks; the knob travels to the match). `mpkit_lab/run/arena.sh lobbywalk`: a dedicated that waits for two seats without the pause, the first walks predicted while it waits, the second comes in and it starts; and the control with the pause. It passes over ENet, WebSocket and the relay.

What to update: nothing. For a lobby you walk, turn `pause_while_waiting` off and hold what belongs to the match until `MpMatch.all_loaded`.

## 0.20.1

- **The host starts its match only if the game asks for it.** New knob `host_can_start` on the `MpFlow` (**Match start** group, `--host-can-start=true`), off by default. On, the player who opened a match on its PC (private or online, slot 1) sees **Start now** and starts it with whoever loaded. In 0.19.0 and 0.20.0 that was always on; now, by default, a match on the host's PC starts as in 0.18: once every seat loaded or the load time passed. With `start_on_timeout` off turn `host_can_start` on too: otherwise nobody starts a match a seat never comes to. A listen host (Host LAN, a browser that hosts) may start as it always could.
- **Example** `examples/bots_2d/`: a match that waits in the world until the host starts it (`start_on_timeout` off, `host_can_start`), with a bot in every free seat (`world.gd`, `bot.gd`: it presses the player's keys with `MpInput.bot_press`) and players who come in late and take a bot's place (`late_join`). It uses `minimal_2d`'s player. `tests/test_examples.gd` plays it.
- **Issuer: a seat the host lets go is free at once.** If a player dropped and its grace ended before its issuer reservation ran out (2 × `ISSUER_TOKEN_TTL_S`, 2 minutes from its join), a late player got `room_full` though the host already reported that seat free. Now, when the host stops reporting it in `held`, its reservation is let go too. A host with no `held` (MpKit 0.19 or older) stays as before. Found by El Eternauta.
- **Tests:** 133 kit tests, 31 issuer tests.

What to update: if you used 0.19's or 0.20's host start in a match on the host's PC, turn `host_can_start` on in the `MpFlow`.

## 0.20.0

- **Each player has its seat in an online room.** The ticket the issuer gives a player on joining is its own. While it is in the match or away within the grace, the issuer gives that seat to nobody else: not from the list, not with the room's code, not to a late player. The host tells the issuer in each heartbeat (`held`). Back comes the same game (the kit remembers the ticket), the same game reopened on the same PC (the issuer knows the install), or whoever shows the ticket: `MpIssuer.seat_ticket(code)` and `MpFlow.join_online(code, ticket)`. Past the grace the seat is free (with `late_join`) or closed.
- **Issuer:** `PUT /v1/rooms/:code` takes `held` (optional) and `POST /v1/rooms/:code/join` takes `ticket` (new refusal: `bad_ticket`). The hold needs the new issuer deployed; with the previous issuer the kit works as in 0.19.
- **Tests:** 132 kit tests, 30 issuer tests; `mpkit_lab/run/late.sh` part 3.

## 0.19.0

- **Explicit start:** `start_on_timeout` (`MpFlow`, `MpLobbyConfig`, `--start-on-timeout=false`). Off, the match never starts by time: it waits for everyone, or for the host to start it.
- **Late join with a ticket:** `late_join` works in a match on the host's PC too (private or online). The newcomer takes its ticket's seat and the gate emits `joined_late(slot)`. An online room with late join stays listed while it has free seats.
- **Bots in the free seats:** `Mp.gate().vacant_slots()` says which seats nobody holds. `MpInput.bot_press` / `bot_release` / `bot_release_all` / `bot_set_value` are a bot's keys on the server (and solo), read like a player's: the same `mp_move`. `MpInput.has_player()` says whether a player plays that seat. Whoever takes the seat keeps the pawn as it is.
- **MpRelayPeer** drops the queued packets of a peer that left or that the host closed: `!connected_peers.has(sender)` no longer shows in the log.
- **Tests:** 130; new e2e `mpkit_lab/run/late.sh`.

## Behavior changes (0.19.0 and 0.20.0)

What is new is optional and comes off (`start_on_timeout` on, `late_join` and `host_can_start` off). This, though, changed for everyone; they are fixes:

- **A valid ticket no longer expires.** Before, the ticket of a seat nobody took expired `ticket_ttl_s` (60 s) after the match was made, and whoever came heard `rejected`. Now the gate decides: `match_started` if the match started without late join, or it comes in with late join. `rejected` is left for a ticket that is no seat at all. `ticket_ttl_s` only ends a match nobody ever came into.
- **Without late join, an online room leaves the list when it starts.** The issuer hands out no more seats (`room_full`); before, the room stayed listed and whoever came in was turned away. In a browser that hosts, seats away within their grace count as taken.
- **A player's seat in its grace is not handed to someone else.** Before, past the issuer's reservation (2 minutes), another player could get a dropped player's ticket, come in as if coming back, and keep its pawn and data. With the 0.20.0 issuer it never happens (see 0.20.0).
- **Network: every player needs the same MpKit version.** 0.19.0 changed the start gate's RPCs (`rpc_state`, `rpc_start`): a build with MpKit 0.18 does not play with one with 0.19 or newer. The issuer compares the game's version, not the kit's, so when you update MpKit raise **Project Settings › Application › Config › Version**: two different builds never meet in an online room. On LAN there is no such check: update every copy together.
