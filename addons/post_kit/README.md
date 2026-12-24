# <img src="icons/post_kit.svg" width="32" height="32" alt=""> PostKit

Postproceso para un juego 3D que también corre en la web: el fondo lejano se desenfoca un poco, la vista se estira hacia donde va cuando corre, el sol y las lámparas encandilan, una explosión manda un anillo por la imagen, la luz cae en haces entre árboles o columnas, las cosas se oscurecen donde tocan el piso y echan finas sombras de contacto hacia el sol, y las esquinas son un poco más oscuras. PostKit dibuja todo eso en tres pasadas a pantalla completa, en Compatibility (WebGL 2), Forward+ y Mobile: la **pasada de sombra** solo oscurece (oclusión ambiental, sombras de contacto), la **pasada de desenfoque** mueve y desenfoca la imagen (profundidad de campo, desenfoque de velocidad, los anillos de los golpes) debajo de las cosas transparentes, y la **pasada principal** es la lente encima de todo (viñeta, bordes de color, encandilamiento, rayos de sol).

- **`PostStack`** (Node): va en cualquier lugar de la escena. Dibuja las pasadas a través del RenderingServer (no agrega nada a la escena), les pasa la cámara, el sol y la velocidad, y reproduce los golpes de `fire()`. También se ve en la vista 3D del editor.
- **`PostPreset`** (Resource): qué efectos corren. `presets/` trae low, medium y high.
- **`PostKick`** (Resource): un tipo de golpe de pantalla (un anillo, un pulso de lente, bordes de color). `kicks/` trae un golpe (hit), una explosión (blast) y una explosión grande (boom).
- **`PostWaves`** (RefCounted): los golpes en pantalla, como datos puros.
- **El look**: un `ShaderMaterial` con `shaders/post.gdshader` (`looks/default.tres`) guarda cómo se ve cada efecto, los de todas las pasadas incluidos; cada efecto es un archivo propio (`post_*.gdshaderinc`).

Un efecto apagado no cuesta nada, y una pasada sin nada que dibujar se oculta. Sin pantalla (un servidor dedicado), no dibuja nada. Sin autoload, sin red.

## Qué hace Godot y qué agrega el kit

| | Godot 4.8 | PostKit |
|---|---|---|
| `Environment` y `CameraAttributes` | Glow en todos los renderers; SSAO, niebla volumétrica y profundidad de campo solo en Forward+ (profundidad de campo también en Mobile): no en la web | Profundidad de campo, oclusión ambiental, rayos de sol y encandilamiento también en Compatibility |
| Oclusión ambiental | SSAO solo en Forward+. Se ve mejor, pero necesita una pasada de normales que vuelve a dibujar todo lo opaco | Una más barata, solo con la profundidad, en todos los renderers. Como el SSAO con `light_affect` en 0, oscurece la luz que no es la del sol (`ao_light_affect`); en Forward+ y Mobile lee la sombra del sol mismo para separarlas |
| `CompositorEffect` | Pasadas de cómputo para Forward+ y Mobile (RenderingDevice): no en la web | Un shader spatial sobre un quad a pantalla completa, que dibujan todos los renderers |
| Un shader que lee la pantalla sobre un quad | Anda en todos lados, pero dos no se encadenan (leen la misma copia de la pantalla), y en Compatibility lo que escribe pasa otra vez por el tonemapper: una pasada que devuelve lo que leyó aclara la imagen | Los efectos en tres pasadas (una que oscurece, una que desenfoca debajo de las cosas transparentes, una para la lente encima de ellas), cada uno con su interruptor; el stack lee el `Environment` de la escena y la pasada deshace su tonemapper, así devuelve el mismo píxel (cualquier tonemapper, exposición, glow, ajustes o escala 3D) |
| Sacudones y golpes de pantalla | Un temblor de cámara o un tween propio | `fire(punto)`: un anillo de refracción desde donde pasó en la pantalla, un pulso de lente y bordes de color, cuatro a la vez |
| Sombras de contacto | Desde la 4.8, solo en Forward+ (`rendering/lights_and_shadows/contact_shadow/enabled`, apagadas por defecto; usá unas u otras). Ninguna en Mobile, en Compatibility ni en la 4.7: donde las cosas tocan el piso el sesgo del mapa de sombras deja un hueco, y las cosas chicas (pasto, piedritas) muchas veces no echan sombra | Sombras en pantalla hacia el sol, de alcance corto, que sacan solo la parte de la luz que da el sol: en Forward+ y Mobile la pasada de sombra lee la sombra del sol mismo, así lo que sombrea nunca se oscurece dos veces |
| Dejar algunas cosas afuera | — | `shade_skip_stencil`: la pasada de sombra se saltea los píxeles que el juego marca con ese valor de stencil (pasto que se sombrea solo, una cara) |

