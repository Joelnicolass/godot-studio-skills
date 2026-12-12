# MpKit — API del addon

Archivos (`res://addons/mp_kit/`):

| Archivo | Rol |
|---------|-----|
| `mp_kit.gd` | Autoload. ENet + RPCs de sesión + signals. Hijos `Rooms` / `Matchmaker`. **Sin** `class_name` (el autoload ya se llama `MpKit`). |
| `mp_ids.gd` | `class_name MpIds` — slot ↔ peer; rejoin reusa slot |
| `mp_room_directory.gd` | `class_name MpRoomDirectory` — hub rooms (opt-in); asiento de sala ≠ slot del hub |
| `mp_matchmaker.gd` | `class_name MpMatchmaker` — cola FIFO; arma un `create_room` al llenar `party_size` |
| `mp_boot.gd` | `class_name MpBoot` — `dedicated_server` / `--dedicated` |
| `mp_lan.gd` | `class_name MpLan` — IPv4 + `advertise` / `browse` |
| `mp_lan_beacon.gd` | `class_name MpLanBeacon` — UDP `MPKIT1` |
| `mp_authority.gd` | `class_name MpAuthority` — authority, freeze 2D/3D, synchronizer, `accept_room_command` |
| `mp_custom_pipe.gd` | `class_name MpCustomPipe` — un canal del túnel |
| `mp_replicate.gd` | `class_name MpReplicate` — authority / sync / freeze / lerp opcional |
| `mp_spawner.gd` | `class_name MpSpawner` — MultiplayerSpawner que retiene su alcance por peer hasta que el spawner de ese peer está listo; `spawn_here(data)`: spawnea en el servidor o en solo, `null` en un cliente |
| `mp_slot_spawner.gd` | `class_name MpSlotSpawner` — un pawn packed por slot ocupado; `spawn_slot(slot)`, `pawn_for(slot)` en todos los peers (un cliente lo encuentra por nombre u `owner_slot`; `null` si se liberó: `MpActor.despawn`; `spawn_slot` crea otro con el mismo nombre, también en el mismo frame); sin `pawn_scene`, un juego sin peones |
| `mp_boot_menu.gd` | `class_name MpBootMenu` — lobby drop-in (`mp_boot_menu.tscn`) |
| `mp_flow.gd` | `class_name MpFlow` — flow opcional (escenas, host/join/1P, catálogo de mundos) |
| `mp_world_ref.gd` | `class_name MpWorldRef` — un mundo del catálogo (`id` + escena) |
| `mp_world_ready.gd` | `class_name MpWorldReady` — legado; no hace falta si hay `MpSpawner` |
| `plugin.cfg` | Editor: Tools, scaffold, snippets, autoload al Enable. |

Estos archivos **no** nombran `GameSession`, `SceneDirector`, copy, `PlayerId` ni `submit_action`.

## Capa alta (lo primero que usa una persona)

