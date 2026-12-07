# <img src="icons/sky_kit.svg" width="32" height="32" alt=""> SkyKit

Cielos para un juego 3D, de cualquier tipo: un día realista con atmósfera y nubes volumétricas, un cielo toon con franjas planas, un crepúsculo pintado, pixel art, el espacio profundo, una tormenta con relámpagos. SkyKit es una caja de piezas intercambiables. El cielo es una pila de **capas** (un fondo, astros como el sol, la luna y las estrellas, nubes, el horizonte, efectos), escrita en **un** shader de cielo que compila solo lo que usa la pila. Alrededor del cielo hay nodos para lo que un shader de cielo no puede hacer solo: el ciclo de día, el clima, las sombras de las nubes en el suelo, nubes de malla y nubes volumétricas delante del mundo. Cada pieza dice en qué renderers corre; cada look viene como una receta.

- **`SkyComposer`** (Node): dibuja el cielo del `WorldEnvironment` desde una `SkyRecipe` y sigue al sol, la luna, la cámara y el viento. Se ve en el editor; **Bake to files** guarda el shader para editarlo a mano.
- **`SkyRecipe`** (Resource): las capas, de atrás hacia adelante. `recipes/` trae 14 looks.
- **Capas** (recursos `SkyLayer`): `SkyGradient`, `SkyAtmosphere`, `SkyPanorama`, `SkySpace`, `SkySun`, `SkyMoon`, `SkyStars`, `SkyAurora`, `SkyPlanet`, `SkyClouds`, `SkyVolumetric`, `SkyHills`, `SkyHaze`, `SkyRays`, `SkyLightning`. Un juego agrega las suyas extendiendo `SkyLayer`.
- **`SkyDayCycle`** (Node): el día. Gira el sol y la luna (latitud, estación, fases de la luna, estrellas alrededor del polo), les da color, y pone la luz, la niebla y la exposición del Environment desde una `SkyPalette` (`palettes/` trae earth y toon). Los mismos segundos dan el mismo cielo en todas las máquinas.
- **`SkyWeather`** (Node): cobertura de nubes, tormenta y relámpagos, iguales en todas las máquinas desde una semilla, con una señal para el trueno. Su cobertura mueve cada manto de nubes: 0.5 deja cada uno como está puesto, 0 despeja el cielo, 1 lo cubre.
- **`SkyCloudShadows`** (Node): las sombras de las nubes en el suelo, que se mueven con ellas, en todos los materiales sin cambiarlos (un pase sobre la pantalla), o exactas en los shaders propios de un juego.
- **`SkyCloudPuffs3D`** (Node3D): nubes 3D estilizadas hechas de bolas, llevadas por el viento, que crecen donde el cielo tiene nube (`puffs/` trae cumulus, toon, pixel y storm).
- **`SkyCloudPass`** (Node): nubes volumétricas delante del mundo, para volar a través de ellas o ver cimas de montañas que se meten en ellas.
- **`SkyCloudBuffer`** (Node): las nubes volumétricas de toda la vista, marchadas un poco en cada frame y guardadas, para que las lean el cielo y el pase: sin grano, y muchos menos rayos.

Todo corre en Compatibility (WebGL 2), Forward+ y Mobile, también las nubes volumétricas; `on_compatibility = FALLBACK` las convierte ahí en nubes 2D con la misma forma, para un teléfono débil. Sin autoload, sin red.

## Qué hace Godot y qué agrega el kit

| | Godot 4.7 | SkyKit |
|---|---|---|
| Un día | Una `DirectionalLight3D` que girás vos | `SkyDayCycle`: el camino real del sol para una latitud y una estación, horas de amanecer y de atardecer, la luna según su fase, las estrellas girando alrededor del polo, el color de la luz según el aire, la luz ambiental, la niebla y la exposición del Environment según la hora, señales `sunrise`, `sunset` y `new_day`, `sync(segundos)` para multiplayer |
| Nubes | Nada (una textura panorámica que no se mueve) | Mantos de nubes 2D en cuatro estilos (realista, toon, pintado, pixel), nubes volumétricas (de cúmulos a cumulonimbos con yunque), nubes de malla, todas desde una sola forma de nubes, llevadas por un solo viento, que se forman y se deshacen mientras avanzan |
| Sombras de las nubes | Nada | Sombras que caen bajo sus nubes y se mueven con ellas, en todos los materiales, en todos los renderers |
| Volar a través de las nubes | Niebla volumétrica (solo Forward+, no son nubes) | `SkyCloudPass`: las nubes volumétricas del cielo dibujadas delante del mundo |
| Clima | Nada | Cobertura y tormenta que cambian con el tiempo, un cielo cubierto que apaga el sol y lo vuelve gris, una tormenta que espesa la niebla, rayos en el cielo con una luz de destello y la demora del trueno, iguales en todas las máquinas |
| Rayos de sol en el cielo | Niebla volumétrica (solo Forward+) | `SkyRays`: haces de luz de sol por los huecos de las nubes, en el cielo, en todos los renderers |
| `ProceduralSkyMaterial`, `PhysicalSkyMaterial` | Un degradado, o un cielo físico, con un disco de sol | Lo mismo, más la luna con fases, estrellas, auroras, planetas, nebulosas, colinas en el horizonte y bruma, en un shader que podés apilar y hornear |
| Un shader de cielo propio | Un shader por Environment, escrito a mano; cualquier `TIME` o cambio de uniform vuelve a renderizar los reflejos | Una pila de capas en el inspector, cada una un `.gdshaderinc` que podés leer; el tiempo, el sol y el viento le llegan como uniforms globales, así el cielo se mueve en cada frame y los reflejos lo siguen al ritmo que elijas |
| El color del cielo de Compatibility | El color del shader de cielo hace un viaje de ida y vuelta por sRGB, así el mismo shader se ve distinto en la web | Cada capa escribe la misma luz en todos los renderers (`skykit_rgb`, `skykit_out`) |

## Instalar

```bash
./install.sh --addon /path/to/godot-project sky_kit
```

Habilitá el plugin **SkyKit**. Agrega los uniforms globales de shader del kit a Project Settings > Shader Globals (cada vez que arranca el editor, solo los que faltan), le da a un composer o a un ciclo de día nuevo su propia copia de la receta o de la paleta por defecto y a un nodo de nubes de malla nuevo un perfil de cúmulo, y actualiza sus avisos cuando los seleccionás, guardás la escena o abrís otra. Las clases andan sin él.

## En 3 pasos

1. Agregá un `WorldEnvironment` (su Environment no necesita cielo: lo pone el composer), una `DirectionalLight3D` para el sol y un `SkyComposer`. Arrastrá una receta de `addons/sky_kit/recipes/` a su `recipe` y, en su menú, **Make Unique (Recursive)**: la copia propia de la escena, para cambiarla (el archivo del kit lo comparten todos los juegos). O armá una: en la receta, agregá capas a `layers` (primero el fondo). La vista 3D muestra el cielo mientras lo cambiás.
2. Agregá un `SkyDayCycle`: recibe su propia copia de `palettes/earth.tres` (para otra paleta, arrastrá una de `palettes/` y hacela única de la misma forma). Arrastrá su `hour` en el inspector para ver el día; `running` lo hace avanzar solo en el juego, un día entero en `day_length` segundos. Dale una segunda `DirectionalLight3D` como `moon` para la luz de luna.
3. Para las sombras de las nubes, agregá un `SkyCloudShadows`; para el clima, un `SkyWeather` (`change_to()` trae una tormenta); para nubes de malla, un `SkyCloudPuffs3D`; para volar a través de nubes volumétricas, un `SkyCloudPass`; para que las nubes volumétricas se vean suaves y cuesten menos, un `SkyCloudBuffer`.

