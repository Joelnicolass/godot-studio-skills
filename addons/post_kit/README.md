# <img src="icons/post_kit.svg" width="32" height="32" alt=""> PostKit

Postproceso para un juego 3D que también corre en la web: el fondo lejano se desenfoca un poco, la vista se estira hacia donde va cuando corre, el sol y las lámparas encandilan, una explosión manda un anillo por la imagen, la luz cae en haces entre árboles o columnas, las cosas se oscurecen donde tocan el piso y las esquinas son un poco más oscuras. PostKit dibuja todo eso en **una** pasada a pantalla completa, en Compatibility (WebGL 2), Forward+ y Mobile:

- **`PostStack`** (Node): va en cualquier lugar de la escena. Dibuja la pasada a través del RenderingServer (no agrega nada a la escena), le pasa la cámara, el sol y la velocidad, y reproduce los golpes de `fire()`. También se ve en la vista 3D del editor.
- **`PostPreset`** (Resource): qué efectos corren. `presets/` trae low, medium y high.
- **`PostKick`** (Resource): un tipo de golpe de pantalla (un anillo, un pulso de lente, bordes de color). `kicks/` trae un golpe (hit), una explosión (blast) y una explosión grande (boom).
- **`PostWaves`** (RefCounted): los golpes en pantalla, como datos puros.
- **El look**: un `ShaderMaterial` con `shaders/post.gdshader` (`looks/default.tres`) guarda cómo se ve cada efecto; cada efecto es un archivo propio (`post_*.gdshaderinc`).

Un efecto apagado no cuesta nada, y un stack sin nada que dibujar oculta su pasada. Sin pantalla (un servidor dedicado), no dibuja nada. Sin autoload, sin red.

## Qué hace Godot y qué agrega el kit

| | Godot 4.7 | PostKit |
|---|---|---|
| `Environment` y `CameraAttributes` | Glow en todos los renderers; SSAO, niebla volumétrica y profundidad de campo solo en Forward+ (profundidad de campo también en Mobile): no en la web | Profundidad de campo, oclusión ambiental, rayos de sol y encandilamiento también en Compatibility |
| `CompositorEffect` | Pasadas de cómputo para Forward+ y Mobile (RenderingDevice): no en la web | Un shader spatial sobre un quad a pantalla completa, que dibujan todos los renderers |
| Un shader que lee la pantalla sobre un quad | Anda en todos lados, pero dos no se encadenan (leen la misma copia de la pantalla), y en Compatibility lo que escribe pasa otra vez por el tonemapper: una pasada que devuelve lo que leyó aclara la imagen | Todos los efectos en una pasada, cada uno con su interruptor; el stack lee el `Environment` de la escena y la pasada deshace su tonemapper, así devuelve el mismo píxel (cualquier tonemapper, exposición, glow, ajustes o escala 3D) |
| Sacudones y golpes de pantalla | Un temblor de cámara o un tween propio | `fire(punto)`: un anillo de refracción desde donde pasó en la pantalla, un pulso de lente y bordes de color, cuatro a la vez |

## Instalar

```bash
./install.sh --addon /path/to/godot-project post_kit
```

Habilitá el plugin **PostKit** (solo actualiza los avisos de un stack cuando lo seleccionás; las clases andan sin él).

## En 3 pasos

1. Agregá un `PostStack` al nivel. Poné `camera` (vacío: la cámara del viewport) y `sun` (la `DirectionalLight3D` de los rayos de sol). Arrastrá un preset a `preset` (`addons/post_kit/presets/`): high en una computadora, medium o low en un teléfono.
2. Ajustá cómo se ve en su `look` (vacío: `looks/default.tres`). Para cambiar un valor en un solo nivel, duplicá el look, cambiá la copia y ponela en `look`. En el editor, la vista 3D lo muestra mientras lo cambiás.
3. Alimentalo desde el juego: `speed_amount` (0 a 1) desde la velocidad, `fire(punto)` o `fire_on_screen(píxel)` en una explosión o un golpe, y `clear()` para terminar todos los golpes de una vez (un corte, un menú).

```
Level (Node3D)
├── WorldEnvironment
├── Sun (DirectionalLight3D)
├── Player
│   └── Camera3D
└── PostStack                     # preset = presets/high.tres; camera = Camera3D; sun = Sun
```

