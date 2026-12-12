# MpKit: matriz de casos

Cada caso del framework y la prueba que lo cubre. `run/all.sh` corre todo lo automático (una hora con la cola compartida); `run/all.sh --quick`, uno de cada tipo por ENet (unos minutos); `run/play.sh` lo muestra en ventanas.
Transportes: lo marcado **T** corre en ENet, WebSocket y relay (`TRANSPORT=enet|ws|relay`); **TLS** también por `wss://` (`TLS=1`).

## Sesión

| Caso | Prueba |
|---|---|
| Jugar solo, sin red | `--probe=solo` (all.sh) |
| El ejemplo mínimo (`examples/minimal_2d`, lo que escribe el asistente) por red: dedicado + cliente que se mueve y suma, y `Mp.player(Mp.me())` en el cliente es su peón | `minimal.sh`; que siga siendo lo del asistente: `tests/test_examples.gd` |
| El ejemplo por turnos (`examples/turns_2d`, `MpOrders`, sin peones) por red: un host y un cliente juegan hasta el final; cada uno recibe solo su propio rechazo; el cliente manda 80 jugadas de golpe (más que los 30 por segundo del túnel) y todas llegan al juez; el cliente se va después de su segunda jugada, vuelve, recibe todas las jugadas y `caught_up` una vez, y sigue; el servidor publica el final de la partida (`publish`) y el cliente lo recibe justo después de la última jugada, sin resync; los dos terminan con el mismo tablero, hash y cantidad de jugadas | `turns.sh`; solo: `tests/test_examples.gd`; `MpOrders` y el túnel: `tests/test_orders.gd`, `tests/test_custom_tunnel.gd` |
| El túnel entre un servidor y un cliente reales (ENet, un proceso): 150 mensajes de golpe llegan todos, en orden; lo que el servidor rechaza (demasiados, demasiado grande) vuelve como `custom_refused`; un cliente rechaza uno demasiado grande o sin asiento antes de mandarlo; un peer que el servidor corta se va al toque (`peer_left`, una vez) y el servidor no le manda nada más (sin «max channels: 0»); a dos clientes que se van en el mismo cuadro no se les manda nada | `tests/test_custom_pacing.gd` |
| El ejemplo de cartas (`examples/cards_2d`: `MpOrders`, `MpSeatState`, `MpSeatBots`) por red: el host arranca solo con bots en los asientos 2 y 3; un cliente entra tarde, toma el asiento de un bot con la mano que tenía y el bot se va; la mano de cada uno nunca llega a otra máquina; una carta que no está en la mano se rechaza; el cliente se va después de su segunda carta, vuelve con la misma mano y todas las jugadas; los dos cuentan las mismas bazas | `cards.sh`; solo: `tests/test_examples.gd`; `MpSeatState` y `MpSeatBots`: `tests/test_seat_state.gd` |
| Volver al asiento de LAN después de cerrar el juego (`--remember-seats`) y el log de los asientos (`--seat-log`), en el ejemplo por turnos: el cliente se mata después de su primera jugada; uno sin credencial se rechaza (`match_started`); uno con el archivo del primero vuelve al asiento 2 y juega hasta el final; el log del host dice in, away, back | `remember.sh` |
| El script local de online (`deploy/online_local.sh`): levanta el emisor y el relay para un juego, el emisor sirve ese juego y ningún otro, imprime los comandos | `local_online.sh`; `?issuer=` del build web: `tests/test_issuer_query.gd` |
| LAN: host + cliente + tardío | `arena.sh` listen **T** |
| Dedicado + cliente + tardío | `arena.sh` dedicated **T** |
| Unirse a una dirección muerta: falla limpio y el menú sigue | `session.sh` deadjoin |
| Servidor lleno (`--max-players`): el que sobra queda afuera | `session.sh` full |
| Salir al menú (Leave) y volver a entrar | `session.sh` leave |
| El servidor se cae: el cliente vuelve al menú | `session.sh` lost |
| Descubrimiento LAN desde el menú, dos ventanas en la misma PC | `session.sh` lan |
| Transporte equivocado (ENet contra WS y al revés) | `session.sh` mismatch |
| Unirse con un nombre de host | `session.sh` hostname |
| Direcciones: IP, nombre, `:puerto`, `#CÓDIGO`, URL | `tests/test_address.gd` |

## Actores

