# Addons (Godot)

Piezas reutilizables del framework. Se copian a `res://addons/<nombre>/` de **cada** juego. Cero reglas de partida, copy de producto o escenas.

| Addon | Rol |
|-------|-----|
| `mp_kit` | Multijugador con nodos y sin RPCs a mano: el juego en un `.tres` (`MpGame`), el mundo en un nodo (`MpWorld`), `MpActor` / `MpInput` / `MpState`, predicción y compensación de lag; solo, LAN, dedicado, salas online con un dedicado por partida, partida privada, web y relay; asistente *Setup game*. Cero gameplay |
| `fsm_kit` | `FsmMachine` + `FsmState` (sin autoload) |
| `plat_kit` | Motor 2D: coyote, jump buffer, apex, corner, lift (sin niveles) |
| `rts_kit` | La capa de mando de un RTS, 2D y 3D: unidades, selección y grupos, órdenes en formación, entrada de comandos (panel de comandos / menú radial opcionales), cámaras de RTS con táctil. Sin red, sin movimiento ni combate |
| `prop_kit` | Props, 2D y 3D: scatter sobre cualquier suelo (grupos, zonas prohibidas, máscaras, variantes), dibujo en lotes (3D), el navmesh por zonas con los props como obstrucciones baratas y rehorneados parciales en hilos de trabajo. Sin red, sin el comportamiento del prop |
| `grass_kit` | Pasto, 3D: hojas dibujadas en la GPU alrededor de la cámara en celdas que se mueven con ella, pintado a mano con pinceles en la vista 3D, un suelo leído de los colliders (alturas, normales, pendiente), claros, pisoteo, un look que cambia en el juego, y su viento para el resto del mundo: árboles y plantas que se mecen (`GrassSway`, shaders de balanceo) y partículas de viento. Sin red, sin reglas del juego |
| `perception_kit` | Percepción, 2D y 3D: un cono de vista con un radio de pérdida más lejano, conciencia de lo cercano, muros que tapan, ruidos, cualquier sentido propio del juego, una memoria que olvida, bandos como capas de física, manijas para arrastrar la vista en el editor. Sin red, sin estados ni combate |
| `spill_kit` | Lo que derrama un cuerpo, 3D: sangre, icor, aceite, baba, tinta. Cada golpe salpica gotas y deja manchas en el piso que quedan; al morir crece un charco que sigue la pendiente. Cada sustancia es un tipo con el aspecto húmedo del kit, texturas PBR propias (albedo, normal, ORM) o el shader del juego. Reglas como valores, una sola propiedad para la red, Compatibility y WebGL 2, nada en un servidor dedicado. Sin vida, daño ni red |
| `grid_kit` | Tableros de hexágonos o de cuadrados con la misma API: `CellGrid` (`HexGrid` y `SquareGrid`; datos puros: valores por casilla, vecinos, distancia, rango, caminos, flood, `to_dict`), el mapa como un `GridLayout` (un `.tres`) y nodos para verlo y elegir casillas en 3D (`GridBoard`, `GridView3D`, `GridCursor`), niebla de guerra por jugador (`CellFog` y `GridFog`: oculta, explorada, visible), con un pincel en la vista 3D del editor. Sin reglas de juego, sin red |
| `turn_kit` | Turnos, rondas y ciclos: `TurnCycle` (datos puros: acciones por turno, rondas, ciclos y fin configurables, asientos inactivos y, opcionales, jugador inicial que rota, fases dentro del turno, tiempo por turno e iniciativa, `to_dict`) y un reloj con un hijo por jugador (`TurnClock`, `TurnSeat`). Sin reglas de juego, sin red |
| `wallet_kit` | Recursos y monedas: `Purse` (datos puros: montos por clave, topes que devuelven lo perdido, pagar todo o nada, sustitutos con tasa que cubren lo que falta (`WalletSubstitute`), `payment_for` para mostrar el costo, `to_dict`) y el nodo `Wallet`. Sin precios ni UI, sin red |
| `command_kit` | Jugadas validadas con historial: cada jugada es una función de tu juego (`do_<nombre>(seat, args…)`, con `can_<nombre>` que da el motivo de rechazo y `undo_<nombre>` opcional); `CommandLog` (datos puros: corre solo las válidas, guarda `{name, seat, args}`, deshace la última, repite un historial) y el nodo `GameCommands`. Sin reglas de juego, sin azar, sin red |
| `unlock_kit` | Árboles de desbloqueo: `UnlockGraph` (datos puros: qué se puede desbloquear ahora, requisitos que se piden todos (`requires`) o alcanza con uno (`requires_any`), un costo que el kit no cobra: `buy(id, pay)` recibe la función que cobra; `why_not`, `lock` para deshacer, `to_dict`), el nodo `UnlockTree` armado con hijos `UnlockEntry` (una adentro de otra la requiere; `new_graph()` da un grafo por jugador) y un `UnlockTreeView` que dibuja el árbol, también en el editor y con una escena propia por entrada. Sin efectos ni red |
| `stat_kit` | Estadísticas con bonus: `StatSheet` (datos puros: una base por estadística y modificadores `StatModifier` que suman, suman porcentajes, multiplican o fijan, en orden ADD → PERCENT → MUL → SET; límites por estadística; la fuente se da al agregar y `remove_source` saca todo lo de una; `stat_changed` solo si cambia, `to_dict`) y el nodo `StatBlock`, que muestra los valores finales en el inspector. Sin ítems, inventario, duración de buffs ni UI, sin red |
| `deck_kit` | Cartas: `CardStack` (datos puros: una pila en orden con el índice 0 arriba, copias por índice, robar, mover entre pilas, mezclar con tu `RandomNumberGenerator`, rellenar con el descarte, `to_dict`), el recurso `CardData`, los nodos `CardPile` y `Deck` (con `rng_seed` o el rng de la partida) y un `HandView` que muestra una mano en abanico, dibujada o con una escena por carta, también en el editor. Sin reglas de cartas, costos ni turnos, sin red |
| `dice_kit` | Dados: `DieData` (caras con valor, etiquetas e ícono; d4 a d20 listos) y `DiceRoll` (datos puros: `sum()`, `count(tag)`, los más altos o bajos, volver a tirar algunos, dados mezclados, `to_dict`), `DiceNotation` (`2d6+1` como texto y de vuelta), tirados con tu `RandomNumberGenerator` (la misma semilla, las mismas tiradas), el nodo `DiceRoller` (botón Roll en el inspector, dados extra) y `DiceTray3D` (los dados giran y caen en 3D, con tu malla). Sin reglas de juego, sin física, sin red |
| `gesture_kit` | Gestos táctiles que Godot no trae: tocar con uno, dos o tres dedos, doble toque, mantener apretado, swipe, arrastrar con la velocidad al soltar, pellizcar y girar con dos dedos. Un `GestureArea` (Control) que avisa con señales y aprieta acciones del Mapa de entrada desde el inspector, y un `GestureReader` de datos puros. El mouse es un dedo (Alt + arrastrar son dos). Sin stick ni botones (los trae Godot), sin cámara ni reglas |
| `warmup_kit` | Una pantalla de carga que precalienta shaders: un `Warmup` dibuja una vez, detrás de la pantalla y frente a la cámara, lo que el nivel muestra después (efectos, balas, enemigos, materiales), como copias sin código del juego, así nada traba la primera vez que aparece; `scan` lo encuentra en los exports. Una `WarmupScreen` tapa un cambio de escena y la carga en un hilo. Sin red, sin reglas |
| `jiggle_kit` | Partes blandas que tiemblan: un `Jiggle3D` dobla en la GPU un sombrero, orejas, una cola, una panza o una gelatina con una grilla chica de resortes, así se bambolean, se quedan atrás y se acomodan cuando el cuerpo se mueve; sostenidas de un lado, fuera de una cabeza con `JiggleSphere3D`, los números en un `JiggleProfile` con presets, un botón Wobble en el editor. Sin cuerpos de física, sin red, sin reglas |
| `post_kit` | Postproceso que también corre en la web: un `PostStack` dibuja una profundidad de campo suave de lo lejano, un desenfoque de velocidad, destellos, anillos de onda expansiva (`fire()`), rayos de sol, oclusión ambiental solo con profundidad, sombras de contacto hacia el sol y una viñeta en tres pasadas de pantalla completa (la pasada de sombra, la pasada de desenfoque debajo de las cosas transparentes, la pasada principal encima de ellas), en Compatibility (WebGL 2), Forward+ y Mobile; presets low, medium y high, un material de look con los números, a la vista en la vista 3D, y el tonemapper de Compatibility deshecho para que los colores no se corran. Sin sacudida de cámara, sin red, sin reglas |
| `sky_kit` | Cielos de cualquier tipo, hechos de capas: un `SkyComposer` escribe un solo shader de cielo desde una receta (una atmósfera física, degradés, panoramas, el espacio, el sol, la luna con fases, estrellas, auroras, planetas, nubes 2D en cuatro estilos, nubes volumétricas, colinas, bruma, rayos de sol, relámpagos; 14 recetas), desplaza las nubes y les cambia la forma, y sigue al sol y a la luna; un `SkyDayCycle` los mueve a lo largo del día con una paleta y pone la luz, la niebla y la exposición según la hora; `SkyWeather` (tormentas y relámpagos, iguales en todas las máquinas), `SkyCloudShadows`, `SkyCloudPuffs3D` (nubes de malla), `SkyCloudPass` (nubes volumétricas delante del mundo) y `SkyCloudBuffer` (nubes volumétricas calculadas de a poco en cada frame). Compatibility (WebGL 2), Forward+ y Mobile, a la vista en el editor. Sin partículas de lluvia, sin red, sin reglas |
| `mist_kit` | Bruma baja sobre el suelo que reacciona: un `MistField3D` simula una alfombra de bruma en la GPU (en bancos que el viento lleva y que cambian de forma, solo donde un `MistMap` pintado la deja, en una ventana que sigue al jugador sobre un mundo grande) y Godot la ilumina como cualquier material; un `MistStirrer3D` bajo un cuerpo abre un surco que se vuelve a llenar, la amontona a los costados y deja remolinos; los efectos son recursos `MistPush` (presets: walk, sweep, gust, whirl, plume) que se reproducen con `play()`. Un pincel de máscara en la vista 3D. Compatibility (WebGL 2), Forward+ y Mobile. Sin colisión, sin red, sin reglas |
| `roto_kit` | Movimiento rotoscopiado: un `Rotoscope` lleva a pasos los AnimationPlayer y AnimationTree, los modificadores de un Skeleton3D, los visuales sostenidos y un cuerpo con root motion, unas pocas poses por segundo, mientras el resto sigue suave y cada animación mantiene su velocidad. El ritmo es un `RotoBeat` (fps, duraciones al azar o con un patrón, jitter; presets en unos, en dos, en tres, dibujado a mano, stop motion); `RotoClock` es el núcleo de datos puros para cualquier otra cosa. Una tira de las poses y una vista previa en el editor. 2D y 3D. Sin red, sin reglas |
| `hair_kit` | Pelo y pelaje: `HairStrandKind` y `HairStrands` pintan texturas de pelos a partir de unos pocos números y las hornean en el editor (presets: 13 tipos, 5 atlas); `HairCardMesh` hace una card en Godot y `blender/hair_cards.py` pone una cabeza de cards sobre cualquier personaje con los huesos que las balancean; shaders de cards sin ordenar (`hair_cards` Kajiya-Kay, `hair_physical` desde la melanina, `hair_toon` con su contorno, versiones de borde suave para cejas y pestañas) y sus funciones para los tuyos; `HairShells3D` hace crecer pelaje desde cualquier malla con UVs; `HairLocks3D` balancea los mechones con spring bones y viento. 26 presets de material y el contorno toon. Sin red, sin reglas |
| `bot_kit` | Bots que juegan a tu personaje como una persona, 3D: aprietan las teclas de un jugador (un `Input` propio), ven al enemigo más cercano sin muros en el medio, apuntan con límites humanos, eligen el arma por la distancia, recorren el navmesh hacia metas y salen de donde se traban; conductas propias como nodos hijos, presets de dificultad; `BotBrain` elige por puntaje sin cuerpo (por turnos, cartas, estrategia). Sin red, sin armas ni vida |