| Pieza | Para qué |
|---|---|
| `mp.gd` (`Mp`) | Verbos de la partida desde cualquier script: `play_solo`, `host`, `join(dirección)`, `leave`, `open_rooms`, `is_server`, `is_online`, `me`, `player(slot)`, `state`, `current_match`, `finish(result)`, `net_quality(slot)` |
| `mp_game.gd` (`MpGame`) | El juego en un `.tres`: es un `MpNetConfig` más `boot_scene`, `world_scene`, `lobby_scene`, `rooms_scene`. En `MpFlow.game` llena `net_config` y cada ruta vacía |
| `nodes/mp_world.gd` (`MpWorld`) | Un nodo en el mundo; en el editor arma `SpawnPoints`, `Actors`, `Players`, `State`, `Match`, `Hud/Leave`, `Hud/Invite`, `Hud/Start` (`MpStartButton`), `Hud/Waiting` (`MpWaitingLabel`) |
| `nodes/mp_actor.gd` (`MpActor`) | Sync, dueño, `to_server` → `mp_sv_*`, `to_all` → `mp_all_*`, predicción (`mp_move`; con predicción, todo `sync_extra` viaja con la pose, desde 0.24) con correcciones que se desvanecen en pantalla (`correction_smoothing_s`), suavizado adaptativo (`shared_timeline`: un mismo retraso para todos los que lo prenden; `max_extrapolate_s`; `draw_delay()`), `snap()` en el servidor después de un teletransporte (viaja con la pose), compensación de lag (`rewound`, `seen_position_of`, `view_lag`) |
| `nodes/mp_input.gd` (`MpInput`) | Las teclas del dueño con la API de `Input`; cada tick manda todos los frames sin confirmar, en delta (`MpInputPacket`); el servidor nunca frena a un jugador (un frame tardío se supone); buffer adaptativo que el dueño mantiene lleno con su ritmo; un rejoin reinicia el input, un asiento sin conexión no tiene teclas apretadas |
| `nodes/mp_state.gd`, `nodes/mp_match.gd` | Valores de partida (`watch(key, cb)`: valor actual y después cada cambio); inicio, espera de asientos, ausencias, fin |
| `nodes/mp_seat_state.gd` (`MpSeatState`) | Valores por asiento que solo ve ese asiento: `set_value(slot, key, value)` (null borra), `add`, `clear_seat` (servidor); `get_value(key)`, `values()`, `watch(key, cb)` / `unwatch`, señal `changed(key, value)` (el asiento de esta máquina); `value_of(slot, key)`; `of(nodo)`; canal `mp_seat_state`; se reenvían en `client_world_ready` |
| `nodes/mp_seat_bots.gd` (`MpSeatBots`) | `bot_scene`, `players` (vacío: los `Players` del `MpWorld`), `fill_solo`; `fill()`, `bot_of(slot)`, `remove(slot)`; señales `bot_added(slot, bot)`, `bot_removed(slot)`. Le pone al bot `slot`, `pawn` e `input` (el `MpInput` del peón) si los declara; al sacarlo suelta sus teclas |
| `nodes/mp_orders.gd` (`MpOrders`) | Las jugadas de un juego sin peones: `submit(name, args)`, `submit_as(slot, name, args)`, `publish(name, args)` (un hecho: sin juez, `applied` con slot 0) y `begin(start)` (servidor; pedidos adentro de `applied` o del juez, corren después de la jugada que se está aplicando, como mucho `CHAIN_MAX` seguidas), `server_only` (export: el `submit` de un asiento → `rejected` con `MpOrders.SERVER_ONLY`), `judge(slot, name, args) -> String`, `state_hash() -> int`; señales `began(start)`, `applied(seq, slot, name, args)`, `rejected(name, args, reason)` (solo en el asiento que la mandó; el motivo del juez, `SERVER_ONLY` o el del túnel: `MpKit.CUSTOM_RATE_LIMITED` / `CUSTOM_TOO_BIG` / `CUSTOM_NO_SEAT`), `desynced(seq)`, `caught_up(seq)` (un cliente tiene todo el historial, `is_replaying()` otra vez falso); `is_replaying()`, `resync()`, `last_seq()`, `start()`, `moves()`; canal `mp_orders` del túnel; historial en partes de 200 al que carga tarde o vuelve |
| `nodes/mp_local_seat.gd` (`MpLocalSeat`) | Quién mira esta pantalla: `slot`, `is_mine(slot)`, `is_online()`, `changed(slot)`, `preview_slot` (solo), `of(node)`, `slot_of(node)` (el slot local si la escena no tiene asiento); se pasa por `@export` a HUD / audio / órdenes |
| `nodes/mp_leave_button.gd`, `nodes/mp_invite_label.gd` | Salir (anda con el mundo pausado); la invitación de una partida privada |
| `core/mp_net_quality.gd` | RTT, jitter (percentil 97), pérdida y nota por conexión |
| `core/mp_lag_comp.gd` | Un segundo de poses por actor en el servidor; `rewind(stamp, callable)` |
| `core/mp_relay_peer.gd` + `relay/server.mjs` | El transporte `relay` (WebSocket a un relay Node, sin IP pública); una sala con host vivo está ocupada |

Detalle de cada pieza: `addons/mp_kit/README.md`. Lo de abajo es el bajo nivel (sigue andando).

## Install

Copiá `addons/mp_kit/` a `res://addons/mp_kit/` del proyecto. Autoload, **antes** del código del juego:

```
MpKit="*res://addons/mp_kit/mp_kit.gd"
```

`MpKit.configure(port, max_players, host_slot, custom_channels)` antes de `host()` / `host_dedicated()` / `join()`. `custom_channels` vacío = todos los canales del túnel.

El tope propio de ENet es `max_players + max_pending_admission` (máximo `MpKit.ENET_MAX_PEERS`, 4095), así un peer que sobra igual conecta y se rechaza con un motivo (`full`) en vez de esperar el timeout.

