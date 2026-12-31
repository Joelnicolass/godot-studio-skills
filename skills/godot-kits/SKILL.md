---
name: godot-kits
description: >-
  Antes de escribir un sistema en un juego Godot: qué kit ya lo hace (pasto, cielo, turnos, bots…).
  Usar también antes de un plan, un RFC o un árbol de archivos, 2D o 3D. Trae la tabla de todos los
  kits (addons) con su skill, su command, dónde anda cada uno y su ejemplo; cuál elegir cuando dos
  se parecen; qué no tiene kit; cómo ver los que el juego ya tiene, y desde dónde instalar uno. No
  instala nada sin el OK del usuario.
---

# Godot — qué kit usar

**Antes de escribir un sistema, buscalo en esta tabla.** Si una fila lo cubre, no lo escribas a mano: ofrecé el kit, leé su skill y sumá su carpeta al árbol de archivos (`[+] addons/<kit>/`). El usuario decide; sin su OK no se copia nada.

Un kit es un addon que se copia al juego. Ninguno depende de otro. Las reglas, el puntaje y el movimiento quedan en el juego.

## 1. Mirá los que el juego ya tiene

```bash
grep -H '^version=' addons/*/plugin.cfg
```

Si no hay ninguno, seguí con la tabla.

- **Ya está el que hace falta:** usalo. Mandan el `README.md` y el `CHANGELOG.md` de esa carpeta: la skill describe la última versión, y la del juego puede ser anterior.
- **Es una versión vieja:** no la actualices por tu cuenta. Decí qué trae la nueva y preguntá.
- **No edites nada dentro de `addons/`:** se pierde al actualizar.

## 2. La tabla

Donde no dice otra cosa, andan en todos los renderers, web incluida.