## Instalar

```bash
./install.sh --addon /path/to/godot-project post_kit
```

Habilitá el plugin **PostKit** (solo actualiza los avisos de un stack cuando lo seleccionás; las clases andan sin él).

## En 3 pasos

1. Agregá un `PostStack` al nivel. Poné `camera` (vacío: la cámara del viewport) y `sun` (la `DirectionalLight3D` de los rayos de sol y las sombras de contacto) en la escena, así las pasadas se compilan mientras carga el nivel. Arrastrá un preset a `preset` (`addons/post_kit/presets/`): high en una computadora, medium o low en un teléfono.
2. Ajustá cómo se ve en su `look` (vacío: `looks/default.tres`). Para cambiar un valor en un solo nivel, duplicá el look, cambiá la copia y ponela en `look`. En el editor, la vista 3D lo muestra mientras lo cambiás; en el juego, `set_look_value(name, value)` lo cambia para este stack.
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

`examples/minimal/minimal.tscn` (la escena principal del lab, F5): una cámara corre por un camino de columnas hacia un sol bajo, entre lámparas que brillan. Las columnas lejanas se desenfocan, las lámparas y el sol encandilan, caen haces de luz entre las columnas, las columnas se oscurecen donde tocan el piso y las piedritas al costado del camino, que no echan sombra propia, reciben sombras de contacto. Shift corre (el desenfoque de velocidad), un clic en el piso hace estallar una explosión ahí, Espacio una explosión grande en el medio; 1 a 8 prenden o apagan cada efecto, Q / W / E usan los presets low, medium y high. `minimal.gd` solo mueve la cámara y alimenta el stack.

## Cómo funciona

- **Tres pasadas.** Después de la escena opaca, tres quads de 2 × 2 cubren la pantalla. Leen la pantalla y su profundidad: Godot copia la pantalla una sola vez, después de la escena opaca y antes de todas las cosas transparentes.
  - **La pasada de sombra** (`shaders/post_shade.gdshader`), primera entre las cosas transparentes, solo oscurece: oclusión ambiental y sombras de contacto. Escribe negro con la parte de la luz que hay que sacar (alfa premultiplicado), que se mezcla igual en todos los renderers.
  - **La pasada de desenfoque** (`shaders/post_blur.gdshader`), justo después, dobla desde dónde se lee la pantalla (los anillos, el pulso de lente) y desenfoca (profundidad de campo, desenfoque de velocidad). Donde lo hace, dibuja la copia de la pantalla, que se tomó antes de la pasada de sombra: ahí la sombra no se ve. En el resto no dibuja nada. Las cosas transparentes (bruma, partículas, vidrio) se dibujan después, encima de lo que desenfoca o dobla, tal como son.
  - **La pasada principal** (`shaders/post.gdshader`), última entre las cosas transparentes, es la lente encima de todo: oscurece las esquinas (viñeta), suma luz (rayos de sol, encandilamiento) y suma la diferencia de los bordes de color con la copia sobre lo que hay, así lo que estaba dibujado debajo queda (un poco más tenue solo donde un borde oscurece un canal, en los cantos marcados). Se saltea lo que reemplazó la pasada de desenfoque.