```
Level (Node3D)
├── WorldEnvironment
├── Sun (DirectionalLight3D)
├── Moon (DirectionalLight3D)       # oculta de día, la maneja el ciclo de día
├── SkyComposer                     # recipe = una copia de recipes/cumulus.tres (Make Unique (Recursive))
├── SkyDayCycle                     # palette = su propia copia de earth; moon = Moon; hour = 9
├── SkyWeather                      # rng_seed = 7 (igual en todas las máquinas)
└── SkyCloudShadows
```

```gdscript
func _on_storm_warning() -> void:
	%SkyWeather.change_to(0.95, 1.0, 20.0)   # cobertura, tormenta, en 20 s


func _on_level_loaded(seconds_since_match_start: float) -> void:
	%SkyDayCycle.sync(seconds_since_match_start)   # todos los jugadores ven la misma hora
	%SkyComposer.sync(seconds_since_match_start)   # las mismas nubes
	%SkyWeather.sync(seconds_since_match_start)     # y los mismos relámpagos (el mismo rng_seed)


func _on_struck(toward: Vector3, distance: float, thunder_in: float) -> void:
	get_tree().create_timer(thunder_in).timeout.connect(%Thunder.play)
```

## Ejemplos

- **`examples/minimal/minimal.tscn`** (la escena principal del lab, F5): un campo con columnas bajo `clear_day`, con el día corriendo en dos minutos. Tiene solo los nodos de los pasos 1 y 2. Una escena que arranca de ella y se guarda en el juego sigue usando la receta y la paleta del kit: hacé únicas las dos, como dicen los avisos.
- **`examples/showcase/showcase.tscn`** (F6): todas las recetas y todas las piezas en una escena, cada una prendida y apagada desde un panel (F1 lo oculta). Elegí la receta; prendé y apagá cada una de sus capas y elegí la calidad de cada manto volumétrico (en Compatibility, con "march them here" apagado dibuja nubes 2D en su lugar); poné a andar el día o arrastrá su hora; ajustá el viento (velocidad y dirección), qué tan rápido cambian de forma las nubes y el ritmo del cielo (para verlas cambiar); arrastrá la cobertura del clima (0.5: la receta como está) y la tormenta, y tirá un rayo; prendé y apagá las sombras de las nubes, el `SkyCloudPass`, el `SkyCloudBuffer` y las nubes de malla. Volá con el botón derecho del mouse y WASD (E y Q suben y bajan, Shift más rápido, la rueda cambia la velocidad); Ground, In the clouds y Over them llevan la cámara ahí. `showcase.gd` solo arma el panel y escribe lo que cambia: cada nodo está armado en el inspector. El lab corre en Compatibility; para verlo en Forward+: `godot --path skykit_lab --rendering-method forward_plus res://addons/sky_kit/examples/showcase/showcase.tscn`.

## Las recetas

| Receta | Qué es | Capas |
|---|---|---|
| `clear_day` (la de por defecto) | El cielo del aire siguiendo al sol, la luna con su fase, estrellas | Atmósfera, estrellas, luna, sol |
| `cumulus` | Cúmulos de buen tiempo, que proyectan sombras | + nubes realistas |
| `cirrus_and_cumulus` | Cirros altos en vetas sobre cúmulos bajos | + dos mantos de nubes |
| `overcast` | Un cielo gris, casi cerrado | + un manto bajo y grueso |
| `sunbeams` | Nubes sueltas y rayos de sol entre ellas | + nubes, rayos de sol |
| `storm` | Un cielo oscuro, un manto bajo y grueso, relámpagos debajo (agregá un `SkyWeather`) | Degradado, relámpagos, nubes |
| `volumetric_day` | Cúmulos volumétricos: bases oscuras, bordes plateados, bruma a lo lejos | Atmósfera, estrellas, luna, sol, volumétricas, bruma |
| `volumetric_sunset` | Un campo más alto de nubes chicas iluminadas desde abajo en el crepúsculo | + volumétricas (altocúmulos) |
| `cumulonimbus` | Nubes de tormenta altísimas con yunques, iluminadas desde adentro por los relámpagos | Atmósfera, luna, sol, relámpagos, volumétricas |
| `toon` | Los colores planos de la paleta del día, un sol duro, estrellas que centellean, nubes toon con contorno, colinas redondas | Degradado (día), estrellas, luna, sol, nubes toon, colinas |
| `painted` | Los colores de la paleta del día con una franja rosa, nubes de pinceladas, mesetas en la bruma | Degradado (día), estrellas, luna, sol, nubes pintadas, colinas, bruma |
| `pixel` | Pocos colores, estrellas cuadradas, nubes con dithering, una línea de árboles | Degradado (día), estrellas, luna, sol, nubes pixel, colinas |
| `space` | Siempre de noche: una franja de galaxia, nebulosas, un planeta con anillos | Degradado (negro), espacio, estrellas, planeta, sol |
| `aurora_night` | Una noche despejada con una aurora sobre picos oscuros | Atmósfera, estrellas, aurora, luna, sol, colinas |

Los cielos que toman los colores de la paleta del día (`toon`, `painted`, `pixel`) necesitan un `SkyDayCycle`; los demás siguen solo a la luz del sol. Para cambiar una receta en un solo nivel, duplicala y cambiá la copia: en el inspector, el menú de la receta, **Make Unique (Recursive)** (también sus capas), o un archivo del juego para compartirla entre escenas: en el dock FileSystem, **Duplicate...** de la receta (un archivo nuevo, con su propio uid). Desde un script: `ResourceSaver.save(load(kit_recipe).duplicate(true), game_path)`; una copia del texto del archivo conserva el `uid="…"` del kit en su primera línea: sacalo. La receta del kit la comparten todos los juegos, y una escena del juego que la usa tal cual muestra un aviso; lo mismo una paleta del kit en un `SkyDayCycle`.

## Cómo funciona

