# <img src="icons/mist_kit.svg" width="32" height="32" alt=""> MistKit

Bruma baja sobre el suelo que reacciona a lo que se mueve a través de ella. Un cuerpo que la cruza caminando abre un surco que se vuelve a llenar, amontona la bruma a sus costados y deja remolinos detrás; el barrido de una espada la arrastra, una ráfaga la sopla lejos, un hechizo la levanta. La bruma forma bancos que el viento lleva y que cambian de forma mientras avanzan, como nubes sobre el suelo, solo donde la pintás, sobre un mundo de cualquier tamaño.

- **`MistField3D`** (Node3D): la bruma. Simula una ventana del suelo (24 × 24 m por defecto) en la GPU y la dibuja como una alfombra que Godot ilumina como cualquier material. Con `follow` (la cámara, el jugador) la ventana se mueve con él de a celdas enteras: la bruma se queda donde está en el mundo.
- **`MistBanks3D`** (Node3D): bruma alta, un hijo del campo. Espesa abajo y rota en bancos y velos más arriba: quien está parado en ella se ve por partes, que cambian con el viento. Solo Forward+.
- **`MistStirrer3D`** (Node3D): un agitador bajo un cuerpo, a sus pies, o en una hoja de espada: aplica su efecto mientras se mueve, y una vez con `play()`.
- **`MistPush`** (Resource): un efecto (un paso, un barrido, una ráfaga, un torbellino, un penacho). `presets/` trae cinco; ajustá uno en el inspector y guardá los tuyos.
- **`MistMap`** (Resource): dónde puede haber bruma, una imagen gris sobre el suelo. Pintala en la vista 3D con el campo seleccionado.
- **`MistPatch`** (RefCounted): el núcleo como datos puros: la ventana, el suelo debajo de ella, los efectos que esperan.

Corre en Compatibility, Forward+ y Mobile, y en un build web (WebGL 2). La simulación es una textura de `resolution` texels (128) que avanza `sim_hz` veces por segundo (60), como mucho una vez por frame; fuera de la pantalla no avanza. Sin autoload, sin red.

Lo que no es: la niebla de distancia o de altura de la escena, humo ni nubes. No tiene colisión ni reglas del juego. La bruma no rodea las paredes (las atraviesa) y no proyecta sombras. Se dibuja sin prueba de profundidad hasta la profundidad de la escena, así un material transparente (agua, vidrio, partículas) se dibuja entero antes o después de ella, no a través.

## Qué hace Godot y qué agrega el kit

| | Godot 4.8 | MistKit |
|---|---|---|
| La niebla y la niebla de altura del `Environment` | Niebla sobre toda la escena según la distancia y la altura: nada la mueve | Una alfombra de unas decenas de centímetros a un metro de alto, en bancos, que los cuerpos y los efectos empujan |
| La niebla volumétrica y `FogVolume` | Niebla en una grilla 3D delante de la cámara, solo en Forward+ (ni en Compatibility ni en la web); un shader le puede dar forma a un volumen, pero nada reacciona a los cuerpos que están adentro | Una simulación de cuánta bruma hay en cada lugar, cuánto está levantada y su velocidad, en todos los renderers |
| `GPUParticles3D` con sprites suaves | Bocanadas que flotan a la deriva: no se abren alrededor de un cuerpo ni se vuelven a llenar | Una sola capa continua que se abre, se amontona, se arremolina y se asienta |

## Instalar

```bash
./install.sh --addon /path/to/godot-project mist_kit
```

Habilitá el plugin **MistKit**: muestra la ventana de un campo y el área de su máscara en la vista 3D, el alcance de un agitador, y la barra «MistKit» con el pincel de la máscara cuando hay un campo seleccionado.

## En 3 pasos

1. Agregá un `MistField3D` donde está la bruma, con su suelo en los colliders de `ground_mask` (los lee solo; **Read ground** los vuelve a leer). Sobre un mundo grande, poné en `follow` la cámara o el jugador.
2. Agregá un `MistStirrer3D` bajo cada cuerpo que camina a través de la bruma, a sus pies. Agita la bruma mientras el cuerpo se mueve, con el efecto walk.
3. Desde código, reproducí los efectos donde pasan y dale al campo el viento del juego:

```
Level (Node3D)
├── Ground (StaticBody3D)            # capa 1: el ground_mask del campo
├── Player (CharacterBody3D)
│   └── MistStirrer3D                # a los pies (y -0.85 para una cápsula de 1.7 m)
└── MistField3D                      # follow = Player (un mundo grande)
```

```gdscript
const SWEEP := preload("res://addons/mist_kit/presets/sweep.tres")


func _on_sword_swung(tip: Vector3, tip_velocity: Vector3) -> void:
	%MistField3D.play(SWEEP, tip, tip_velocity)     # abre la bruma a lo largo del golpe


func _process(_delta: float) -> void:
	%MistField3D.wind = Vector2(wind_velocity.x, wind_velocity.z)   # el viento propio del juego, en metros por segundo
```

En el editor, la bruma se mueve en la vista 3D. **Try** en el campo reproduce su `try_push` por el medio de la ventana, moviéndose con `try_velocity`, durante al menos un segundo; **Play** en un agitador reproduce su efecto donde está.

## Bancos, un mundo grande y una máscara

- **Bancos.** `coverage` (1: una alfombra en todos lados) deja suelo despejado entre los bancos cuando es más bajo. Su forma sale de `shape_texture`: el ruido del kit, o cualquier textura gris que se repite cuyas partes claras juntan la bruma, de `bank_size` metros de ancho. El viento los lleva, y `evolve` les cambia la forma por su cuenta (dos capas de la textura se deslizan una sobre otra). `breakup` vuelve la bruma despareja dentro de un banco y la deshilacha en jirones.
- **Seguir.** Solo se simula y se dibuja la ventana: `size` (24 × 24 m) alrededor del campo, o alrededor de `follow`. Se mueve de a celdas enteras (`size` / (`resolution` / 2)), así la bruma no se desliza, y los surcos que ya tiene se quedan donde están en el mundo. El suelo al que llega la ventana se lee de a unos cientos de celdas por frame.
- **El borde de la ventana.** La bruma está en la elipse que entra en la ventana (sus esquinas quedan vacías). Se desvanece a lo largo de `edge_fade` metros en el borde, deshilachada hacia adentro por el ruido. Dejá que la niebla propia de la escena siga más allá: el ejemplo roaming usa una densidad de niebla de 0.02 con una ventana de 48 m y `edge_fade` 10.
- **La máscara.** `mask`, un `MistMap` sobre un área del suelo: blanco donde hay bruma según los bancos, negro donde no hay (un camino, una casa, un lago). Fuera de su área, `mask_outside`. Seleccioná el campo: **MistKit ▸ New mask over the window** (o sobre los colliders del suelo) crea una en un archivo al lado de la escena, y el pincel **Mask** la pinta (Ctrl o Cmd borra). Desde código: `MistMap.new(area, metres = 0.25, level = 1)`, `paint()`, o `map.image = MistMap.grey_of(your_image)`.

## Bruma alta (`MistBanks3D`)

La alfombra llega a las rodillas. Para que alguien aparezca de a pedazos (la cabeza, un hombro, y las piernas perdidas), poné un `MistBanks3D` como hijo del campo:

```
MistField3D            # la alfombra: el suelo, la ventana, el viento
└── MistBanks3D        # los bancos altos
```

- Se escribe en la niebla volumétrica de Godot: prendé `volumetric_fog_enabled` en el Environment (su densidad puede ser 0). Las luces y sus sombras la cruzan. **Solo en Forward+.**
- El suelo, la ventana, el viento, la máscara y los surcos son los del campo: donde la máscara es negra no hay bruma a ninguna altura, y donde un cuerpo abre la alfombra, la bruma alta también se abre hasta la cintura.
- Cuánto alumbra: a la sombra, `volumetric_fog_ambient_inject` del Environment (en 0, un banco sin luz directa es negro); bajo una luz, el `light_volumetric_fog_energy` de esa luz.
- Una silueta se lee cuando la bruma de atrás es más clara que ella: una luz o un claro detrás ayudan más que subir `density`.
- `clear_near` deja limpio lo que rodea a la cámara: lo cercano queda nítido y oscuro, y la bruma empieza más allá.
- Los detalles más chicos que una celda de la niebla volumétrica (unos 30 cm a 11 m) no se ven; `rendering/environment/volumetric_fog/volume_size` las hace más finas y cuesta más.