- **Interruptores.** Cada efecto tiene un interruptor en el shader, que pone el preset (y `set_effect()`); un efecto apagado se saltea sus lecturas. Un interruptor cambiado en el preset mismo (también en el inspector) llega en el momento a todos los stacks que lo usan. Cada pasada se oculta cuando no dibujaría nada. La pasada principal dibuja cuando están prendidos el encandilamiento, la lente o los rayos de sol (con un sol), o hay un golpe. La pasada de desenfoque dibuja cuando está prendida la profundidad de campo, el desenfoque de velocidad pasa de 0, o hay un golpe. La pasada de sombra dibuja cuando está prendida la oclusión ambiental, o las sombras de contacto con un sol. Las tres siempre dibujan el primer frame, así los shaders están listos antes del primer golpe.
- **El look.** El stack dibuja una copia de `look` por pasada (sus shaders tienen los mismos uniforms): las pasadas de sombra y de desenfoque con la prioridad de render más baja, ordenadas antes que cualquier otra cosa transparente a menos de 100 km (`FIRST_M`), la pasada principal con la más alta, ordenada 100 m más cerca que la cámara (`LAST_M`), después que cualquier otra cosa transparente a su alrededor (tenga la prioridad de render que tenga el archivo del look). En el editor, un valor cambiado en el archivo del look llega a todas las copias en el momento. En el juego, `set_look_value(name, value)` las cambia todas, solo para este stack; un `look` nuevo arranca desde sus propios valores. Los uniforms que escribe el stack (los interruptores, los anillos, el sol, la velocidad, la pantalla) no son del look (`post_feed.gdshaderinc`).
- **Los golpes.** `fire(punto)` pone un anillo donde el punto cae en la pantalla (ninguno si está detrás de la cámara, o tan lejos de la pantalla que el anillo no llega); `fire_on_screen(píxel)`, donde le digas. Un golpe se dibuja desde su comienzo. Cuatro anillos a la vez; un quinto toma el lugar del más viejo. Un golpe con pulso de lente o bordes de color reemplaza los del anterior. `strength` escala el doblez, el pulso y los bordes. Corren con el tiempo propio del stack (`_process`), en pausa con el árbol.
- **El sol.** Los rayos de sol salen de donde viene la luz de `sun`, proyectado a la pantalla. Los haces se apagan cuando el sol sale de la pantalla (`rays_offscreen_margin`) o se acerca al costado de la cámara, y sin sol, o con uno oculto, no hay. Su color es el de la luz por `rays_tint` por `rays_scale` (bajalo al mediodía en un ciclo de día).
- **La parte del sol.** Las sombras de contacto sacan solo la luz del sol, y la oclusión ambiental el resto (y `ao_light_affect` de la del sol). En Forward+ y Mobile, mientras el stack tiene un `sun`, la pasada de sombra está iluminada por él (`shaders/post_shade_lit.gdshader`): cada píxel se ilumina donde está la imagen, así el `light()` del sol recibe ahí la sombra y la luz del sol mismo. Con eso y `scene_albedo` la pasada juzga qué parte de la luz del píxel da el sol. Un punto que el mapa de sombras ya sombrea no se oscurece otra vez (revisado: el 99,9 % de esos píxeles cambia 1 / 255 o menos). Con un sol débil, al amanecer o bajo nubes, las sombras de contacto sacan poco y la oclusión ambiental respeta poco; con uno oculto u oscuro, las sombras de contacto no sacan nada y la oclusión ambiental no respeta nada. El shader depende de que haya un sol puesto, no de que el sol brille ni de qué efectos están prendidos, así ni un atardecer ni un menú de opciones lo cambian. Compatibility no puede leer la sombra del sol (la busca por vértice), y tampoco el sombreado por vértice forzado: ahí un píxel de al menos `sunlit_floor` de brillo cuenta como fuera de la sombra del sol, y la luz que el sol le da ahí dice su parte, una estimación. Esa luz es el color del sol (lineal) por su energía (con unidades físicas de luz, sus lux sobre π), por la exposición de la cámara, por `scene_albedo` y la orientación del píxel. Compatibility suma un sol con sombras en una pasada propia, en sRGB (la documentación de Godot, "3D lights and shadows"): ahí la parte es del valor de la pantalla. La `light_cull_mask` del sol tiene que incluir las `layers` del stack.
- **Sombras de contacto.** Desde cada punto la pasada de sombra avanza hacia el sol (`contact_length_m`, `contact_steps` pasos desde un comienzo con ruido) contra el buffer de profundidad. Un paso que queda detrás de la imagen por menos de `contact_thickness_m` está adentro de algo, y el punto pierde la luz del sol (`contact_strength`, más suave cuanto más lejos está el paso, y apagada hacia `contact_max_distance_m`).
- **Oclusión ambiental.** Seis lecturas de profundidad en un disco de `ao_radius_m` de ancho alrededor de cada punto, con una normal sacada de la profundidad (cuatro lecturas más para una más nítida donde sombrea con un sol); el piso plano queda abierto (`ao_bias`). Oscurece la luz que no es la del sol: un campo al sol queda claro, la sombra bajo un saliente se oscurece. `ao_light_affect` en 1 oscurece toda la luz, como hacía 0.1.0.
- **Stencil.** Con `shade_skip_stencil` en un valor (1 a 255), la pasada de sombra se saltea los píxeles cuyo stencil lo tiene: el juego marca con ese valor lo que quiere dejar afuera (pasto cuyo shader se sombrea solo, la cara de un personaje), en un `StandardMaterial3D` (`stencil_mode` Custom, flags Write, compare Always, el valor como referencia) o en un shader (`stencil_mode write, compare_always, 128;`). El stack arma una copia del shader de sombra con la prueba (`stencil_mode read, compare_not_equal, N;` en lugar de la línea `//postkit:stencil`), una vez por valor. Probado en todos los renderers y en WebGL 2.
- **La cámara.** `camera` ubica en la pantalla el sol, el punto de fuga y el punto de `fire()`; vacío, la cámara del viewport. En el editor, la cámara de la vista 3D. Las pasadas van al mundo de esa cámara (también una cámara en un SubViewport con un mundo propio, o una que se pone en el juego), y su caja se mueve con la cámara, así dibujan a cualquier distancia del origen. `layers` son las capas visuales donde se dibujan las pasadas: otra cámara del mismo mundo (un minimapa, un espejo) cuya cull mask las deja afuera no recibe postproceso, y tampoco un ReflectionProbe cerca de la cámara.
- **El color de Compatibility.** Compatibility pasa por el tonemapper y codifica lo que escribe un shader spatial, y su copia de la pantalla ya pasó por eso. En cada frame el stack lee el `Environment` de la cámara (si no, el del mundo, si no, su respaldo): el tonemapper, su blanco y su contraste, la exposición, y si glow, SSAO, ajustes, un fondo de canvas o una escala 3D mueven el tonemapper después de la escena. La pasada lo deshace, suma su luz en lineal y resuelve qué devolver. Probado en el lab: con cada tonemapper, glow, ajustes, una escala 3D, HDR 2D y MSAA, la pasada devuelve el mismo píxel tal como lo muestra una pantalla SDR (`checks/display_check.tscn`: 0 o 1 / 255, con ventana y en WebGL 2), y los rayos de sol suman la misma luz que en Forward+ (`checks/light_check.tscn`). Forward+ y Mobile guardan la pantalla en luz lineal, y la pasada escribe luz lineal.
- **El encandilamiento** estira los píxeles que pasan `glare_threshold` (lineal, antes del tonemapper) donde la pantalla guarda cualquier luz: Forward+, HDR 2D, y Compatibility cuando el glow mueve el tonemapper después de la escena. Donde la pantalla le pone un tope a la luz (la pantalla de Compatibility con tonemapper, su pantalla cuando solo SSAO, ajustes, un fondo de canvas o una escala 3D mueven el tonemapper después de la escena, y Mobile, que guarda luz hasta 2 salvo que HDR 2D esté prendido), estira los píxeles cuyo canal más débil pasa `glare_threshold_display` del tope: luz blanca, no una pared al sol. El stack le dice a la pasada cuál, en cada frame. Cada lectura de una estela se corre por píxel a lo largo del brazo y a lo ancho, así las copias de una luz se ensanchan y se suavizan cuanto más lejos están de ella (`glare_blur`), la estela es una sola pieza y no una fila de copias, y se apaga del todo en su punta. `glare_taps` dice cuántas lecturas toma un brazo: más, una estela más suave y más cara.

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
| | `glare_blur` | 0.25 | Cuánto se abre una copia de la luz a lo ancho de la estela, como parte de su distancia a la luz (0: copias tan nítidas y tan altas como la luz) |
| | `glare_taps` | 8 | Lecturas de cada lado del brazo horizontal (el vertical toma menos): más, una estela más suave; una larga de una luz chica quiere de 12 a 16 |
| Ondas de choque | `ring_width_ratio`, `ring_min_width` | 0.35, 0.03 | Qué tan ancho es un anillo |
| | `ring_chroma` | 0.45 | Cuánto se separan los colores dentro de un anillo |
| Rayos de sol | `rays_strength`, `rays_length`, `rays_decay`, `rays_reach` | 0.8, 0.5, 0.95, 0.7 | Qué tan brillantes y largos son los haces, y hasta dónde cuenta el cielo desde el sol |
| | `rays_on_sky`, `rays_air_m` | 0.35, 60 | Cuánto cae sobre el cielo mismo (un halo), y cuánto aire tiene una pared cercana delante |
| Oclusión ambiental | `ao_radius_m`, `ao_intensity` | 0.6, 1 | El área que se oscurece, y cuánto |
| | `ao_bias`, `ao_max_distance_m` | 0.005, 45 | Para que el piso plano no se oscurezca, y dónde se apaga |
| | `ao_light_affect` | 0 | Cuánto oscurece también la luz del sol (0: solo el resto de la luz, como el SSAO de Godot por defecto; 1: toda) |
| Sombras de contacto | `contact_length_m`, `contact_strength` | 0.4, 0.7 | Hasta dónde hacia el sol algo todavía sombrea, y cuánto de la luz del sol saca |
| | `contact_thickness_m` | 0.05 | Qué tan gruesas se toman las cosas detrás de lo que ve la cámara: más gruesas que ellas, sus sombras de contacto se ensanchan lejos de la cámara |
| | `contact_max_distance_m`, `contact_steps` | 40, 8 | Dónde se apagan, y cuántos pasos dan hacia el sol (4 a 16; con más encuentran cosas más finas) |
| Luz del sol | `scene_albedo` | 0.4 | Qué tan claras son las superficies en promedio (0.2 tierra oscura, 0.8 nieve): la pasada de sombra juzga desde ahí qué parte de la luz de un píxel da el sol |
| | `sunlit_floor` | 0.25 | Solo Compatibility y el sombreado por vértice forzado: qué tan brillante (lineal) tiene que ser un píxel para contar como fuera de la sombra del sol (con la mitad de brillo: adentro) |
| Lente | `vignette_strength`, `vignette_start`, `vignette_end` | 0.3, 0.45, 1.1 | Las esquinas |
| | `fringe_px` | 0 | Bordes de color fijos en los bordes, en píxeles a 1080 líneas |