- **Un shader hecho de capas.** Una `SkyRecipe` escribe un shader de cielo: cada capa trae su include (sus funciones, en `shaders/layers/`), sus uniforms (sus propiedades, con su nombre de prefijo: `clouds_cover`, y `clouds_2_cover` para un segundo manto) y unas pocas líneas de `sky()`. Solo compilan las capas de la receta, y solo las líneas de sus interruptores (un estilo de nubes que no está elegido no está en el shader). Un cambio de valor solo pone un uniform; un cambio que altera el código escribe un shader nuevo. **Bake to files** guarda ese shader y su material (`.gdshader` y `.tres`): usalos sin el composer, o editalos a mano.
- **El cielo se pone, no se guarda.** El composer pone su cielo del lado del RenderingServer del Environment mientras está en el árbol y lo devuelve cuando sale: el recurso Environment nunca cambia, y una escena guardada en el editor no lleva nada de eso.
- **Lo que se mueve pasa por uniforms globales.** El tiempo, el sol, la luna, el viento, la evolución de las nubes, la cámara, los colores del día, el clima y el manto de nubes llegan al shader como uniforms globales de shader (`SkyGlobals`), cada uno escrito por un solo nodo. El cielo se mueve en cada frame sin tocar su material; sus reflejos (la luz ambiental y reflejada que el mundo recibe del cielo) lo siguen cada `reflections_every` segundos, y en el momento si cambia el look o salta el sol (una hora nueva, una partida cargada). Un cielo que usara `TIME` o cambiara un uniform en cada frame los volvería a renderizar en cada frame.
- **Una sola forma de nubes.** Dónde están las nubes es una sola función del mundo (`sky_deck.gdshaderinc`): las nubes 2D, las nubes volumétricas, las nubes de malla, las sombras y los rayos de sol le preguntan todos a ella, así una sombra cae bajo su nube y una nube de malla crece donde el cielo tiene nube. La primera capa de nubes que proyecta sombras escribe su manto (altura, tamaño, cobertura, suavidad, deriva, patrón, estiramiento) en los globales; el viento (el `wind` del composer) lo lleva.
- **Nubes que cambian.** Las nubes se forman, crecen y se deshacen mientras avanzan, al ritmo del `cloud_evolution` del composer (1: una nube se vuelve otra en unos dos minutos; `skykit_evolution`). El manto lee su mapa de cobertura dos veces, con las dos lecturas separándose en diagonal, y las vuelve a mezclar en valores repartidos tan parejo como los de una sola lectura: una nube crece donde las dos coinciden altas y se deshace donde se separan, mientras la parte del cielo que cubre el manto sigue siendo su cobertura. Los bancos de nubes y los claros pasan despacio sobre él; las volutas de las nubes volumétricas suben a través de ellos, y su detalle más rápido (hierven); el detalle de las nubes 2D se revuelve; las nubes de malla crecen y se achican con el manto y sus bultos ruedan. Todo lo que le pregunta al manto, también las sombras, cambia con él.
- **El clima mueve la cobertura.** La cobertura de un manto es lo que muestra sin clima. La cobertura de un `SkyWeather` mueve cada manto que sigue al clima (`cover_from` `WEATHER`, el de por defecto; `OWN` conserva la suya): 0.5 deja cada uno como está puesto, por debajo los afina hacia despejado, por encima los llena hacia cubierto, así una receta con un manto alto y fino y uno bajo y grueso los mantiene distintos. También se mueven los bancos y los claros: a 0 el cielo está despejado y a 1, cubierto. Fuera del árbol, un `SkyWeather` deja la cobertura en 0.5.
- **La cámara.** El composer escribe dónde está su cámara (`camera`, si no, la del viewport; en el editor, la de la vista 3D): las nubes cerca de la cámara pasan más rápido que las lejanas, la cámara puede volar debajo, dentro y encima de un manto, y mover la cámara no vuelve a renderizar los reflejos (el `POSITION` de un shader de cielo sí).
- **El día.** `SkyDayCycle` tiene un `SkyClock` (su núcleo): con la hora, la latitud, la estación y el norte da la dirección del sol, la de la luna (va detrás del sol según su fase), el polo del cielo y cuánto giraron las estrellas. Sus luces son suyas: las gira, les da color (desde la paleta, o desde el aire: `SkyAir`, blanca arriba, naranja abajo), pone su energía y oculta cada una cuando está bajo el horizonte. Escribe la luz ambiental, la niebla y la exposición del Environment en cada frame a través del RenderingServer, con las curvas de la paleta por los valores propios del Environment, y las devuelve cuando sale del árbol. Las horas de una paleta se estiran para que el amanecer sea siempre a las 6:00 y el atardecer a las 18:00, así una paleta sirve para un día largo de verano y para uno corto de invierno.
- **El clima.** `SkyWeather` tiene un `SkyForecast` (su núcleo): la cobertura y la tormenta en el tiempo, y relámpagos desde hashes de una semilla y del tiempo (sin generador de números aleatorios), así los rayos de cualquier momento se saben sin reproducir los anteriores: dos máquinas con la misma semilla y los mismos segundos ven los mismos rayos. La dirección y el brillo de un rayo van a `skykit_flash`: `SkyLightning` dibuja el rayo, las nubes se iluminan, `flash_light` ilumina el mundo.
- **Sombras.** `SkyCloudShadows` dibuja un quad sobre la pantalla que lee la profundidad, reconstruye el lugar de cada píxel en el mundo y lo oscurece donde el manto tapa el sol (solo en la parte que pone el sol: las caras que le dan la espalda pierden menos). Escribe negro con un alfa, así no necesita una copia de la pantalla y corre en la web. El shader propio de un juego puede, en cambio, llamar a `skykit_cloud_light_at()` en su `light()` (`sky_shadows.gdshaderinc`): exacto, solo sobre el sol. Con el pase prendido, esas llamadas dan 1, así nada se oscurece dos veces.
- **Nubes volumétricas.** `SkyVolumetric` marcha el espesor del manto (curvado con la Tierra) con un perfil de altura por tipo de nube (una nube altísima se angosta al subir, un cumulonimbo se abre en un yunque), erosionado por un ruido 3D (volutas, después jirones o coliflor), iluminado por el sol y la luna a través de las nubes mismas (Beer, un término de polvo, dos lóbulos de Henyey-Greenstein para el borde plateado, octavas de dispersión múltiple que dejan la base de una nube gris y no negra), oscurecido por la tormenta, iluminado por los relámpagos, con lluvia bajo sus partes gruesas (`rain`). Más allá de `far` se vuelve una lámina plana que pasa a ser la parte del cielo que cubre el manto, así las nubes llegan al horizonte sin parpadear. Varios mantos en una receta (cúmulos bajo una tormenta, un manto alto sobre uno bajo) se dibujan en el orden en que los cruza cada rayo. Los reflejos reciben una marcha barata de cada manto, así un cielo cubierto oscurece la luz que el cielo le da al mundo. En Forward+ dibuja en el pase del cielo a media o a un cuarto de resolución, o en el cielo mismo con `FULL`; en Mobile, a resolución completa; en Compatibility, a resolución completa con `compatibility_steps` (un `SkyCloudBuffer` marcha un dieciseisavo de ellos en cada frame), o, con `on_compatibility` `FALLBACK`, un `SkyClouds` con la misma forma (altura, espesor, tamaño, cobertura, suavidad, deriva, patrón; la luz es la propia de las nubes 2D): lo más barato, para un teléfono débil. `SkyCloudPass` marcha las mismas nubes desde la cámara hasta lo que muestra cada píxel, sobre el mundo.
- **El buffer de nubes.** Marchar cada píxel en cada frame deja grano (cada píxel empieza sus pasos en otro lugar) y es lo que más cuesta de todas las piezas. `SkyCloudBuffer` guarda las nubes de toda la vista en un buffer de la mitad del tamaño de la pantalla en cada eje, en tres viewports 2D propios: en cada frame uno marcha un píxel de cada bloque de 2 × 2 (un bloque en 4 frames, con los pasos de cada frame empezando en otro lugar), otro los pone sobre lo que tenía el buffer, movido a donde mira ahora la cámara y mantenido dentro de la dispersión de los píxeles nuevos a su alrededor, su media más o menos su desvío (así un giro no deja estela, y las nubes que cambian rápido no dejan escalones), y otro guarda una copia para el frame siguiente. El cielo pone el buffer en vez de marchar sus mantos; `SkyCloudPass` lo lee donde el mundo está más allá de todos los mantos y marcha el resto (un pico dentro de un manto, un avión en las nubes). Un dieciseisavo de los rayos en cada frame, promediado entre frames: nubes suaves por menos. Un corte (la cámara salta más de 200 m), un tamaño nuevo o un campo de visión nuevo lo vuelve a empezar; el destello de un relámpago entra en el momento. Sigue a una cámara: otra marcha como si no estuviera.
- **Nubes de malla.** `SkyCloudPuffs3D` tiene un `SkyPuffField` (su núcleo): nubes en una grilla con jitter sobre un cuadrado que se repite por el mundo, cada una un montón de bolas. Su shader las lleva con el viento, las hace dar la vuelta dentro del cuadrado (que sigue a la cámara) y hace crecer cada una tanto como nube tiene el manto sobre ella. Un MultiMesh dibujado a través del RenderingServer; iluminadas a mano (sol, luna, relámpagos, un borde plateado), desvanecidas con un dither cerca de la cámara y en el borde del cuadrado, así quedan opacas y no hace falta ordenarlas.
- **El color de Compatibility.** Compatibility le hace al color del shader de cielo un viaje de ida y vuelta por sRGB (y el mundo lee los reflejos de la misma forma). Cada capa lee sus colores con `skykit_rgb()` y el shader escribe a través de `skykit_out()`, así la misma capa da la misma luz en todos los renderers. Los materiales de Compatibility también toman `ALBEDO` como sRGB: el pase de nubes y las nubes de malla codifican su luz ahí.

## Qué corre en cada renderer