## Efectos (`MistPush`)

Un efecto es un recurso. Sus números están a pleno en su centro y se desvanecen hasta nada en su `radius`, multiplicados por la fuerza con la que se aplica. `clear`, `thicken` y `lift` son tasas por segundo; `outward` y `swirl` son velocidades. Su propia velocidad (la de un agitador, o la que recibe `play()`) tiene un tope de 8 m/s (`MistPatch.MAX_SPEED`).

| | Qué hace |
|---|---|
| `radius` | Hasta dónde llega, en metros (sus empujes, montones y remolinos llegan más o menos al doble) |
| `clear`, `thicken`, `lift` | Despeja la bruma donde está (20: unos dos tercios en un veinteavo de segundo), agrega bruma, la levanta (hasta el `lift_height` del campo por encima de su tope) |
| `drag` | Cuánto de su propia velocidad toma la bruma (0 a 1) |
| `outward`, `swirl` | Empuja la bruma hacia afuera desde su centro (menos de 0: la atrae), la hace girar a su alrededor, en metros por segundo |
| `heap`, `wake` | Mientras se mueve: la bruma que apartó se amontona a sus costados y adelante, y un par de remolinos gira detrás; los dos crecen con su velocidad |
| `seconds` | Cuánto dura cuando se reproduce, desvaneciéndose |

| Preset | radius | clear | thicken | lift | drag | outward | swirl | heap | wake | seconds |
|---|---|---|---|---|---|---|---|---|---|---|
| `walk` (el de por defecto de un agitador) | 0.5 | 20 | | | | | | 1 | 0.6 | 1 |
| `sweep` (una hoja de espada) | 0.4 | 6 | | | 0.7 | | | 0.4 | 1.5 | 0.3 |
| `gust` | 1.5 | 2.5 | | | | 4 | | | | 0.3 |
| `whirl` | 2 | 1.5 | | | | 0.6 | 4 | | | 0.8 |
| `plume` | 1.2 | | 1.5 | 4 | | 1.5 | | | | 0.25 |

Uno propio: en el FileSystem, **New Resource ▸ MistPush**, poné sus números y dáselo a un agitador (`effect`) o a `play()`. Probalo en el campo (`try_push`, **Try**) mientras lo ajustás. `drag` cerca de 1 con un efecto que se mueve hace una estela que lo sigue; `outward` con `lift` tira la bruma hacia arriba y hacia afuera; un `swirl` negativo gira para el otro lado.

## Ejemplos

- `examples/minimal/minimal.tscn` (la escena principal del lab, F5): una alfombra de bruma de la mañana alrededor de un poste, llevada por un viento suave. El caminante da vueltas alrededor del poste y salta; su agitador abre un surco que se vuelve a llenar. Espacio salta, un clic reproduce una ráfaga, E un torbellino alrededor del caminante, W da vuelta el viento.
- `examples/roaming/roaming.tscn`: bancos sobre un campo de 160 m, mucho más grande que la ventana de 48 m, que sigue al caminante (WASD o las flechas, Shift corre). Los bancos se desplazan y cambian de forma; la máscara (`roaming_mask.res`) mantiene despejado el camino; C sube y baja la cobertura, un clic reproduce una ráfaga.
- `examples/banks/banks.tscn` (solo Forward+: `godot --path mistkit_lab --rendering-method forward_plus res://addons/mist_kit/examples/banks/banks.tscn`): de noche, con una lámpara detrás, unas figuras que la bruma alta tapa por partes. B la prende y la apaga.

## Cómo funciona