## Signals (el juego escucha)

- `peer_joined(peer_id, slot)` — aceptado y sloteado
- `peer_left(peer_id, slot)` — mapping limpio; el slot queda reservado para rejoin
- `join_failed` — el cliente no llegó
- `admission_rejected(reason)` — cliente: el servidor lo rechazó (`match_started`, `full`, `grace_over`, `slot_taken`, `seat_closed`, `rejected`)
- `server_lost` — servidor caído con la partida en curso; el kit ya hizo `leave()`
- `server_closed` — el servidor se fue después de terminar la partida (`session_ended` llegó antes): el fin normal, no `server_lost`; el kit ya hizo `leave()` y el `MpFlow` vuelve al lobby o al menú sin aviso
- `host_silent(seconds)` / `host_back` — cliente: el servidor no mandó latido por `host_silent_after_s` (1,5; late 4/s): su juego se congeló, su pestaña pasó a segundo plano en un celular, o se trabó la conexión. `is_host_silent()`
- `client_world_ready(peer_id)` — el cliente registró spawners
- `load_world` — hay que abrir la escena de match (el proceso servidor no recibe este RPC)
- `snapshot_received(data)` — `Dictionary` vuestro
- `session_ended(data)` — `Dictionary` vuestro
- `slot_assigned(slot)` — este cliente aprendió su slot
- `custom_received(channel, data, from_peer)` — túnel opaco (from_peer `1` si lo empujó el servidor)
- `custom_refused(channel, data, reason)` — en el cliente que lo mandó: un mensaje que nunca llegó a `custom_received` (`CUSTOM_TOO_BIG`, `CUSTOM_NO_SEAT`, `CUSTOM_RATE_LIMITED`); `data` es `{}` cuando el servidor lo rechazó por el tamaño

## RPCs del kit (lista cerrada)

Cliente → servidor: `rpc_world_ready`, `rpc_custom_to_server`, `rpc_input_frames(key, packet)` (los frames de un `MpInput`), `rpc_actor_call(key, action, args, view)` (`MpActor.to_server`)  
Servidor → clientes: `rpc_assign_slot`, `rpc_load_world`, `rpc_snapshot`, `rpc_session_ended`, `rpc_custom_from_server`, `rpc_custom_refused`, `rpc_input_slack(key, slack)` (el pacing de un `MpInput`)  
`key` = `MpKit.route_key(node)` (el camino del nodo, igual en todos los peers): lo que llega para un nodo que ya no está (murió) o todavía no llegó se descarta sin error.  
`MpRoomDirectory`: `rpc_assign_room` (authority → ese peer; `room_id` va como `String`)

Input de pawn y semántica del dict custom **fuera** del kit.

## Métodos útiles

- `host(dedicated=false) -> Error` / `host_dedicated() -> Error` / `join(address) -> Error` / `leave()`
- `rooms` / `matchmaker` — hijos `Rooms` y `Matchmaker`. `leave()` los **resetea** (cierra salas, vacía la cola), no los `queue_free`.
- `is_networked()` / `is_server()` / `is_dedicated()` / `is_listen_host()`
- `local_slot()` — `0` en dedicated (no hay jugador local). **No** es el asiento de una hub room.
- `occupied_slots()` / `peer_id_for(slot)` / `slot_for_peer(peer_id)`
- `request_world_ready()`
- `broadcast_load_world()` / `load_world_to(peer)`
- `push_snapshot(data)` / `push_snapshot_to(peer, data)`
- `broadcast_session_ended(data)`
- `after_real(seconds, callable)` — lo corre pasado tiempo REAL (timeouts de red; el tiempo de juego cambia con `--fixed-fps` o `Engine.time_scale`). El timeout de admisión y la espera antes de cortar del kit lo usan
- `report_loaded()` — el mundo local terminó de cargar (MpFlow la llama con `world_reports_loaded`): un cliente avisa al servidor (su asiento cuenta en la puerta), el servidor o solo le avisan a la puerta que su propio mundo entró
- `is_peer_world_ready(peer_id)`; `ready_peers()` — servidor: peers con slot y world_ready (mandales tus efectos `@rpc` de un instante con `rpc_id`; reproducilo también en el servidor)
- `send_custom(channel, data)` / `broadcast_custom(channel, data, only_world_ready = false)` / `push_custom_to` / `is_custom_channel_allowed`. El `send_custom` de un cliente respeta `custom_limit` (30/s, 60 de golpe): lo que pasa de ahí espera en el cliente, en orden (hasta `CUSTOM_OUTBOX_MAX`, 256), sin perder ninguno
- `remember_seats` (y `--remember-seats`, `--seat-file=`): el cliente guarda la credencial de su asiento de LAN en `SEATS_FILE` (`user://mpkit_seats.cfg`) y la presenta de nuevo aunque el juego se haya cerrado; una credencial de más de `SEAT_MEMORY_S` (1 h) no se presenta. `forget_seat_credentials()` la borra también del disco
- `slot_of_sender(from_peer)`: el asiento que mandó un mensaje del túnel, igual en solo, host y cliente. Un `broadcast_custom` desde un handler de `custom_received` sale justo después (un eco del mismo canal y datos se descarta con aviso; una cadena se corta en `CUSTOM_CHAIN_MAX`, 256); un canal fuera de `custom_channels` avisa una vez