```gdscript
const BOOM := preload("res://addons/post_kit/kicks/boom.tres")


func _physics_process(_delta: float) -> void:
	%PostStack.speed_amount = inverse_lerp(8.0, 30.0, velocity.length())   # estelas desde 8 m/s, plenas a 30
	%PostStack.speed_heading = velocity                                        # apuntan a donde va


func _on_exploded(at: Vector3) -> void:
	%PostStack.fire(at, 1.0, BOOM)        # un anillo desde donde está en la pantalla, un pulso de lente
```

Seleccioná el PostStack y apretá **Fire a kick** en el inspector: el golpe se reproduce en la vista 3D (no se guarda nada). La vista 3D muestra los efectos como los verá el juego (`preview_in_editor` lo apaga).

## Ejemplo mínimo

`examples/minimal/minimal.tscn` (la escena principal del lab, F5): una cámara corre por un camino de columnas hacia un sol bajo, entre lámparas que brillan. Las columnas lejanas se desenfocan, las lámparas y el sol encandilan, caen haces de luz entre las columnas y las columnas se oscurecen donde tocan el piso. Shift corre (el desenfoque de velocidad), un clic en el piso hace estallar una explosión ahí, Espacio una explosión grande en el medio; 1 a 7 prenden o apagan cada efecto, Q / W / E usan los presets low, medium y high. `minimal.gd` solo mueve la cámara y alimenta el stack.

## Cómo funciona

- **Una pasada.** Después de la escena opaca, un quad de 2 × 2 cubre la pantalla con el material del look (una copia, dibujada última entre las cosas transparentes). Lee la pantalla y su profundidad, dobla desde dónde lee (los anillos, el pulso de lente, los bordes de color), desenfoca (profundidad de campo, desenfoque de velocidad), oscurece (oclusión ambiental, viñeta) y suma luz (rayos de sol, encandilamiento). Mezcla con alfa premultiplicado: donde no dobla ni desenfoca, queda lo que estaba dibujado debajo, también las cosas transparentes.
- **Interruptores.** Cada efecto tiene un interruptor en el shader, que pone el preset (y `set_effect()`); un efecto apagado se saltea sus lecturas. Un interruptor cambiado en el preset mismo (también en el inspector) llega en el momento a todos los stacks que lo usan. El stack oculta la pasada cuando no dibujaría nada: no está prendido ninguno de los efectos que siempre dibujan (profundidad de campo, encandilamiento, oclusión ambiental, lente, rayos de sol con un sol), el desenfoque de velocidad está en 0 y no hay ningún golpe. Siempre dibuja el primer frame, así el shader está listo antes del primer golpe.
- **El look.** El stack dibuja una copia de `look`, última entre las cosas transparentes (tenga la prioridad de render que tenga el archivo del look). En el editor, un valor cambiado en el archivo del look llega a la copia en el momento; en el juego, cambiá la copia (`material()`), para un solo stack. Los uniforms que escribe el stack (los interruptores, los anillos, el sol, la velocidad, la pantalla) no son del look (`post_feed.gdshaderinc`).
- **Los golpes.** `fire(punto)` pone un anillo donde el punto cae en la pantalla (ninguno si está detrás de la cámara, o tan lejos de la pantalla que el anillo no llega); `fire_on_screen(píxel)`, donde le digas. Un golpe se dibuja desde su comienzo. Cuatro anillos a la vez; un quinto toma el lugar del más viejo. Un golpe con pulso de lente o bordes de color reemplaza los del anterior. `strength` escala el doblez, el pulso y los bordes. Corren con el tiempo propio del stack (`_process`), en pausa con el árbol.
- **El sol.** Los rayos de sol salen de donde viene la luz de `sun`, proyectado a la pantalla. Los haces se apagan cuando el sol sale de la pantalla (`rays_offscreen_margin`) o se acerca al costado de la cámara, y sin sol, o con uno oculto, no hay. Su color es el de la luz por `rays_tint` por `rays_scale` (bajalo al mediodía en un ciclo de día).
- **La cámara.** `camera` ubica en la pantalla el sol, el punto de fuga y el punto de `fire()`; vacío, la cámara del viewport. En el editor, la cámara de la vista 3D. La pasada va al mundo de esa cámara (también una cámara en un SubViewport con un mundo propio, o una que se pone en el juego), y su caja se mueve con la cámara, así dibuja a cualquier distancia del origen. `layers` son las capas visuales donde se dibuja la pasada: otra cámara del mismo mundo (un minimapa, un espejo) cuya cull mask las deja afuera no recibe postproceso, y tampoco un ReflectionProbe cerca de la cámara.
- **El color de Compatibility.** Compatibility pasa por el tonemapper y codifica lo que escribe un shader spatial, y su copia de la pantalla ya pasó por eso. En cada frame el stack lee el `Environment` de la cámara (si no, el del mundo, si no, su respaldo): el tonemapper, su blanco y su contraste, la exposición, y si glow, SSAO, ajustes, un fondo de canvas o una escala 3D mueven el tonemapper después de la escena. La pasada lo deshace, suma su luz en lineal y resuelve qué devolver. Probado en el lab: con cada tonemapper, glow, ajustes, una escala 3D, HDR 2D y MSAA, la pasada devuelve el mismo píxel tal como lo muestra una pantalla SDR (`checks/display_check.tscn`: 0 o 1 / 255, con ventana y en WebGL 2), y los rayos de sol suman la misma luz que en Forward+ (`checks/light_check.tscn`). Forward+ y Mobile guardan la pantalla en luz lineal, y la pasada escribe luz lineal.
- **El encandilamiento** estira los píxeles que pasan `glare_threshold` (lineal, antes del tonemapper) donde la pantalla guarda cualquier luz: Forward+, HDR 2D, y Compatibility cuando el glow mueve el tonemapper después de la escena. Donde la pantalla le pone un tope a la luz (la pantalla de Compatibility con tonemapper, su pantalla cuando solo SSAO, ajustes, un fondo de canvas o una escala 3D mueven el tonemapper después de la escena, y Mobile, que guarda luz hasta 2 salvo que HDR 2D esté prendido), estira los píxeles cuyo canal más débil pasa `glare_threshold_display` del tope: luz blanca, no una pared al sol. El stack le dice a la pasada cuál, en cada frame.