- **La simulación.** Una textura (`resolution` texels a lo largo del lado más largo de la ventana) guarda, para cada lugar, cuánta bruma hay, cuánto está levantada y su velocidad. Dos `SubViewport` se turnan: cada paso lee el anterior, corrido las celdas que se movió la ventana, y lleva todo a lo largo de su velocidad y del viento. La bruma se vuelve a llenar hacia sus bancos en `refill_seconds`, la bruma levantada se asienta en `settle_seconds`, un empuje se calma en `calm_seconds`. Hasta 16 efectos por paso, los más nuevos: un empuje cuenta por el paso en el que llegó. Los pasos corren a `sim_hz` (como mucho uno por frame), y ninguno fuera de la pantalla.
- **El dibujo.** El interior de una caja alrededor de la ventana: cada píxel marcha su rayo a través de la alfombra en `steps` pasos hasta lo que la escena dibujó ahí, y suma la bruma que cruzó. La alfombra es gruesa hasta dos quintos de su tope, y después se afina. Su tope sube sobre un montón, se hunde en un surco y sube donde la levantaron. Los jirones salen de un ruido que lleva el viento.
- **La luz.** Godot la ilumina en el medio de la bruma que cruzó el rayo, mirando hacia donde se inclina el tope ahí: el sol con sus sombras (`receive_shadows`), la luz ambiental, la niebla de la escena, así toma los colores del día. Con iluminación global la caja queda afuera y la luz propia de la bruma es la luz ambiental del Environment (`gi_mode` en Dynamic: la luz de SDFGI). Las caras de abajo de la caja suben hasta la bruma (un vértice más o menos cada metro), así Compatibility, que busca la sombra del sol donde están las caras, la toma sobre el suelo y no debajo.
- **El suelo.** Rayos hacia abajo sobre los colliders de `ground_mask`, el impacto más bajo debajo de cada celda: lo que está parado sobre el suelo (un poste, una roca, una casa) asoma de la bruma en vez de llevarla encima. Una loma en el collider propio del suelo es suelo. `ground_from = FLAT` lo pone a la altura del campo.
- **En 8 bits.** Donde la textura de la simulación guarda 8 bits por canal (un navegador sin targets float), su redondeo lleva dither para que un llenado lento igual se llene. Los navegadores con WebGL 2 suelen tener half floats, así que este camino todavía no se vio en un navegador.

## Cuánto cuesta

- **La simulación:** una pasada sobre `resolution` × `resolution` texels (menos en una ventana que no es cuadrada), `sim_hz` veces por segundo, con hasta 16 efectos por paso.
- **El dibujo:** `steps` × 4 lecturas de textura por cada píxel que cubre la caja de la ventana, más 8 lecturas para su luz. Un `size` más grande en pantalla cuesta más píxeles.
- **El suelo:** `read_ground()` tira hasta 6 rayos por cada celda de una vez ((`resolution` / 2)², 4096 por defecto): llamalo en un momento tranquilo. Mientras sigue, 256 celdas por frame, así que después de un teletransporte la ventana entera tarda 16 frames.
- **Medido** (`probe/cost.gd`: la cámara del ejemplo roaming, la bruma sobre la mayor parte de la pantalla, 1920 × 1080, un Apple M4): el dibujo lleva 2.1 ms de GPU en Forward+ y 1.4 ms en Mobile; en Compatibility el frame tarda 2.0 ms más con la bruma a la vista (la simulación, el dibujo y la parte de la CPU juntos). En Forward+, 0.8 ms de eso es la luz con las sombras del sol (`receive_shadows` apagado ahorra 0.4 ms de eso), y `steps` = 4 ahorra 0.4 ms; `resolution` 64 casi no ahorra nada. Los píxeles que cubre la bruma son lo que más cuesta.

## API

### `MistField3D` (Node3D)