Un golpe (`PostKick`): `ring_radius` (altos de pantalla), `ring_bend`, `ring_s`, `ring_transition` y `ring_ease` (cómo crece); `lens_pulse` y `lens_s`; `fringe_px` y `fringe_s`.

| Golpe | Anillo | Pulso de lente | Bordes de color |
|---|---|---|---|
| `kicks/hit.tres` | chico (0.25), 0.3 s | — | 2 px |
| `kicks/blast.tres` (el de por defecto) | 0.6, 0.45 s | — | 4 px |
| `kicks/boom.tres` | toda la pantalla, 0.7 s | 0.25 | 8 px |

## Cuánto cuesta cada efecto

Lo que lee un efecto por píxel, donde corre: profundidad de campo 8 lecturas de color y 8 de profundidad (donde desenfoca), desenfoque de velocidad 8 de color (a velocidad), encandilamiento 2 de color por cada `glare_taps` en el brazo horizontal y menos en el vertical (26 con los 8 del look), ondas de choque 3 (mientras hay un golpe), rayos de sol 16 de profundidad, lente ninguna. La pasada principal misma lee la pantalla cuatro veces y su profundidad una; la pasada de desenfoque lee la profundidad una vez, y la pantalla tres veces solo donde mueve o desenfoca la imagen. En Compatibility, cada píxel que cambian también pasa por el tonemapper y vuelve. La pasada de sombra lee la profundidad una vez (y la pantalla donde sombrea), más 6 lecturas de profundidad para la oclusión ambiental, 4 para una normal más nítida donde sombrea con un sol, y una por paso para las sombras de contacto (`contact_steps`, dentro de `contact_max_distance_m`). En Forward+ y Mobile está iluminada: cada píxel lee la sombra del sol (como un material iluminado) y pasa por las otras luces de la escena.

