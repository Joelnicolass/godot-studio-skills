# Changelog de MpKit

Las versiones anteriores a 0.19.0 están en el historial de git del repo del kit (los commits «MpKit 0.x.y: …»).

## 0.30.2

- **La imagen de Docker y `fly.toml` parten de Godot 4.8** (decían 4.7.2). `deploy/fly.sh` sigue tomando la versión del `godot` de tu PATH o de `--godot`.
- **Guía:** exportar con Godot 4.8 conserva los `Packed*Array` de los recursos, que la 4.7.2 vaciaba. El objeto que queda sin liberar al salir, por un script cargado en un hilo, sigue en la 4.8.

Qué actualizar: nada, si tu juego está en Godot 4.8. Si se queda en la 4.7, decilo: `--godot 4.7.2` a `fly.sh` (cada corrida escribe una versión en `fly.toml`: la que le pasás o la del `godot` de tu PATH), o `--build-arg GODOT_VERSION=4.7.2` si armás la imagen a mano. `MpKit.VERSION` pasa a 0.30.2, así que el servidor y los clientes tienen que correr el mismo build.

## 0.30.1

- **`Mp.player(slot)` funciona en un mundo sin `MpWorld`:** en uno armado por vos con un `MpSlotSpawner`, como el ejemplo `arena_2d`, daba null para todos los asientos. Ahora les pregunta a los `MpSlotSpawner` de la escena. Con un `MpWorld` no cambia nada.

Qué actualizar: nada en tu proyecto. `MpKit.VERSION` pasa a 0.30.1, así que el servidor y los clientes tienen que correr el mismo build.

## 0.30.0

- **`MpOrders.publish(name, args)`:** el servidor agrega lo que no mandó ningún asiento (los dados que tiró, lo que hizo un monstruo, el resultado de una jugada). Sin juez: todos lo reciben en orden como `applied(seq, 0, name, args)` (el slot 0 es el servidor), queda en el historial para el que carga tarde o vuelve, y `state_hash` lo controla como a cualquier jugada. Lo pidió un juego.
- **`MpOrders.server_only`:** prendido, solo el servidor le agrega cosas (`publish`, `submit_as`): un registro de hechos aparte de las jugadas de los asientos. El `submit` de un asiento, también el del host, vuelve como `rejected` con `MpOrders.SERVER_ONLY` y nunca llega al juez.
- **Lo que se pide mientras se aplica una jugada la espera:** `publish`, `submit_as` y `begin` llamados desde tu `applied` o desde tu juez corren cuando esa jugada ya salió a todos, en el orden en que se pidieron. Antes, un `submit_as` desde `applied` salía antes que la jugada que lo causó, y un cliente pedía todas las jugadas de nuevo. Un handler que siempre pide otra se corta después de `MpOrders.CHAIN_MAX` (1000) seguidas, con un error.
- **Los textos del HUD se traducen:** `MpStartButton`, `MpWaitingLabel` y `MpInviteLabel` pasan su `text_format` por tus traducciones (`atr`), y `MpWorld` escribe «Leave» en el Text del botón, donde lo podés cambiar en el inspector (Godot lo traduce como el de cualquier Button).
- **Ejemplo:** `turns_2d` publica el final de cada partida desde su propio `applied` y lleva el marcador con eso; el marcador viaja con el `begin` de la próxima partida. `mpkit_lab/run/turns.sh` controla que en el cliente el final llegue justo después de la última jugada, sin resync.

Qué actualizar: nada en tu proyecto. Si publicabas hechos con un segundo `MpOrders` y un juez que solo los aceptaba mientras una bandera tuya estaba prendida, usá `publish` en un `MpOrders` con `server_only`. Un `MpWorld` que ya está en tus escenas conserva su botón Leave con el Text vacío («Leave» al jugar): escribí ahí tu texto si querés otro. `MpKit.VERSION` pasa a 0.30.0, así que servidor y clientes tienen que correr el mismo build.

## 0.29.0