| | Compatibility (WebGL 2) | Forward+ | Mobile |
|---|---|---|---|
| Todas las capas menos `SkyVolumetric` | Sí | Sí | Sí |
| `SkyVolumetric` | Marchada a resolución completa (`DRAW`, el de por defecto; con un `SkyCloudBuffer`, un dieciseisavo en cada frame), o nubes 2D con la misma forma (`FALLBACK`) | Resolución completa, media o un cuarto (`resolution`) | Resolución completa |
| `SkyCloudPass` | Sí (no con `FALLBACK`) | Sí | Sí |
| `SkyCloudBuffer` | Sí, no con `FALLBACK` (guardado de una forma que entra en un target de 8 bits: la web sin targets float) | Sí | Sí |
| `SkyDayCycle`, `SkyWeather`, `SkyCloudShadows`, `SkyCloudPuffs3D` | Sí | Sí | Sí |

Sin pantalla (un servidor dedicado), el pase de las sombras, el pase de nubes, el buffer de nubes y las nubes de malla no dibujan nada; el ciclo de día y el clima siguen con sus relojes.

## Cuánto cuesta

Trabajo aproximado por píxel de cielo (lecturas de ruido, salvo que se diga otra cosa). Donde hay un tiempo, se midió en una Mac (M4) a 1280 × 720 con `volumetric_day`: el más bajo de varias corridas, sobre el mismo frame sin nubes.

| Pieza | Costo |
|---|---|
| `SkyGradient`, `SkySun`, `SkyMoon`, `SkyHills`, `SkyHaze`, `SkyPanorama` | Unas pocas líneas de cálculo cada una |
| `SkyStars` | Una celda por píxel (una estrella no cuesta nada donde no hay ninguna) |
| `SkyAtmosphere` | `steps` (12) a lo largo de la vista, 4 hacia el sol en cada uno; los reflejos usan la mitad |
| `SkyAurora`, `SkySpace`, `SkyPlanet` | `steps` (24) planos; unas pocas octavas; un disco y un anillo |
| `SkyClouds` | Realista con 4 pasos de luz: unas 75; toon, pintado y pixel: unas 30. En los reflejos, solo la forma |
| `SkyRays` | Unas 12 lecturas del manto, solo a menos de `reach` grados del sol |
| `SkyLightning` | Casi nada sin un destello |
| `SkyVolumetric` (Forward+) | LOW casi nada, MEDIUM (la de por defecto) unos +1 ms, HIGH unos +2 ms, ULTRA (cada píxel) unos +17 ms |
| `SkyVolumetric` (Mobile, resolución completa) | Unos +1 ms sobre un frame de 7 ms |
| `SkyVolumetric` (Compatibility) | `DRAW` (el de por defecto) unos +3 ms (`light_steps` 2: unos +2 ms); `FALLBACK` unos +0.3 ms |
| `SkyCloudBuffer` | Su marcha es un dieciseisavo de la vista por frame, y después un resolve: unos +0.3 ms en Compatibility y Forward+, y en Mobile, no más que un frame sin nubes |
| `SkyCloudPass` | `steps` (64) × `light_steps` (3) por píxel que muestra el mundo a través del manto: unos 12.6 ms mirando hacia abajo a través de él, 6.4 ms con 32 / 2; casi nada donde un rayo nunca cruza el manto |
| `SkyCloudShadows` | Una lectura del manto (unas 11 lecturas de ruido) por píxel; se oculta sin manto, sin sol o con el sol puesto |
| `SkyCloudPuffs3D` | 100 nubes (1400 bolas con detail 2): +0.1 a 0.3 ms en Compatibility, +0.2 a 2.8 ms en Forward+; 400 nubes unos +1 ms y +3 ms; las sombras suman el dibujo de una cascada |

Los reflejos se dibujan a `reflections_size` (64) y, por defecto, repartidos en unos pocos frames (`reflections_mode`): lo que cuesta una actualización también se reparte. En la web, dales un `SkyCloudBuffer` a las nubes volumétricas (sin uno, `light_steps` 2 ahorra cerca de un tercio de lo que cuestan ahí). En un teléfono débil, preferí las nubes 2D (`on_compatibility` `FALLBACK` para un manto volumétrico), un perfil con `detail` 1 para las nubes de malla y un `SkyAtmosphere.steps` más bajo.

## API

### `SkyComposer` (Node)

| | |
|---|---|
| `recipe: SkyRecipe` | Las capas (vacío: una copia propia de `recipes/clear_day.tres`, `drawn_recipe()`). Un cambio llega al cielo en el momento |
| `sun`, `moon: DirectionalLight3D` | Las luces que sigue el cielo. Vacías: las del `SkyDayCycle` de la escena, si no, la primera luz direccional cuyo Sky Mode no es Light Only (el sol); sin luna: opuesta al sol, sin luz |
| `camera: Camera3D` | Desde dónde se ve el cielo (vacío: la del viewport; en el editor, la de la vista 3D) |
| `world_environment` | De quién es el cielo que dibuja (vacío: el Environment del mundo) |
| `preview_in_editor` | Muestra el cielo en el editor (true) |
| Tiempo: `time_scale` (1), `animate_in_editor` (false), `wind: Vector2` (m/s en x y en z: 12, 4), `cloud_evolution` (1: una nube se vuelve otra en unos dos minutos; 0: conservan sus formas) | `time` son los segundos propios del cielo (`skykit_time`); `sync(seconds)` lo pone a partir de los segundos desde un comienzo compartido (las mismas nubes en cada máquina). Cambiar el viento o `cloud_evolution` sigue desde donde están las nubes |
| Reflejos: `reflections_every` (1 s; 0: solo cuando cambia el look), `reflections_size` (64), `reflections_mode` (incremental) | |
| `bake(path) -> Error`, `bake_path`, botón **Bake to files** | Guarda el shader y su material |
| `material() -> ShaderMaterial`, `drawn_recipe()`, `layer(type) -> SkyLayer`, `environment()` | Leelos, no los guardes |
| `refresh_reflections()` | Vuelve a renderizar los reflejos en el próximo frame (después de un cambio que el composer no ve) |
| `sun_light()`, `moon_light()`, `static find_sun(root, skip)` | Las luces que sigue |
| `static decks_in(root) -> Array` | Los mantos `SkyVolumetric` del primer composer debajo de `root` (lo que dibujan `SkyCloudPass` y `SkyCloudBuffer` cuando su `clouds` está vacío) |
| Editor | Avisos: sin WorldEnvironment, una receta que no dibuja nada, un fondo encima de otras capas, una capa que este renderer no puede dibujar y que no tiene respaldo, sin sol, otro composer, una de las recetas del kit (o sus capas) en una escena del juego |

### `SkyDayCycle` (Node)