| | |
|---|---|
| `size` (24, 24), `height` (0.6 m), `density` (1.8), `color`, `wind` (Vector2, m/s) | La ventana, qué tan alta y espesa está la alfombra en reposo, su color, el viento en x y en z |
| `follow: Node3D` | El nodo que sigue la ventana (ninguno: alrededor del campo) |
| Bancos: `coverage` (1), `shape_texture`, `bank_size` (6 m), `evolve` (0.3 m/s), `breakup` (0.3) | |
| Máscara: `mask: MistMap`, `mask_outside` (1) | |
| Movimiento: `refill_seconds` (3), `calm_seconds` (1.2), `lift_height` (1.5 m), `settle_seconds` (2.5) | |
| Aspecto: `edge_fade` (6 m), `glow` (1), `receive_shadows` (true) | Apagado: no cae ninguna sombra sobre la bruma |
| Aspecto: `direct_light` (1) | Cuánta luz directa toma la alfombra, al lado de la ambiental, que toma entera. Bajo un sol o una luna fuertes, menos evita que sea una sábana blanca |
| Aspecto: `shadow_depth` (1) | Cuán oscuras caen las sombras del sol. Con menos, la luz se reparte adentro de la bruma; las lámparas no cambian |
| Lomos: `billows` (0), `billow_size` (5 m), `billow_stretch` (3), `billow_turn`, `hollow` (0) | La alfombra ondula como un mar de niebla. `hollow` la afina entre dos lomos: con mucho, subí `steps` a 16 o queda un tramado fino. Lee la textura varias veces más por paso: medilo en el destino más lento |
| Aspecto: `gi_mode` (Disabled) | Cómo toma la iluminación global (SDFGI, VoxelGI, LightmapGI) la caja donde se dibuja la bruma, como el de un `GeometryInstance3D`. Disabled: afuera, la luz propia de la bruma es la luz ambiental del Environment (lo que se ve a través de ella sigue tomando la de la GI). Static: SDFGI toma las caras de la caja, una tapa sobre lo que queda debajo de la bruma. Dynamic: la bruma iluminada con la luz de SDFGI sin esa tapa (una cueva, bajo los árboles), pero un VoxelGI toma la caja en cada frame; con un LightmapGI, iluminada con sus sondas |
| Suelo: `ground_from` (`COLLIDERS`, `FLAT`), `ground_mask` (1) | Botón **Read ground** |
| Costo: `resolution` (128), `sim_hz` (60), `steps` (8), `preview_in_editor` | |
| Probar: `try_push` (walk), `try_velocity` (3, 0) | Botón **Try** |
| `patch: MistPatch` | El núcleo |
| `stir(at, velocity, effect = null, strength = 1)` | Aplica un efecto en este frame (null: walk), `strength` de 0 a 1; llamalo en cada frame desde algo que se mueve. Lejos de la bruma o fuera de la ventana, nada |
| `play(effect, at, velocity = ZERO, strength = 1)` | Reproduce un efecto una vez durante sus `seconds`, viajando con `velocity`; `strength` de 0 a 1. Lejos de la bruma o fuera de la ventana, nada |
| `read_ground() -> int` | Vuelve a leer el suelo debajo de la ventana (después de que cambió el nivel); cuántas celdas encontraron suelo |
| `sim_texture() -> Texture2D` | El paso más nuevo de la simulación (r bruma, g levantada, ba velocidad), para un shader del juego (pasto mojado donde hay bruma); null mientras no dibuja |
| `ground_texture() -> Texture2D` | La altura del suelo debajo de la ventana (r, en el espacio del campo); null mientras no dibuja |
| `drift() -> Vector2` | Hasta dónde llevó el viento a los bancos, en el espacio del campo |
| `is_drawing() -> bool` | False en headless, en un servidor dedicado, o en el editor con la vista previa apagada |
| Constantes | `GROUP`, `WALK`, `NOISE`, `GROUND_REACH` (200 m), `GROUND_HITS` (6), `GROUND_READS_PER_FRAME` (256) |
| Avisos | Escalado, inclinado, ningún collider debajo de la ventana, una máscara sin imagen |

### `MistBanks3D` (Node3D)

`height` (2.6 m), `density` (0.35 por metro), `color`, `coverage` (0.6: cuánto suelo tiene bancos; el resto, bruma baja y fina), `torn` (0.7: cuánto se rompen más arriba), `bank_size` (14 m), `evolve` (0.3), `clear_near` (2 m). Avisos: no es hijo de un `MistField3D`, corrido de su campo, otro renderer, la niebla volumétrica del Environment apagada.

### `MistStirrer3D` (Node3D)

`effect` (walk), `strength` (1), `stir_while_moving` (true), `stir_in_wind` (true: quieto en el `wind` del campo también agita), `min_speed` (0.2 m/s, a través de la bruma), `velocity` (medida en cada frame de física), `play(strength = 1)`, botón **Play**, `GROUP`.