- **Un cliente que manda de más no pierde nada:** pasado `custom_limit` (30 por segundo, 60 de golpe), `send_custom` guarda sus mensajes en el cliente y los manda en orden apenas puede. Antes el servidor los descartaba sin avisar, y con `MpOrders` una jugada descartada dejaba al cliente esperando para siempre (ni `applied` ni `rejected`). Lo encontró Albores con bots en los clientes.
- **`MpKit.custom_refused(channel, data, reason)`:** en el cliente que lo mandó, un mensaje que nunca llegó a `custom_received`: `CUSTOM_TOO_BIG` (más que `custom_max_bytes`), `CUSTOM_NO_SEAT` (mandado antes de `slot_assigned`) o `CUSTOM_RATE_LIMITED` (más de 256 esperando, o el servidor igual los recibió amontonados). El servidor le avisa al cliente unos pocos por segundo como mucho. `MpOrders` lo convierte en `rejected(name, args, reason)`: cada `submit` termina en `applied` o en `rejected`.
- **`MpOrders.caught_up(seq)`:** un cliente tiene todas las jugadas que el servidor tenía para él (después de cargar, de volver o de `resync()`) e `is_replaying()` vuelve a ser falso. Lo pidió Albores.
- **Se acabó `Unable to send packet on channel 0, max channels: 0` en el servidor:** cuando MpKit cortaba a un peer (rechazado, o su asiento recuperado por su jugador) el servidor le seguía mandando mientras ENet cerraba la conexión. Ahora corta por `SceneMultiplayer`, que deja de mandarle en el acto; `peer_disconnected` y `peer_left` siguen llegando, ahora. El servidor de salas también.
- **Tampoco cuando dos clientes se van en el mismo tick** (todos salen cuando termina una partida): el servidor le avisaba al segundo que se había ido el primero mientras ENet lo cerraba. El servidor de MpKit y el lobby ahora corren con `server_relay` apagado: un cliente solo habla con el servidor, como ya pasaba por el relay. Un cliente ya no puede mandarle un RPC a otro cliente a través del servidor (ningún patrón de MpKit lo hacía).
- **Salas largas en la PC de un jugador** (privadas u online): la partida toma `rejoin_grace_s` del `MpFlow` del juego (siempre era 60 s), espera a los asientos lo que diga `load_timeout_s` cuando pasa de 60 s, y dura lo que diga el nuevo `MpFlow.match_max_s` (2 h por defecto, como antes; 0 = sin tope; `--match-max-s=`). Antes, una sala de 6 h se cerraba a las 2 h. `MpLobbyConfig.match_max_s` = 0 también es sin tope. Lo pidió Albores.
- **`--seat-log` en un dedicado que corre una partida tras otra** imprimía cada línea una vez por cada partida anterior: sus handlers ahora se van con su `MpMatch`.
- **Lab:** `tests/test_custom_pacing.gd` (un servidor y clientes reales en un proceso: 150 mensajes de golpe llegan todos y en orden, lo que el servidor rechaza vuelve, a un peer cortado no se le manda nada más, a dos clientes que se van juntos no se les manda nada); `run/turns.sh` manda 80 jugadas de golpe desde el cliente (todas llegan al juez) y revisa `caught_up` al volver.

Qué actualizar: nada en tu proyecto. Si espaciabas a mano los mensajes de tu cliente, podés sacarlo; si esperabas el final del historial con `call_deferred`, `caught_up` lo dice. Un juego que echa peers por su cuenta debería usar `MpKit.reject_peer`. Si un cliente tuyo mandaba `rpc()` a los otros clientes, mandalo al servidor y que el servidor lo reparta (`to_all`, `broadcast_custom`). `MpKit.VERSION` pasa a 0.29.0, así que servidor y clientes tienen que correr el mismo build.

## 0.28.0

- **Probar online en tu PC:** `bash addons/mp_kit/deploy/online_local.sh <game_id> [max_players]` levanta un emisor y un relay locales para tu juego (claves y secreto nuevos en cada corrida, nada escrito en el proyecto) e imprime cómo abrir cada copia. Reemplaza los scripts propios que tenían El Eternauta y la web de insultos.
- **`?issuer=` en el build web:** `?issuer=http://127.0.0.1:8891` en la dirección de la página hace lo mismo que `--issuer-url=` en escritorio, para probar con el emisor local. Solo toma una dirección local (localhost, 127.0.0.1, [::1]): una página de internet no puede apuntar el juego a otro servidor. Lo hacía Intervendoom por su cuenta.
- **El log de los asientos:** `--seat-log` en el servidor (o `MpMatch.log_seats`) escribe una línea por evento: «MpKit seats: seat 2 in», «seat 2 loaded (1/2)», «match started (all_loaded)», «seat 2 away», «seat 2 back», «seat 3 abandoned (grace_over)», «seat 3 closed», «peer N turned away (match_started)». Lo tenía Sacrifice (`SeatPresence`).
- **Volver al asiento de LAN después de cerrar el juego:** con `MpFlow.remember_seats` (o `--remember-seats`) el cliente guarda la credencial de su asiento en `user://` y vuelve a él aunque el juego se haya cerrado, dentro de la gracia. Apagado de entrada; dos copias en una PC, cada una con su `--seat-file=`. Lo pidió Albores.
- **Lab:** `run/remember.sh` (un cliente matado, uno sin credencial rechazado, uno con su archivo de vuelta en su asiento, y el log de los asientos del host) y `run/local_online.sh` (el script local, sin Godot).
- **Docs:** la forma de `version`, `kit` y `session` para el emisor (issuer/README.md).