| | |
|---|---|
| `palette: SkyPalette` | Los colores según la hora (vacío: una copia propia de `palettes/earth.tres`, `drawn_palette()`) |
| `hour` (0 a 24), `running` (true), `day_length` (600 s) | La hora del día; en el editor se queda quieta, arrastrala |
| `sun`, `moon: DirectionalLight3D`, `world_environment` | De lo que es dueño (sol vacío: la primera luz direccional de la escena que no es Light Only ni su luna; sin luna: sin luz de luna) |
| Luz: `sun_energy` (1), `moon_energy` (0.15), `light_step` (0°: las luces se mueven de a pasos de esta cantidad de grados, para sombras que no se deslizan) | |
| Lugar: `latitude` (35°), `season` (0: un equinoccio, ±23.44 los solsticios), `north` | |
| Luna: `moon_start` (0.5: llena el día 0), `month_days` (29.53) | |
| Clima: `weather: SkyWeather` (vacío: el clima no cambia nada acá), `overcast_light` (0.15), `overcast_color`, `storm_fog` (1) | La cobertura del clima pasada 0.5 baja las luces hasta `overcast_light` en 1 y las lleva hacia `overcast_color` (la luna solo con el `moon_color` de la paleta); una tormenta espesa la niebla (densidad y densidad en altura; la de profundidad llega a 1 como mucho, la volumétrica queda igual) hasta `storm_fog` veces. El cielo conserva el sol despejado (las nubes por encima de la cobertura están a pleno sol). Una luz que el ciclo ya no gira, o el ciclo fuera del árbol: la luz recupera su color y su energía despejados |
| `clock: SkyClock`, `day: int` | El núcleo, y los días enteros desde el comienzo |
| `sync(seconds, start_hour = 12)` | Pone el reloj a partir de los segundos desde un comienzo compartido |
| `is_day()`, `drawn_palette()`, `sun_light()`, `environment()` | |
| `overcast()`, `fog_density()` | Cuánto tapa la luz el clima (0 a 1, `SkyForecast.overcast()` de la cobertura del clima), y la densidad de niebla que recibe el Environment ahora |
| `turns(light)`, `clear_color(light)`, `clear_energy(light)` | Si una luz es su sol o su luna, y esa luz antes del clima (con lo que un `SkyComposer` ilumina el cielo mientras el clima la apaga) |
| Señales | `sunrise`, `sunset`, `new_day(day)` (no en el editor) |
| Editor | Avisos: sin sol, la luna es el sol, una paleta que ajusta el Environment y no hay ninguno, otro ciclo del día, una de las paletas del kit (o sus curvas) en una escena del juego |

### `SkyWeather` (Node)

| | |
|---|---|
| `cover` (0.5: cada manto tal como está puesto; 0 despejado, 1 cubierto), `storm` (0), `running` (true) | Ahora; poner uno lo cambia en el momento |
| Relámpagos: `strikes_per_minute` (6 con tormenta plena), `lightning_from` (0.35 de tormenta), `near` (800 m), `far` (12 km), `flash_light` (una `DirectionalLight3D` con Sky Mode Light Only), `flash_energy` (2), `flash_color` | |
| Semilla: `rng_seed` (0: una propia), `rng: RandomNumberGenerator` (el de la partida: toma un número cuando se lo asigna) | |
| `forecast: SkyForecast`, `time` | El núcleo, y sus segundos |
| `change_to(cover_to, storm_to, seconds, start = -1)` | De a poco; el mismo `start` en cada máquina para un cambio compartido. Hasta un `start` posterior sigue el cambio en curso (se guarda uno: una segunda llamada para más adelante lo reemplaza) |
| `sync(seconds)` | Los segundos desde el comienzo compartido |
| `strike(toward = ZERO, distance = -1)` | Un rayo propio del juego (solo en esta máquina, salvo que todas las máquinas lo llamen) |
| Señal `struck(toward, distance, thunder_in)` | Dónde cayó un rayo (horizontal), a qué distancia, y cuándo se oye su trueno. Una vez por rayo; un reloj que salta más de `CATCH_UP_S` (2 s: un `sync` lejano, una partida cargada) no avisa ninguno de los rayos que saltó |
| Editor | Botón **Strike**; avisos: una luz del destello que se ve en el cielo, otro clima |

### `SkyCloudShadows` (Node)

`darkness` (0.5), `reach` (6000 m; 0: sin límite), `on_everything` (true: el pase; false: solo los shaders que incluyen `sky_shadows.gdshaderinc`), `camera`, `layers`, `preview_in_editor`, `is_drawing()`. Avisos: ninguna capa de nubes que proyecte sombras, otro `SkyCloudShadows`.

### `SkyCloudPuffs3D` (Node3D)

| | |
|---|---|
| `profile: SkyPuffProfile` | Cómo se ven (vacío: un cúmulo); `puffs/` trae cumulus, toon, pixel, storm |
| `cover_from` (`DECK`: el manto del cielo; `WEATHER`: `cover` según lo mueve el clima; `OWN`), `cover`, `cloud_size`, `softness`, `drift`, `pattern`, `height` | Dónde están las nubes cuando no siguen el manto |
| `area` (3000 m), `clouds` (100), `follow_camera` (true), `cast_shadows` (false), `mesh` (vacío: la bola del kit) | |
| Fundido: `fade_near` (40 m), `fade_edge` (0.2) | |
| `rng_seed` (1; 0: una propia), `rng` (el del juego: un número cuando se lo asigna y en cada `regenerate()`) | La misma semilla hace crecer las mismas nubes, por más veces que vuelvan a crecer |
| `field: SkyPuffField`, `regenerate()`, `drawn_profile()`, `material()`, `middle()` | El núcleo; botón **Regenerate** |
| Editor | Avisos: rotado o escalado (se ignora), sigue un manto que ninguna capa arma (usa sus propios números), sigue una cámara y la escena no tiene ninguna, más de 20 000 bolas, uno de los perfiles del kit (`puffs/`) en una escena del juego |

### `SkyCloudPass` (Node)

`clouds: SkyVolumetric` (vacío: cada manto `SkyVolumetric` de la receta de un composer de la escena, en el orden en que los encuentra cada rayo; cada manto cuesta su propia marcha), `camera`, `layers`, `preview_in_editor`; Costo: `steps` (64), `light_steps` (3), `compatibility_steps` (16), `vary_each_frame` (false: prendido con TAA o FSR 2, y con menos pasos); `drawn_clouds() -> Array`, `is_drawing()`, `material()`, `static shader_code(volumes: Array)` (los uniforms de los mantos llevan el prefijo `static prefix_of(index)`: `cloud_`, `cloud_2_` y así). Avisos: sin nubes, nubes apagadas, Compatibility con `FALLBACK`, otro pase sobre alguna de las mismas nubes. Con un `SkyCloudBuffer` que guarda los mismos mantos, un píxel cuyo mundo está más allá de todos los mantos lee el buffer.

### `SkyCloudBuffer` (Node)

| | |
|---|---|
| `clouds: SkyVolumetric` | Las nubes que guarda (vacío: cada manto `SkyVolumetric` de la receta de un composer de la escena) |
| `camera: Camera3D` | La cámara que sigue (vacío: la del viewport; en el editor, la de la vista 3D). Otra cámara marcha sus propias nubes |
| `resolution` (`HALF`) | El tamaño del buffer: `FULL` el de la pantalla, `HALF` la mitad de ancho y de alto (un dieciseisavo de los rayos en cada frame), `QUARTER` |
| `preview_in_editor` (true) | Lo usa en la vista 3D del editor |
| `reset()` | Lo vuelve a empezar (después de un corte que no ve: ve un salto de más de 200 m, un tamaño nuevo y un campo de visión nuevo) |
| `is_drawing()`, `drawn_clouds() -> Array`, `texture()`, `static shader_code(volumes: Array)` | Leelos |
| Editor | Avisos: sin nubes, nubes apagadas, Compatibility con `FALLBACK`, una cámara que no es de perspectiva, otro buffer, un `SkyCloudPass` que dibuja otras nubes |

En un giro, las nubes que entran se ven más suaves durante unos frames, y volar a través de ellas les desdibuja un poco los bordes. Para apagarlo, sacalo del árbol.

### `SkyRecipe` (Resource)

`layers: Array[SkyLayer]` (de atrás hacia adelante; los mantos de nubes consecutivos con una altura, `_sky_slab()`, se dibujan en el orden en que los encuentra cada rayo, sea cual sea su orden acá; asigná un array nuevo o usá `add_layer(layer, at = -1)` y `remove_layer(layer)`: un array cambiado en el lugar no se detecta en el juego; en el editor lo detecta un `SkyComposer`, por **Make Unique (Recursive)**); `drawn(renderer)` (las capas habilitadas, con sus respaldos), `layer(type)`, `prefixes(renderer)`, `shader_code(renderer)`, `values(renderer)`, `static subpass_of(item, renderer)`, `static top_down(decks)` (los índices de los mantos, del más alto al más bajo).

### Capas

Cada capa tiene `enabled`. Los colores son como los muestra el inspector.