| Caso | Prueba |
|---|---|
| Sync de posición y propiedades extra, al nacer y en vivo | `arena.sh` **T** |
| `to_server` del dueño (`mp_sv_*`) | `arena.sh` recolor **T** |
| `to_all` (`mp_all_*`) | `arena.sh` flash **T** |
| El servidor rechaza `mp_sv_*` de quien no es dueño (RPC directo) | `arena.sh` listen, rejoin **T** |
| Actor sin dueño con `callers = ANYONE` y `sender_slot` | `arena.sh` bell **T** |
| `spawn_actor` y `despawn` en todos; el que vuelve no ve restos | `arena.sh` shot, rejoin **T** |
| Nodo solo del servidor en `spawn_path`: sin gate, sin romper clientes | `arena.sh` watch `--probe-server-node` **T** |
| `MpInput.set_value` llega al servidor | `arena.sh` watch (aim) **T** |
| Predicción: respuesta inmediata y corrección ~0 con lag, jitter y pérdida | `arena.sh` lag **T** |
| Una red mucho peor (60 ms + 60 ms de jitter, 15 % de pérdida): ninguna corrección (no se pierde ni se saltea ningún frame) y el otro jugador se sigue moviendo parejo | `arena.sh` lossy **T** |
| Un peón que muere y vuelve en el mismo frame (`MpActor.despawn` + `spawn_slot`): el nuevo entra cuando sale el viejo y es `Pawn_1` en el servidor y en el cliente, que lo mueve; después muere del todo mientras su jugador aprieta teclas, se cierra el asiento (`close_seat`) y el jugador se va: sin errores y sin un solo `Node not found` en el servidor ni en el cliente (las teclas tardías viajan por `MpKit`) | `arena.sh` respawn **T** |
| Un teletransporte con solo `net.snap()` en el servidor: el propio jugador y otro ven un salto, nunca un deslizamiento; el control sin él lo ve dibujado a mitad de camino | `arena.sh` teleport **T** |
| Rejoin a un peón que el servidor conservó (despawn_on_leave apagado): sin conexión no tiene teclas apretadas; al volver, el input de la conexión nueva (desde seq 1) lo mueve al instante | `arena.sh` keeppawn **T** |
| Una corrección que el dueño no puede predecir (el servidor lo empuja) se desvanece en pantalla; también con la physics interpolation del motor; el control sin suavizado ve un salto | `arena.sh` correct **T** |
| Demora con que aparece el movimiento de otro jugador (`remote_delay_ms`; tope con `MAX_REMOTE_DELAY_MS`) | `arena.sh` lag **T** |
| `Mp.net_quality()` mide el RTT, la pérdida y el jitter de la red simulada | `arena.sh` lag **T** |
| Compensación de lag: disparos con anticipación a un blanco que camina aciertan; con `--lag-comp=off`, la mayoría erra | `arena.sh` lagshot **T** |
| Un deportivo (`examples/sports_2d`) a 40 ms con jitter: la carrera y la barrida propias, predichas con su estado en `sync_extra`, se corrigen menos de dos ticks de su paso; la pelota y los jugadores se dibujan en un mismo momento (`shared_timeline`); las barridas que tocaron en la pantalla de quien barre ganan la pelota (6 de 6), sin compensación casi nunca | `sports.sh` (ENet y `TRANSPORT=ws`) **T** |
| Pedir la lista de salas (o cualquier llamada al emisor) desde el `_ready` de la escena de arranque: el pedido sale | `probe/issuer_at_ready.tscn` (all.sh) |
| Con predicción, `sync_extra` viaja con la pose; una escena guardada antes avisa | `tests/test_actor_sync.gd`, `tests/test_examples.gd` |
| Buffers adaptativos, calidad de red, historial de poses y frame con el momento visto | `tests/test_input_queue.gd`, `test_net_quality.gd`, `test_lag_comp.gd`, `test_input_frame_view.gd` |
| Suavizado con buffer: el otro jugador se ve parejo | `arena.sh` lag (observe) **T** |
| Inundación de túnel y de `mp_sv_*`: solo pasan las ráfagas | `arena.sh` flood **T** |
| Reglas de sync, cola de input, interpolador, reloj, llamadas, tope | `tests/*.gd` |
| Qué nodos replica el spawner (hechos públicos) | `tests/test_spawner_rule.gd` |

## Partida