Editor: [editor.md](editor.md).

`rpc_load_world` es `call_remote`: el **servidor no lo recibe**. Entra al mundo por el código del juego (listen host y dedicated).

## MpBoot

```gdscript
MpBoot.is_dedicated_process()   # dedicated_server / dedicated feature, or --dedicated in cmdline or user args
MpBoot.user_flag("dedicated")
MpBoot.user_value("mp-port", "7777")
```

No trates `--headless` solo como dedicated.

## MpAuthority

```gdscript
MpAuthority.claim_server(node)           # authority = peer 1
MpAuthority.ensure_sync(node, PackedStringArray([".:position", ".:rotation"]))
MpAuthority.freeze_rigid_proxy(body)     # RigidBody2D/3D; no-op si sos authority
MpAuthority.should_send_command()        # networked y no server
MpAuthority.accept_command(self, player_slot)  # en submit_*: server + sender == peer del slot
MpAuthority.command_slot(self)                 # en submit_* de un nodo compartido: slot del sender (0 = rechazar)
MpAuthority.accept_room_command(self, room_id, seat)  # server + sender == peer_for_seat
```

`accept_command` no cambia: sigue validando el **slot del hub**. `accept_room_command` valida el **asiento de esa room**.

| Método | Condición |
|--------|-----------|
| `accept_command(node, player_slot)` | Servidor y `get_remote_sender_id() == MpKit.peer_id_for(player_slot)` |
| `command_slot(node)` | Servidor: slot del sender (`0` fuera del servidor, sin red o peer desconocido) |
| `accept_room_command(node, room_id, seat)` | Servidor y `get_remote_sender_id() == MpKit.rooms.peer_for_seat(room_id, seat)` |

## MpRoomDirectory

Hijo `Rooms` del autoload (`MpKit.rooms`). Mutadores **solo servidor** (cliente: no-op, `FAILED`, id vacío). Las salas vacías cuentan en `max_rooms` hasta `close_room`.

`@export`: `max_rooms` (16), `seats_per_room` (2), `code_length` (4). Alfabeto de código: `A-Z0-9` sin `0O1I`.

Identidad: ENet `peer_id` = RPC; hub **slot** (`MpIds` / `local_slot()`) = conexión al proceso; room **id** (`StringName`, p.ej. `r_1`); room **seat** = `0..seats-1` en esa sala.

| Método | Qué hace |
|--------|----------|
| `create_room(seats=-1) -> StringName` | Sala vacía. `-1` → `seats_per_room`. Id vacío si hay tope. Genera código único. **No** sienta a nadie. |
| `join_room(peer_id, room_id) -> Error` | Próximo asiento libre; RPC `room_assigned` a ese peer. Si ya está en otra sala: `leave_room` y sienta. Misma sala: `OK` idempotente. |
| `join_room_by_code(peer_id, code) -> Error` | Normaliza a mayúsculas. |
| `leave_room(peer_id)` | Libera el asiento. No cierra la sala. |
| `close_room(room_id)` | Saca a todos y borra la sala. |
| `reset()` | Limpia mapas **sin** RPC (lo llama `MpKit.leave()`). |
| `room_id_for_peer` / `seat_for_peer` | Sala / asiento (`-1` si no está sentado). |
| `peer_for_seat(room_id, seat)` | Peer en ese asiento (`0` si vacío). |
| `peers_in_room` / `code_for_room` / `is_room_full` / `room_count` | Consultas. |
| `push_snapshot_to_room` / `push_custom_to_room` | `MpKit.push_snapshot_to` / `push_custom_to` **por miembro**. Nunca `push_snapshot` a todo el hub. |