| Capa | Tipo | Propiedades principales |
|---|---|---|
| `SkyGradient` | Fondo | `colors_from` (`OWN` o `DAY`: los de la paleta), `top`, `horizon`, `ground`, `glow`, `middle` + `middle_amount` (la banda rosa de un amanecer), `horizon_size`, `ground_amount`, `ground_size`, `glow_size`, `energy` |
| `SkyAtmosphere` | Fondo | `air_tint`, `air_density`, `haze_tint`, `haze_density`, `haze_height`, `haze_forward`, `ozone`, `multiple`, `altitude`, `sun_intensity`, `moon_intensity`, `adapt` (ojos que se adaptan al anochecer), `night`, `ground`, `ground_amount`, `energy`, `steps` |
| `SkyPanorama` | Fondo | `panorama` (equirectangular), `hdr`, `tint`, `energy`, `rotation`, `flow` + `flow_speed` + `flow_strength` (un mapa de flujo mueve sus nubes) |
| `SkySpace` | Astro | Nebulosas (`nebula_color`, `nebula_color_2`, `nebula_amount`, `nebula_scale`), una banda de galaxia (`band_*`), un `map` de estrellas + `map_energy`, `turn`, `day_visibility`, `below_horizon`, `detail`, `pattern` |
| `SkySun` | Astro | `colors_from`, `color`, `size`, `energy`, `edge` (qué tan suave es el borde del disco), `rim` (oscurecimiento del limbo), `halo`, `halo_size`, `below_horizon` |
| `SkyMoon` | Astro | `place` (la luz de la luna o `azimuth` / `elevation` fijos), `phase_from` (el sol, el día o `phase`), `color`, `size`, `energy`, `face` (una textura), `detail`, `earthshine`, `halo`, `halo_size`, `day_visibility`, `below_horizon` |
| `SkyStars` | Astro | `amount`, `scale`, `size`, `brightness`, `twinkle`, `twinkle_speed`, `colors`, `shape` (redonda, chispa, cuadrada), `turn`, `day_visibility`, `horizon_fade`, `pattern` |
| `SkyAurora` | Astro | `low_color`, `high_color`, `energy`, `height`, `thickness`, `scale`, `speed`, `waviness`, `sharpness`, `coverage`, `azimuth`, `spread`, `steps`, `day_visibility` |
| `SkyPlanet` | Astro | `azimuth`, `elevation`, `size`, `turn`, `color`, `night_color`, `surface` (una textura) + `spin`, `bands` + `band_count`, `air` + `air_amount`, un anillo (`ring`, `ring_inner`, `ring_outer`, `ring_tilt`, `ring_roll`, `ring_color`), `energy`, `day_visibility`, `below_horizon`, `pattern` |
| `SkyClouds` | Nubes | `style` (realista, toon, pintado, pixel), `height`, `thickness`, `size`, `cover_from` (`WEATHER`: lo mueve un `SkyWeather`; `OWN`) + `cover`, `cover_variation` (bancos de nubes y claros), `softness`, `detail`, `stretch` (vetas a lo largo del viento), `drift`, `pattern`, `opacity`, `reach`, `lit_color`, `shade_color`, `sky_tint`, `casts_shadows`, `in_reflections`; por estilo: realista `light_steps`, `silver`, `translucency`; toon `bands`, `outline`, `outline_color`; pintado `bands`, `brush`; pixel `bands`, `pixel_size`, `dither` |
| `SkyVolumetric` | Nubes | Forma: `bottom`, `thickness`, `cloud_type` (0 estrato a 1 cumulonimbo), `bottom_smooth`, `top_smooth`, `size`, `cover_from` (`WEATHER` o `OWN`) + `cover`, `cover_variation` (bancos de nubes y claros), `softness`, `drift`, `pattern`. Detalle: `shape_size`, `billow`, `flat_base`, `detail_size`, `erosion`, `wispy_bottom`, `wispy_top` (1 jirones, 0 coliflor), `noise`. Luz: `density`, `density_at_base`, `brightness`, `sky_light`, `base_color`, `top_color`, `color_height`, `ground_light`, `silver`, `forward`, `back`, `powder`. Lluvia: `rain`. Distancia: `fade`, `far` (se marchan hasta ahí, una capa plana más allá). `casts_shadows`. Costo: `quality` (low, medium, high, ultra, custom), `steps`, `light_steps`, `resolution`, `on_compatibility`, `compatibility_steps` |
| `SkyHills` | Horizonte | `color`, `rows`, `height`, `roughness`, `shape` (colinas, picos, mesetas, árboles), `fade`, `night_dark`, `rim`, `pattern` |
| `SkyHaze` | Horizonte | `colors_from`, `color`, `height`, `density`, `softness`, `sun_glow`, `below` |
| `SkyRays` | Efecto | `intensity`, `reach`, `low_sun`, `contrast`, `steps`, `colors_from`, `color` |
| `SkyLightning` | Efecto | `color`, `energy`, `width`, `glow`, `glow_size`, `jag`, `branches`, `flash`, `flash_size`, `darken`, `height` |

**Una capa propia** extiende `SkyLayer` y sobrescribe: `_sky_kind()`, `_sky_include()` (un `.gdshaderinc` con sus funciones), `_sky_uniforms()` (las propiedades que se vuelven uniforms: float, int, bool, vectores, colores, texturas, `Gradient` y `Curve`), `_sky_code(p)` (sus líneas en `sky()`; `p` es el prefijo de sus uniforms, `sk` el estado del cielo), y si los necesita `_sky_in_radiance()`, `_sky_radiance_code(p)` (sus propias líneas, más baratas, en los reflejos), `_sky_runs_on(renderer)`, `_sky_fallback()`, `_sky_deck()`, `_sky_light(sun, moon, moon_light)` (la luz de un fondo sobre las nubes: `horizon`, `above`, `adapt`), `_sky_slab()` (la base y la cima de un manto, para que los mantos se dibujen en el orden en que los encuentra cada rayo), `_sky_subpass()`, `_sky_subpass_code(p)`, `_sky_lay_code(p)` (líneas en el pase completo después de que se aplica su pase de menor resolución), `_sky_texture_hint(property)`. Sus setters llaman a `emit_changed()` (o a `_watch(before, after)` para un `Gradient`, una `Curve` o una textura, así sus propios cambios llegan al cielo). `sky_common.gdshaderinc` tiene el estado (`sk.dir`, `sk.uv`, `sk.pixel`, `sk.pixel_angle`, `sk.sun`, `sk.sun_color`, `sk.sun_energy`, `sk.sun_size`, `sk.moon` y sus `_color`, `_energy`, `_size`, `_phase`, `sk.hour`, `sk.pole`, `sk.stars_turn`, `sk.time`, `sk.night`, `sk.color`, `sk.horizon`, `sk.cubemap`, `sk.clouds_laid`) y las funciones auxiliares (`skykit_rgb`, `skykit_over`, `skykit_luma`, `skykit_turn`, `skykit_equirect`, `skykit_star_dir` y más).

### `SkyPalette` (Resource)

Gradientes a lo largo del día (0:00 a la izquierda, 24:00 a la derecha): `sky_top`, `sky_horizon`, `sky_ground`, `sky_glow` (alfa: qué tan fuerte), `sun_color`, `moon_color`, `ambient_color`, `fog_color`. Curvas a lo largo del día, multiplicadores: `sun_energy` (× la del ciclo), `moon_energy`, `ambient_energy` y `exposure` (× los del Environment). `fog_follows_horizon`. Uno que se deja vacío no se escribe, salvo `sun_color` y `sun_energy` (entonces los del aire: `SkyAir`) y `moon_energy` (entonces 1). Hacé que las 0:00 y las 24:00 sean iguales. Estáticas `color_at(gradient, hour, otherwise = WHITE)`, `value_at(curve, hour, otherwise = 1)`.

### `SkyPuffProfile` (Resource)