Qué actualizar: nada en tu proyecto; todo lo nuevo viene apagado. Si tu juego tenía su propio script para un emisor local, podés cambiarlo por `deploy/online_local.sh`. `MpKit.VERSION` pasa a 0.28.0, así que servidor y clientes tienen que ir con el mismo build.

## 0.27.0

- **`MpSeatState`: lo que solo ve un asiento** (su mano de cartas, su munición, su objetivo secreto), al lado de lo público de `MpState`. El servidor escribe `set_value(slot, key, value)` y solo la máquina de ese asiento lo recibe (`changed`, `watch`), otra vez cuando carga tarde o vuelve. Es del asiento, no del jugador: el que lo toma después (un jugador tarde, un bot) lo encuentra ahí. Lo pidió El Eternauta (su `PrivateChannel`).
- **`MpSeatBots`: bots en los asientos libres.** Pone tu `bot_scene` en cada asiento que nadie ocupa cuando arranca la partida o se abandona uno, lo saca (soltando sus teclas) cuando un jugador toma el asiento, y nunca vuelve a un asiento cerrado. Le da al bot su `slot`, el `pawn` y el `input` del asiento. Solo, llena los otros asientos. Lo pidieron El Eternauta (`SquadBots`) e Intervendoom (`bot_filler`).
- **`MpOrders.of(nodo)`** lo encuentra desde cualquier lado.
- **Ejemplo `cards_2d`:** la carta más alta para tres, sin peones, con `MpOrders`, `MpSeatState` y `MpSeatBots`. `mpkit_lab/run/cards.sh` lo juega en red: el host arranca solo con bots, un cliente entra tarde, toma el asiento de un bot con la mano que tenía, se va y vuelve.
- **`bots_2d`** pone sus bots con `MpSeatBots` (`bot.tscn`) en vez de su propio código.
- **Guía:** §7.12 (`MpSeatState`), «Bots en los asientos libres» con `MpSeatBots` (§7.5), y `--start-seats` en un listen host no cuenta el asiento del host.

Qué actualizar: nada en tu proyecto. Si tu juego llena asientos con bots a mano, podés cambiarlo por un `MpSeatBots`. `MpKit.VERSION` pasa a 0.27.0, así que servidor y clientes tienen que ir con el mismo build.

## 0.26.0

- **`MpOrders`: las jugadas de un juego sin peones** (por turnos, de cartas, de tablero, las órdenes de un RTS). Un nodo en el mundo:
  - un asiento manda `submit(name, args)`;
  - el servidor pregunta a tu `judge` y numera las que acepta;
  - todos reciben `applied(seq, slot, name, args)` en el mismo orden, el servidor también, y el rechazo le llega solo al asiento que la mandó (`rejected`).
  - `begin(start)` arranca la partida con tu semilla.
  - El que carga tarde, vuelve o pide `resync()` recibe `began` y todas las jugadas otra vez (`is_replaying()`), en partes que entran en el relay.
  - Con `state_hash`, cada jugada lleva el hash del servidor y un peer distinto recibe `desynced(seq)`.
  - Solo y en el host, todo corre al toque; un bot juega desde el servidor con `submit_as`.
- **Ejemplo `turns_2d`:** un tres en línea por turnos sin peones, con `MpOrders`. `mpkit_lab/run/turns.sh` lo juega en red: un host y un cliente que se va a mitad de partida, vuelve y sigue.
- **Un `MpWorld` sin Player Scene es un juego sin peones.** Ya no avisa, ningún asiento recibe peón y el servidor igual sabe cuándo cargó cada cliente (`client_world_ready`).
- **`MpKit.slot_of_sender(from_peer)`:** el asiento que mandó un mensaje del túnel, igual en solo, en el host y en un cliente. `slot_for_peer(1)` da 0 jugando solo.
- **`broadcast_custom` desde un handler de `custom_received`** ya no se pierde en silencio: sale justo después del mensaje que se atiende, en el orden pedido. El mismo canal con los mismos datos (un eco) se descarta con un aviso, y una cadena que nunca termina se corta a los 256 (`CUSTOM_CHAIN_MAX`).
- **Un canal fuera de `custom_channels`** avisa una vez en vez de perderse sin decir nada.
- **`Mp.player(slot)` y `pawn_for(slot)` en un cliente** encuentran el peón que hizo el servidor; antes daban null.
- **La compensación de lag** mueve también los cuerpos y áreas que cuelgan del actor (una hurtbox `Area3D`), no solo el actor.
- **Un rechazo de entrada queda en el log** del servidor y del cliente, con su motivo.
- **`MpWorld` avisa en el editor** si es la raíz de la escena: ahí arma piezas 2D y no puede ubicar a los jugadores.
- **Presets de export de ejemplo:** dejan afuera los ejemplos, tests, archivos de deploy y herramientas del editor del kit.
- **Guía:**
  - lo que más les costó a otros juegos, al principio;
  - juegos por turnos (§7.9);
  - qué le llega al que carga tarde o vuelve (§7.10);
  - el túnel con sus topes (§7.11);
  - dos ventanas sin clics y los flags de la puerta (§8);
  - el bug de Godot 4.7.2 que vacía los `Packed*Array` al exportar y el origen de un iframe (§11);
  - lo que sorprende del emisor (§10).