Signals (servidor): `room_created(room_id, code)`, `peer_seated(room_id, peer_id, seat)`, `room_ready(room_id)` (todos los asientos llenos), `peer_unseated(...)`, `room_closed(room_id)`.

Cliente: `room_assigned(room_id, seat)` desde `rpc_assign_room`.

`MpKit.peer_left` → `leave_room`. Sin reglas de forfeit.

## MpMatchmaker

Hijo `Matchmaker` (`MpKit.matchmaker`). **Sin** RPCs. Usa `MpKit.rooms`, no paths. `@export party_size = 2`.

| Método | Qué hace |
|--------|----------|
| `enqueue(peer_id)` | Ignora si ya está en cola **o** ya sentado. |
| `dequeue(peer_id)` | Idempotente. |
| `queued_count()` / `is_queued(peer_id)` | Consultas. |
| `reset()` | Vacía la cola (`MpKit.leave()`). |

Cuando `queued_count() >= party_size`: FIFO toma `party_size`, `create_room(party_size)`, `join_room` cada uno, emite `match_assembled(room_id, peer_ids: PackedInt32Array)`. Instantáneo (sin Accept). Si `create_room` falla: los deja en cola y no emite.

`MpKit.peer_left` → `dequeue`. Sin tema, nick ni `change_scene`.

## MpSpawner

Extiende `MultiplayerSpawner` nativo. Usa la **visibilidad por peer** del `MultiplayerSynchronizer`: Godot manda un nodo spawneado a un peer en cuanto alguno de sus synchronizers le es visible (un nodo sin ninguno va a todos), y un nodo estático con sync solo sincroniza donde es visible.

Default `hold_until_world_ready = true`:

1. Servidor: todo synchronizer que le pertenece al spawner nace oculto, también los que se agregan después. Dueño: los spawners cuyo padre es el ancestro más cercano del synchronizer con un hijo `MpSpawner`; si no hay, todos los `MpSpawner` de la escena. Bajo `spawn_path`, este spawner.
2. Cliente: el spawner llama `MpKit.request_world_ready()` y `rpc_spawner_ready` sobre sí mismo (deferred).
3. Servidor: con `rpc_spawner_ready` de un peer, `set_visibility_for(peer, true)` en lo que retiene → Godot entrega spawn + sync.
4. `room_id` (opcional, en el servidor): revela solo a peers sentados en esa sala; `peer_seated` / `peer_unseated` revelan / ocultan (al levantarse se despawnea en ese cliente).
5. `gate_unsynced_spawns` (default on): un actor sin synchronizer recibe un synchronizer vacío `MpSpawnGate` en todos los peers al entrar a `spawn_path`.

- Inspector: `spawn_path` = padre de los actores. `extra_scenes` = packed scenes.
- Código del juego: `add_child(node, true)` bajo ese padre, cuando quieras. Identidad (`player_slot`, etc.) va en el `MultiplayerSynchronizer` con `spawn = true`, no en un RPC.
- Synchronizers: en la escena, o `MpAuthority.ensure_sync` antes del `add_child` / en el `_ready` del propio actor. Los posteriores faltan en el paquete de spawn (el que vuelve: `ERR_INVALID_DATA`); el spawner les hace `push_error`.
- `spawn_function`: asignala en cualquier `_ready` de la escena (el del spawner, un hermano o el padre); el spawner la envuelve al final de ese frame (diferido), antes de que nada spawnee. Si la asignás más tarde, avisa y el primer nodo cuenta como agregado a mano.
- `is_revealed_to(peer_id)` (servidor): ese peer tiene el spawner y pasa el `room_id`.
- `hold_until_world_ready = false` solo si todos los peers ya tienen esta escena.
- Costo: por revelado / cambio de asiento, un recorrido de la escena; por nodo que entra al árbol, un chequeo de tipo. Nada por frame.

## MpSlotSpawner