Forma: `puffs`, `width`, `height`, `puff_size`, `edge_size`, `lumpiness`, `flat_base`, `merge`, `detail` (0 a 3: 20, 80, 320 o 1280 caras por bola). Aspecto: `style` (suave, toon, pixel), `color`, `shade`, `ambient`, `base_light`, `bands`, `rim`, `storm_darkness`, `pixel_size`. Presets `cumulus()`, `toon()`, `pixel()`, `storm()`.

### Núcleos (RefCounted)

- `SkyClock`: `hour`, `day`, `day_length`, `latitude`, `season`, `north`, `moon_start`, `month_days`; `advance(seconds)`, `set_elapsed(seconds, start_hour)`, `days()`, `sun_direction()`, `moon_direction()`, `moon_phase()`, `moon_lit()`, `pole()`, `stars_turn()`, `is_day()`, `sunrise()`, `sunset()`, `palette_hour()`, `direction(hour_angle, declination)`.
- `SkyAir` (estáticas): `through(toward, air, haze, ozone) -> Color` (cuánto de una luz llega al suelo, lineal), `light(toward, …) -> {color, energy}`.
- `SkyForecast`: `time`, `strike_seed`, `strikes_per_minute`, `lightning_from`, `near_m`, `far_m`, `flash_height_m`; `advance()`, `set_elapsed()`, `cover()`, `storm()`, `cover_at()`, `storm_at()`, `set_now()`, `change_to()`, `strike_in(index)`, `strikes_between(from, to)`, `strike()`, `flash_at()`, `flash()`, `brightness()`, `static thunder_delay(distance)`, `static overcast(cover)` (0 hasta una cobertura de 0.5, 1 en 1).
- `SkyPuffField`: `size`, `clouds`, `profile`, `puffs`, `customs`; `build(rng)`, `count()`, `static wrapped()`, `static grown()`, `static puff_mesh(detail)`.
- `SkyGlobals`: `ALL` (cada global, su tipo y su valor por defecto), `declare()`, `add_to_project()`, `write(name, value, written)`, `value(name)`, `linear(color, alpha = 1)`.

### Uniforms globales de shader

Cualquier shader puede hacer `#include "res://addons/sky_kit/shaders/sky_globals.gdshaderinc"` y leerlos. Los colores son lineales.

| Uniform | Lo escribe | Guarda |
|---|---|---|
| `skykit_time`, `skykit_camera`, `skykit_wind`, `skykit_evolution` | `SkyComposer` | Los segundos del cielo; desde dónde se ve; el desplazamiento que acumuló el viento (xy, m) y su velocidad (zw, m/s); cuánto cambiaron de forma las nubes (`cloud_evolution` por los segundos) |
| `skykit_sun`, `skykit_sun_color`, `skykit_moon`, `skykit_moon_color` | `SkyComposer` | Hacia dónde está cada astro y la energía de su luz; el color de su luz y su tamaño angular |
| `skykit_deck`, `skykit_deck_shape` | `SkyComposer` | El manto de nubes que proyecta sombras: altura, tamaño de las nubes, cobertura (negativa, -1 - la cobertura: la mueve el clima), suavidad; deriva, patrón, estiramiento |
| `skykit_day`, `skykit_pole`, `skykit_day_top`, `skykit_day_horizon`, `skykit_day_ground`, `skykit_day_glow` | `SkyDayCycle` | La hora de la paleta y la fase de la luna; el polo del cielo y cuánto giraron las estrellas; los colores del cielo del día |
| `skykit_weather`, `skykit_flash` | `SkyWeather` | Cobertura (0.5 sin clima: cada manto tal como está puesto) y tormenta; hacia el último rayo (de largo 1 + su distancia en km) y su brillo |
| `skykit_shadows` | `SkyCloudShadows` | Qué tan oscuras, hasta dónde, si el pase las dibuja |
| `skykit_air`, `skykit_air_light`, `skykit_sun_space` | `SkyComposer` | El color del aire hacia el horizonte y la densidad de la niebla; la luz del cielo desde arriba; la luz del sol antes del aire y cuánto se aclara el cielo al anochecer |
| `skykit_cover_map`, `skykit_blue_noise` | El plugin (texturas) | El mapa de cobertura de las nubes; el ruido azul donde empieza cada marcha |
| `skykit_cloud_buffer`, `skykit_cloud_buffer_view`, `skykit_cloud_buffer_at` | `SkyCloudBuffer` | El buffer; la vista que guarda (la proyección por la rotación de la cámara); dónde está su cámara (xyz) y si guarda nubes (w) |

### Includes de shader para los shaders propios de un juego

- `shaders/sky_shadows.gdshaderinc`: `skykit_cloud_light_at(world, LIGHT, INV_VIEW_MATRIX)` en `light()` (la sombra de las nubes sobre esa luz; la posición en el mundo entra por un varying, mirá el encabezado del archivo) y `skykit_cloud_shade_view(VERTEX, INV_VIEW_MATRIX)` en `fragment()`.
- `shaders/sky_deck.gdshaderinc`: `skykit_deck_at(world_xz)` (cuánta nube hay sobre un punto), `skykit_deck_light(world, toward, darkness)`, `skykit_cloud_cover(world_xz, size, cover, softness, drift, pattern, variation)` y `skykit_cloud_field(…)` (también qué tan adentro de su nube), `skykit_cloud_cover_far(world_xz, footprint, …)` (visto de lejos, sin parpadeo), las piezas `skykit_cloud_place`, `skykit_cloud_shape(place, lod)` (las dos lecturas del mapa de cobertura que cambian a medida que evolucionan las nubes), `skykit_cloud_cover_here`, `skykit_cloud_soft`, y `skykit_deck_streak(xz, stretch)`. Un argumento `cover` va de 0 a 1, o -1 - la cobertura para una que mueve el clima (`skykit_cover_of`, `skykit_cover_own`, `skykit_cover_weathered`).
- `shaders/layers/sky_volumetric.gdshaderinc`: las nubes volumétricas a lo largo de un rayo, para dibujarlas en un pase propio: `skykit_volume_clouds(origin, dir, reach, jitter, pixel_angle, noise, SkyVolume)` (todo junto: rgb premultiplicado, a la cobertura), o sus piezas `skykit_volume_march(…, out mean_t)`, `skykit_volume_beyond(…)`, `skykit_volume_air(clouds, t, SkyVolume)` y `skykit_volume_light(SkyVolume) -> SkyVolumeLight`; `skykit_volume_under(front, back)` pone un color premultiplicado debajo de otro; `SkyVolumetric.volume_code(p)` escribe el `SkyVolume` a partir de los uniforms de una capa.
- `shaders/sky_cloud_pass.gdshaderinc`: `skykit_cloud_pass_ray(SCREEN_UV, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, out camera, out dir, out reach)` (false en los píxeles del cielo), `skykit_cloud_pass_where(camera, dir, reach, SkyVolume)` (0 ningún manto en el rayo, 1 el mundo más allá de él, 2 adentro o delante), `skykit_cloud_pass(camera, dir, reach, FRAGCOORD.xy, VIEWPORT_SIZE, TIME, INV_PROJECTION_MATRIX, noise, SkyVolume)` (un manto sobre el mundo).
- `shaders/sky_cloud_buffer.gdshaderinc`: `skykit_cloud_buffer_read(dir, camera, out clouds)` (las nubes en una dirección tal como las guarda un `SkyCloudBuffer`; false sin buffer, desde otra cámara o fuera de su vista), `skykit_cloud_buffer_on(camera)`, `skykit_cloud_buffer_encode` / `_decode`, `skykit_cloud_buffer_dir(uv, inv_projection, basis)`.

## Querés → escribís