## Los números (el look)

| Grupo | Uniform | Por defecto | Qué hace |
|---|---|---|---|
| Profundidad de campo | `dof_far_start_m`, `dof_far_end_m` | 30, 120 | Dónde el fondo empieza a desenfocarse y dónde el desenfoque es pleno |
| | `dof_max_radius_px` | 3 | El desenfoque pleno, en píxeles a 1080 líneas (sigue el alto de la pantalla) |
| | `dof_tilt` | 0 | Más desenfoque hacia arriba de la pantalla (un aire de tilt-shift) |
| Desenfoque de velocidad | `speed_blur_length` | 0.05 | Largo de las estelas a velocidad plena, una parte del camino al punto de fuga |
| | `speed_blur_inner`, `speed_blur_outer` | 0.35, 1 | Dónde empieza el desenfoque y dónde es pleno, en altos de pantalla desde el punto de fuga |
| Encandilamiento | `glare_threshold`, `glare_threshold_display` | 1.9, 0.96 | Qué tan brillante tiene que ser un píxel para estirarse (arriba) |
| | `glare_strength`, `glare_length_px`, `glare_vertical_ratio` | 0.5, 64, 0.3 | Qué tan fuertes y largas son las estelas, y el brazo vertical corto |
| | `glare_tint` | blanco cálido | Su color |
| Ondas de choque | `ring_width_ratio`, `ring_min_width` | 0.35, 0.03 | Qué tan ancho es un anillo |
| | `ring_chroma` | 0.45 | Cuánto se separan los colores dentro de un anillo |
| Rayos de sol | `rays_strength`, `rays_length`, `rays_decay`, `rays_reach` | 0.8, 0.5, 0.95, 0.7 | Qué tan brillantes y largos son los haces, y hasta dónde cuenta el cielo desde el sol |
| | `rays_on_sky`, `rays_air_m` | 0.35, 60 | Cuánto cae sobre el cielo mismo (un halo), y cuánto aire tiene una pared cercana delante |
| Oclusión ambiental | `ao_radius_m`, `ao_intensity` | 0.6, 1 | El área que se oscurece, y cuánto |
| | `ao_bias`, `ao_max_distance_m` | 0.005, 45 | Para que el piso plano no se oscurezca, y dónde se apaga |
| Lente | `vignette_strength`, `vignette_start`, `vignette_end` | 0.3, 0.45, 1.1 | Las esquinas |
| | `fringe_px` | 0 | Bordes de color fijos en los bordes, en píxeles a 1080 líneas |