Extiende `MpSpawner`. `@export pawn_scene`, `spawn_points`, `actor_name_prefix` (`Pawn_`). Listen host spawnea el slot local en `_ready`. Joiners en `client_world_ready`; los peers que ya tenían el mundo listo cuando entra el spawner, en `_ready`. Dedicated no spawnea slot 0. Identidad: nombre `Pawn_<n>` y `player_slot` si el actor lo exporta.

## MpWorldReady

Opcional / legado. Si la escena ya tiene un `MpSpawner`, este nodo no-op. Escenas viejas pueden dejarlo.

## MpReplicate

Hijo del actor. Inspector: `interpolate` (default on) + `interpolate_speed`. Solo proxies; la authority no interpola. `sync_properties` es lo que Wire replication pone en el synchronizer nuevo; el synchronizer vive en la escena (no se crea en runtime; `push_error` si falta).

## MpBootMenu

Escena `res://addons/mp_kit/mp_boot_menu.tscn`. Copy por `@export`. Si hay un autoload `MpFlow`, lo usa. Si no: `world_scene` asignado = loop sin código del juego (`drive_kit`: el host arma la puerta de arranque con `start_seats` y le manda el mundo a cada asiento que admite). Vacío = solo UI; tu código del juego escucha las signals.

## MpFlow

Autoload **después** de `MpKit` (Tools → **New session flow...**, o `extends MpFlow`). No es puntaje ni reglas: boot/world, `play_solo` / `host_lan` / `join_lan` / `return_to_boot`, salas online que hospedan los jugadores (`host_online(players, name, listed, ticket)` → `MpOnline`, el ticket de partida del juego al proceso de partida de escritorio / `MpOnline.ticket` en un navegador; MpKit.transport no se toca, `await join_online(code, ticket = "")` (el ticket propio del asiento: `MpIssuer.seat_ticket(code)`; el emisor no le da a nadie más el asiento de un jugador que está o está ausente dentro de la gracia), `await online_rooms()`, `online_texts`, `host_silent_status` / `host_silent_timeout_s`; `host_here()` es `host_lan()` sin el chequeo de navegador; `in_world()`: este jugador está en el mundo de la partida o cargándolo), advertise LAN, la puerta de arranque en cada camino que hostea (grupo **Match start**: `rejoin_grace_s`, `load_timeout_s`, `start_on_timeout`, `host_can_start`, `start_seats`, `late_join`, `pause_while_waiting`; `--start-seats=N`, `--late-join`, `--start-on-timeout=false`, `--host-can-start=true`, `--pause-while-waiting=false`; una partida en la PC del host, privada u online, toma `start_on_timeout`, `late_join`, `host_can_start` (el slot 1 arranca) y `pause_while_waiting` de acá con `fill_match_start(config)`; todo apagado por defecto; grupo **Match end**: `stay_after_finish_s`, `--stay-after-finish-s=`, una partida terminada en la PC del host sigue arriba mientras sus jugadores leen la pantalla de fin y se cierra cuando se va el último, 0 por defecto, también por `fill_match_start`), dedicated al primer cliente. `server_closed` (el servidor se fue después del final) llama a `leave_match()`; `seat_closed_status` muestra el rechazo `seat_closed`. El mundo carga en un hilo (`MpWorldLoader`): `world_load_progressed(ratio, phase)`, `world_loaded`; con `world_reports_loaded` (`--world-reports-loaded`) el mundo llama a `report_world_loaded()` / `report_world_progress(r)` y la puerta lo espera; ganchos `_before_world_load()`, `_extra_world_loads()`.

## MpMatchGate