Medido en un Apple M4 a 1600 × 900, la vista del ejemplo, sobre la pasada principal con solo la lente (`probe/cost.gd`, Vulkan para los tiempos de GPU; PostKit 0.4.0). Una sola corrida: una fila puede moverse 0,3 ms de una corrida a otra, así que compará filas de la misma corrida, no de tablas distintas. Sin medir en Compatibility ni en un teléfono (ahí no hay tiempos de GPU):

| | Forward+ | Mobile |
|---|---|---|
| Sombras de contacto, 8 pasos | +0,75 ms | +0,51 ms |
| Sombras de contacto, 6 pasos | +0,65 ms | +0,47 ms |
| Sombras de contacto sin iluminar (como las dibuja Compatibility) | +0,24 ms | +0,31 ms |
| Oclusión ambiental | +0,66 ms | +0,45 ms |
| Oclusión ambiental y sombras de contacto | +0,97 ms | +0,68 ms |
| Encandilamiento, 5 lecturas | +0,44 ms | +0,36 ms |
| Encandilamiento, 8 lecturas (las del look) | +0,70 ms | +0,56 ms |
| Encandilamiento, 12 lecturas | +0,96 ms | +0,80 ms |
| Encandilamiento, 16 lecturas | +1,25 ms | +1,01 ms |
| Profundidad de campo (la pasada de desenfoque) | +0,08 ms | +0,25 ms |
| Desenfoque de velocidad a toda velocidad (la pasada de desenfoque) | menos de 0,05 ms | menos de 0,05 ms |
| Todo (`high`) | +2,5 ms | +2,0 ms |

| Preset | Corre |
|---|---|
| `low` | desenfoque de velocidad, ondas de choque, lente |
| `medium` | low + profundidad de campo, encandilamiento, sombras de contacto |
| `high` | todo (suma rayos de sol y oclusión ambiental) |

El costo crece con los píxeles: en un teléfono o una pantalla grande, bajá `scaling_3d_scale` (las pasadas lo siguen) o usá un preset más bajo.

## API

### `PostStack` (Node)