Un golpe (`PostKick`): `ring_radius` (altos de pantalla), `ring_bend`, `ring_s`, `ring_transition` y `ring_ease` (cómo crece); `lens_pulse` y `lens_s`; `fringe_px` y `fringe_s`.

| Golpe | Anillo | Pulso de lente | Bordes de color |
|---|---|---|---|
| `kicks/hit.tres` | chico (0.25), 0.3 s | — | 2 px |
| `kicks/blast.tres` (el de por defecto) | 0.6, 0.45 s | — | 4 px |
| `kicks/boom.tres` | toda la pantalla, 0.7 s | 0.25 | 8 px |

## Cuánto cuesta cada efecto

Lo que lee un efecto por píxel, donde corre: profundidad de campo 8 lecturas de color y 8 de profundidad (donde desenfoca), desenfoque de velocidad 8 de color (a velocidad), encandilamiento hasta 20 de color, ondas de choque 3 (mientras hay un golpe), rayos de sol 16 de profundidad, oclusión ambiental 6 de profundidad, lente ninguna. La pasada misma lee la pantalla tres veces y su profundidad una. En Compatibility, cada píxel que cambia la pasada también pasa por el tonemapper y vuelve.

| Preset | Corre |
|---|---|
| `low` | desenfoque de velocidad, ondas de choque, lente |
| `medium` | low + profundidad de campo, encandilamiento |
| `high` | todo (suma rayos de sol y oclusión ambiental) |

El costo crece con los píxeles: en un teléfono o una pantalla grande, bajá `scaling_3d_scale` (la pasada lo sigue) o usá un preset más bajo.

## API

### `PostStack` (Node)

| | |
|---|---|
| `preset: PostPreset` | Qué efectos corren (vacío: todos). Un preset nuevo, o un interruptor cambiado en él, borra lo de `set_effect()` |
| `look: ShaderMaterial` | Cómo se ven (vacío: `looks/default.tres`); el stack dibuja una copia |
| `kick: PostKick` | Lo que reproduce `fire()` cuando no recibe ninguno (vacío: `kicks/blast.tres`) |
| `camera: Camera3D` | La cámara para la que son los efectos (vacío: la del viewport) |
| `layers` | Las capas visuales donde se dibuja la pasada (1) |
| `preview_in_editor` | Muestra los efectos en la vista 3D del editor (true) |
| Desenfoque de velocidad: `speed_amount` (0 a 1), `speed_heading` (mundo; cero: hacia donde mira la cámara) | |
| Rayos de sol: `sun: DirectionalLight3D`, `rays_tint`, `rays_scale` (1), `rays_offscreen_margin` (0.35 pantallas) | |
| `waves: PostWaves` | Los golpes en pantalla (el núcleo) |
| `fire(at, strength = 1, kind = null)` | Reproduce un golpe en un punto del mundo (sin anillo detrás de la cámara o demasiado lejos de la pantalla) |
| `fire_on_screen(screen_px, strength = 1, kind = null)` | Reproduce un golpe en un punto de la pantalla, en píxeles del viewport |
| `clear()` | Termina todos los golpes de una vez |
| `set_effect(effect, on)`, `is_on(effect)` | Prende o apaga un efecto por encima del preset (apagar las ondas de choque termina los golpes) |
| `material() -> ShaderMaterial` | La copia del look con la que dibuja (también antes de que el stack esté en un árbol) |
| `Effect` | `DOF`, `SPEED_BLUR`, `GLARE`, `SHOCKWAVES`, `GOD_RAYS`, `AO`, `LENS` |
| Constantes | `SWITCHES` (el interruptor del shader de cada efecto), `FED` (los uniforms que escribe), `DEFAULT_LOOK`, `DEFAULT_KICK` |
| Editor | Botón **Fire a kick**; avisos: un look sin los uniforms de PostKit, rayos de sol sin sol |

### `PostPreset` (Resource)

`dof`, `speed_blur`, `glare`, `shockwaves`, `god_rays`, `ao`, `lens` (true); `switches() -> Array[bool]` (en el orden de `PostStack.Effect`). Cambiar un interruptor emite `changed`.

### `PostKick` (Resource)