Qué actualizar: nada en tu proyecto. Si tu juego hacía un `broadcast_custom` desde `custom_received` y contaba con que se ignorara, ahora sale. `MpKit.VERSION` pasa a 0.26.0, así que servidor y clientes tienen que ir con el mismo build.

## 0.25.2

- **Iconos propios en el editor:** cada nodo y recurso del kit tiene el suyo, del color del kit: se ven en el árbol de escena, en «Agregar nodo» y en el FileSystem.

Qué actualizar: nada en tu proyecto. `MpKit.VERSION` pasa a 0.25.2, así que servidor y clientes tienen que ir con el mismo build.

## 0.25.1

- **El asistente genera nombres únicos (`%`) en lugar de rutas `$`.** `Setup game...` escribe el script del jugador con `%MpActor`, `%MpInput` y `%Visual`, y marca esos nodos como nombre único en la escena (`unique_name_in_owner`). `examples/minimal_2d` queda igual a lo que genera. **MpKit: New session flow...** escribe `res://autoloads/session_flow.tscn` (más su `.gd`) en lugar de `res://glue/`, y las rutas de ejemplo del kit (`main/boot.tscn`, `levels/<nivel>/<nivel>.tscn`) siguen el layout por carpetas por tema. `examples/bots_2d`: el bot ya no busca el `MpInput` en su padre; `world.gd`, que lo crea, se lo pasa, y lleva su propio registro de peón a bot.

Qué actualizar: nada en tu proyecto. `MpKit.VERSION` pasa a 0.25.1, así que servidor y clientes tienen que ir con el mismo build.

## 0.25.0

- **Una sola línea de tiempo.** `MpActor › Smoothing › shared_timeline`: todo actor `BUFFERED` con esto prendido se dibuja en el mismo momento del servidor, al retraso adaptativo más grande que necesite alguno (sube y baja de a poco, como el de uno solo). Antes cada actor calculaba el suyo, y la pelota podía verse un tick corrida de los pies que la tocan. Apagado por defecto. Lo pidió futbolito-match.
- **Sin adivinar.** `MpActor › Smoothing › max_extrapolate_s` (0,1 s, como antes): pasado el último estado, cuánto sigue un proxy con su movimiento antes de esperar. En 0 espera enseguida.
- `MpActor.draw_delay()`: cuánto atrás se dibuja un proxy ahora.
- **La lista de salas desde el arranque.** Una llamada al emisor (`MpFlow.online_rooms()`, `host_online()`, `join_online()`) hecha desde el `_ready` de la escena de arranque nunca salía: el kit sumaba su `HTTPRequest` a la raíz mientras la raíz todavía armaba sus hijos, y fallaba con `ERR_UNCONFIGURED`. Ahora lo suma al frame siguiente y espera a que esté listo. Lo encontró futbolito-match.
- **GUIDE §7.8, «Sin predicción: todo en una línea de tiempo»**: cuándo conviene en un juego de pelota (el ping como lag de las teclas, sin saltos), cómo se configura, y el lag medido de la tecla a la pantalla a 80 ms por tramo con 2 % de pérdida: 290 ms con un buffer fijo de 0,1 s, 235 ms adaptativo y 200 ms sin buffer. Sin predicción, el servidor aplica las teclas más nuevas: no hay cola de teclas que acortar.
- `examples/sports_2d`: la pelota y los jugadores con `shared_timeline`. Su jugador anda también con la predicción apagada (el servidor corre el mismo `mp_move` en `_physics_process`): apagala en el inspector, guardá la escena y queda el caso de §7.8 «Sin predicción».
- **Tests:** 157 del kit (el jugador del ejemplo sin predicción corre y se barre; dos proxies que comparten se dibujan al mismo retraso, el que cubre al más lento; uno que no comparte sigue con el suyo; con `max_extrapolate_s` en 0 espera en el último estado). `mpkit_lab/probe/issuer_at_ready.tscn` (en `all.sh`) pide al emisor desde el `_ready` de la escena de arranque, contra un emisor de prueba local. `mpkit_lab/run/sports.sh` comprueba por red que la pelota y el portador se dibujan en el mismo momento (0 s de diferencia), y ahora pide que la carrera y la barrida propias se corrijan menos de dos ticks de su paso (con más corridas se vieron 5,4 px corriendo y 9 px en la barrida: un frame que el servidor tuvo que suponer, en un giro).

