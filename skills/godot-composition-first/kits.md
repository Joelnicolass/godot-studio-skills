# Kits — cuál usar para cada necesidad

**Leé esta tabla antes de planificar un sistema.** Si una fila cubre lo que pide el juego, no lo escribas a mano: ofrecé el kit, cargá su skill y sumá su carpeta al árbol (`[+] addons/<kit>/`). El usuario decide; sin su OK no se copia nada.

Cada kit es un addon que se copia al juego con `./install.sh --addon <proyecto> <kit>` y no depende de ningún otro. Lo que el kit no hace (las reglas, el puntaje, el movimiento) queda en el juego.

| Si el juego necesita | Kit | Skill | Command | Empezá por |
|---|---|---|---|---|
| Multijugador (LAN, dedicado, online) | MpKit | [godot-mp-kit](../godot-mp-kit/SKILL.md) | `/new-mp-feature` (y *Setup game* en el editor) | `addons/mp_kit/examples/minimal_2d/boot.tscn` |
| Estados de un actor (Idle, Move, Hurt) | FsmKit | [godot-fsm](../godot-fsm/SKILL.md) | `/add-state-machine` | `addons/fsm_kit/examples/minimal_2d/` |
| Saltos de plataformas 2D con perdón | PlatKit | [godot-platformer-2d](../godot-platformer-2d/SKILL.md) | `/add-platformer-2d` | `addons/plat_kit/examples/minimal_2d/` |
| Selección y órdenes de un RTS | RtsKit | [godot-rts-kit](../godot-rts-kit/SKILL.md) | `/add-rts-controls` | `addons/rts_kit/examples/minimal_2d/` |
| Props plantados y su navmesh; árboles listos | PropKit | [godot-prop-kit](../godot-prop-kit/SKILL.md) | `/add-props` | `addons/prop_kit/examples/minimal_3d/` |
| Pasto 3D | GrassKit | [godot-grass-kit](../godot-grass-kit/SKILL.md) | `/add-grass` | `addons/grass_kit/examples/minimal_3d/` |
| Enemigos o guardias que ven y oyen | PerceptionKit | [godot-perception-kit](../godot-perception-kit/SKILL.md) | `/add-perception` | `addons/perception_kit/examples/minimal_3d/` |
| Sangre, manchas y charcos (o aceite, baba, tinta) | SpillKit | [godot-spill-kit](../godot-spill-kit/SKILL.md) | `/add-spill` | `addons/spill_kit/examples/minimal_3d/` |
| Bots que juegan como una persona (shooter, arena) | BotKit | [godot-bot-kit](../godot-bot-kit/SKILL.md) | `/add-bots` | `addons/bot_kit/examples/minimal_3d/` |
| Un bot por turnos que elige por puntaje (utility AI) | BotKit (`BotBrain`) | [godot-bot-kit](../godot-bot-kit/SKILL.md) | `/add-bots` | `addons/bot_kit/examples/turn_based/` |
| Tableros de hexágonos o de cuadrados, niebla de guerra | GridKit | [godot-grid-kit](../godot-grid-kit/SKILL.md) | `/add-grid` | `addons/grid_kit/examples/minimal_3d/` |
| Turnos, fases, rondas y tiempo por turno | TurnKit | [godot-turn-kit](../godot-turn-kit/SKILL.md) | `/add-turns` | `addons/turn_kit/examples/minimal/` |
| Recursos y monedas (topes, costos, sustitutos) | WalletKit | [godot-wallet-kit](../godot-wallet-kit/SKILL.md) | `/add-wallet` | `addons/wallet_kit/examples/minimal/` |
| Jugadas validadas con deshacer y repetición | CommandKit | [godot-command-kit](../godot-command-kit/SKILL.md) | `/add-commands` | `addons/command_kit/examples/minimal/` |
| Árboles de tecnología, talentos o habilidades | UnlockKit | [godot-unlock-kit](../godot-unlock-kit/SKILL.md) | `/add-unlocks` | `addons/unlock_kit/examples/minimal/` |
| Estadísticas con bonus (equipo, buffs, tecnologías) | StatKit | [godot-stat-kit](../godot-stat-kit/SKILL.md) | `/add-stats` | `addons/stat_kit/examples/minimal/` |
| Mazo, mano y descarte (robar, mezclar con semilla, rellenar) | DeckKit | [godot-deck-kit](../godot-deck-kit/SKILL.md) | `/add-deck` | `addons/deck_kit/examples/minimal/` |
| Dados (tirar, sumar, contar símbolos, semilla) | DiceKit | [godot-dice-kit](../godot-dice-kit/SKILL.md) | `/add-dice` | `addons/dice_kit/examples/minimal/` |
| Gestos táctiles (swipe, doble toque, mantener, pellizcar, girar) | GestureKit | [godot-gesture-kit](../godot-gesture-kit/SKILL.md) | `/add-gestures` | `addons/gesture_kit/examples/minimal/` |
| Un tirón la primera vez que aparece un efecto (precalentar shaders detrás de una pantalla de carga) | WarmupKit | [godot-warmup-kit](../godot-warmup-kit/SKILL.md) | `/add-warmup` | `addons/warmup_kit/examples/minimal/` |
| Partes blandas que tiemblan (un sombrero, orejas, una cola, una panza, una gelatina) | JiggleKit | [godot-jiggle-kit](../godot-jiggle-kit/SKILL.md) | `/add-jiggle` | `addons/jiggle_kit/examples/minimal/` |
| Postproceso también en la web (profundidad de campo, desenfoque de velocidad, destellos, ondas expansivas, rayos de sol, AO, sombras de contacto, viñeta) | PostKit | [godot-post-kit](../godot-post-kit/SKILL.md) | `/add-post` | `addons/post_kit/examples/minimal/` |
| Un cielo de cualquier tipo, un ciclo de día y noche, nubes, clima y relámpagos, las sombras de las nubes | SkyKit | [godot-sky-kit](../godot-sky-kit/SKILL.md) | `/add-sky` | `addons/sky_kit/examples/minimal/` |
| Bruma baja que reacciona (los cuerpos la abren, espadas y hechizos la empujan), en bancos, sobre un mundo grande | MistKit | [godot-mist-kit](../godot-mist-kit/SKILL.md) | `/add-mist` | `addons/mist_kit/examples/minimal/` |
| Movimiento a pasos, rotoscopiado (en dos, en tres, stop motion) mientras el resto sigue suave | RotoKit | [godot-roto-kit](../godot-roto-kit/SKILL.md) | `/add-rotoscope` | `addons/roto_kit/examples/minimal/` |
| Pelo y pelaje: cards de pelo sobre un personaje, texturas de pelos, pelo de cards, físico y toon, capas de pelaje, mechones que se balancean con el viento | HairKit | [godot-hair-kit](../godot-hair-kit/SKILL.md) | `/add-hair` | `addons/hair_kit/examples/minimal/` |
| Un look sobre toda la pantalla, 2D o 3D (una paleta, píxeles, tramado, un televisor de tubo, película, sepia, una maqueta) | FilterKit | [godot-filter-kit](../godot-filter-kit/SKILL.md) | `/add-filter` | `addons/filter_kit/examples/minimal/` |
| Puntos unidos por conexiones (salas y puertas, rutas, senderos, un diálogo) que se abren y se cierran sin aislar a nadie, y su mapa | GraphKit | [godot-graph-kit](../godot-graph-kit/SKILL.md) | `/add-graph` | `addons/graph_kit/examples/minimal/` |
| Un suelo que cede (barro, nieve, arena) con huellas y charcos, en Forward+ | GroundKit | [godot-ground-kit](../godot-ground-kit/SKILL.md) | `/add-ground` | `addons/ground_kit/examples/surfaces/` |