| Si el juego necesita | Kit | Skill | Command | Dónde anda | Empezá por |
|---|---|---|---|---|---|
| Multijugador: LAN, online, salas, servidor dedicado | MpKit | [godot-mp-kit](../godot-mp-kit/SKILL.md) | `/new-mp-feature` | 2D y 3D; en la web, solo con salas online | `addons/mp_kit/examples/minimal_2d/` |
| Estados de un personaje o enemigo (Idle, Move, Hurt) | FsmKit | [godot-fsm](../godot-fsm/SKILL.md) | `/add-state-machine` | 2D y 3D | `addons/fsm_kit/examples/minimal_2d/` |
| Saltos de plataformas que perdonan (coyote time, jump buffer) | PlatKit | [godot-platformer-2d](../godot-platformer-2d/SKILL.md) | `/add-platformer-2d` | 2D | `addons/plat_kit/examples/minimal_2d/` |
| Seleccionar unidades, darles órdenes, formaciones, cámara de estrategia (RTS, MOBA) | RtsKit | [godot-rts-kit](../godot-rts-kit/SKILL.md) | `/add-rts-controls` | 2D y 3D | `addons/rts_kit/examples/minimal_2d/` |
| Un bosque, árboles listos, rocas, vegetación, y el navmesh que cortan | PropKit | [godot-prop-kit](../godot-prop-kit/SKILL.md) | `/add-props` | 2D y 3D; los ocho árboles y los lotes, 3D | `addons/prop_kit/examples/minimal_3d/` |
| Hacer árboles y arbustos propios que pasen por una foto; un bosque que «parece un juego» | TreeKit | [godot-vegetation](../godot-vegetation/SKILL.md) | `/add-trees` | 3D; hace falta Blender para hacerlos | `addons/tree_kit/examples/minimal/` |
| Miles de árboles o casas hasta el horizonte; un juego lento por los modelos lejanos | ImpostorKit | [godot-impostor-kit](../godot-impostor-kit/SKILL.md) | `/add-impostors` | 3D, **solo Forward+** | `addons/impostor_kit/examples/minimal/` |
| Pasto, y viento que mece árboles y plantas | GrassKit | [godot-grass-kit](../godot-grass-kit/SKILL.md) | `/add-grass` | 3D | `addons/grass_kit/examples/minimal_3d/` |
| Huellas que se hunden en barro, nieve o arena; charcos, también bajo la lluvia | GroundKit | [godot-ground-kit](../godot-ground-kit/SKILL.md) | `/add-ground` | 3D, **Forward+ y Mobile, no la web** | `addons/ground_kit/examples/surfaces/` |
| Enemigos o guardias que ven, oyen y recuerdan (sigilo) | PerceptionKit | [godot-perception-kit](../godot-perception-kit/SKILL.md) | `/add-perception` | 2D y 3D | `addons/perception_kit/examples/minimal_3d/` |
| Bots que juegan como una persona (shooter, arena) | BotKit | [godot-bot-kit](../godot-bot-kit/SKILL.md) | `/add-bots` | 3D | `addons/bot_kit/examples/minimal_3d/` |
| Un rival por turnos o de cartas que elige por puntaje | BotKit (`BotBrain`) | [godot-bot-kit](../godot-bot-kit/SKILL.md) | `/add-bots` | 2D y 3D | `addons/bot_kit/examples/turn_based/` |
| Sangre, manchas en el piso y charcos (o aceite, baba, tinta) | SpillKit | [godot-spill-kit](../godot-spill-kit/SKILL.md) | `/add-spill` | 3D | `addons/spill_kit/examples/minimal_3d/` |
| Un tablero de casillas, alcance, caminos, niebla de guerra | GridKit | [godot-grid-kit](../godot-grid-kit/SKILL.md) | `/add-grid` | 3D; los datos (`HexGrid`, `SquareGrid`, niebla) sirven en 2D | `addons/grid_kit/examples/minimal_3d/` |
| Un laberinto, un mapa de nodos, rutas, salas conectadas, un diálogo con ramas | GraphKit | [godot-graph-kit](../godot-graph-kit/SKILL.md) | `/add-graph` | 2D y 3D | `addons/graph_kit/examples/minimal/` |
| Turnos, fases, rondas, iniciativa, reloj por turno | TurnKit | [godot-turn-kit](../godot-turn-kit/SKILL.md) | `/add-turns` | 2D y 3D | `addons/turn_kit/examples/minimal/` |
| Deshacer, repetir una partida, rechazar jugadas con motivo | CommandKit | [godot-command-kit](../godot-command-kit/SKILL.md) | `/add-commands` | 2D y 3D | `addons/command_kit/examples/minimal/` |
| Recursos y monedas: costos, topes, sustitutos | WalletKit | [godot-wallet-kit](../godot-wallet-kit/SKILL.md) | `/add-wallet` | 2D y 3D | `addons/wallet_kit/examples/minimal/` |
| Árbol de tecnologías, talentos, perks, mejoras permanentes | UnlockKit | [godot-unlock-kit](../godot-unlock-kit/SKILL.md) | `/add-unlocks` | 2D y 3D | `addons/unlock_kit/examples/minimal/` |
| Estadísticas con bonus: equipo, buffs, porcentajes | StatKit | [godot-stat-kit](../godot-stat-kit/SKILL.md) | `/add-stats` | 2D y 3D | `addons/stat_kit/examples/minimal/` |
| Cartas: mazo, mano, descarte, mezclar | DeckKit | [godot-deck-kit](../godot-deck-kit/SKILL.md) | `/add-deck` | 2D y 3D; la mano se dibuja en la interfaz | `addons/deck_kit/examples/minimal/` |
| Dados: tirar, sumar, contar símbolos, ventaja | DiceKit | [godot-dice-kit](../godot-dice-kit/SKILL.md) | `/add-dice` | 2D y 3D; la bandeja, 3D | `addons/dice_kit/examples/minimal/` |
| Gestos con los dedos: swipe, doble toque, pellizcar, mantener | GestureKit | [godot-gesture-kit](../godot-gesture-kit/SKILL.md) | `/add-gestures` | 2D y 3D | `addons/gesture_kit/examples/minimal/` |
| El juego se traba la primera vez que aparece algo; una pantalla de carga | WarmupKit | [godot-warmup-kit](../godot-warmup-kit/SKILL.md) | `/add-warmup` | 2D y 3D | `addons/warmup_kit/examples/minimal/` |
| Un cielo, día y noche, nubes, tormentas, relámpagos | SkyKit | [godot-sky-kit](../godot-sky-kit/SKILL.md) | `/add-sky` | 3D | `addons/sky_kit/examples/minimal/` |
| Niebla baja que se abre cuando alguien camina; bruma alta que tapa por partes (Forward+) | MistKit | [godot-mist-kit](../godot-mist-kit/SKILL.md) | `/add-mist` | 3D | `addons/mist_kit/examples/minimal/` |
| Fondo desenfocado, rayos de sol, ondas de explosión, oclusión, viñeta | PostKit | [godot-post-kit](../godot-post-kit/SKILL.md) | `/add-post` | 3D | `addons/post_kit/examples/minimal/` |
| Look de toda la pantalla: pixelado, paleta, CRT, Game Boy, sepia, película, cámara corporal; aire caliente o un portal que deforma la imagen; mirar por un círculo (mira, catalejo); un mareo, un sueño, ver doble | FilterKit | [godot-filter-kit](../godot-filter-kit/SKILL.md) | `/add-filter` | 2D y 3D | `addons/filter_kit/examples/minimal/` |
| Un tajo, garras, un espadazo, una estela con efecto, un círculo mágico, una grieta, una ráfaga; algo que rasga la pantalla | StrokeKit | [godot-stroke-kit](../godot-stroke-kit/SKILL.md) | `/add-stroke` | 2D y 3D | `addons/stroke_kit/examples/minimal/` |
| Fuego: una fogata, una antorcha, un enemigo o un objeto en llamas, un aro o una carga que arde, un título en llamas | FireKit | [godot-fire-kit](../godot-fire-kit/SKILL.md) | `/add-fire` | 2D y 3D | `addons/fire_kit/examples/minimal/` |
| Pelo, barba, una trenza o una cola de caballo, un animal peludo | HairKit | [godot-hair-kit](../godot-hair-kit/SKILL.md) | `/add-hair` | 3D | `addons/hair_kit/examples/minimal/` |
| Partes blandas que tiemblan: orejas, un sombrero, una panza, una gelatina | JiggleKit | [godot-jiggle-kit](../godot-jiggle-kit/SKILL.md) | `/add-jiggle` | 3D | `addons/jiggle_kit/examples/minimal/` |
| Animación a pasos: stop motion, tipo Spider-Verse | RotoKit | [godot-roto-kit](../godot-roto-kit/SKILL.md) | `/add-rotoscope` | 2D y 3D | `addons/roto_kit/examples/minimal/` |