| Querés | Escribís |
|---|---|
| Un cielo en un minuto | Un `SkyComposer` con una receta de `recipes/` |
| Día y noche | Un `SkyDayCycle` con una paleta; `hour`, `running`, `day_length` |
| El mismo cielo para todos los jugadores | `SkyDayCycle.sync(seconds)`, `SkyComposer.sync(seconds)` y `SkyWeather.sync(seconds)` (el mismo `rng_seed`) desde el reloj de la partida |
| Días de invierno en el norte | `latitude = 60`, `season = -23.44` |
| Luces que no deslizan las sombras en cada frame | `light_step = 0.5` |
| Una noche en la que se ve | Una paleta cuyos `moon_energy` y `ambient_energy` siguen altos de noche, y una luz `moon` |
| Nubes en un juego toon o pixel | `SkyClouds` con `style` toon o pixel (las recetas `toon` y `pixel`) |
| Cirros en vetas | `SkyClouds` con `stretch` de 4 a 8, una `height` alta, `casts_shadows` apagado |
| Sombras de las nubes en el suelo | Un `SkyCloudShadows`, con una capa de nubes que proyecte sombras |
| Que caigan solo en tu shader de terreno | `on_everything = false` y `skykit_cloud_light_at()` en su `light()` |
| Una tormenta que se acerca | `SkyWeather.change_to(0.95, 1.0, 20.0)` y una receta con `SkyLightning` |
| Un día gris, cubierto, de luz tenue | `SkyDayCycle.weather` = el `SkyWeather`, con su cobertura arriba de 0.5; `storm_fog` entre 2 y 4 para una niebla más espesa en una tormenta |
| Un cielo que se despeja, o que se nubla | `SkyWeather.change_to(0.1, 0.0, 60.0)` o `change_to(0.9, 0.0, 60.0)`: todos los mantos lo siguen |
| Un manto que el clima no toca (un cirro alto) | `cover_from = OWN` en esa capa |
| Nubes más vivas o más tranquilas | `SkyComposer.cloud_evolution` (2: una nube cambia en un minuto; 0: nunca) y `wind` |
| Truenos | `struck` → reproducí el sonido después de `thunder_in` segundos |
| Nubes realistas en una computadora | `SkyVolumetric` (`volumetric_day`) en Forward+ |
| Cúmulos chicos debajo de una tormenta, o un manto alto sobre uno bajo | Dos `SkyVolumetric` en la receta (`cumulonimbus`); cada uno cuesta su propia marcha |
| Lluvia vista de lejos | `SkyVolumetric.rain`, o una tormenta de `SkyWeather` |
| Volar a través de ellas | `SkyCloudPass` |
| Nubes volumétricas sin grano, por menos | Un `SkyCloudBuffer` |
| El mismo juego en la web | Agregá un `SkyCloudBuffer`: las nubes volumétricas marchan un dieciseisavo de la vista en cada frame. En un teléfono débil, `on_compatibility = FALLBACK`: ahí, nubes 2D |
| Nubes 3D estilizadas | `SkyCloudPuffs3D` con un perfil de `puffs/` |
| Tu propio aspecto | Duplicá una receta y cambiá sus capas; o **Bake to files** y editá el shader |
| Un tipo nuevo de capa | Extendé `SkyLayer` (arriba) |

## Consejos

- **Compatibility puede iluminar el suelo mucho más** que Forward+ cuando están prendidos a la vez una luz direccional con sombras y un cielo (un piso gris puede quedar blanco). Godot lo hace con cualquier cielo (también con `ProceduralSkyMaterial`); compará los looks en el renderer con el que publicás.
- **Los reflejos se atrasan a propósito.** Un sol que se mueve los vuelve a renderizar cada `reflections_every` segundos; un salto, en el momento, y un look nuevo, en el momento y otra vez en los segundos siguientes (su shader puede estar compilándose todavía). Para un mundo brillante bajo un día rápido, bajalo; para un teléfono, subilo.
- **Las nubes se dibujan en el cielo.** `SkyClouds` y `SkyVolumetric` nunca están delante del suelo ni del mundo: visto desde arriba del manto, el cielo muestra sus cimas, pero solo `SkyCloudPass` (volumétricas) o `SkyCloudPuffs3D` (mallas) ponen nubes delante de una montaña.
- **Los degradés suaves hacen bandas en 8 bits.** Un cielo amplio y suave (un atardecer despejado, un día cubierto) puede mostrar escalones entre tonos en la pantalla. Prendé `rendering/anti_aliasing/quality/use_debanding` en Project Settings: Godot le aplica dithering a la imagen final y los escalones desaparecen.
- **Los rayos de sol también están en el cielo.** `SkyRays` muestra haces en el cielo; para haces sobre el suelo y el mundo usá un postproceso.
- **Grano volumétrico.** El comienzo al azar de la marcha se ve como grano, sobre todo en los bordes iluminados y a lo lejos. Un `SkyCloudBuffer` lo borra promediándolo entre frames. Sin uno, con TAA o FSR 2, prendé `SkyCloudPass.vary_each_frame` y bajale los pasos.
- **El pase y la niebla.** La niebla del Environment no llega a `SkyCloudPass` (las nubes se desvanecen con su propio `fade`), y un vidrio delante de las nubes (una cabina) queda tapado por ellas: el pase se dibuja último.
- **La luz del destello** tiene que tener su Sky Mode en Light Only, o el cielo la toma por el sol.
- **Precalentá el cielo** detrás de una pantalla de carga en la web: el primer frame lo compila.
- **Las nubes volumétricas y el tonemapper.** Sus cimas brillantes y sus bases grises necesitan lugar: usá ACES o AgX (Linear recorta las cimas en blanco), y una niebla exponencial fina (densidad de unos 0.00003) para que las nubes lejanas y el suelo lejano se mezclen en el mismo aire.
- **Un día cubierto.** Dale el `SkyWeather` al `SkyDayCycle`: pasada una cobertura de 0.5 el sol se apaga y se vuelve gris, así las sombras se debilitan (siguen igual de nítidas: para unas más suaves, el juego sube el `light_angular_distance` del sol en Forward+), y las nubes del cielo conservan su luz. `SkyCloudShadows` oscurece la luz que queda: con el cielo cerrado bajá su `darkness`, o el suelo queda el doble de oscuro.
- **El color de la niebla.** Con un cielo de los colores del día, `fog_follows_horizon` mezcla el suelo lejano con el horizonte; con `SkyAtmosphere`, en cambio, dale a la niebla del Environment algo de perspectiva aérea.

## Fuentes

La atmósfera sigue a Nishita et al. 1993 y a S. Hillaire, "A Scalable and Production Ready Sky and Atmosphere Rendering Technique" (EGSR 2020), con las constantes de E. Bruneton ("Precomputed Atmospheric Scattering", 2008). Las nubes volumétricas siguen a A. Schneider, "The Real-time Volumetric Cloudscapes of Horizon Zero Dawn" (SIGGRAPH 2015) y su continuación de 2017, a M. Wrenninge et al., "Oz: The Great and Volumetric" (SIGGRAPH 2013) y a S. Hillaire, "Physically Based Sky, Atmosphere and Cloud Rendering in Frostbite" (SIGGRAPH 2016). Los pasos de luz de las nubes 2D siguen a "2D Clouds" de drift (Shadertoy 4tdSWr); los rayos de sol se basan en K. Mitchell, "Volumetric Light Scattering as a Post-Process" (GPU Gems 3, cap. 13); los hashes son "Hash without Sine" de D. Hoskins (Shadertoy 4djSRW). Cada include nombra sus fuentes.

## Tests

```bash
godot --headless --path skykit_lab --import
godot --headless --path skykit_lab --script res://addons/sky_kit/tests/sky_test_runner.gd
```

`SKYKIT TESTS PASS (n)`. Con ventana: `godot --editor --path skykit_lab -- --skykit-editor-check` lo revisa en el editor real; las sondas de `skykit_lab/probe/` guardan capturas de cada receta, hora, estilo de nube, el clima, las sombras, las nubes de malla y las nubes volumétricas (`skykit_lab/README.md`).