`/root/MpKit/Gate` (`MpKit.gate`, `Mp.gate()`). Un solo dueño de quién se sienta y cuándo arranca la partida: `IDLE` (sin armar: solo o un servidor sin flow) → `FILLING` (asientos libres abiertos; el mundo pausado en todos los peers, salvo con `pause_while_waiting` apagado (un lobby que se camina: los que cargaron juegan, el juego frena lo suyo con `MpMatch.waiting`), hasta que cargan los asientos esperados, `load_timeout_s` si `start_on_timeout`, o el host lo arranca) → `RUNNING` (solo vuelve un asiento que se fue, dentro de `rejoin_grace_s`, y su credencial o ticket gana sobre una conexión vieja; con `late_join` un recién llegado todavía toma un asiento que nadie ocupa, también el de su ticket, y se emite `joined_late(slot)`; el resto se rechaza con `match_started` (también un ticket válido cuyo asiento nadie tomó) / `grace_over` / `slot_taken` / `full` / `seat_closed`; `rejected` solo para un ticket que no nombra asiento). Servidor: `vacant_slots()` (los asientos que nadie ocupa: tus bots), `closed_slots()` (los que ya nadie puede tomar), `close_seat(slot)` (el peón murió o escapó: nadie vuelve a sentarse ahí, ni su jugador; mientras siga conectado se queda; al irse abandona al instante; señal `seat_closed(slot)`), `start_by(slot)` (`starter_slot`: el slot 1 de una partida en la PC del host, con `MpFlow.host_can_start`). `start_seats` (MpFlow y MpBootMenu, por defecto 0 = todos los asientos, `--start-seats=N`; `load_timeout_s` 15 s, después arranca con los que cargaron). Credencial por asiento en modo abierto (LAN, dedicado a mano), el ticket en salas. `loaded_count()` / `expected_count()` valen también en el cliente (para un HUD de «esperando»). Host LAN y, con `host_can_start`, el slot 1 de una partida en su PC: `can_start_now()` / `start_now()` (`MpStartButton` en el HUD; en ese cliente `start_now()` se lo pide al servidor). Bots: `MpInput.bot_press(action, strength)` / `bot_release` / `bot_release_all` / `bot_set_value` en el servidor, mientras `has_player()` es falso; un jugador que entra al asiento los reemplaza. Un dedicado a mano se vuelve a armar después de cada partida: `MpFlow.next_open_match()` (mundo nuevo), con `MpKit.session_ended_sent` y el servidor vacío, o `all_gone`. `MpMatch` reemite sus señales en el mundo.

Un mundo:

```gdscript
extends MpFlow

func _ready() -> void:
	boot_path = "res://main/boot.tscn"
	world_path = "res://levels/match/match.tscn"
	start_when = StartWhen.DEDICATED_FIRST_CLIENT
	super._ready()
```

Varios mundos — catálogo `MpWorldRef` (inspector `worlds`, o `add_world`). El lobby llama `select_world(&"2d")`. El joiner recibe `world_id` en el snapshot. `--world=3d` (user arg) selecciona si el id existe.

```gdscript
func _ready() -> void:
	boot_path = "res://main/boot.tscn"
	add_world(&"2d", "res://levels/match_2d/match_2d.tscn")
	add_world(&"3d", "res://levels/match_3d/match_3d.tscn")
	start_when = StartWhen.DEDICATED_FIRST_CLIENT
	super._ready()

# lobby
MpFlow.select_world(&"3d")
```

`snapshot_for_joiner()` ya manda `world_id`. Override y `super.snapshot_for_joiner()` si necesitás más estado.

`MpFlow.find_in_tree(self)` localiza el autoload aunque no se llame `MpFlow` (la demo usa otro nombre).

## MpLan

`MpLan.get_local_ipv4()` / `MpLan.is_valid_ipv4(ip)` para el lobby listen. Online: IP de la VPS (o `127.0.0.1` en dev), no la LAN del cliente.

```gdscript
MpLan.advertise(parent, "Sala")   # UDP; parentéalo a un nodo que sobreviva el change_scene (autoload)
MpLan.browse(parent)              # signal rooms_changed(rooms: Array) — **LAN browse**, no hub rooms
```

## MpIds (contrato)

- Listen: slot `host_slot` (1) = jugador host = ENet peer 1. Clientes: `host_slot+1..max_players`.
- Dedicated: peer 1 sin slot. Clientes: `host_slot..max_players`.
- `unbind_peer` deja el slot en `0` (libre para rebind), no borra el cupo.
- `assign_client` reusa slot si el peer ya estaba, o rebind de slot vacío.
- `occupied_slots()` = slots con peer ≠ 0.

## Fallos que el kit ya cubre

| Fallo típico | Mitigación |
|--------------|------------|
| 1P abre puerto | `is_networked()` false hasta `host()`/`join()` |
| HUD usa unique_id | `local_slot()` (0 = dedicated) |
| Spawn antes de escena cliente | `MpSpawner.hold_until_world_ready` + `rpc_spawner_ready` |
| RigidBody cliente pelea con sync | `freeze_rigid_proxy` |
| `leave()` con peer null | `OfflineMultiplayerPeer` |
| Host se cae | `server_lost` (después del final: `server_closed`) |
| IP basura | `join_failed` |
| Cupo | `create_server` max_clients + `disconnect_peer` |
