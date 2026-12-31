# Godot studio kit

Un estudio chico para **Claude Code o Cursor + Godot 4**: el chat no “hace el juego”, **orquesta**. Pregunta, escribe PRD/RFC, y reparte plan / código / review a subagentes. El resultado no es un `World.gd` de mil líneas: es una **base chica, jugable y clara**, que un humano (o otra IA) puede seguir desde el inspector.

Repo: https://github.com/Joelnicolass/godot-studio-skills — en inglés en `main`, en español en `release/spanish`.

## Por qué existe

Sin este kit, un agente suele:

- Perder el contexto del desarrollo.
- Asumir una arquitectura, o mezclar varias en un mismo desarrollo.
- Crear scripts con muchas responsabilidades: mezclar puntaje, spawn, vfx, etc.
- Implementar el producto entero en un turno, sin PRD ni RFC.
- Saltarse la fase de testeo antes de entregar la implementación.

Con el kit:

- **Vos** elegís el tamaño del proyecto (por entidad, el recomendado, o sistemas + contenido) **antes** de crear carpetas. Queda una estructura donde cada cosa se encuentra: `docs/tuning.md` dice qué abrir para cambiar cada valor.
- **Vos** elegís si hay multiplayer y de qué tipo (sin MP · local/WiFi · online)
- Se prioriza lo simple y predecible: cada feature es escena(s) con un dueño por número (el `.tres` de su tipo, o la raíz de la escena), no un `match kind`. Si cambiar un número exige abrir más de 2 archivos, el diseño está mal.
- Un humano lo ve y lo ajusta en el editor: cada `@export` con tooltip, rango y unidad, y lo que se ve al correr se ve al abrir la escena.
- Código estándar de Godot: patrones probados (señales, bus `Events`, FSM, componentes…), tipado real, `gdformat` / `gdlint`, y GUT + CI si hay tests (skill `godot-code-quality`).
- Un RFC a la vez, con **árbol de archivos** aprobado, review, playtest y pase visual si los pedís
- MpKit aparte del gameplay; notas entre sesiones en Engram o `.studio/MEMORY.md` si hace falta.
- El juego vive en **otro** repo; acá hay skills, commands, agentes y addons (MpKit, FsmKit, PlatKit, RtsKit, PropKit, GrassKit, PerceptionKit, SpillKit, BotKit, GridKit, TurnKit, WalletKit, CommandKit, UnlockKit, StatKit, DeckKit, DiceKit, GestureKit, WarmupKit, JiggleKit, PostKit, SkyKit, MistKit, RotoKit, HairKit, FilterKit, GraphKit, GroundKit, ImpostorKit, StrokeKit, FireKit, TreeKit). AgentKit / playtester: [godot-studio-playtest](https://github.com/Joelnicolass/godot-studio-playtest)

| Pieza               | Dónde                                                                          | Qué es                                                                                           |
| ------------------- | ------------------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------ |
| Orquestador         | `skills/godot-studio-workflow/`                                                | El agente del chat: entrevista + `/implement-feature` (PRD/RFC opcionales)                       |
| Cómo escribir Godot | `skills/`                                                                      | Arquitectura, composición, calidad de código, MpKit, FSM, plataformas 2D, controles de RTS, props y su navmesh, pasto, percepción, sangre y otras sustancias, bots, tableros, turnos, recursos y jugadas, gestos táctiles, una pantalla de carga que precalienta shaders, juicy, materiales, diseño de mecánicas y loops, dirección de efectos y de golpes (que una muerte tenga peso, que un golpe se sienta en quien lo recibe), investigar features, visual, memoria, tests y CI, un banco de determinismo (con AgentKit) |
| Subagentes          | `agents/`                                                                      | Tech lead, developer, reviewer; tester y visual opcionales. Playtester: módulo playtest          |
| Commands            | `commands/`                                                                    | `/implement-feature`, `/add-juicy`, `/add-state-machine`, `/add-platformer-2d`, `/add-rts-controls`, `/add-props`, `/add-grass`, `/add-perception`, `/add-spill`, `/add-bots`, `/add-grid`, `/add-turns`, `/add-wallet`, `/add-commands`, `/add-unlocks`, `/add-stats`, `/add-deck`, `/add-dice`, `/add-gestures`, `/add-warmup`, `/add-jiggle`, `/add-post`, `/add-sky`, `/add-mist`, `/add-rotoscope`, `/add-hair`, `/add-filter`, `/add-graph`, `/add-ground`, `/add-impostors`, `/add-stroke`, `/add-fire`, `/add-trees`, `/create-prd`, … |
| MpKit               | `addons/mp_kit/`                                                               | Multiplayer con nodos y sin RPCs a mano: el juego en un `.tres` (`MpGame`), el mundo en un nodo (`MpWorld`), los verbos de la partida en `Mp`, más `MpActor`, `MpInput`, `MpState`, `MpMatch` `MpOrders` (las jugadas de un juego por turnos o sin peones), `MpSeatState` (lo que solo ve un asiento) y `MpSeatBots` (bots en los asientos libres). Predicción, buffers adaptativos, compensación de lag y calidad de red; LAN, dedicated, salas online, partida privada, web, relay para servidores sin IP pública (Railway), deploy a VPS y asistente *Setup game*. **Cero** gameplay. Empezá por `addons/mp_kit/QUICKSTART.md` (paso a paso: `GUIDE.md`); pruebas sin juego en `mpkit_lab/run/all.sh`. |
| AgentKit            | [godot-studio-playtest](https://github.com/Joelnicolass/godot-studio-playtest) | CLI de agentes + harness. Este kit lo instala; no se mantiene acá.                               |
| FsmKit              | `addons/fsm_kit/`                                                              | `FsmMachine` + `FsmState`. Sin autoload.                                                         |
| PlatKit             | `addons/plat_kit/`                                                             | Motor 2D: coyote, buffer, apex, corner, lift. Sin niveles ni puntaje.                            |
| RtsKit              | `addons/rts_kit/`                                                              | Controles de RTS para 2D y 3D: unidades, selección y grupos, órdenes tipadas en formación, entrada de comandos (panel de comandos y menú radial opcionales), cámaras de RTS con táctil. Sin red adentro; sin movimiento ni combate. Empezá por `addons/rts_kit/GUIDE.md` (incluye MpKit); tests en `rtskit_lab/`. |
| PropKit             | `addons/prop_kit/`                                                             | Props para 2D y 3D: scatter sobre cualquier suelo como nodos guardados (grupos, zonas prohibidas, máscaras, variantes), dibujo en lotes (3D), miles puestos por código que también se chocan, y el navmesh horneado por zonas con los props como obstrucciones baratas, rehorneando solo lo que cambió en hilos de trabajo. Trae ocho árboles realistas listos para plantar, con niveles de distancia. Sin red adentro; sin el comportamiento del prop. Empezá por `addons/prop_kit/README.md`; tests en `propkit_lab/`. |
| GrassKit            | `addons/grass_kit/`                                                            | Pasto para 3D: hojas dibujadas en la GPU alrededor de la cámara en celdas que se mueven con ella, pintado a mano con pinceles en la vista 3D (dónde crece, qué tan alto, el color del suelo, manchas de flores), tiers que ralean con la distancia sin que nada aparezca de golpe, un suelo leído de los colliders (alturas exactas, normales, pendiente), hojas que salen del color propio del suelo, claros, pisoteo, manchas que tiñen las hojas y el suelo (sangre, pintura, aceite, nieve, barro), un look que cambia en el juego, el mismo viento para árboles, plantas y partículas (`GrassSway`, shaders de balanceo, `wind_particles.tscn`), y copas de tarjetas de hojas iluminadas como un solo volumen (**Fit crown**) o por masas de hojas (**Bake crown**). Sin red adentro. Empezá por `addons/grass_kit/README.md`; tests en `grasskit_lab/`. |
| PerceptionKit       | `addons/perception_kit/`                                                       | Lo que percibe un actor, en 2D y 3D: un cono de vista que sigue viendo hasta más lejos, conciencia de lo cercano en todas las direcciones, muros que tapan, ruidos oídos, cualquier sentido propio del juego (luz, alarmas), una memoria que olvida con la última posición, bandos como capas de física, y manijas para arrastrar la vista en el editor. Sin red adentro; sin estados ni combate. Empezá por `addons/perception_kit/README.md`; tests en `perceptionkit_lab/`. |
| SpillKit            | `addons/spill_kit/`                                                            | Lo que derrama un cuerpo, en 3D (sangre, icor, aceite, baba, tinta): cada golpe salpica y mancha el piso, al morir crece un charco que sigue la pendiente; cada sustancia es un tipo con el aspecto húmedo del kit, texturas PBR propias o el shader del juego; reglas como valores, una sola propiedad para la red, Compatibility y WebGL 2, botones para probarlo en el editor |
| BotKit              | `addons/bot_kit/`                                                              | Bots que juegan a tu personaje como una persona, en 3D: un nodo que aprieta las teclas de un jugador (un `Input` propio que tu personaje lee), ve al enemigo más cercano sin muros en el medio, apunta con límites humanos (reacción, error, cono, ráfagas, adelanto y parábola), elige el arma por la distancia, recorre el navmesh hacia pickups, a donde vio al enemigo o a cualquier punto, y sale de donde se traba; conductas propias como nodos hijos, presets de dificultad, la vista y las manijas en el editor. Y `BotBrain`, que elige por puntaje sin cuerpo (un bot por turnos, de cartas o de estrategia), con ruido y semilla. Sin red adentro. Empezá por `addons/bot_kit/README.md`; tests en `botkit_lab/`. |
| GridKit             | `addons/grid_kit/`                                                             | Tableros de hexágonos o de cuadrados con la misma API: `CellGrid` (`HexGrid` y `SquareGrid`; datos puros: valores por casilla, vecinos, distancia, rango, caminos, flood, `to_dict`), el mapa como un `GridLayout` (un `.tres`) y nodos para verlo y elegir casillas en 3D (`GridBoard`, `GridView3D`, `GridCursor`, `GridPathCursor` para un camino con flechas, `GridOutline` para paredes alrededor del tablero), niebla de guerra por jugador (`CellFog` y `GridFog`: oculta, explorada, visible), con un pincel en la vista 3D del editor (terreno, casillas y alturas). Sin reglas de juego, sin red. Empezá por `addons/grid_kit/README.md`; tests en `gridkit_lab/`. |
| TurnKit             | `addons/turn_kit/`                                                             | Turnos, rondas y ciclos: `TurnCycle` (datos puros: acciones por turno, rondas, ciclos y fin configurables, asientos inactivos y, opcionales, jugador inicial que rota, fases dentro del turno, tiempo por turno, iniciativa y asientos que comparten un turno y pasan cada uno, `to_dict`) y un reloj con un hijo por jugador (`TurnClock`, `TurnSeat`). Sin reglas de juego, sin red. Empezá por `addons/turn_kit/README.md`; tests en `turnkit_lab/`. |
| WalletKit           | `addons/wallet_kit/`                                                           | Recursos y monedas: `Purse` (datos puros: montos por clave, topes que devuelven lo perdido, pagar todo o nada, sustitutos con tasa que cubren lo que falta (`WalletSubstitute`), `payment_for` para mostrar el costo, `to_dict`) y el nodo `Wallet`. Sin precios ni UI, sin red. Empezá por `addons/wallet_kit/README.md`; tests en `walletkit_lab/`. |
| CommandKit          | `addons/command_kit/`                                                          | Jugadas validadas con historial: cada jugada es una función de tu juego (`do_<nombre>(seat, args…)`, con `can_<nombre>` que da el motivo de rechazo y `undo_<nombre>` opcional); `CommandLog` (datos puros: corre solo las válidas, guarda `{name, seat, args}`, deshace la última, repite un historial) y el nodo `GameCommands`. Sin reglas de juego, sin azar, sin red. Empezá por `addons/command_kit/README.md`; tests en `commandkit_lab/`. |
| UnlockKit           | `addons/unlock_kit/`                                                           | Árboles de desbloqueo: `UnlockGraph` (datos puros: qué se puede desbloquear ahora, requisitos que se piden todos (`requires`) o alcanza con uno (`requires_any`), un costo que el kit no cobra: `buy(id, pay)` recibe la función que cobra; `why_not`, `lock` para deshacer, `to_dict`), el nodo `UnlockTree` armado con hijos `UnlockEntry` (una adentro de otra la requiere; `new_graph()` da un grafo por jugador) y un `UnlockTreeView` que dibuja el árbol, también en el editor y con una escena propia por entrada. Sin efectos ni red. Empezá por `addons/unlock_kit/README.md`; tests en `unlockkit_lab/`. |
| StatKit             | `addons/stat_kit/`                                                             | Estadísticas con bonus: `StatSheet` (datos puros: una base por estadística y modificadores `StatModifier` que suman, suman porcentajes, multiplican o fijan, en orden ADD → PERCENT → MUL → SET; límites por estadística; la fuente se da al agregar y `remove_source` saca todo lo de una; `stat_changed` solo si cambia, `to_dict`) y el nodo `StatBlock`, que muestra los valores finales en el inspector. Sin ítems, inventario, duración de buffs ni UI, sin red. Empezá por `addons/stat_kit/README.md`; tests en `statkit_lab/`. |
| DeckKit             | `addons/deck_kit/`                                                             | Cartas: `CardStack` (datos puros: una pila en orden con el índice 0 arriba, copias por índice, robar, mover entre pilas, mezclar con tu `RandomNumberGenerator`, rellenar con el descarte, `to_dict`), el recurso `CardData`, los nodos `CardPile` y `Deck` (con `rng_seed` o el rng de la partida) y un `HandView` que muestra una mano en abanico, dibujada o con una escena por carta, también en el editor. Sin reglas de cartas, costos ni turnos, sin red. Empezá por `addons/deck_kit/README.md`; tests en `deckkit_lab/`. |
| DiceKit             | `addons/dice_kit/`                                                             | Dados: `DieData` (caras con valor, etiquetas e ícono; d4 a d20 listos) y `DiceRoll` (datos puros: `sum()`, `count(tag)`, los más altos o bajos, volver a tirar algunos, dados mezclados, `to_dict`), `DiceNotation` (`2d6+1` como texto y de vuelta), tirados con tu `RandomNumberGenerator` (la misma semilla, las mismas tiradas), el nodo `DiceRoller` (botón Roll en el inspector, dados extra) y `DiceTray3D` (los dados giran y caen en 3D, con tu malla). Sin reglas de juego, sin física, sin red. Empezá por `addons/dice_kit/README.md`; tests en `dicekit_lab/`. |
| GestureKit          | `addons/gesture_kit/`                                                          | Gestos táctiles que Godot no trae: tocar con varios dedos, doble toque, mantener apretado, swipe, arrastrar con la velocidad al soltar, pellizcar y girar. Un `GestureArea` (Control) que avisa con señales o aprieta acciones del Mapa de entrada, y un `GestureReader` de datos puros. El mouse es un dedo (Alt + arrastrar son dos). Sin stick ni botones (los trae Godot), sin cámara. Empezá por `addons/gesture_kit/README.md`; tests en `gesturekit_lab/`. |
| WarmupKit           | `addons/warmup_kit/`                                                           | Una pantalla de carga que precalienta shaders: un `Warmup` dibuja una vez, detrás de la pantalla, lo que el nivel muestra después (efectos, balas, enemigos, materiales), como copias sin código del juego, así nada traba la primera vez que aparece (peor en la web). Encuentra qué precalentar en los exports, y una `WarmupScreen` tapa el cambio desde el menú y carga el nivel en un hilo. Empezá por `addons/warmup_kit/README.md`; tests en `warmupkit_lab/`. |
| JiggleKit           | `addons/jiggle_kit/`                                                           | Partes blandas que tiemblan: un `Jiggle3D` sobre un sombrero, orejas, una cola, una panza o una gelatina hace que se bamboleen, se queden atrás y se acomoden cuando el cuerpo se mueve, dobladas en la GPU por una grilla chica de resortes; sostenidas de un lado, fuera de una cabeza gracias a esferas, con presets y un botón Wobble en el editor. Empezá por `addons/jiggle_kit/README.md`; tests en `jigglekit_lab/`. |
| PostKit             | `addons/post_kit/`                                                             | Postproceso que también corre en la web: un `PostStack` dibuja profundidad de campo, un desenfoque de velocidad, destellos, anillos de onda expansiva en las explosiones, rayos de sol, oclusión ambiental, sombras de contacto y una viñeta en tres pasadas a pantalla completa (los desenfoques debajo de las cosas transparentes, la lente encima), en Compatibility (WebGL 2), Forward+ y Mobile, con presets low, medium y high y un look con los números, a la vista en la vista 3D. Empezá por `addons/post_kit/README.md`; tests en `postkit_lab/`. |
| SkyKit              | `addons/sky_kit/`                                                              | Cielos de cualquier tipo: un `SkyComposer` apila capas en un solo shader de cielo (una atmósfera física, degradés, el sol, la luna con fases, estrellas, auroras, el espacio, nubes 2D en estilo realista, toon, pintado o pixel, nubes volumétricas, colinas, rayos de sol, relámpagos) desde 14 recetas, con nubes que se desplazan y cambian de forma; un `SkyDayCycle` mueve el sol y la luna a lo largo del día y pone la luz y la niebla según la hora; `SkyWeather` trae tormentas y relámpagos, las nubes proyectan sombras en el suelo, nubes de malla, nubes volumétricas para atravesar volando. Compatibility (WebGL 2), Forward+ y Mobile, a la vista en la vista 3D. Empezá por `addons/sky_kit/README.md`; tests en `skykit_lab/`. |
| MistKit             | `addons/mist_kit/`                                                             | Bruma baja sobre el suelo que reacciona: un `MistField3D` simula una alfombra de bruma en la GPU, iluminada por Godot como cualquier material; un cuerpo que camina a través de ella (`MistStirrer3D`) abre un surco que se vuelve a llenar y deja remolinos, efectos que hacés vos (`MistPush`: un barrido, una ráfaga, un torbellino, un penacho) la empujan; se junta en bancos que el viento lleva y que cambian de forma, solo donde una máscara pintada la deja, en una ventana que sigue al jugador sobre un mundo de cualquier tamaño. Compatibility (WebGL 2), Forward+ y Mobile. Empezá por `addons/mist_kit/README.md`; tests en `mistkit_lab/`. Una bruma más alta (`MistBanks3D`, solo Forward+) tapa por partes a quien está parado en ella. |
| RotoKit             | `addons/roto_kit/`                                                             | Movimiento rotoscopiado: un `Rotoscope` al lado del AnimationPlayer o del AnimationTree de un personaje lo mueve a pasos, unas pocas poses por segundo, cada pose sostenida uno o más pasos (en dos, en tres, al azar o con un patrón), mientras el resto de la imagen sigue suave y cada animación mantiene su velocidad; los modificadores del esqueleto (IK, look-at, spring bones), los visuales que mueve el código y el root motion van a pasos con él. Ritmos como presets, una tira de las poses y una vista previa en el editor. 2D y 3D, todos los renderers. Empezá por `addons/roto_kit/README.md`; tests en `rotokit_lab/`. |
| HairKit             | `addons/hair_kit/`                                                             | Pelo y pelaje, y las herramientas para hacerlos: texturas de pelos pintadas a partir de unos pocos números (lacio, ondulado, rulos, crespo, una trenza, cejas, pestañas) y horneadas en el editor; cards de pelo hechas en Godot (`HairCardMesh`) o puestas sobre cualquier cabeza por un script de Blender con los huesos que las balancean; shaders de cards que no necesitan ordenar (Kajiya-Kay, pelo físico desde la melanina, pelo toon con su contorno); capas de pelaje sobre cualquier malla con UVs (`HairShells3D`); mechones que se balancean con spring bones y viento (`HairLocks3D`). Todos los renderers y la web. Arrancá con `addons/hair_kit/README.md`; tests en `hairkit_lab/`. |
| FilterKit           | `addons/filter_kit/`                                                           | Estilos de pantalla para juegos 2D y 3D: un `ScreenFilter` vuelve a dibujar la imagen terminada debajo del HUD con una paleta (el color más cercano, una rampa tramada, o paletas por zona), píxeles grandes, tramado, un contorno, una corrección de color, una franja de desenfoque, resplandor, líneas de televisor de tubo, grano de película, una viñeta, lo que agrega una cámara de verdad (lente, barrido al girar, compresión) y el aire que se deforma alrededor de algo (`ScreenWarp3D`: un fuego, un portal), un círculo por el que se mira (una mira, una linterna) y la imagen entera a la deriva o vista doble (un mareo, un sueño), cada etapa apagada en 0; 22 estilos, overrides sobre todos los estilos (un juego de pixel art conserva sus propios píxeles), Load palette, se ve en las vistas 2D y 3D, en Compatibility (WebGL 2), Forward+ y Mobile. Empezá por `addons/filter_kit/README.md`; tests en `filterkit_lab/`. |
| GraphKit            | `addons/graph_kit/`                                                            | Puntos unidos por conexiones, para cualquier juego: salas y puertas, ciudades y rutas, las líneas de un diálogo. Un `LinkGraph` con conexiones en los dos sentidos o en uno, que se abren y se cierran sin aislar a nadie, caminos con tu propio costo, y un mapa orgánico o una grilla con una llamada; `LinkGraph2D` y `LinkGraph3D` ponen tu escena en cada punto y cada conexión, `LinkCurves` hace senderos curvos que no se tocan y `LinkGraphMap` dibuja el mapa. El azar siempre es el de la partida. Sin reglas del juego. Empezá por `addons/graph_kit/README.md`; tests en `graphkit_lab/`. |
| GroundKit           | `addons/ground_kit/`                                                           | Un suelo 3D que cede: barro, nieve, arena o lo que quieras en hasta cuatro capas, con terrones que mueven la malla, charcos (que pueden reflejar lo que hay alrededor) y huellas que lo hunden de verdad (`SoftGround3D`, `GroundSteps3D`, `press`). El terreno sale de dos imágenes. Para Forward+ (Mobile también; la web no). Sin reglas del juego. Empezá por `addons/ground_kit/README.md`; tests en `groundkit_lab/`. |
| ImpostorKit         | `addons/impostor_kit/`                                                         | Miles de árboles, rocas o casas a lo lejos por casi nada: un `ImpostorSet` le saca fotos a cada modelo desde todos los ángulos y un shader las mezcla según la cámara, con la luz y las sombras del momento. `Impostor3D` cambia un modelo por su foto a cierta distancia y `make_field()` dibuja miles. Solo para Forward+. Sin reglas del juego. Empezá por `addons/impostor_kit/README.md`; tests en `impostorkit_lab/`. |
| StrokeKit           | `addons/stroke_kit/`                                                           | Tajos, garras, estelas y formas que brillan sin escribir un shader: un `Stroke3D` o `Stroke2D` dibuja una línea (con las manijas de Godot, entre dos lugares o detrás de un arma) con un `StrokeStyle`: forma, relleno, borde de brasa, aire que deforma la imagen, onda y ritmo del golpe. Ocho estilos, vista previa en el editor, sobre la imagen o en el mundo. Anda en la web. Sin daño ni sonido. Empezá por `addons/stroke_kit/README.md`; tests en `strokekit_lab/`. |
| FireKit             | `addons/fire_kit/`                                                             | Fuego que se mueve como fuego: un `Flames3D` o `Flames2D` es un fluido chico cuyas llamas suben, se retuercen y quedan atrás al moverse. Quema una línea (fogata, antorcha), un aro que se llena como una carga, un dibujo (letras, runas) o las mallas de las que cuelga, desde los pies. Seis estilos y vista previa en el editor. Anda en la web. Sin daño, sonido ni chispas. Empezá por `addons/fire_kit/README.md`; tests en `firekit_lab/`. |
| TreeKit             | `addons/tree_kit/`                                                             | Hace árboles y arbustos que pasan por una foto: saca ramas enteras de un árbol escaneado, las fotografía en una lámina y hace crecer árboles que las llevan en las puntas, con el tronco sólido, luz que atraviesa las hojas, viento y noche. Tres botones en un `TreeRecipe`, o el mismo programa fuera de Godot. Necesita Blender para hacerlos, no para jugar. Empezá por `addons/tree_kit/README.md`; tests en `treekit_lab/`. |

Qué **no** entra acá: puntaje, copy, escenas de un título, `GameSession`, `SceneDirector`. Eso es código del juego.

## Cómo funciona

El detalle (diagramas del orquestador, roles, los dos tamaños de proyecto, tipos de multiplayer, flujo de una iteración, arte/shaders) está en [docs/architecture.md](docs/architecture.md). Diagramas interactivos: [el flujo de una feature](https://joelnicolass.github.io/godot-studio-skills/) y [un kit en tu juego](https://joelnicolass.github.io/godot-studio-skills/kits.html) (fuentes en [docs/diagram/](docs/diagram/README.md)). En corto: entrevista → `/implement-feature` → un OK sobre el árbol (incluye `res://debug/` si hace falta) → developer → reviewer → playtester sobre esa escena → el orquestador clasifica el FAIL → cierre en `FEATURES.md`. El pase visual se pregunta. El contrato del slice es el `F<n>`, no un RFC obligatorio.

## Instalar (Claude Code o Cursor)

```bash
./install.sh --claude            # ~/.claude/skills, commands, agents
./install.sh                     # ~/.cursor/skills, commands, agents (default)
./install.sh --all               # los dos
./install.sh --claude --project  # ./.claude/ del cwd (sin --claude: ./.cursor/)
```

Desde GitHub:

```bash
npx skills add Joelnicolass/godot-studio-skills -g -a claude-code -y   # o -a cursor
npx skills add Joelnicolass/godot-studio-playtest -g -a claude-code -y
```

`npx skills` solo copia `skills/`. Commands, subagentes y los addons van con `./install.sh` (este instalador también trae el módulo playtest). Desinstalar: `./uninstall.sh` con los mismos flags (`--claude`, `--all`, `--project`).

Abrí una **sesión nueva** después de instalar. En Claude Code, `/agents` lista los `studio-*` y `/` muestra los commands.

### Qué cambia entre Claude Code y Cursor

Los mismos archivos sirven para los dos; el kit no tiene una copia por harness.

| Pieza           | Claude Code                                                                                   | Cursor                                    |
| --------------- | --------------------------------------------------------------------------------------------- | ----------------------------------------- |
| Skills          | `~/.claude/skills/<skill>/SKILL.md`                                                           | `~/.cursor/skills/<skill>/SKILL.md`       |
| Commands        | `~/.claude/commands/*.md` → `/implement-feature`. Usa `description` / `argument-hint`         | `~/.cursor/commands/*.md`                 |
| Subagentes      | `~/.claude/agents/*.md`. Solo lectura con `disallowedTools`; `skills:` precarga las del rol   | `~/.cursor/agents/*.md`. `readonly: true` |
| Lanzar un rol   | Tool `Agent` (`subagent_type`)                                                                | Tool `Task` (`subagent_type`)             |
| Preguntar       | `AskUserQuestion`                                                                             | `AskQuestion`                             |
| MCP (opcional)  | `.mcp.json` en la raíz del juego o `claude mcp add`                                           | `.cursor/mcp.json`                        |
| Reglas del juego | `CLAUDE.md` que importa `@RULES.md` (ver [`example/CLAUDE.md`](example/CLAUDE.md))           | `AGENTS.md` o `.cursor/rules/`            |

En Claude Code los subagentes no le preguntan al usuario ni lanzan otros subagentes: devuelven la duda y el orquestador pregunta. `./install.sh --addon … agent_kit` deja además la regla del workspace en el juego (la escribe el módulo playtest): `.cursor/rules/` para Cursor y, desde playtest v0.3.0, `.claude/rules/` para Claude Code.

## Commands de producto

Camino corto (default):

1. `/implement-feature` — una feature o el slice vertical (árbol → OK → código → review). Crece `FEATURES.md`.
2. `/add-juicy` — feel jugoso (shake, VFX, post, impacto) sobre un evento que ya existe
3. `/add-state-machine` — `FsmMachine` + estados hijos (addon FsmKit)
4. `/add-platformer-2d` — coyote, jump buffer, apex, corner (addon PlatKit)
5. `/add-rts-controls` — unidades, selección, grupos, órdenes en formación, cámara de RTS (addon RtsKit)
6. `/add-props` — props plantados, dibujo en lotes, un navmesh por zonas que ellos cortan (addon PropKit)
7. `/add-grass` — pasto alrededor de la cámara en la GPU, sobre los colliders del suelo, pintado a mano en la vista 3D (addon GrassKit)
8. `/add-perception` — actores que ven, oyen y recuerdan, con un cono de vista que se arrastra en el editor, 2D o 3D (addon PerceptionKit)
9. `/add-spill` — sangre y otras sustancias: salpicaduras, manchas en el piso y un charco al morir, con PBR propio o el shader del juego, en 3D (addon SpillKit)
10. `/add-bots` — bots que juegan a tu personaje como una persona: ven, apuntan, eligen arma, recorren el nivel, con presets de dificultad, en 3D; o un bot por turnos que elige por puntaje (`BotBrain`) (addon BotKit)
11. `/add-grid` — tableros de hexágonos o de cuadrados: el mapa guardado, pintado en la vista 3D, una escena por casilla con clic y hover, cursores (addon GridKit)
12. `/add-turns` — turnos: de quién es, acciones, fases, tiempo por turno, rondas, ciclos, jugador inicial que rota y turnos compartidos (addon TurnKit)
13. `/add-wallet` — recursos y monedas: topes, pagar todo o nada, sustitutos con tasa y el costo para mostrar (addon WalletKit)
14. `/add-commands` — jugadas validadas con motivo de rechazo, deshacer y un historial que se guarda y se repite (addon CommandKit)
15. `/add-unlocks` — árboles de desbloqueo: qué se puede desbloquear, qué requiere qué (todos o uno de) y cuánto cuesta, comprar en una llamada, armados en el editor (addon UnlockKit)
16. `/add-stats` — estadísticas con bonus: ADD → PERCENT → MUL → SET, límites, fuentes que se sacan de una vez y valores finales en el inspector (addon StatKit)
17. `/add-deck` — cartas: mazo con semilla, mano, descarte, robar, mezclar y rellenar, copias de una carta, una mano en abanico (addon DeckKit)
18. `/add-dice` — dados: caras con números o símbolos, suma y conteo por etiqueta, ventaja y volver a tirar, semilla, bandeja 3D (addon DiceKit)
19. `/add-gestures` — gestos táctiles: tocar con varios dedos, doble toque, mantener, swipe, arrastrar y lanzar, pellizcar y girar, con el mouse como dedo (addon GestureKit)
20. `/add-warmup` — una pantalla de carga que precalienta shaders y assets, así nada traba la primera vez que aparece (addon WarmupKit)
21. `/add-jiggle` — partes blandas que tiemblan: un sombrero, orejas, una cola, una panza, una gelatina que se bambolean y se acomodan cuando el cuerpo se mueve (addon JiggleKit)
22. `/add-post` — postproceso que también corre en la web: profundidad de campo, desenfoque de velocidad, destellos, ondas expansivas en las explosiones, rayos de sol, AO, sombras de contacto y una viñeta, con presets (addon PostKit)
23. `/add-sky` — cielos de cualquier tipo: realistas, volumétricos, toon, pintados, pixel, el espacio, una tormenta; un ciclo de día y noche, clima y relámpagos, las sombras de las nubes en el suelo (addon SkyKit)
24. `/add-mist` — bruma baja que reacciona: los cuerpos la abren al caminar a través de ella, efectos que hacés vos (un barrido, una ráfaga, un torbellino) la empujan, en bancos que lleva el viento, solo donde la pintás (addon MistKit)
25. `/add-rotoscope` — movimiento rotoscopiado: las animaciones se mueven a pasos, unas pocas poses por segundo (en dos, en tres, dibujado a mano), mientras el resto de la imagen sigue suave (addon RotoKit)
26. `/add-hair` — pelo y pelaje: cards de pelo puestas sobre tu personaje, texturas de pelos a partir de unos pocos números, shaders de pelo de cards, físico y toon, capas de pelaje, mechones que se balancean con el viento (addon HairKit)
27. `/add-filter` — estilos de pantalla sobre todo el juego, 2D o 3D: una paleta (8 bits, portátiles, 1 bit), píxeles grandes, tramado, un televisor de tubo, película, sepia, una maqueta, una corrección de color, aire caliente alrededor de algo, una mira redonda, un mareo, debajo del HUD; un juego de pixel art conserva sus propios píxeles (addon FilterKit)
28. `/add-graph` — puntos unidos por conexiones: salas, rutas, senderos o un diálogo que se abren y se cierran durante la partida sin aislar a nadie, armados con el rng de la partida, y su mapa (addon GraphKit)
29. `/add-ground` — un suelo que cede: barro, nieve o arena con huellas que lo hunden, terrones y charcos, en Forward+ (addon GroundKit)
30. `/add-impostors` — fotos en lugar de los modelos lejanos: miles de árboles, rocas o casas hasta el horizonte, en Forward+ (addon ImpostorKit)
31. `/add-stroke` — tajos, garras, estelas o formas que brillan y deforman la imagen, 2D o 3D (addon StrokeKit)
32. `/add-fire` — fuego 2D o 3D: fogata, antorcha, un enemigo en llamas, un aro que se carga, un título que arde (addon FireKit)
33. `/add-trees` — hacer árboles y arbustos 3D que pasen por una foto, sólidos y con viento (addon TreeKit)
34. `/new-mp-feature` — solo scaffold de un actor MpKit
35. `/create-material` — material / textura procedural con [Material Maker](https://github.com/RodZill4/material-maker) → `.tres`
36. `/research-feature` — entender una mecánica de un juego similar (investigación web, y decompilarlo si se puede abrir) antes de implementarla
37. `/workflow-status`

Contrato escrito, si lo pedís:

32. `/create-prd` → `PRD.md` (GDD **corto y vivo**, no el título entero)
33. `/verify-prd` → `PRD-REVIEW.md`
34. `/extract-features` → `FEATURES.md`
35. `/generate-rules` → `RULES.md`
36. `/create-visual-guide` → `VISUAL.md`
37. `/generate-rfcs` → `RFCs/` + `RFCS.md`
38. `/implement-rfc <id>`
39. `/review-rfc <id>`
40. `/manage-changes`
41. `/test-strategy` — opcional

## Instalar addons en un proyecto Godot

```bash
./install.sh --addon /path/to/godot-project            # MpKit
./install.sh --addon /path/to/godot-project fsm_kit    # FsmKit
./install.sh --addon /path/to/godot-project plat_kit   # PlatKit
./install.sh --addon /path/to/godot-project rts_kit    # RtsKit
./install.sh --addon /path/to/godot-project prop_kit   # PropKit
./install.sh --addon /path/to/godot-project grass_kit  # GrassKit
./install.sh --addon /path/to/godot-project perception_kit  # PerceptionKit
./install.sh --addon /path/to/godot-project spill_kit  # SpillKit
./install.sh --addon /path/to/godot-project bot_kit    # BotKit
./install.sh --addon /path/to/godot-project grid_kit   # GridKit
./install.sh --addon /path/to/godot-project turn_kit   # TurnKit
./install.sh --addon /path/to/godot-project wallet_kit # WalletKit
./install.sh --addon /path/to/godot-project command_kit # CommandKit
./install.sh --addon /path/to/godot-project unlock_kit # UnlockKit
./install.sh --addon /path/to/godot-project stat_kit   # StatKit
./install.sh --addon /path/to/godot-project deck_kit   # DeckKit
./install.sh --addon /path/to/godot-project dice_kit   # DiceKit
./install.sh --addon /path/to/godot-project gesture_kit # GestureKit
./install.sh --addon /path/to/godot-project warmup_kit  # WarmupKit
./install.sh --addon /path/to/godot-project jiggle_kit  # JiggleKit
./install.sh --addon /path/to/godot-project post_kit    # PostKit
./install.sh --addon /path/to/godot-project sky_kit     # SkyKit
./install.sh --addon /path/to/godot-project mist_kit    # MistKit
./install.sh --addon /path/to/godot-project roto_kit    # RotoKit
./install.sh --addon /path/to/godot-project hair_kit    # HairKit
./install.sh --addon /path/to/godot-project filter_kit  # FilterKit
./install.sh --addon /path/to/godot-project graph_kit  # GraphKit
./install.sh --addon /path/to/godot-project ground_kit # GroundKit
./install.sh --addon /path/to/godot-project impostor_kit # ImpostorKit
./install.sh --addon /path/to/godot-project stroke_kit # StrokeKit
./install.sh --addon /path/to/godot-project fire_kit # FireKit
./install.sh --addon /path/to/godot-project tree_kit # TreeKit
./install.sh --addon /path/to/godot-project agent_kit  # AgentKit (lo trae del repo playtest)
```

Habilitá cada plugin en Proyecto → Plugins. MpKit además necesita el autoload (`MpKit="*res://addons/mp_kit/mp_kit.gd"`); primeros pasos en `addons/mp_kit/QUICKSTART.md`, referencia en `addons/mp_kit/README.md`, editor en `skills/godot-mp-kit/editor.md`, online/VPS en `skills/godot-mp-kit/dedicated.md`. AgentKit vive en [godot-studio-playtest](https://github.com/Joelnicolass/godot-studio-playtest): JSON/harness en `res://agent/` del juego; detalle en el README de ese repo. PlatKit no es un clon de Celeste: dash/stamina quedan en el juego. RtsKit manda y el juego actúa: le da a cada unidad su orden y el juego camina y pelea (`addons/rts_kit/README.md`). PropKit planta los props y mantiene barato su navmesh; lo que hace un prop queda en el juego (`addons/prop_kit/README.md`). GrassKit dibuja pasto alrededor de la cámara sobre el suelo del juego; los datos del suelo y cuándo cambia son del juego (`addons/grass_kit/README.md`). PerceptionKit dice qué ve, oye y recuerda un actor; lo que hace con eso queda en el juego (`addons/perception_kit/README.md`).

Herramientas externas que el flujo **ofrece** cuando hacen falta (nunca las instala sin preguntar): [Material Maker](https://github.com/RodZill4/material-maker) para materiales y texturas procedurales (skill `godot-material-maker`), [Infinigen](https://github.com/princeton-vl/infinigen) para muchas variantes de un prop 3D realista (skill `godot-infinigen`, con el script que las lleva a un `.glb` liviano), y un decompilador (gdsdecomp, ILSpy, …) para abrir un juego similar al investigar una mecánica (skill `godot-feature-research`). Igual que los MCP de Aseprite y Blender. Hay una skill más por cada herramienta de afuera que sirve para Godot: `godot-blender-skills`, `godot-blender-mcp`, `godot-unirig`, `godot-meshoptimizer`, `godot-rapier`, `godot-lygia` y `godot-hyperframes` (tráiler). El índice, con las que no aplican: [`skills/godot-composition-first/tools.md`](skills/godot-composition-first/tools.md).

Hay una demo lista en [`example/`](example/README.md) (1P, LAN, dedicated, mundos 2D y 3D con placeholders, flujo PRD→RFC). Snippets VS Code/Cursor: `.vscode/mpkit.code-snippets` (el instalador los copia).

## Ejemplos de cada kit

Cada kit trae un **ejemplo mínimo**: la integración más chica que anda, para abrir y apretar F6, con su código explicado en el README del kit junto a **tips y recomendaciones**. Los tests de cada kit juegan sus ejemplos.

| Kit | Ejemplo mínimo | Completos | README | Tests |
|---|---|---|---|---|
| MpKit | `addons/mp_kit/examples/minimal_2d/boot.tscn`: lo que escribe *Setup game* (menú, mundo, jugador predicho) | `arena_2d/boot.tscn`, `bots_2d/boot.tscn` (el host arranca, bots en los asientos libres, unirse tarde), `sports_2d/boot.tscn` (dos contra dos con pelota: barrida predicha, quite con compensación de lag), `turns_2d/boot.tscn` (un tres en línea por turnos, sin peones, con `MpOrders`), `cards_2d/boot.tscn` (cartas para tres: manos privadas con `MpSeatState`, bots en los asientos libres con `MpSeatBots`) | [QUICKSTART](addons/mp_kit/QUICKSTART.md) | `mpkit_lab/run/all.sh` |
| FsmKit | `addons/fsm_kit/examples/minimal_2d/minimal_2d.tscn`: `Idle`, `Move`, `Hurt` con payload | — | [README](addons/fsm_kit/README.md) | `fsmkit_lab/` |
| PlatKit | `addons/plat_kit/examples/minimal_2d/minimal_2d.tscn`: un jugador y dos repisas, sin código | — | [README](addons/plat_kit/README.md) | `platkit_lab/` |
| RtsKit | `addons/rts_kit/examples/minimal_2d/minimal_2d.tscn`: seis soldados y el equipo de mando | `skirmish_3d`, `skirmish_2d` | [GUIDE](addons/rts_kit/GUIDE.md) | `rtskit_lab/` |
| PropKit | `addons/prop_kit/examples/minimal_3d/minimal_3d.tscn`: árboles alrededor de un campamento, en lotes | `forest_3d`, `trees_3d` (un bosque con los ocho árboles del kit), `grove_2d` | [README](addons/prop_kit/README.md) | `propkit_lab/` |
| GrassKit | `addons/grass_kit/examples/minimal_3d/minimal_3d.tscn`: un piso y un campo, con el shader del suelo | `grass_3d`, `wind_3d` (un bosquecito y partículas con el mismo viento, copas de tarjetas como un volumen), `crown_3d` (el mismo árbol con cuatro luces en la copa), `stains_3d` (clic y el pasto se mancha) | [README](addons/grass_kit/README.md) | `grasskit_lab/` |
| PerceptionKit | `addons/perception_kit/examples/minimal_3d/minimal_3d.tscn`: un guardia que gira la cabeza hacia lo que percibe (y `minimal_2d`) | `guards_3d` | [README](addons/perception_kit/README.md) | `perceptionkit_lab/` |
| SpillKit | `addons/spill_kit/examples/minimal_3d/minimal_3d.tscn`: un muñeco que sangra, mancha el piso y deja un charco | `substances_3d` (seis sustancias: aspecto del kit, PBR propio, shader propio) | [README](addons/spill_kit/README.md) | `spillkit_lab/` |
| BotKit | `addons/bot_kit/examples/minimal_3d/minimal_3d.tscn`: un robot que te caza alrededor de unos muros | `arena_3d` (cuatro bots, rifle y granadas, pickups, huir herido), `turn_based` (un aldeano por turnos que elige por puntaje) | [README](addons/bot_kit/README.md) | `botkit_lab/` |
| GridKit | `addons/grid_kit/examples/minimal_3d/minimal_3d.tscn`: un tablero hexagonal de radio 4 que sale de un `GridLayout`; un clic marca la casilla y sus vecinas | `squares_3d` (cuadrados de 8 × 8: rango, un camino con flechas y paredes alrededor), `fog_3d` (la niebla de dos jugadores) | [README](addons/grid_kit/README.md) | `gridkit_lab/` |
| TurnKit | `addons/turn_kit/examples/minimal/minimal.tscn`: tres asientos se pasan el turno con fases (`draw`, `play`) y 10 segundos por turno, el primero de cada ronda rota y la partida termina a los dos ciclos | — | [README](addons/turn_kit/README.md) | `turnkit_lab/` |
| WalletKit | `addons/wallet_kit/examples/minimal/minimal.tscn`: cosechar con topes que pierden lo que sobra y construir con sustitutos con tasa (2 de comida cubren 1 de madera, el oro cubre todo 1 a 1) | — | [README](addons/wallet_kit/README.md) | `walletkit_lab/` |
| CommandKit | `addons/command_kit/examples/minimal/minimal.tscn`: fichas por turnos en un tablero de 5 × 5 con `do_place`, `can_place` y `undo_place`, con rechazo de casillas ocupadas, Undo y Replay | — | [README](addons/command_kit/README.md) | `commandkit_lab/` |
| UnlockKit | `addons/unlock_kit/examples/minimal/minimal.tscn`: nueve tecnologías en tres ramas con `UnlockEntry` anidadas, un enlace cruzado, un «uno de» y una del principio, dibujadas por un `UnlockTreeView`; un clic en la vista compra con puntos (`tree.buy`)| — | [README](addons/unlock_kit/README.md) | `unlockkit_lab/` |
| StatKit | `addons/stat_kit/examples/minimal/minimal.tscn`: la carta de un héroe con espada, escudo y pantano que se ponen y se sacan, y una bendición de dos bonus que se apila y se saca con `remove_source`| — | [README](addons/stat_kit/README.md) | `statkit_lab/` |
| DeckKit | `addons/deck_kit/examples/minimal/minimal.tscn`: un mazo de 12 cartas (tres copias de una), robar a una mano de 5 que usa una escena propia por carta, descartar con un clic, rellenar el mazo mezclado y repartir con una semilla (la misma semilla, el mismo orden)| — | [README](addons/deck_kit/README.md) | `deckkit_lab/` |
| DiceKit | `addons/dice_kit/examples/minimal/minimal.tscn`: un dado propio (3 hit, 2 blank, 1 crit) que se tira de a 1, 2 o 3 en una bandeja 3D; con la misma semilla vuelven las mismas tiradas| — | [README](addons/dice_kit/README.md) | `dicekit_lab/` |
| GestureKit | `addons/gesture_kit/examples/minimal/minimal.tscn`: una tarjeta que se arrastra y se lanza, se pellizca y se gira con dos dedos (Alt + arrastrar con el mouse), vuelve con un doble toque, se marca manteniendo y cambia de color con un swipe | — | [README](addons/gesture_kit/README.md) | `gesturekit_lab/` |
| WarmupKit | `addons/warmup_kit/examples/minimal/menu.tscn`: Play tapa con la pantalla de carga el cambio al nivel; el nivel precalienta su ráfaga (chispas, un destello con su propio shader, una luz) y Espacio la dispara sin tirón la primera vez | — | [README](addons/warmup_kit/README.md) | `warmupkit_lab/` |
| JiggleKit | `addons/jiggle_kit/examples/minimal/minimal.tscn`: un caminante con un sombrero que no se mete en su cabeza y dos orejas que cuelgan camina, gira y salta; una gelatina se sacude cuando cae y tiembla donde se le hace clic | — | [README](addons/jiggle_kit/README.md) | `jigglekit_lab/` |
| PostKit | `addons/post_kit/examples/minimal/minimal.tscn`: una cámara corre por un camino de pilares hacia un sol bajo; los pilares lejanos se desenfocan, las lámparas y el sol destellan, la luz cae en rayos, las piedritas sin sombra reciben sombras de contacto; Shift estira la vista, un clic dispara una explosión, 1-8 y Q / W / E cambian efectos y presets | — | [README](addons/post_kit/README.md) | `postkit_lab/` |
| SkyKit | `addons/sky_kit/examples/minimal/minimal.tscn`: un campo con pilares bajo un cielo despejado, el día corre en dos minutos, de la tarde a una noche estrellada con la luna; `examples/showcase/showcase.tscn` tiene cada receta y cada pieza (capas, el día, el clima, las sombras, el pase, el buffer, nubes de malla) para prender y apagar desde un panel, y una cámara que vuela (también a través de nubes volumétricas) | — | [README](addons/sky_kit/README.md) | `skykit_lab/` |
| MistKit | `addons/mist_kit/examples/minimal/minimal.tscn`: una alfombra de bruma de la mañana alrededor de un poste; un caminante da vueltas a su alrededor y salta, y abre un surco que se vuelve a llenar; un clic reproduce una ráfaga, E un torbellino, W da vuelta el viento; `examples/roaming/roaming.tscn` tiene bancos sobre un campo de 160 m, la ventana siguiendo al caminante y un camino despejado por una máscara pintada; `examples/banks/banks.tscn`, solo en Forward+, tiene figuras que la bruma alta tapa por partes | — | [README](addons/mist_kit/README.md) | `mistkit_lab/` |
| RotoKit | `addons/roto_kit/examples/minimal/minimal.tscn`: un títere baila y una bola gira a su alrededor, los dos a pasos, mientras un molino gira suave; Espacio apaga y prende el Rotoscope, del 1 al 5 eligen su ritmo (en unos, en dos, en tres, dibujado a mano, stop motion) | — | [README](addons/roto_kit/README.md) | `rotokit_lab/` |
| HairKit | `addons/hair_kit/examples/minimal/minimal.tscn`: un chibi con pelo largo, cejas y pestañas puestos por el script de Blender del kit, sus mechones balanceándose mientras mira alrededor; del 1 al 5 cambian el look (cards, physical castaño, rubio, entrecano, toon), un clic sacude el pelo, W sopla viento; `examples/gallery/gallery.tscn` tiene un bob con flequillo, una cola de caballo, un afro, una trenza, pelo toon, pelaje (un osito y pelotas) y cada forma de card | — | [README](addons/hair_kit/README.md) | `hairkit_lab/` |
| FilterKit | `addons/filter_kit/examples/minimal/minimal.tscn`: una cámara da vueltas alrededor de una escena chica iluminada debajo de un estilo; ← / → lo cambian entre los 22, ↑ / ↓ su cantidad, P conserva los propios píxeles de la imagen, 0 no dibuja ninguno; la ayuda encima nunca se filtra; `examples/warp/warp.tscn` tiene una olla de brasas que deforma la imagen a su alrededor, y con 3 la imagen entera se marea; `examples/spot/spot.tscn`, una lente que sigue a un farol y se carga con Espacio | — | [README](addons/filter_kit/README.md) | `filterkit_lab/` |
| GraphKit | `addons/graph_kit/examples/minimal/minimal.tscn`: 20 puntos con sus conexiones curvas y el mapa en la esquina; **New** arma otro y **Change** cierra una conexión y abre otra | — | [README](addons/graph_kit/README.md) | `graphkit_lab/` |
| GroundKit | `addons/ground_kit/examples/surfaces/surfaces.tscn`: barro, arena y nieve, con dos que caminan y dejan huellas; un clic deja una marca redonda | — | [README](addons/ground_kit/README.md) | `groundkit_lab/` |
| ImpostorKit | `addons/impostor_kit/examples/minimal/minimal.tscn`: un árbol y una casa al lado de sus fotos, y 4000 atrás | — | [README](addons/impostor_kit/README.md) | `impostorkit_lab/` |
| StrokeKit | `addons/stroke_kit/examples/minimal/minimal.tscn`: arrastrar da un tajo, con ocho estilos; `examples/blade`: una espada que dibuja el suyo; `examples/minimal_2d`: en 2D | — | [README](addons/stroke_kit/README.md) | `strokekit_lab/` |
| FireKit | `addons/fire_kit/examples/minimal/minimal.tscn`: una fogata, un aro que se carga y un muñeco que se prende; `examples/minimal_2d`: una antorcha, un aro y un título en llamas | — | [README](addons/fire_kit/README.md) | `firekit_lab/` |
| TreeKit | `addons/tree_kit/examples/minimal/minimal.tscn`: una arboleda hecha con el kit, de día y de noche | — | [README](addons/tree_kit/README.md) | `treekit_lab/` |

Cada lab es un proyecto Godot chico, con el kit por symlink; su README dice cómo correr los tests.

## Layout

```
docs/                          # arquitectura y flujo en detalle
example/                       # demo Godot 4.8 (1P + LAN + dedicated, 2D y 3D)
addons/mp_kit/
addons/fsm_kit/
addons/plat_kit/
addons/rts_kit/
addons/prop_kit/
addons/grass_kit/
addons/perception_kit/
addons/spill_kit/
addons/bot_kit/
addons/grid_kit/
addons/turn_kit/
addons/wallet_kit/
addons/command_kit/
addons/unlock_kit/
addons/stat_kit/
addons/deck_kit/
addons/dice_kit/
addons/gesture_kit/
addons/warmup_kit/
addons/jiggle_kit/
addons/post_kit/
addons/sky_kit/
addons/mist_kit/
addons/roto_kit/
addons/hair_kit/
addons/filter_kit/
addons/graph_kit/
addons/ground_kit/
addons/impostor_kit/
addons/stroke_kit/
addons/fire_kit/
addons/tree_kit/
mpkit_lab/                     # tests, pruebas de red y ejemplos de MpKit, sin juego
fsmkit_lab/                    # tests y ejemplo de FsmKit, sin juego
platkit_lab/                   # tests y ejemplo de PlatKit, sin juego
rtskit_lab/                    # tests y ejemplos de RtsKit, sin juego
propkit_lab/                   # tests y ejemplos de PropKit, sin juego
gridkit_lab/                   # tests y ejemplo de GridKit, sin juego
turnkit_lab/                   # tests y ejemplo de TurnKit, sin juego
walletkit_lab/                 # tests y ejemplo de WalletKit, sin juego
commandkit_lab/                # tests y ejemplo de CommandKit, sin juego
unlockkit_lab/                 # tests y ejemplo de UnlockKit, sin juego
statkit_lab/                   # tests y ejemplo de StatKit, sin juego
deckkit_lab/                   # tests y ejemplo de DeckKit, sin juego
dicekit_lab/                   # tests y ejemplo de DiceKit, sin juego
gesturekit_lab/                # tests y ejemplo de GestureKit, sin juego
warmupkit_lab/                 # tests, ejemplo y sonda del tirón de WarmupKit, sin juego
jigglekit_lab/                 # tests, ejemplo, chequeo del editor y sonda de capturas de JiggleKit, sin juego
postkit_lab/                   # tests, ejemplo, chequeo del editor, chequeos del color, la luz, el contacto, el encandilamiento y las cosas transparentes, sondas de capturas y de costo de PostKit, sin juego
skykit_lab/                    # tests, ejemplos, chequeo del editor, generadores de recetas y sondas de capturas de SkyKit, sin juego
mistkit_lab/                   # tests, ejemplos, chequeo del editor y sonda de capturas de MistKit, sin juego
rotokit_lab/                   # tests, ejemplo, chequeo del editor y sonda con ventana de RotoKit, sin juego
hairkit_lab/                   # tests, ejemplos, chequeo del editor, sonda con ventana y las herramientas que hacen sus presets y modelos de HairKit, sin juego
filterkit_lab/                 # tests, ejemplos, chequeo de píxeles, chequeo del editor y una hoja con todos los estilos de FilterKit, sin juego
graphkit_lab/                  # tests, ejemplo y chequeo del editor de GraphKit, sin juego
groundkit_lab/                 # tests, ejemplo, chequeo del editor y sonda de capturas de GroundKit (Forward+), sin juego
impostorkit_lab/               # tests y ejemplo de ImpostorKit (Forward+), sin juego
strokekit_lab/                 # tests, ejemplos, chequeo de píxeles, chequeo del editor y sondas de StrokeKit, sin juego
firekit_lab/                   # tests, ejemplos, chequeo de píxeles, chequeo del editor y sondas de FireKit, sin juego
treekit_lab/                   # tests, ejemplo, chequeo del programa, de los shaders y del editor de TreeKit, sin juego
meadow_lab/                    # GrassKit, SkyKit y PostKit juntos: una pradera fotorrealista con un reloj, sin juego
grasskit_lab/                  # tests y ejemplos de GrassKit, sin juego
perceptionkit_lab/             # tests y ejemplos de PerceptionKit, sin juego
spillkit_lab/                  # tests y ejemplos de SpillKit, sin juego
botkit_lab/                    # tests y ejemplos de BotKit, sin juego
skills/
  godot-studio-workflow/
  godot-studio-memory/
  godot-layered-architecture/
  godot-composition-first/
  godot-kits/
  godot-code-quality/
  godot-mp-kit/
  godot-visual-qa/
  godot-testing/
  godot-animation/
  godot-juicy/
  godot-fsm/
  godot-platformer-2d/
  godot-rts-kit/
  godot-prop-kit/
  godot-grass-kit/
  godot-perception-kit/
  godot-spill-kit/
  godot-bot-kit/
  godot-grid-kit/
  godot-turn-kit/
  godot-wallet-kit/
  godot-command-kit/
  godot-unlock-kit/
  godot-stat-kit/
  godot-deck-kit/
  godot-dice-kit/
  godot-gesture-kit/
  godot-warmup-kit/
  godot-jiggle-kit/
  godot-post-kit/
  godot-sky-kit/
  godot-mist-kit/
  godot-roto-kit/
  godot-hair-kit/
  godot-filter-kit/
  godot-graph-kit/
  godot-ground-kit/
  godot-impostor-kit/
  godot-stroke-kit/
  godot-fire-kit/
  godot-material-maker/
  godot-infinigen/
  godot-vegetation/
  godot-blender-skills/
  godot-blender-mcp/
  godot-unirig/
  godot-meshoptimizer/
  godot-rapier/
  godot-lygia/
  godot-hyperframes/
  godot-feature-research/
  godot-game-design/
  godot-vfx-direction/
  godot-impact-direction/
  godot-determinism/
agents/                        # studio-tech-lead, studio-developer, …
commands/
install.sh
```

AgentKit, `/agent-kit`, `studio-playtester` y el editor de flow: [godot-studio-playtest](https://github.com/Joelnicolass/godot-studio-playtest).

Cómo crece el framework: extraer a `addons/` o `skills/` cuando algo se reusa. Lo que se aprende dirigiendo un juego (cómo se siente algo, qué se probó y no anduvo) va a una skill de dirección: [docs/direction-skills.md](docs/direction-skills.md). No copiar un FX o un tracker de puntaje “por las dudas”.

## Licencia

[MIT](LICENSE).