Qué actualizar: nada; lo nuevo está apagado por defecto. `MpKit.VERSION` pasa a 0.25.0, así que servidor y clientes tienen que ir con el mismo build.

## 0.24.0

- **La predicción ya no se corrige en cada acción.** En un `MpActor` con predicción, cada valor de `sync_extra` que no era una pose ni una velocidad (un contador de dash o de barrida, un stun, la dirección) se mandaba cuando cambiaba, en otro paquete que la pose. La reconciliación volvía a la pose del servidor y repetía las teclas desde el estado de otro tick. Medido con un dash contado en `sync_extra`, a 40 ms con jitter: 35 px de corrección promedio (picos de 133 px) por ENet y por WebSocket. Ahora, con predicción, todo `sync_extra` viaja con la pose en cada envío, y la corrección baja a 0,5-1,3 px. Lo encontró futbolito-match: sus barridas se veían tarde y su jugador se corregía todo el tiempo.
- **Un deportivo en tiempo real.** Ejemplo nuevo `examples/sports_2d/`: dos contra dos, con una pelota del servidor dibujada `BUFFERED` y, en los pies del que la lleva, en su propia pantalla. La carrera y la barrida son predichas, con su estado en `sync_extra`. El quite se juzga contra donde el que se barre veía al rival (`seen_position_of`), y el partido arranca cuando entraron todos. La GUIDE suma §7.8, con el caso, las siete reglas y qué hacer con un motor central.
- **Tests:** 154 del kit:
  - con predicción, `sync_extra` va con la pose, y una escena vieja ya no coincide (avisa);
  - el ejemplo guardado para predecir;
  - un partido solo con barrida, gambeta, patada y gol.
- **Lab:** `mpkit_lab/run/sports.sh` juega el ejemplo con un dedicado y dos clientes, a 40 ms por tramo con jitter, por ENet y por WebSocket:
  - las barridas que tocaron en la pantalla de quien barre ganan la pelota 6 de 6 con compensación de lag, y entre 0 y 3 de 6 sin ella;
  - la carrera y la barrida propias se corrigen menos de un tick de su paso (4 a 6 px). Con el envío viejo, la barrida propia se corregía 70 px.

Qué actualizar: abrí en el editor cada escena con un `MpActor` con predicción y `sync_extra`, y guardala (MpKit avisa al jugar: «its saved MpSync is out of date»). Hasta que la guardes, sigue mandando esos valores aparte. Cambia lo que se manda, así que `MpKit.VERSION` pasa a 0.24.0: servidor y clientes tienen que ir con el mismo build.

## 0.23.0

- **Sacar el peón de un jugador conectado no deja errores.** Hasta acá, después de `MpActor.despawn()` el servidor escribía, por cada peón, `Node not found: ".../Pawn_N/MpInput"`, `Failed to get cached node` e `Invalid packet received`. Eran las teclas que el cliente mandó antes de enterarse de que el peón ya no estaba. Un host corrido con `--fail-on-error` (un CI, un harness de pruebas) se cortaba ahí, y el depurador del editor las mostraba en rojo cada vez que moría un jugador. Ahora los cuadros de entrada de `MpInput` y las llamadas `MpActor.to_server` viajan por `MpKit`, que vive siempre, con una clave por nodo (`MpKit.route_key`: su camino, igual en todos los peers). Lo que llega para un nodo que ya no está (murió) o que todavía no llegó se descarta sin decir nada. Lo pidió El Eternauta: su prueba de RFC-020A corre con `--fail-on-error`.
- **Para tu juego no cambia nada:** `to_server`, `MpInput` y su lectura siguen igual, también la lista de quién puede llamar (`callers`), el tope de tamaño y el límite de llamadas.
- **Cambio de protocolo:** los RPC internos `MpInput.rpc_frames` / `rpc_slack` y `MpActor.rpc_server_call` / `rpc_server_call_seen` pasan a `MpKit.rpc_input_frames`, `rpc_input_slack` y `rpc_actor_call`. Un build de 0.22 y uno de 0.23 no se entienden.
- **Tests:** 151 del kit (`test_routes.gd`: cada `MpInput` y `MpActor` toma su clave al entrar y la devuelve al salir; un cuadro, una llamada o un aviso de pacing para un peón que ya no está se descarta sin error; un peón hecho de nuevo con el mismo nombre toma la misma clave). `mpkit_lab/run/arena.sh respawn` ahora saca el peón mientras su jugador aprieta teclas y exige cero `Node not found` en el servidor y en el cliente. Pasa todo `arena.sh` por ENet, y `dedicated`, `respawn`, `lag` y `flood` por WebSocket y el relay; también `rooms.sh` (public, rejoin, abandon), `private.sh`, `finish.sh`, `online.sh`, `late.sh` y `session.sh`.