### `MistPush` (Resource)

`radius`, `clear`, `thicken`, `lift`, `drag`, `outward`, `swirl`, `heap`, `wake`, `seconds`; `packed(uv, velocity, strength) -> Array[Vector4]` (lo que lee la simulación).

### `MistMap` (Resource)

`area` (Rect2, el espacio del campo), `image` (L8); `MistMap.new(area, metres = 0.25, level = 1)` (como mucho 2048 texels de ancho, lleno con `level`), `static grey_of(image) -> Image`, `texture()`, `value_at(at, outside = 1)`, `paint(at, radius, strength, erase = false, falloff = 0.5) -> Rect2i`, `fill(value)`, `region(rect)`, `put(part, at)`.

### `MistPatch` (RefCounted)

`size`, `center`, `ground_cells`; `uv_of(local)`, `local_of(uv)`, `covers(local)`, `cell_size()`, `move_to(to) -> Vector2i`, `unread(limit)`, `unread_count()`, `set_height(index, height)` (NAN: sin suelo ahí, conserva la altura), `stir(effect, local, velocity, strength, seconds = 0)`, `play(effect, local, velocity, strength, seconds = -1)`, `playing()`, `advance(seconds)`, `due(delta, hz) -> float`, `waiting()`, `take_pushes(step_seconds = 0)`, `clear_pushes()`, `clear()`, `flat()`, `set_ground(heights)`, `heights()`, `ground_point(x, z)`, `ground_at(local)`, `ground_range()`, `ground_image()`. Constantes `MAX_PUSHES` (16), `MAX_WAITING` (64), `MAX_SPEED` (8 m/s).

## En el editor

Seleccioná un campo: el menú «MistKit» y el pincel **Mask** aparecen arriba de la vista 3D. Con el pincel prendido, la barra bajo la vista tiene su tamaño, su fuerza y su caída, una casilla **Erase** y una línea que dice qué máscara pinta.

- **MistKit ▸** New mask over the window, New mask over the ground's colliders (un archivo `<scene>_<field>_mask.res` al lado de la escena, un texel cada 0.25 m, como mucho 2048 de ancho: guardá la escena primero), Fill the mask, Clear the mask, Import the mask from an image (su gris, estirado sobre el área de la máscara: primero creá una máscara), Show the mask, Shortcuts.
- **Mask**: el botón izquierdo pinta donde puede haber bruma, Ctrl (Cmd) + botón izquierdo o la casilla **Erase** borra, `[` `]` cambian el tamaño, `-` `=` la fuerza, Esc baja el pincel. La presión de un lápiz de tableta escala la fuerza. Con el pincel prendido, la máscara se ve sobre el suelo (rojo donde no hay bruma, con **Show the mask** marcado) y la bruma se llena o se despeja mientras pintás. Cada trazo es un paso del historial; las máscaras cambiadas desde el último guardado se escriben cuando se guarda la escena. Deshacer una máscara nueva la saca del campo pero deja su archivo: borrá el archivo a mano si no lo querés.
- La vista 3D muestra la ventana sobre el suelo que leyó y hasta qué altura llega la bruma, el área de la máscara (naranja) y el alcance de un agitador.

## Querés → escribís

