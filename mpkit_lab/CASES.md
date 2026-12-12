# MpKit: the case matrix

Every case of the framework and the test that covers it. `run/all.sh` runs everything automatic (an hour with a shared queue); `run/all.sh --quick`, one of each kind over ENet (a few minutes); `run/play.sh` shows it in windows.
Transports: what is marked **T** runs over ENet, WebSocket and the relay (`TRANSPORT=enet|ws|relay`); **TLS** also over `wss://` (`TLS=1`).

## Session

| Case | Test |
|---|---|
| Play solo, no network | `--probe=solo` (all.sh) |
| The minimal example (`examples/minimal_2d`, what the wizard writes) over the network: dedicated + a client that moves and scores, and `Mp.player(Mp.me())` on the client is its pawn | `minimal.sh`; that it stays the wizard's: `tests/test_examples.gd` |
| The turn-based example (`examples/turns_2d`, `MpOrders`, no pawns) over the network: a host and a client play to the end; each gets only its own refusal; the client sends 80 moves at once (more than the tunnel's 30 a second) and every one reaches the judge; the client leaves after its second move, comes back, gets every move and `caught_up` once, and plays on; the server publishes the end of the game (`publish`) and the client gets it right after the last move, with no resync; both end with the same board, hash and number of moves | `turns.sh`; solo: `tests/test_examples.gd`; `MpOrders` and the tunnel: `tests/test_orders.gd`, `tests/test_custom_tunnel.gd` |
| The tunnel between a real server and client (ENet, one process): 150 messages at once all arrive, in order; what the server refuses (too many, too big) comes back as `custom_refused`; a client refuses one too big or with no seat before sending it; a peer the server cuts leaves at once (`peer_left`, once) and the server sends it nothing more (no "max channels: 0"); two clients that leave in the same frame get nothing sent to them | `tests/test_custom_pacing.gd` |
| The card example (`examples/cards_2d`: `MpOrders`, `MpSeatState`, `MpSeatBots`) over the network: the host starts alone with bots in seats 2 and 3; a client joins late, takes a bot's seat with the hand it had and the bot goes; each hand never reaches another machine; a card not in the hand is refused; the client leaves after its second card, comes back with the same hand and every move; both count the same tricks | `cards.sh`; solo: `tests/test_examples.gd`; `MpSeatState` and `MpSeatBots`: `tests/test_seat_state.gd` |
| Back in the LAN seat after closing the game (`--remember-seats`) and the seats' log (`--seat-log`), on the turn-based example: the client is killed after its first move; one with no credential is turned away (`match_started`); one with the first one's file comes back to seat 2 and plays to the end; the host's log says in, away, back | `remember.sh` |
| The local online script (`deploy/online_local.sh`): it brings up the issuer and relay for a game, the issuer serves that game and no other, it prints the commands | `local_online.sh`; the web build's `?issuer=`: `tests/test_issuer_query.gd` |
| LAN: host + client + late joiner | `arena.sh` listen **T** |
| Dedicated + client + late joiner | `arena.sh` dedicated **T** |
| Joining a dead address: fails cleanly and the menu carries on | `session.sh` deadjoin |
| A full server (`--max-players`): the extra player stays out | `session.sh` full |
| Leaving to the menu (Leave) and entering again | `session.sh` leave |
| The server goes down: the client goes back to the menu | `session.sh` lost |
| LAN discovery from the menu, two windows on the same PC | `session.sh` lan |
| The wrong transport (ENet against WS and the other way round) | `session.sh` mismatch |
| Joining with a host name | `session.sh` hostname |
| Addresses: IP, name, `:port`, `#CODE`, URL | `tests/test_address.gd` |

## Actors

| Case | Test |
|---|---|
| Sync of position and extra properties, on spawn and live | `arena.sh` **T** |
| The owner's `to_server` (`mp_sv_*`) | `arena.sh` recolor **T** |
| `to_all` (`mp_all_*`) | `arena.sh` flash **T** |
| The server refuses `mp_sv_*` from a non-owner (a direct RPC) | `arena.sh` listen, rejoin **T** |
| An ownerless actor with `callers = ANYONE` and `sender_slot` | `arena.sh` bell **T** |
| `spawn_actor` and `despawn` everywhere; the one coming back sees no leftovers | `arena.sh` shot, rejoin **T** |
| A server-only node under `spawn_path`: no gate, clients unbroken | `arena.sh` watch `--probe-server-node` **T** |
| `MpInput.set_value` reaches the server | `arena.sh` watch (aim) **T** |
| Prediction: an immediate answer and a ~0 correction with lag, jitter and loss | `arena.sh` lag **T** |
| A much worse network (60 ms + 60 ms jitter, 15 % loss): no correction (no frame is lost or skipped) and the other player still moves steadily | `arena.sh` lossy **T** |
| A pawn that dies and comes back in the same frame (`MpActor.despawn` + `spawn_slot`): the new one enters once the old one is out and is `Pawn_1` on the server and on the client, which moves it; then it dies for good while its player presses keys, the seat closes (`close_seat`) and the player leaves: no errors and not one `Node not found` on the server or the client (the late keys travel through `MpKit`) | `arena.sh` respawn **T** |
| A teleport with only `net.snap()` on the server: the player itself and another one see one jump, never a slide; the control without it sees it drawn partway | `arena.sh` teleport **T** |
| Rejoin onto a pawn the server kept (despawn_on_leave off): without a connection it holds no keys; back, the new connection's input (from seq 1) moves it at once | `arena.sh` keeppawn **T** |
| A correction the owner cannot predict (the server pushes it) fades on screen; with the engine's physics interpolation too; the control without smoothing sees a jump | `arena.sh` correct **T** |
| How late another player's move shows (`remote_delay_ms`; a cap with `MAX_REMOTE_DELAY_MS`) | `arena.sh` lag **T** |
| `Mp.net_quality()` measures the simulated network's RTT, loss and jitter | `arena.sh` lag **T** |
| Lag compensation: led shots at a walking target hit; with `--lag-comp=off`, most miss | `arena.sh` lagshot **T** |
| A sports game (`examples/sports_2d`) at 40 ms with jitter: its own running and slide, predicted with their state in `sync_extra`, are corrected less than two ticks of their step; the ball and the players are drawn at one moment (`shared_timeline`); the slides that touched on the slider's screen win the ball (6 out of 6), almost never without compensation | `sports.sh` (ENet and `TRANSPORT=ws`) **T** |
| Asking for the room list (or any issuer call) from the boot scene's `_ready`: the request leaves | `probe/issuer_at_ready.tscn` (all.sh) |
| With prediction, `sync_extra` rides with the pose; a scene saved before warns | `tests/test_actor_sync.gd`, `tests/test_examples.gd` |
| Adaptive buffers, network quality, pose history and the frame's view time | `tests/test_input_queue.gd`, `test_net_quality.gd`, `test_lag_comp.gd`, `test_input_frame_view.gd` |
| Buffered smoothing: the other player looks steady | `arena.sh` lag (observe) **T** |
| Flooding the tunnel and `mp_sv_*`: only the bursts get through | `arena.sh` flood **T** |
| Sync rules, input queue, interpolator, clock, calls, rate cap | `tests/*.gd` |
| Which nodes the spawner replicates (public facts) | `tests/test_spawner_rule.gd` |

## Match

| Case | Test |
|---|---|
| `MpState` and the one coming back: same slot with the seat's credential, score and bell still there, `player_back` | `arena.sh` rejoin (LAN and dedicated) **T** |
| Start gate: whoever arrives after the start is turned away (`match_started`), with no slot nor world, and the flow shows the reason | `arena.sh` late **T** |
| `late_join`: a newcomer after the start still sits and plays | `arena.sh` latejoin **T** |
| Network timeouts on the real clock: a server whose game clock races ahead (`--fixed-fps`) still admits a client 150 ms away | `arena.sh` fastclock **T** |
| Loading screen (`--world-reports-loaded`): the dedicated, the client and solo hold until their world reports itself loaded, then play | `arena.sh` reports **T** |
| The end of a match on the host's PC (`finish.sh`): the friend keeps its end screen; `quit` (it closes `result_quit_delay_s` after, no "lost the server": `server_closed`), `leave` (`--stay-after-finish-s=30`: it stays up until the friend leaves, then closes), `again` (the host opens another private match: the finished one gives way), `online` (the same with an issuer room, `MpOnline`) | `finish.sh` **T** (online: issuer + relay) |
| A closed seat (`close_seat`): its player stays until it leaves, then is turned away (`seat_closed`); never free again with late join nor for a bot; with a ticket; before the start; the next match opens it | `tests/test_match_gate.gd` |
| A lobby you walk (`--pause-while-waiting=false`): while the match waits for two seats, the first moves its pawn predicted and the server sees it; the second comes in, it starts on `all_loaded` and they play; the control with the pause holds still | `arena.sh` lobbywalk **T** |
| A dedicated by hand (`--dedicated`, default seats) serves one match after another: a fresh world after a finished match once everyone left, and after everyone dropped past the grace | `arena.sh` survive **T** |
| The gate's rules (filling, full, `need`, grace, a live seat, ticket, `load_timeout`, `all_gone`, `reset`, `late_join`, a credential or ticket displacing a stale connection, the server's own world: `wait_host`, solo, its timeout) | `tests/test_match_gate.gd` |
| `MpMatch.finish` reaches everyone and the room | `rooms.sh` public **T TLS** |
| Going back to the match (the lobby's button) within the grace | `rooms.sh` rejoin **T** |
| Abandoning past the grace: the other one wins | `rooms.sh` abandon **T** |
| The world waits paused (on everyone) until the seats load | `rooms.sh` wait **T** |

## Rooms and servers

| Case | Test |
|---|---|
| A public room from the list | `rooms.sh` public **T TLS** |
| A private room by code, leaving and coming back, chat | `rooms.sh` private **T** |
| Two rooms at once on one room server | `rooms.sh` tworooms **T** |
| The `max_matches` cap | `rooms.sh` cap **T** |
| A client without TLS against a `wss://` lobby | `rooms.sh` public `TLS=1` |
| A private match on the PC with a code; a wrong code stays out | `private.sh` **T** |
| A room a desktop player hosts through the issuer (its PC's match process); a friend finds it in the list and joins; the issuer forgets it at the end | `online.sh` |
| A room a host's own game hosts (the browser's way): a friend joins with the code typed `abc-def`; the host freezes 3 s (SIGSTOP), the friend waits (`host_silent` / `host_back`) and the match ends normally; a third player hears "room full", a made-up code "no such room" | `online.sh` |
| A browser hosts a room (the web export in headless Chrome: CORS to the issuer, the relay token in the URL); a desktop friend finds it by name and plays it | `online.sh` (SKIP without Chrome) |
| An online room for 3 with `start_on_timeout` off and `late_join`: the match still waits past the load time; the host starts it alone with the Start button; a bot (in the match process) walks each free seat; a late player finds the room in the list as `playing`, comes in (`joined_late`), gets the bot's pawn where it left it and moves it with its own keys; the host wins | `late.sh` |
| An online room for 3 without late join starts by time with the host alone: it leaves the issuer's list and a try to join gets `room_full` | `late.sh` |
| Each player has its seat: a player's game crashes (SIGKILL); past its reservation and inside its grace, another player asks for a seat and never gets that one; the same player opens the game again (same install) and gets its ticket and seat back | `late.sh` |
| The issuer's rules (rooms, seats, versions, limits, the list, silent hosts) and HTTP (checks, rate limits, CORS, Fly's IP, the tokens), in Node; the relay taking its tokens | `npm test` in `addons/mp_kit/issuer` |
| Relay: player rooms need the issuer's token (none, the secret, another room's, a client's, another key's, expired → 403), once, `max` caps the room, a host refused 4009 keeps it | `npm test` in `addons/mp_kit/relay` |
| A browser host with its tab hidden keeps simulating (`MpWebKeepAlive`): 60 ticks/s for 8+ minutes in Chromium | measured by hand (a hidden tab cannot be driven headless) |
| Two room servers on one machine (a systemd line) | `instances.sh` |
| The server image (deploy/fly/Dockerfile) built from the lab: a dedicated and a room server (its matches inside the container) behind a local relay, played through | `docker.sh` (SKIP without Docker) |
| Wizard: a new 2D and 3D game playable over the network (`game.tres` + `MpWorld`) | `wizard.sh` |
| Wizard: the new game's rooms (the menu's *Online rooms*, the match, `Mp.leave()` to the lobby, Back to the boot) | `wizard.sh` |
| `MpWorld` in the real editor: builds its pieces when the scene opens and when it is added; they are saved | `editor.sh` |
| The wizard running inside the editor | `editor.sh` |
| `MpGame` fills the flow; `Mp` without a network; `MpWorld` builds, packs and loads back | `tests/test_mp_facade.gd`, `tests/test_mp_world.gd` |
| `MpState.watch` (current value, then each change), `MpLocalSeat` (the seat on this screen, `preview_slot` solo), `MpSpawner.spawn_here` solo | `tests/test_world_helpers.gd` |
| A web client (browser) against a WebSocket dedicated | `web.sh` (headless Chrome, or open the URL by hand) |
| A web client through the relay (the server hosts a relay room) | `TRANSPORT=relay web.sh` |
| Relay: only whoever has the secret hosts (header or query); without a secret nobody, unless `RELAY_OPEN=1` | `relay.sh` |
| Relay: a room with a live host refuses a second host (4009, like a port in use) | `relay.sh` |
| Relay: its own rules (fake peers) and end to end with ws clients, in Node (`npm test` in `addons/mp_kit/relay`) | `relay.sh` |
| Relay: a refused match is launched again on another port and only the one that listens is announced | `tests/test_launcher_relay_retry.gd` |
| Relay end to end: with every port but one taken, the private match starts on the free one and is played | `relayfault.sh` clash |
| Relay: a dedicated killed (kill -9) and started again at once gets its room back | `relayfault.sh` restart |
| Relay: with the host frozen, another dedicated is refused and stops; once the relay drops the silent one, a third gets in | `relayfault.sh` frozen |
| Visible windows: LAN, dedicated and rooms, also through the relay (`play.sh … --watch`) | `play.sh` |
| Private match: the invite in the HUD, a second click, another private match on the same PC (through the relay too) | `private.sh` **T** |
| The Leave button while the match waits for seats (paused world) | `rooms.sh` wait |
| `deploy.sh` (the commands it would run), also with `--transport relay` and the secret apart | `deploy.sh … --dry-run` |

## Not covered here (and why)

| Case | Reason |
|---|---|
| A Linux export and a real VPS | they need the Linux export templates and a test VPS |
| The relay running on Railway | it is the same `server.mjs` tested locally; Railway is not reached from here |
| Web clients through the relay with a public `wss://` | it needs the Railway domain (over a local `ws://` it is covered: `TRANSPORT=relay web.sh`) |
| A *Dedicated Server* export started without `--dedicated` | the `dedicated_server` tag only exists in an export |