Cada addon trae un **ejemplo mínimo** (`examples/minimal_2d/` o `examples/minimal_3d/`: la integración más chica que anda, F6) y, en su README, ese código explicado con **tips y recomendaciones**. La tabla con todos está en el [README del repo](../README.md#ejemplos-de-cada-kit).

**AgentKit** no vive acá: [godot-studio-playtest](https://github.com/Joelnicolass/godot-studio-playtest). `./install.sh --addon … agent_kit` lo trae de la rama `main` de ese repo (AgentKit 0.1.6, con el módulo `determinism`; otra rama con `GODOT_STUDIO_PLAYTEST_REF`). `example/addons/agent_kit/` de acá es una copia de referencia.

Nuevos addons nacen acá cuando un segundo juego (o un segundo feature) los necesita. No forks por título.

Instalar en un proyecto:

```bash
./install.sh --addon /path/to/godot-project
./install.sh --addon /path/to/godot-project agent_kit
./install.sh --addon /path/to/godot-project fsm_kit
./install.sh --addon /path/to/godot-project plat_kit
./install.sh --addon /path/to/godot-project rts_kit
./install.sh --addon /path/to/godot-project prop_kit
./install.sh --addon /path/to/godot-project grass_kit
./install.sh --addon /path/to/godot-project perception_kit
./install.sh --addon /path/to/godot-project spill_kit
./install.sh --addon /path/to/godot-project bot_kit
./install.sh --addon /path/to/godot-project grid_kit
./install.sh --addon /path/to/godot-project turn_kit
./install.sh --addon /path/to/godot-project wallet_kit
./install.sh --addon /path/to/godot-project command_kit
./install.sh --addon /path/to/godot-project unlock_kit
./install.sh --addon /path/to/godot-project stat_kit
./install.sh --addon /path/to/godot-project deck_kit
./install.sh --addon /path/to/godot-project dice_kit
./install.sh --addon /path/to/godot-project gesture_kit
./install.sh --addon /path/to/godot-project warmup_kit
./install.sh --addon /path/to/godot-project jiggle_kit
./install.sh --addon /path/to/godot-project post_kit
./install.sh --addon /path/to/godot-project sky_kit
./install.sh --addon /path/to/godot-project mist_kit
./install.sh --addon /path/to/godot-project roto_kit
./install.sh --addon /path/to/godot-project hair_kit
```