**Mirá el renderer** (`rendering/renderer/rendering_method`) antes de ofrecer GroundKit o ImpostorKit: la web usa Compatibility y ahí no se dibujan.

## 3. Cuando dos se parecen

| Duda | Cuál |
|---|---|
| Un mapa: ¿casillas o puntos unidos? | Casillas con distancia, alcance y niebla: GridKit. Salas, ciudades, senderos o nodos, sin casillas: GraphKit |
| Un laberinto | GraphKit: `LinkGraph.grid()`, el `rng` de la partida en `graph.rng`, y `close_some()`. GridKit no arma laberintos |
| Nodos con flechas | Se compran una vez y tienen costo: UnlockKit. Se recorren, y se abren o se cierran: GraphKit |
| Un diálogo con ramas | GraphKit guarda las líneas y las respuestas; la caja de texto es del juego |
| Un enemigo con IA | Un guardia que te ve o te oye: PerceptionKit. Un rival que juega como un jugador: BotKit. Qué hace en cada estado: FsmKit |
| Algo queda marcado en el piso | Se hunde (huellas, ruedas): GroundKit. Se tiñe, sobre un piso: SpillKit. Se tiñe, sobre pasto: GrassKit |
| El suelo de un nivel 3D | Barro, nieve o arena que ceden: GroundKit. En la web, o un piso duro: un material común (skill `godot-material-maker`) |
| Árboles | Plantarlos, que se choquen, y ocho listos: PropKit. **Hacer** los propios, que pasen por una foto: TreeKit. Que se mezan, y la luz de su copa: GrassKit. Miles hasta el horizonte: ImpostorKit |
| El juego va lento por los modelos | Lejos y en Forward+: ImpostorKit. A media distancia, o en la web: los niveles de PropKit y la skill `godot-meshoptimizer` |
| Una cola | De caballo, o de pelo: HairKit. De un animal, sin huesos: JiggleKit |
| Un efecto sobre toda la pantalla | Usa la distancia (desenfoque del fondo, oclusión, rayos de sol): PostKit. Solo la imagen (paleta, píxeles, película), o el barrido al girar la cámara: FilterKit. El desenfoque al correr: PostKit. La imagen deformada: quieta alrededor de algo (aire caliente, un portal) o entera (un mareo, un sueño), FilterKit; un anillo que se expande (una explosión), PostKit; a lo largo de un camino (un tajo), StrokeKit |
| Una estela | De color y nada más, detrás de una bala o una rueda: `TrailFx` de `godot-juicy`. Con borde, dibujo o aire que se deforma: StrokeKit. Manchas o huellas que quedan: SpillKit o GroundKit |
| Algo con fuego | Que arde un rato en un lugar, en un cuerpo o en un dibujo: FireKit. Un tajo o un látigo de fuego, de un golpe: StrokeKit. Una explosión, humo o chispas: partículas (skill `godot-juicy`). El aire que ondula encima: FilterKit |
| Niebla | Al ras del suelo y se abre, o alta y con siluetas: MistKit. De guerra, en un tablero: GridKit. La del horizonte: el `Environment` |
| Una onda que se expande | Sobre la imagen, y no toca nada: PostKit. Que levanta el suelo a su paso: `show_wave` de GroundKit (el suelo) y de GrassKit (el pasto y los árboles) |
| El juego se traba | Solo la primera vez que aparece algo: WarmupKit. Siempre: el perfilador, no un kit |