Qué actualizar: `MpKit.VERSION` pasa a 0.23.0, así que servidor y clientes tienen que ir con el mismo build. Si tu juego llamaba a mano a `rpc_server_call` o `rpc_frames` (no estaban documentados), usá `to_server` y `MpInput`.

## 0.22.1

- **Un peón que tu juego libera se olvida.** Hasta acá, después de `MpActor.despawn()` (murió) el `MpSlotSpawner` guardaba el peón liberado. `pawn_for(slot)` y `spawn_slot(slot)` fallaban en el servidor (`Trying to return a previously freed instance`), y también cuando ese jugador se iba (`despawn_on_leave`). Ahora `pawn_for` da `null`, `spawn_slot` crea uno nuevo y el que se va no deja nada que liberar. Un peón que vuelve en el mismo frame en que murió entra apenas sale el viejo (desde el frame siguiente) y conserva el nombre `Pawn_<slot>` en todos los peers; antes salía `Pawn_3`. Lo encontró El Eternauta: su jugador muerto sigue mirando y después se va.
- **Tests:** 148 del kit (4 nuevos en `test_slot_spawner.gd`; los 3 que tocan el peón liberado fallan con el spawner de 0.22.0). `mpkit_lab/run/arena.sh respawn`: un dedicado saca el peón de P1 y lo vuelve a crear en el mismo frame; el cliente ve el `Pawn_1` nuevo y lo mueve; después muere del todo, se cierra el asiento y el jugador se va, sin errores. Pasa por ENet, WebSocket y el relay; `dedicated`, `keeppawn`, `latejoin` y `late.sh` siguen en verde.

Qué actualizar: nada. `MpKit.VERSION` pasa a 0.22.1, así que servidor y clientes tienen que ir con el mismo build.

## 0.22.0

- **Un asiento que se cierra.** `Mp.gate().close_seat(slot)` (servidor): nadie vuelve a sentarse en ese asiento en esta partida. Ni un recién llegado (`late_join`), ni un bot tuyo (`vacant_slots()` ya no lo da), ni su propio jugador cuando se fue: se lo rechaza con `seat_closed`, y el flow lo muestra con `seat_closed_status`. Llamalo cuando el peón de ese asiento quedó afuera de la partida para siempre (murió, escapó) y tu juego lo sacó. Su jugador, mientras siga conectado, se queda: tu juego decide qué ve (una cámara de espectador, su pantalla de fin). Cuando se va, el asiento abandona al instante (`player_abandoned`, motivo `seat_closed`): no hay gracia que esperar. Antes del arranque, la partida deja de esperarlo. Una sala online o privada deja de repartirlo (`closed_slots()`), y `held_slots()` ya no lo cuenta. Señal nueva `seat_closed(slot)`. Lo pidió El Eternauta: el que murió o escapó no vuelve a entrar a un asiento sin peón.
- **Terminar no es «se perdió el servidor».** Si el servidor se va después de que la partida terminó (`MpMatch.finish`), el cliente ya no recibe `MpKit.server_lost`: recibe la señal nueva `MpKit.server_closed`, y el `MpFlow` vuelve al lobby o al menú sin el aviso «Lost the server». Lo mismo si después del final el host queda en silencio hasta `host_silent_timeout_s`. `server_lost` queda para la caída de verdad, con la partida en curso.
- **La pantalla de fin espera al jugador.** Knob nuevo `stay_after_finish_s` en el `MpFlow` (grupo nuevo **Match end**, `--stay-after-finish-s=`), 0 por defecto. Con más de 0, una partida terminada en la PC del host (privada u online, `MpLocalServer`) sigue arriba mientras sus jugadores estén adentro: leen tu pantalla de fin y salen con un clic (`leave_match()`, `MpLeaveButton`). El proceso se cierra cuando se va el último, nunca antes de `result_quit_delay_s` y como mucho a los `stay_after_finish_s`. En 0, como antes: se cierra `result_quit_delay_s` (3 s) después del resultado y el que sigue adentro vuelve al lobby o al menú. La partida de un servidor de salas lo toma de su `MpLobbyConfig.stay_after_finish_s` (en `agent_fields`). Lo pidió El Eternauta: su pantalla de fin queda hasta que el jugador hace clic.
- **Una partida terminada que sigue arriba no es la que corre.** `MpLocalServer.running()` ya no la devuelve, `is_finished()` dice que terminó e `invites()` queda vacío. `MpLocalServer.start_on()` y `MpFlow.host_online()` la cierran y abren una nueva; los que seguían leyendo vuelven al menú sin «server lost». La sala online deja de repartir asientos (`MpOnline.is_finished()`) y se cierra en el emisor cuando se va su proceso de partida. `MpMatchLauncher.is_finished(id)`.
- **Tests:** 144 del kit:
  - `close_seat`: el jugador se queda hasta que se va y después se lo rechaza; el asiento nunca vuelve a quedar libre con late join; con ticket; antes del arranque; en la partida siguiente.
  - `server_closed` contra `server_lost`.
  - `stay_after_finish_s` viaja a la partida.

  `mpkit_lab/run/finish.sh`: un amigo con su pantalla de fin, en cuatro modos (`quit`, `leave`, `again`, `online`). Pasa por ENet; `quit`, `leave` y `again` también por WebSocket y el relay; `online`, por el emisor y el relay de la corrida. `private.sh`, `online.sh`, `late.sh`, `rooms.sh public`, `session.sh lost` y `arena.sh latejoin` siguen en verde.