## Cuando dos se parecen

| Duda | Cuál |
|---|---|
| Un mapa: ¿casillas o puntos unidos? | Casillas con distancia, alcance y niebla: GridKit. Salas, ciudades, senderos o nodos de un mapa, sin casillas: GraphKit |
| Nodos con flechas | Se compran una vez y tienen costo y requisitos: UnlockKit. Se recorren, y se abren o se cierran: GraphKit |
| Un diálogo con ramas | GraphKit guarda las líneas y las respuestas; la caja de texto es del juego |
| Un laberinto | Con pasillos de casillas: GridKit. Claros unidos por senderos, o que cambia sin encerrar a nadie: GraphKit |
| Algo queda marcado en el piso | Se hunde (huellas, ruedas, un golpe en la nieve): GroundKit. Se tiñe, sobre un piso: SpillKit. Se tiñe, sobre pasto: GrassKit |
| El suelo de un nivel 3D | Barro, nieve o arena que ceden, en Forward+: GroundKit. En la web, o un piso duro: un material común (Material Maker) |
| Árboles | Ubicarlos, y ocho listos para plantar: PropKit. Que se mezan y la luz de su copa: GrassKit |
| Un efecto sobre toda la pantalla | Lee la profundidad (desenfoque, oclusión, rayos de sol): PostKit. Solo la imagen (paleta, píxeles, película): FilterKit |
| Niebla | Al ras del suelo y reacciona: MistKit. Niebla de guerra en un tablero: GridKit. La del horizonte: el `Environment` |

**El renderer manda.** GroundKit no se dibuja en Compatibility, que es el que usa la web: no lo ofrezcas para un juego web.