## 4. No hay kit

- **Temblor de cámara, hit-stop, partículas, estelas simples, sonidos de la interfaz:** skill `godot-juicy` (`/add-juicy`).
- **Que un golpe, una muerte o un poder se sienta con peso:** no es un kit, es dirección: §7. Ahí está también la reacción de un cuerpo 3D a un golpe.
- **Qué mecánica sumar, el loop central, el ritmo:** skill `godot-game-design`. Dice también qué kit ayuda a cada mecánica.
- **Texturas y materiales:** skill `godot-material-maker`. **Modelos con variantes:** `godot-infinigen`.
- **Lluvia o nieve que cae:** partículas del juego. SkyKit trae la tormenta, la luz y los relámpagos; GroundKit, los anillos de las gotas en los charcos (`rain`).
- **Sangre, pasto o cielo en 2D:** esos kits son 3D.
- **Inventario, tienda, misiones, menús, guardar la partida, minimapa del mundo:** código del juego. Los datos de WalletKit, StatKit, DeckKit y UnlockKit se guardan con su `to_dict` o su equivalente.

Decí que no hay kit y seguí con el código del juego; no fuerces uno que se parece.

## 5. Instalar uno

El instalador está en el clon del repo de los kits, no en el juego. Su carpeta figura en `installed-from.md`, al lado de este archivo.

```bash
bash <repo>/install.sh --addon-only /ABS/GODOT_ROOT <kit>
```

- `<kit>` es el nombre de la carpeta: `grass_kit`, `turn_kit`. `/ABS/GODOT_ROOT` es la carpeta con `project.godot`.
- Usá `--addon-only`. `--addon` reinstala además todas las skills.
- Si `installed-from.md` no está, o la carpeta ya no existe, **preguntale al usuario dónde tiene el repo**. Si no lo tiene, ofrecé clonarlo: `https://github.com/Joelnicolass/godot-studio-skills`.
- Si el juego ya tenía el kit, lo reemplaza entero y dice de qué versión a cuál pasó.
- Después, abrí el proyecto una vez o corré `godot --headless --path <juego> --import`.

## 6. Pasárselo a un subagente

Un subagente no ve este chat. Pegale en el prompt la fila de cada kit que toca, si ya está en el juego y su versión, y la ruta absoluta de su `SKILL.md`.

## 7. Que se sienta: las skills de dirección

Un kit da la pieza; una skill de dirección (`godot-*-direction`) dice cómo se usa para que se sienta: la idea, los números para empezar, y lo que ya se probó y no anduvo. No instalan nada. Cargala **antes** de elegir el kit.

| Si el pedido es | Skill | No es |
|---|---|---|
| Que un golpe se sienta en quien lo recibe: el enemigo no se entera, no hay peso, el arma lo atraviesa; cuerpo a cuerpo, un parry, una herida | [godot-impact-direction](../godot-impact-direction/SKILL.md) | El aviso del ataque o la muerte: la de abajo. La sangre, SpillKit; el tajo que se ve, StrokeKit |
| Que una muerte, un poder, una captura o un final tenga peso; un efecto plano, apagado, barato o «de la interfaz»; un ataque que se tiene que leer | [godot-vfx-direction](../godot-vfx-direction/SKILL.md) | Una sacudida o unas partículas sueltas: `godot-juicy` |

Para escribir otra con lo que se aprendió en un juego: `docs/direction-skills.md`, en el repo de los kits (§5 dice dónde está).