| | |
|---|---|
| `preset: PostPreset` | Qué efectos corren (vacío: todos). Un preset nuevo, o un interruptor cambiado en él, borra lo de `set_effect()` |
| `look: ShaderMaterial` | Cómo se ven (vacío: `looks/default.tres`); el stack dibuja una copia |
| `kick: PostKick` | Lo que reproduce `fire()` cuando no recibe ninguno (vacío: `kicks/blast.tres`) |
| `camera: Camera3D` | La cámara para la que son los efectos (vacío: la del viewport) |
| `layers` | Las capas visuales donde se dibujan las pasadas (1) |
| `shade_skip_stencil` | El valor de stencil cuyos píxeles se saltea la pasada de sombra, 1 a 255 (0: ninguno). Ponelo en la escena: cada valor compila una copia del shader de sombra |
| `preview_in_editor` | Muestra los efectos en la vista 3D del editor (true) |
| Desenfoque de velocidad: `speed_amount` (0 a 1), `speed_heading` (mundo; cero: hacia donde mira la cámara) | |
| `sun: DirectionalLight3D` | De él salen los rayos de sol, en contra de él caen las sombras de contacto, y la pasada de sombra lee su luz; oculto u oscuro, ni rayos ni sombras de contacto. Su `light_cull_mask` tiene que incluir `layers`. Ponelo en la escena: si se pone después, la pasada de sombra iluminada (Forward+, Mobile) se compila en ese momento |
| Rayos de sol: `rays_tint`, `rays_scale` (1), `rays_offscreen_margin` (0.35 pantallas) | |
| `waves: PostWaves` | Los golpes en pantalla (el núcleo) |
| `fire(at, strength = 1, kind = null)` | Reproduce un golpe en un punto del mundo (sin anillo detrás de la cámara o demasiado lejos de la pantalla) |
| `fire_on_screen(screen_px, strength = 1, kind = null)` | Reproduce un golpe en un punto de la pantalla, en píxeles del viewport |
| `clear()` | Termina todos los golpes de una vez |
| `set_effect(effect, on)`, `is_on(effect)` | Prende o apaga un efecto por encima del preset (apagar las ondas de choque termina los golpes) |
| `set_look_value(name, value)` | Cambia un valor del look para este stack, en todas las pasadas (no el archivo del look; no los uniforms de `FED`). Un `look` nuevo arranca desde sus propios valores; en el editor, gana el archivo del look |
| `material() -> ShaderMaterial` | La copia del look de la pasada principal (también antes de que el stack esté en un árbol) |
| `blur_material() -> ShaderMaterial` | La copia de la pasada de desenfoque: `post_blur.gdshader` |
| `shade_material() -> ShaderMaterial` | La copia de la pasada de sombra: `post_shade.gdshader`, iluminada por el sol `post_shade_lit.gdshader`, o una copia de cualquiera de los dos con la prueba de stencil |
| `Effect` | `DOF`, `SPEED_BLUR`, `GLARE`, `SHOCKWAVES`, `GOD_RAYS`, `AO`, `LENS`, `CONTACT_SHADOWS` |
| Constantes | `SWITCHES` (el interruptor del shader de cada efecto), `FED` (los uniforms que escribe), `SHADE_FED` (los que solo lee la pasada de sombra), `DEFAULT_LOOK`, `DEFAULT_KICK`, `PASS_SHADER`, `BLUR_SHADER`, `BLUR_EFFECTS` (los efectos de la pasada de desenfoque, cuyos interruptores también lee la pasada principal), `SHADE_SHADER`, `SHADE_LIT_SHADER`, `STENCIL_MARK`, `FAR_M`, `FIRST_M`, `LAST_M` |
| Editor | Botón **Fire a kick**; avisos: un look sin los uniforms de PostKit, rayos de sol o sombras de contacto sin sol, un sol cuya `light_cull_mask` deja afuera las `layers` de las pasadas, decals emisivas que llegan a la pasada de sombra iluminada |

### `PostPreset` (Resource)

`dof`, `speed_blur`, `glare`, `shockwaves`, `god_rays`, `ao`, `lens`, `contact_shadows` (true); `switches() -> Array[bool]` (en el orden de `PostStack.Effect`). Cambiar un valor emite `changed`.

### `PostKick` (Resource)

`ring_radius`, `ring_bend`, `ring_s`, `ring_transition`, `ring_ease`, `lens_pulse`, `lens_s`, `fringe_px`, `fringe_s` (arriba).

### `PostWaves` (RefCounted)

`fire(center_uv, strength, kick)` (un centro que no es finito: sin anillo, solo el pulso y los bordes), `step(delta)`, `is_active()`, `clear()`, `rings() -> PackedVector4Array` (centro, radio, doblez; `RING_COUNT` = 4), `lens()`, `fringe_px()`.

### Shader