| Querés | Escribís |
|---|---|
| Alguien que aparece entre la bruma por partes | Un `MistBanks3D` bajo el campo, y luz detrás de él |
| Bruma que se abre alrededor del jugador | Un `MistStirrer3D` a los pies del jugador |
| Bruma que el viento sopla alrededor de un cuerpo quieto, una roca, una carpa | Un agitador en él, con `stir_in_wind` prendido (el de por defecto); apagado donde gasta demasiados de los 16 empujes de un paso |
| Una espada que la corta | Un agitador en la hoja con `presets/sweep.tres`, `stir_while_moving` prendido; o `play(SWEEP, tip, tip_velocity)` en el golpe |
| Un ataque giratorio, una explosión, un pisotón | `play(GUST, at)` o `play(WHIRL, at)`, o tu propio `MistPush` |
| Un hechizo que la levanta | `presets/plume.tres`, o `lift` y `thicken` en uno propio |
| Un vehículo que avanza abriéndola | Un agitador con un `radius` más grande y más `heap` y `wake` |
| Bancos, no una alfombra | `coverage` de 0.5 a 0.8, `evolve` arriba de 0 |
| Formas propias | `shape_texture`: una textura gris que se repite, clara donde se junta la bruma |
| Nada de bruma en el camino o bajo techo | Una máscara, pintada (negra donde no hay) |
| Un mundo grande | `follow` = la cámara o el jugador, la niebla de la escena más allá de la ventana |
| Bruma que sabe la hora del día | Nada: la iluminan las luces y la niebla de la escena |
| Bruma sobre la que no cae ninguna sombra (un aspecto más suave y plano) | `receive_shadows` apagado |
| Pasto mojado donde hay bruma | Leé `sim_texture()` en tu shader (r es la bruma) |

## Consejos

- **Costo.** `resolution` fija el tamaño de la simulación (128 texels sobre 24 m: un texel de 19 cm); `steps`, la marcha por píxel; `sim_hz`, cada cuánto avanza; un `size` más grande cubre más pantalla. Bajá `resolution` y `steps` para un teléfono o la web y revisá cómo se ve ahí.
- **Fina y densa.** `height` es el tope de la alfombra en reposo; la mayor parte está en sus dos quintos de abajo. Una `density` más espesa tapa el suelo y muestra más los surcos.
- **El suelo tiene que estar en `ground_mask`**, y los cuerpos que caminan a través de la bruma no (no son suelo). Un nivel que cambia (se cae un puente): `read_ground()`.
- **Dejá el campo sin escalar y derecho** (girarlo alrededor de Y está bien); usá `size` y `height`.
- **No muevas el campo.** Dejalo en el nivel y poné `follow`: un campo hijo del jugador arrastra la bruma y su máscara con él.
- **Gana el cuerpo más bajo.** Un poste que es una forma del cuerpo propio del suelo es suelo, y la bruma queda encima de él: dale al poste su propio cuerpo. Cualquier cosa en `ground_mask` debajo del suelo (un piso bajo un puente, un kill plane) baja la bruma hasta ahí.
- **Un agitador oculto no agita.**
- **Agitadores en los ticks de física.** Un agitador mide su velocidad de un frame de física al siguiente: funciona bajo cualquier cuerpo, un prop animado o un hueso.
- **Una cámara metida en la bruma** (una criatura chica, una cámara al ras del suelo) la ve alrededor tan espesa como es: blanca de cerca, como en una niebla de verdad. Dejá la cámara por encima de `height`, o bajá `density`.
- **Su dither.** Cada píxel empieza su marcha un poco más lejos o más cerca que sus vecinos, así una marcha gruesa se mezcla en vez de hacer bandas. Con TAA o FSR 2 en el viewport el dither cambia en cada frame y lo suavizan; sin ellos, se ve como un patrón fino donde termina la bruma: más `steps` lo hacen más fino.
- **Una cámara ortográfica** (cenital, isométrica) funciona: sus rayos son paralelos.
- **Un servidor dedicado** no dibuja nada ni avanza nada; el `patch` del campo igual recibe efectos (se descartan en cada frame).

## Tests

```bash
godot --headless --path mistkit_lab --import
godot --headless --path mistkit_lab --script res://addons/mist_kit/tests/mist_test_runner.gd
```

`MISTKIT TESTS PASS (n)`. En el editor real (con ventana): `godot --editor --path mistkit_lab -- --mistkit-editor-check`. Con ventana: `godot --path mistkit_lab --script res://probe/shot.gd -- <folder> [seconds...] [scene=roaming] [turn=<degrees>] [walk=<x>,<z>] [eye=<metres>] [ortho=<metres>] [taa=1] [<property>=<value>]` guarda capturas de un ejemplo e imprime lo que tiene su simulación; `godot --path mistkit_lab --script res://probe/cost.gd -- [scene=roaming] [size=1920x1080] [<property>=<value>]` cronometra sus frames con la bruma a la vista y oculta (`--rendering-driver vulkan` en una Mac para los tiempos de GPU).