| Caso | Prueba |
|---|---|
| `MpState` y el que vuelve: mismo slot con la credencial del asiento, puntos y campana siguen, `player_back` | `arena.sh` rejoin (LAN y dedicado) **T** |
| Puerta de arranque: el que llega después del arranque se rechaza (`match_started`), sin slot ni mundo, y el flow muestra el motivo | `arena.sh` late **T** |
| `late_join`: un recién llegado después del arranque igual se sienta y juega | `arena.sh` latejoin **T** |
| Timeouts de red con el reloj real: un servidor cuyo reloj de juego se adelanta (`--fixed-fps`) igual admite a un cliente a 150 ms | `arena.sh` fastclock **T** |
| Pantalla de carga (`--world-reports-loaded`): el dedicado, el cliente y solo esperan a que su mundo avise que cargó, y después juegan | `arena.sh` reports **T** |
| El fin de una partida en la PC del host (`finish.sh`): el amigo deja su pantalla de fin; `quit` (se cierra `result_quit_delay_s` después, sin «server lost»: `server_closed`), `leave` (`--stay-after-finish-s=30`: sigue arriba hasta que el amigo sale, y ahí se cierra), `again` (el host abre otra privada: la terminada le deja el lugar), `online` (lo mismo con una sala del emisor, `MpOnline`) | `finish.sh` **T** (online: emisor + relay) |
| Un asiento cerrado (`close_seat`): su jugador se queda hasta que se va, después se lo rechaza (`seat_closed`); nunca vuelve a quedar libre con late join ni para un bot; con ticket; antes del arranque; la partida siguiente lo abre | `tests/test_match_gate.gd` |
| Un lobby que se camina (`--pause-while-waiting=false`): mientras la partida espera dos asientos, el primero mueve su peón con predicción y el servidor lo ve; el segundo entra, arranca por `all_loaded` y juegan; el control con la pausa queda quieto | `arena.sh` lobbywalk **T** |
| Un dedicado a mano (`--dedicated`, asientos por defecto) sirve una partida tras otra: mundo nuevo después de una partida terminada cuando se fueron todos, y después de que todos se cayeron pasada la gracia | `arena.sh` survive **T** |
| Reglas de la puerta (llenar, lleno, `need`, gracia, asiento vivo, ticket, `load_timeout`, `all_gone`, `reset`, `late_join`, una credencial o ticket que desplaza una conexión vieja, el mundo del propio servidor: `wait_host`, solo, su timeout) | `tests/test_match_gate.gd` |
| `MpMatch.finish` llega a todos y a la sala | `rooms.sh` public **T TLS** |
| Volver a la partida (botón del lobby) dentro de la gracia | `rooms.sh` rejoin **T** |
| Abandono pasada la gracia: gana el otro | `rooms.sh` abandon **T** |
| El mundo espera pausado (en todos) a que carguen los asientos | `rooms.sh` wait **T** |

## Salas y servidores