`shaders/post.gdshader` (la pasada principal), `shaders/post_blur.gdshader` (la pasada de desenfoque), `shaders/post_shade.gdshader` y `shaders/post_shade_lit.gdshader` (la pasada de sombra, sin iluminar e iluminada por el sol) incluyen los cuatro `post_pass` (el cuerpo de las pasadas), que incluye un archivo por efecto: `post_shockwave`, `post_lens`, `post_dof`, `post_speed_blur`, `post_ao`, `post_sun` (la parte del sol), `post_contact`, `post_god_rays`, `post_glare`, más `post_screen` (la pantalla, la profundidad, la posición, la normal, el ruido), `post_feed` (lo que escribe el stack) y `post_display` (el color de Compatibility, ida y vuelta). Así los cuatro tienen los mismos uniforms, y un look guarda los números de todas las pasadas. Una copia de `post.gdshader` sirve como look si conserva los uniforms de `post_feed`: la dibuja la pasada principal, y las pasadas de sombra y de desenfoque siguen siendo las del kit.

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
| Estelas de encandilamiento más suaves, o más nítidas | Más `glare_blur` (y `glare_taps` para una estela larga), o 0 |
| Un valor del look desde el juego (un ciclo de día, un menú de opciones) | `set_look_value(&"glare_strength", 0.8)` |
| Un nivel sin rayos de sol | Su propio preset, o `set_effect(PostStack.Effect.GOD_RAYS, false)` |
| Cosas apoyadas en el piso, no flotando | `sun` puesto y las sombras de contacto prendidas (medium o high) |
| Hojas de pasto o piedritas que no echan sombra, apoyadas | Lo mismo: las sombras de contacto las encuentran en el buffer de profundidad |
| Sombras de contacto demasiado anchas en cosas finas | Un `contact_thickness_m` más bajo |
| Rincones y pies más oscuros, el piso al sol claro | La oclusión ambiental prendida (high), `ao_light_affect` en 0 |
| Dejar el pasto (o una cara) fuera de la sombra | Su material escribe un valor de stencil; `shade_skip_stencil` = ese valor |
| Un minimapa sin postproceso | Dejá las `layers` del stack fuera de la cull mask de la cámara del minimapa (y de la de un ReflectionProbe) |
| Terminar los golpes en un corte | `clear()` |
| Bruma, partículas o vidrio sobre el fondo desenfocado | Nada: se dibujan encima de la pasada de desenfoque |
| Algo dibujado después de la lente (sin viñeta ni encandilamiento encima) | Su material con `render_priority` 127, y un `sorting_offset` mayor que su distancia a la cámara más 100 m (`LAST_M`) |

## Consejos