`ring_radius`, `ring_bend`, `ring_s`, `ring_transition`, `ring_ease`, `lens_pulse`, `lens_s`, `fringe_px`, `fringe_s` (arriba).

### `PostWaves` (RefCounted)

`fire(center_uv, strength, kick)` (un centro que no es finito: sin anillo, solo el pulso y los bordes), `step(delta)`, `is_active()`, `clear()`, `rings() -> PackedVector4Array` (centro, radio, doblez; `RING_COUNT` = 4), `lens()`, `fringe_px()`.

### Shader

`shaders/post.gdshader` incluye un archivo por efecto: `post_shockwave`, `post_lens`, `post_dof`, `post_speed_blur`, `post_ao`, `post_god_rays`, `post_glare`, más `post_screen` (la pantalla, la profundidad, la posición, el ruido), `post_feed` (lo que escribe el stack) y `post_display` (el color de Compatibility, ida y vuelta). Una copia del shader sirve como look si conserva los uniforms de `post_feed`.

## Querés → escribís

| Querés | Escribís |
|---|---|
| Postproceso en la web | Un `PostStack` con un preset; el renderer es Compatibility |
| Menos en un teléfono | `preset = presets/low.tres` (o medium); un menú de opciones cambia `preset` |
| Estelas a velocidad | `speed_amount` desde la velocidad, `speed_heading` desde la velocidad como vector |
| Un anillo donde hay una explosión | `fire(posición_de_la_explosión)`, o con `kicks/boom.tres` para una grande |
| Un golpe en el HUD | `fire_on_screen(píxel, 1.0, HIT)` |
| Haces desde el sol | `sun` = la DirectionalLight3D; `rays_scale` desde un ciclo de día |
| Más encandilamiento, una viñeta más suave | Los números del look (una copia del look por nivel) |
| Un nivel sin rayos de sol | Su propio preset, o `set_effect(PostStack.Effect.GOD_RAYS, false)` |
| Un minimapa sin postproceso | Dejá las `layers` del stack fuera de la cull mask de la cámara del minimapa (y de la de un ReflectionProbe) |
| Terminar los golpes en un corte | `clear()` |

## Consejos

- **Donde dobla o desenfoca, dibuja la escena opaca.** Las cosas transparentes (partículas, vidrio) no están en la copia de la pantalla: dentro de un anillo, en el fondo desenfocado, y donde los bordes de color (los de la lente, o los de un golpe mientras dura) corren un canal un píxel o más, hacia los bordes, no se ven en ese momento. En el resto, el medio de la pantalla incluido, quedan debajo de la pasada como estaban. Con un golpe cuyo `fringe_px` es 0, las partículas de una explosión se ocultan solo dentro de su anillo.
- **Forward+ tiene lo suyo.** En una computadora con Forward+, el SSAO, el glow y la profundidad de campo de Godot (Environment, CameraAttributes) se ven mejor para lo mismo: apagá ahí la oclusión ambiental y la profundidad de campo de PostKit, y dejá el resto.
- **El encandilamiento necesita luz por encima del umbral.** Un material emisivo (`emission_energy_multiplier` por encima de 2) o el disco del sol en el cielo. Un material unshaded no tiene emisión.
- **Mobile sin HDR 2D** guarda luz solo hasta 2, y Compatibility con una escala 3D (o SSAO o ajustes) y sin glow la guarda solo hasta 1: ahí el encandilamiento usa `glare_threshold_display`.
- **El primer frame** dibuja la pasada con todos los interruptores que tiene prendidos; un juego que precalienta sus shaders detrás de una pantalla de carga debería tener el stack en la escena en ese momento.
- **Un servidor dedicado** no dibuja nada: el stack no hace nada sin pantalla.

## Tests

```bash
godot --headless --path postkit_lab --import
godot --headless --path postkit_lab --script res://addons/post_kit/tests/post_test_runner.gd
```

`POSTKIT TESTS PASS (n)`. Con ventana: `godot --editor --path postkit_lab -- --postkit-editor-check` lo revisa en el editor real; `godot --path postkit_lab res://checks/display_check.tscn` revisa el color de Compatibility; `checks/light_check.tscn`, corrido en Forward+ y después en Compatibility, revisa la luz que suma; `godot --path postkit_lab --script res://probe/shot.gd -- <carpeta>` guarda capturas de cada efecto.