| Caso | Prueba |
|---|---|
| Sala pública desde la lista | `rooms.sh` public **T TLS** |
| Sala privada por código, salir y volver, chat | `rooms.sh` private **T** |
| Dos salas a la vez en un servidor de salas | `rooms.sh` tworooms **T** |
| Tope `max_matches` | `rooms.sh` cap **T** |
| Cliente sin TLS contra lobby `wss://` | `rooms.sh` public `TLS=1` |
| Partida privada en la PC con código; código equivocado afuera | `private.sh` **T** |
| Una sala que hospeda un jugador de escritorio por el emisor (el proceso de partida de su PC); un amigo la encuentra en la lista y entra; el emisor la olvida al terminar | `online.sh` |
| Una sala que hospeda el propio juego del host (la forma del navegador): un amigo entra con el código escrito `abc-def`; el host se congela 3 s (SIGSTOP), el amigo espera (`host_silent` / `host_back`) y la partida termina normal; un tercero oye "sala llena", un código inventado "no existe" | `online.sh` |
| Un navegador hospeda una sala (el export web en un Chrome headless: CORS al emisor, el token del relay en la URL); un amigo de escritorio la encuentra por nombre y la juega | `online.sh` (SKIP sin Chrome) |
| Una sala online para 3 con `start_on_timeout` apagado y `late_join`: la partida sigue esperando pasado el tiempo de carga; el host la arranca solo con el botón Start; un bot (en el proceso de partida) camina cada asiento libre; un jugador tarde encuentra la sala en la lista como `playing`, entra (`joined_late`), recibe el peón del bot donde lo dejó y lo mueve con sus teclas; el host gana | `late.sh` |
| Una sala online para 3 sin late join arranca por tiempo con el host solo: sale de la lista del emisor y un intento de entrar da `room_full` | `late.sh` |
| Cada jugador tiene su asiento: el juego de un jugador se cae (SIGKILL); pasada su reserva y dentro de su gracia, otro jugador pide asiento y nunca recibe el suyo; el mismo jugador abre el juego otra vez (misma instalación) y recupera su ticket y su asiento | `late.sh` |
| Las reglas del emisor (salas, asientos, versiones, límites, la lista, hosts en silencio) y HTTP (chequeos, rate limits, CORS, la IP de Fly, los tokens), en Node; el relay aceptando sus tokens | `npm test` en `addons/mp_kit/issuer` |
| Relay: las salas de jugadores piden el token del emisor (ninguno, el secreto, de otra sala, de cliente, de otra clave, vencido → 403), una vez, `max` limita la sala, un host rechazado 4009 lo conserva | `npm test` en `addons/mp_kit/relay` |
| Un host en el navegador con la pestaña oculta sigue simulando (`MpWebKeepAlive`): 60 ticks/s más de 8 minutos en Chromium | medido a mano (una pestaña oculta no se maneja headless) |
| Dos servidores de salas en una máquina (línea de systemd) | `instances.sh` |
| La imagen del servidor (deploy/fly/Dockerfile) construida con el lab: un dedicado y un servidor de salas (sus partidas dentro del contenedor) detrás de un relay local, jugados a través | `docker.sh` (SKIP sin Docker) |
| Asistente: juego nuevo 2D y 3D jugable en red (`game.tres` + `MpWorld`) | `wizard.sh` |
| Asistente: las salas del juego nuevo (menú *Online rooms*, partida, `Mp.leave()` al lobby, Back al boot) | `wizard.sh` |
| `MpWorld` en el editor real: arma sus piezas al abrir la escena y al agregarlo; se guardan | `editor.sh` |
| El asistente corriendo dentro del editor | `editor.sh` |
| `MpGame` llena el flow; `Mp` sin red; `MpWorld` arma, empaqueta y vuelve a cargar | `tests/test_mp_facade.gd`, `tests/test_mp_world.gd` |
| `MpState.watch` (valor actual y después cada cambio), `MpLocalSeat` (el asiento de esta pantalla, `preview_slot` en solo), `MpSpawner.spawn_here` en solo | `tests/test_world_helpers.gd` |
| Cliente web (navegador) contra dedicado WebSocket | `web.sh` (Chrome headless, o abrir la URL a mano) |
| Cliente web por el relay (el servidor hostea una sala del relay) | `TRANSPORT=relay web.sh` |
| Relay: solo hostea quien tiene el secreto (header o query); sin secreto nadie, salvo `RELAY_OPEN=1` | `relay.sh` |
| Relay: una sala con host vivo rechaza a un segundo host (4009, como un puerto en uso) | `relay.sh` |
| Relay: sus reglas (peers falsos) y de punta a punta con clientes ws, en Node (`npm test` en `addons/mp_kit/relay`) | `relay.sh` |
| Relay: una partida rechazada vuelve a lanzarse en otro puerto y solo se anuncia la que escucha | `tests/test_launcher_relay_retry.gd` |
| Relay de punta a punta: con todos los puertos menos uno tomados, la partida privada arranca en el libre y se juega | `relayfault.sh` clash |
| Relay: un dedicado muerto (kill -9) y arrancado otra vez enseguida vuelve a tener su sala | `relayfault.sh` restart |
| Relay: con el host congelado, otro dedicado se rechaza y se cierra; cuando el relay suelta al mudo, un tercero entra | `relayfault.sh` frozen |
| Ventanas visibles: LAN, dedicado y salas, también por relay (`play.sh … --watch`) | `play.sh` |
| Partida privada: invitación en el HUD, segundo clic, otra partida privada en la misma PC (también por relay) | `private.sh` **T** |
| Botón Leave mientras la partida espera asientos (mundo pausado) | `rooms.sh` wait |
| `deploy.sh` (comandos que correría), también con `--transport relay` y el secreto aparte | `deploy.sh … --dry-run` |

## No cubierto acá (y por qué)

| Caso | Motivo |
|---|---|
| Export de Linux y un VPS real | requieren las plantillas de export de Linux y un VPS de prueba |
| El relay corriendo en Railway | es el mismo `server.mjs` que se prueba local; Railway no se toca desde acá |
| Clientes web por el relay con `wss://` público | requiere el dominio de Railway (por `ws://` local sí: `TRANSPORT=relay web.sh`) |
| Export *Dedicated Server* arrancado sin `--dedicated` | la etiqueta `dedicated_server` solo existe en un export |