- **Las cosas transparentes se dibujan encima del desenfoque, nítidas.** La pasada de desenfoque (profundidad de campo, desenfoque de velocidad, anillos) se dibuja antes que ellas, así la bruma, las partículas y el vidrio se dibujan encima de lo que desenfoca o dobla, tal como son: ni desenfocados ni doblados. La pasada principal (viñeta, bordes de color, encandilamiento, rayos de sol) se dibuja encima de ellas. Revisado en todos los renderers: un quad mezclado y uno sumado sobre un fondo desenfocado, doblado o sombreado son ese quad sobre él, a menos de 2,4 / 255 (`checks/transparent_check.tscn`). Lo mismo pasa con lo que Godot dibuja entre las cosas transparentes aunque escriba la profundidad o lea la pantalla: alfa con pre-pasada de profundidad (follaje, pelo), agua, refracción. La pasada de sombra tampoco los oscurece: la oclusión ambiental calculada a su profundidad cae sobre lo que está detrás, donde lo dejan ver. Los bordes de color también las conservan: suman su diferencia con la copia sobre lo que hay, y solo donde un borde oscurece un canal en un canto marcado lo de abajo se ve un poco menos (revisado: un quad transparente que cubre toda la vista se ve 0,99 de sí mismo bajo bordes de 4 px, en todos los renderers).
- **La pasada de sombra oscurece solo la escena opaca.** Se dibuja antes que las cosas transparentes, así nunca las oscurece (como el SSAO de Godot). Donde la pasada de desenfoque desenfoca o dobla, la sombra no se ve (la copia de la pantalla se tomó antes).
- **Otra cosa transparente con la prioridad de render más baja** se dibuja después de las pasadas de sombra y de desenfoque, salvo que esté a más de 100 km (`FIRST_M`); otra con la más alta, antes de la pasada principal salvo que su `sorting_offset` sea mayor que su distancia a la cámara más 100 m (`LAST_M`). La pasada a pantalla completa de otro kit que sigue a la cámara se dibuja antes, así la viñeta la oscurece; con una cámara ortogonal, solo si esa pasada se ordena por su origen (`sorting_use_aabb_center` en false). Las pasadas se ordenan por la posición de la cámara, así que vale lo mismo con una cámara ortogonal y con una cámara que se mueve hasta 100 m entre el `_process` del stack y el frame.
- **Forward+ tiene lo suyo.** En una computadora con Forward+, el SSAO, el glow y la profundidad de campo de Godot (Environment, CameraAttributes) se ven mejor para lo mismo (la profundidad de campo de PostKit solo desenfoca el fondo lejano, nunca lo cercano): apagá ahí la oclusión ambiental y la profundidad de campo de PostKit, y dejá el resto. Godot no tiene sombras de contacto: las de PostKit van con su SSAO. La oclusión ambiental de PostKit cuesta mucho menos (no vuelve a dibujar nada): dejala donde el SSAO es demasiado lento.
- **Muchas lámparas con sombra.** Iluminada, la pasada de sombra pasa por cada luz que llega a sus `layers` (sus sombras se leen antes de que el `light()` de la pasada pueda saltearlas). Poné `layers` en una capa que las lámparas dejan afuera de su `light_cull_mask` y el sol conserva.
- **Decals emisivas.** La pasada de sombra iluminada se ilumina donde está la imagen, así que una decal también cae sobre ella ahí, y la emisión de una decal emisiva se ve dos veces: dejá las `layers` del stack fuera de la `cull_mask` de una decal emisiva (el stack avisa y las nombra).
- **Compatibility y un sol con sombras.** Compatibility suma una luz con sombras en una pasada propia, en sRGB: donde también hay luz ambiental, el piso queda más claro que en Forward+ (medido en 4.7: el doble de claro, con un sol bajo y la luz ambiental de un cielo azul). La documentación de Godot dice que ahí se baje la energía de la luz. La pasada de sombra lo sigue.
- **Las sombras de contacto sin TAA** muestran el ruido por píxel de los pasos en su borde suave; TAA o FSR 2 lo suavizan.
- **El encandilamiento necesita luz por encima del umbral.** Un material emisivo (`emission_energy_multiplier` por encima de 2) o el disco del sol en el cielo. Un material unshaded no tiene emisión.
- **Una luz chica con una estela larga se ve granulada** con las 8 lecturas del look (una estela más de diez veces más larga que el ancho de la luz, como la de una chispa): subí `glare_taps` a 12 o 16, o acortá la estela. Cada lectura cuesta más o menos lo mismo que la siguiente (mirá los costos). TAA o FSR 2 también suavizan el grano.
- **Mobile sin HDR 2D** guarda luz solo hasta 2, y Compatibility con una escala 3D (o SSAO o ajustes) y sin glow la guarda solo hasta 1: ahí el encandilamiento usa `glare_threshold_display`.
- **El primer frame** dibuja todas las pasadas con todos los interruptores que tienen prendidos (la pasada de sombra iluminada cuando el stack tiene un sol, en Forward+ y Mobile); un juego que precalienta sus shaders detrás de una pantalla de carga debería tener el stack en la escena en ese momento, con su `sun`.
- **Un servidor dedicado** no dibuja nada: el stack no hace nada sin pantalla.

## Tests

```bash
godot --headless --path postkit_lab --import
godot --headless --path postkit_lab --script res://addons/post_kit/tests/post_test_runner.gd
```

`POSTKIT TESTS PASS (n)`. Con ventana: `godot --editor --path postkit_lab -- --postkit-editor-check` lo revisa en el editor real (sumá `--rendering-method forward_plus` para la pasada de sombra iluminada); `godot --path postkit_lab res://checks/display_check.tscn` revisa el color de Compatibility; `checks/light_check.tscn`, corrido en Forward+ y después en Compatibility, revisa la luz que suma; `checks/contact_check.tscn`, en cada renderer, revisa la pasada de sombra (sombras de contacto en cosas que no echan sombra, del lado contrario al sol, ninguna en el piso abierto al sol, ninguna dentro de la sombra del sol, ninguna de noche, ninguna donde la pasada de desenfoque las desenfoca por encima; un valor de stencil salteado; oclusión ambiental que deja la luz del sol); `checks/transparent_check.tscn`, en cada renderer, revisa que las cosas transparentes se dibujen encima de la pasada de desenfoque y debajo de la pasada principal, que la pasada de sombra no las toque, y el orden contra otra pasada de la prioridad más alta (un frame atrasado, con una cámara ortogonal, y la receta para dibujar después de la lente); `godot --path postkit_lab --script res://probe/shot.gd -- <carpeta>` guarda capturas de cada efecto; `probe/cost.gd` mide cuánto cuestan.