Qué actualizar: `MpKit.VERSION` pasa a 0.22.0, así que servidor y clientes tienen que ir con el mismo build. Si tu juego escuchaba `MpKit.server_lost` para saber que la partida terminó, escuchá `MpMatch.finished` (o `MpKit.server_closed`). Para una pantalla de fin que espera el clic, poné `stay_after_finish_s` (por ejemplo 120) y llamá a `leave_match()` desde tu botón.

## 0.21.0

- **Un lobby que se camina.** Nuevo knob `pause_while_waiting` en el `MpFlow` (grupo **Match start**, `--pause-while-waiting=false`), prendido por defecto. Apagado, nadie se pausa mientras la partida espera a sus asientos: los jugadores que ya cargaron mueven su peón, con predicción, igual que después del arranque, mientras llegan los demás. La puerta no cambia: cuenta las cargas (también con `world_reports_loaded`), arranca por `all_loaded`, Start now o `load_timeout_s`, y el que llega durante la espera se sienta y camina. Lo pidió El Eternauta: su refugio, con un mapa en un atril, se camina mientras llegan los demás.
- **Lo que le toca al juego:** frenar sus propios sistemas (el reloj del día, las amenazas, los bots) hasta el arranque, con `MpMatch.waiting`, `waiting_changed` (todos los peers) y `all_loaded` (servidor). Explicado en [GUIDE 7.5](GUIDE.md#75-inicio-y-fin-mpmatch), «Un lobby que se camina».
- **Viaja a cada partida:** una partida en la PC del host (privada u online) lo toma del `MpFlow` del juego; la de un servidor de salas, de su `MpLobbyConfig` (`pause_while_waiting`, en `agent_fields`). `MpMatchGate.pause_while_waiting`; `pause_clients` solo cuenta con la pausa prendida.
- **Tests:** 136 del kit (la puerta sin pausa: espera, arranca por carga, por el host y por tiempo, solo; un cliente se pausa solo si el servidor lo pide; el knob viaja a la partida). `mpkit_lab/run/arena.sh lobbywalk`: un dedicado que espera dos asientos sin pausa, el primero camina con predicción mientras espera, el segundo entra y arranca; y el control con la pausa. Pasa por ENet, WebSocket y el relay.

Qué actualizar: nada. Para un lobby que se camina, apagá `pause_while_waiting` y frená lo que es de la partida hasta `MpMatch.all_loaded`.

## 0.20.1

- **El host arranca su partida solo si el juego lo pide.** Nuevo knob `host_can_start` en el `MpFlow` (grupo **Match start**, `--host-can-start=true`), apagado por defecto. Prendido, el que abrió una partida en su PC (privada u online, el slot 1) ve **Start now** y la arranca con los que ya cargaron. En 0.19.0 y 0.20.0 eso estaba siempre prendido; ahora, por defecto, una partida en la PC del host arranca como en 0.18: cuando cargaron todos o pasó el tiempo de carga. Con `start_on_timeout` apagado prendé también `host_can_start`: si no, nadie arranca una partida a la que un asiento nunca llega. El listen host (Host LAN, un navegador que hospeda) puede arrancar como siempre.
- **Ejemplo** `examples/bots_2d/`: una partida que espera en el mundo hasta que el host la arranca (`start_on_timeout` apagado, `host_can_start`), con un bot en cada asiento libre (`world.gd`, `bot.gd`: aprieta las teclas del jugador con `MpInput.bot_press`) y jugadores que entran tarde y toman el lugar de un bot (`late_join`). Usa el jugador de `minimal_2d`. Lo juega `tests/test_examples.gd`.
- **Emisor: un asiento que el host suelta queda libre enseguida.** Si un jugador se caía y su gracia terminaba antes de que venciera su reserva del emisor (2 × `ISSUER_TOKEN_TTL_S`, 2 minutos desde que entró), el que llegaba tarde recibía `room_full` aunque el host ya informaba ese asiento como libre. Ahora, cuando el host deja de informarlo en `held`, su reserva se suelta también. Un host sin `held` (MpKit 0.19 o anterior) sigue como antes. Lo encontró El Eternauta.
- **Tests:** 133 del kit, 31 del emisor.

Qué actualizar: si usabas el arranque por el host de 0.19 o 0.20 en una partida en la PC del host, prendé `host_can_start` en el `MpFlow`.

## 0.20.0

- **Cada jugador tiene su asiento en una sala online.** El ticket que el emisor le da al entrar es el suyo. Mientras está en la partida o ausente dentro de la gracia, el emisor no le da ese asiento a nadie más: ni desde la lista, ni con el código de sala, ni a uno que llega tarde. El host se lo informa al emisor en cada latido (`held`). Vuelve el mismo juego (el kit recuerda el ticket), el mismo juego reabierto en la misma PC (el emisor reconoce la instalación) o quien muestre el ticket: `MpIssuer.seat_ticket(code)` y `MpFlow.join_online(code, ticket)`. Pasada la gracia el asiento queda libre (con `late_join`) o cerrado.
- **Emisor:** `PUT /v1/rooms/:code` acepta `held` (opcional) y `POST /v1/rooms/:code/join` acepta `ticket` (rechazo nuevo: `bad_ticket`). Para que la reserva valga hay que desplegar el emisor nuevo; con el emisor anterior el kit anda como en 0.19.
- **Tests:** 132 del kit, 30 del emisor; `mpkit_lab/run/late.sh` parte 3.

## 0.19.0

- **Arranque explícito:** `start_on_timeout` (`MpFlow`, `MpLobbyConfig`, `--start-on-timeout=false`). Apagado, la partida nunca arranca por tiempo: espera a todos, o a que el host la arranque.
- **Unirse tarde con ticket:** `late_join` vale también en una partida en la PC del host (privada u online). El que llega entra al asiento de su ticket y la puerta emite `joined_late(slot)`. Una sala online con late join sigue en la lista mientras tenga asientos libres.
- **Bots en los asientos libres:** `Mp.gate().vacant_slots()` dice qué asientos nadie ocupa. `MpInput.bot_press` / `bot_release` / `bot_release_all` / `bot_set_value` son las teclas de un bot en el servidor (y en solo), leídas como las de un jugador: el mismo `mp_move`. `MpInput.has_player()` dice si un jugador juega ese asiento. El que toma el asiento se queda con el peón tal cual.
- **MpRelayPeer** descarta los paquetes en cola de un peer que se fue o que el host echó: ya no aparece `!connected_peers.has(sender)` en el log.
- **Tests:** 130; e2e nueva `mpkit_lab/run/late.sh`.

## Cambios de comportamiento (0.19.0 y 0.20.0)

Lo nuevo es opcional y viene apagado (`start_on_timeout` prendido, `late_join` y `host_can_start` apagados). Esto, en cambio, cambió para todos; son correcciones:

- **Un ticket válido ya no vence.** Antes, el ticket de un asiento que nadie tomó vencía a los `ticket_ttl_s` (60 s) de creada la partida, y el que llegaba oía `rejected`. Ahora decide la puerta: `match_started` si la partida arrancó sin late join, o entra con late join. `rejected` queda solo para un ticket que no es de ningún asiento. `ticket_ttl_s` solo cierra una partida a la que nunca entró nadie.
- **Sin late join, una sala online sale de la lista al arrancar.** El emisor no reparte más asientos (`room_full`); antes la sala seguía listada y el que entraba era rechazado. En un navegador que hospeda, los asientos en gracia cuentan como ocupados.
- **El asiento de un jugador en gracia no se le da a otro.** Antes, pasada la reserva del emisor (2 minutos), otro jugador podía recibir el ticket de un jugador caído, entrar como si volviera y quedarse con su peón y sus datos. Con el emisor de 0.20.0 nunca pasa (ver 0.20.0).
- **Red: todos los jugadores necesitan la misma versión de MpKit.** 0.19.0 cambió los RPC de la puerta de arranque (`rpc_state`, `rpc_start`): un build con MpKit 0.18 no juega con uno con 0.19 o más nuevo. El emisor compara la versión del juego, no la del kit, así que al actualizar MpKit subí **Project Settings › Application › Config › Version**: dos builds distintos no se cruzan en una sala online. En LAN no hay ese chequeo: actualizá todas las copias juntas.
