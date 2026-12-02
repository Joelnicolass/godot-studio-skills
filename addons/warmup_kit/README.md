# <img src="icons/warmup_kit.svg" width="32" height="32" alt=""> WarmupKit

La primera vez que aparece un efecto, una bala, un enemigo o un material, el juego puede trabarse mientras se compila su shader: solo esa vez, y peor en la web y con el renderer Compatibility, que compilan un shader la primera vez que se dibuja. WarmupKit dibuja todo eso una vez, detrás de una pantalla de carga, antes de jugar:

- **`Warmup`** (Node): va en el nivel. Junta lo que va a aparecer después (`scenes`, `materials`, `environments`, o `scan`, que lo encuentra en tus exports), dibuja una copia de cada cosa frente a la cámara durante un par de frames y avisa cuánto lleva (`progressed`) y cuándo terminó (`finished`).
- **`WarmupScreen`** (CanvasLayer): la pantalla que lo tapa, con una barra y lo que está haciendo. `WarmupScreen.change_scene` además tapa un cambio de escena: carga el nivel en un hilo y se le pasa al Warmup del nivel.
- **`WarmupGhost`** y **`WarmupPlan`** (RefCounted): la copia sin código y la lista de qué precalentar, como datos puros.

Las copias **no corren** nada del código de tu juego. Solo se copian las clases que dibujan (mallas, sprites, partículas, luces, decals, labels, controles), con los valores guardados en sus escenas; todo lo demás (un script, física, sonido, video, un timer, una cámara, un animation player) pasa a ser un nodo sin más. No hay autoload ni red: con MpKit, el juego conecta dos Callables (abajo).

## Qué hace Godot y qué agrega el kit

| | Godot 4.7 | WarmupKit |
|---|---|---|
| Compatibility (web, teléfonos viejos) | Compila un shader la primera vez que se dibuja: el frame espera | Dibuja cada uno detrás de la pantalla antes de jugar |
| Forward+ / Mobile | Compila las pipelines cuando cargan las mallas y los shaders, y el resto cuando un nodo entra al árbol y se dibuja por primera vez | Las copias entran al árbol y se dibujan detrás de la pantalla |
| Lo que recomienda (docs, "Reducing stutter from shader compilations") | Mostrar cada material, shader y partícula en cámara al menos un frame mientras carga el nivel | Eso, ya resuelto: qué dibujar, dónde, cuánto tiempo, una pantalla encima, y un control de que de verdad compiló |
| Pantalla de carga | `ResourceLoader.load_threaded_request` y tu propia pantalla | `WarmupScreen`: carga, cambia la escena y llena el resto de la barra mientras precalienta |

Medido en `warmupkit_lab` (30 efectos con shaders nunca compilados que aparecen uno por frame; el frame más largo): Compatibility 225–334 ms sin precalentar, 3–8 ms precalentado (lo mismo que un frame en reposo); Forward+ 12–15 s sin precalentar, 12 ms precalentado y ninguna pipeline compilada durante el juego.

## Instalar

```bash
./install.sh --addon /path/to/godot-project warmup_kit
```

Habilitá el plugin **WarmupKit**: suma `Warmup` y `WarmupScreen` a Crear nodo.

## En 3 pasos

1. Agregá un `Warmup` al nivel. Dejá `scan` prendido: encuentra las escenas, materiales y entornos a los que apuntan los exports de tus scripts (el `@export var bullet: PackedScene` de un spawner, un `EnemyType` con su escena, los entornos de un ciclo de día) y los nodos que arrancan ocultos. Lo que no puede ver (una escena que tu código carga por ruta, un material que arma), ponelo en `scenes`, `materials` o `environments`. El botón **List what it warms** del inspector imprime la lista.
2. Arrastrá `addons/warmup_kit/screen/warmup_screen.tscn` a su `screen`. Para el look de tu juego, hacé una escena heredada (**Escena → Nueva escena heredada**) y cambiala ahí.
3. Arrancá la partida con `finished`:

```gdscript
@onready var warmup: Warmup = %Warmup


func _ready() -> void:
	warmup.finished.connect(_start_match)
```

Desde el menú, tapá todo el cambio con la pantalla y cargá el nivel en un hilo:

```gdscript
func _on_play_pressed() -> void:
	var screen := WarmupScreen.change_scene(get_tree(), "res://levels/forest/forest.tscn")
	screen.failed.connect(func(_path: String) -> void: play_button.disabled = false)
```

La barra se llena hasta la mitad mientras cargan los archivos y el resto mientras el nivel precalienta. El `screen` del nivel no se muestra dos veces: un Warmup toma la pantalla que ya está abierta.

## Con MpKit

MpKit ya carga el mundo en un hilo (`MpFlow.goto_world`) y deja que el mundo diga cuándo está listo. Prendé **`world_reports_loaded`** en tu `MpFlow` y pasale las dos señales del Warmup, en el mundo:

```gdscript
func _ready() -> void:
	var flow := MpFlow.find_in_tree(self)
	if flow != null:
		%Warmup.progressed.connect(flow.report_world_progress)
		%Warmup.finished.connect(flow.report_world_loaded)
```

Cada jugador cuenta como cargado en la puerta de arranque cuando su mundo está precalentado. La puerta pausa el árbol mientras espera: el Warmup y su pantalla siguen igual. En un servidor dedicado (sin pantalla) el Warmup termina en el acto. Si tu pantalla de carga ya escucha `world_load_progressed`, dejá vacío el `screen` del Warmup; si no, la del kit tapa el precalentado.

## Ejemplo mínimo

`examples/minimal/menu.tscn` (la escena principal del lab): **Play** llama a `WarmupScreen.change_scene` con `minimal.tscn`. El nivel tiene un `Warmup` con la pantalla del kit y escanea su raíz, donde `minimal.gd` exporta `burst` (chispas con su propio material de proceso, un destello con su propio shader y una luz). Una vez precalentado, Espacio dispara una ráfaga, sin tirón la primera vez. F6 sobre `minimal.tscn` solo muestra lo mismo, con la pantalla propia del nivel.

## Cómo precalienta

- **Qué:** cada escena de `scenes`, cada material de `materials`, cada entorno de `environments` y lo que `scan` encuentra bajo `scan_root` (vacío: el padre del Warmup): los `PackedScene`, `Material` y `Environment` de los valores exportados de tus scripts, siguiendo tus propios tipos de `Resource` y las escenas que nombran (hasta 6 niveles), y los nodos que dibujan pero arrancan ocultos o sin emitir. Cada cosa una vez. Quedan afuera: lo que ya está en pantalla (se dibuja igual en el primer frame), el Warmup y su pantalla, y una escena con su propio Warmup (otro nivel).
- **La copia:** `WarmupGhost` arma la escena con lo que guardó (`PackedScene.get_state()`, con escenas heredadas y escenas puestas adentro), sin instanciarla. Las clases que dibujan vienen con sus valores guardados, visibles con alfa entero y emitiendo (4 partículas: el shader es el mismo); el resto pasa a ser `Node3D` / `Node2D` sin más, que mantienen la posición de lo de abajo. Un material suelto se dibuja en una esfera (3D), un rectángulo (2D) o partículas (un material de proceso).
- **Dónde:** las copias 3D frente a la cámara a `distance_m`, en una grilla que entra en lo que ve la cámara (también una angosta u ortogonal). Si todavía no hay cámara (la del jugador aparece después), usa una propia mientras precalienta. Cada copia 2D dos veces: en el canvas del nivel (con sus luces 2D) y en una capa justo debajo de la pantalla (como un HUD). Un entorno se pone en la cámara durante una tanda y después vuelve el de la cámara.
- **Cuánto:** `per_batch` copias a la vez, cada tanda dibujada `frames_per_batch` frames, y después se liberan. Vuelve a recorrer toda la lista mientras la pasada anterior tuvo un frame lento (`max_passes`, 3): un driver puede saltearse el frame que sigue a una compilación larga, y una tanda dibujada ahí nunca compilaría. Ya compilado, una pasada cuesta unos pocos frames.
- **Sin pantalla** (un servidor dedicado, tests headless) arma la lista y termina en el acto.

## API

### `Warmup` (Node)

| | |
|---|---|
| `scenes: Array[PackedScene]`, `materials: Array[Material]`, `environments: Array[Environment]` | Qué precalentar, además de lo que encuentra `scan` |
| `auto_start` (true) | Arranca después de todos los `_ready` del nivel; apagado: llamá a `start()` |
| Scan: `scan` (true), `scan_root` (vacío: el padre) | Encuentra qué precalentar (`WarmupPlan.scan`) |
| Screen: `screen: PackedScene` | `warmup_screen.tscn` o una escena heredada. Si hay una pantalla abierta, usa esa |
| Pace: `per_batch` (8), `frames_per_batch` (2), `max_passes` (3) | Cuántas a la vez, cuánto tiempo, cuántas pasadas como mucho |
| Where: `distance_m` (3), `camera` (vacío: la del viewport, o una propia) | Dónde van las copias 3D |
| `plan: WarmupPlan` | La lista y cuánto lleva |
| `start()`, `is_running()`, `is_done()` | `start()` cuando ya terminó precalienta todo de nuevo y vuelve a mostrar la pantalla |
| `progressed(ratio)`, `finished` | 0 al arrancar, después sube con cada tanda (la primera pasada hasta 90 %), 1 una sola vez al final; después `finished` |
| Editor | Avisos: nada para precalentar, sin pantalla, un material de cielo o de niebla en `materials`. Botón **List what it warms** |

### `WarmupScreen` (CanvasLayer)

| | |
|---|---|
| `static change_scene(tree, path, screen_scene = null) -> WarmupScreen` | Tapa un cambio a `path`: se muestra, carga la escena en un hilo, la cambia, sigue a su Warmup o se cierra después de `handover_frames`. Una segunda llamada mientras hay un cambio en camino devuelve esa pantalla |
| `static current(tree) -> WarmupScreen` | La pantalla abierta (no una que se está cerrando), o null |
| `failed(path)` | La escena no cargó: se cierra y el juego queda donde estaba |
| `follow(warmup)`, `show_progress(ratio, text)`, `close()` | Un Warmup llama a `follow`; tu propia carga la maneja con los otros dos |
| `loading_text`, `warming_text`, `fade_s` (0,25), `handover_frames` (3), `frames_before_load` (2) | Textos (sirven claves de traducción), el fundido de salida, la espera de un Warmup, los frames que se dibuja antes de empezar a cargar (en la web sin hilos la carga bloquea) |
| Nodes: `bar: Range`, `status: Label`, `cover: CanvasItem` | Asignados en la escena |
| `phase` | `SHOWN`, `LOADING`, `HANDING_OVER`, `WARMING`, `CLOSING` |

### `WarmupPlan` (RefCounted)

`add_scene(scene)`, `add_material(material)` (uno de cielo o niebla queda afuera), `add_environment(environment)`, `add_hidden(node)`, `scan(root)`, `size()`, `taken()`, `progress()`, `is_done()`, `next(count) -> Array[Object]`, `rewind()`, `clear()`, `items()`. Un nodo oculto que el nivel liberó mientras tanto no sale en `next` ni en `items` (cuenta como dado).

### `WarmupGhost` (RefCounted, estático)

`of_scene(scene) -> Node`, `of_material(material) -> Node`, `of_node(node) -> Node` (null cuando no dibuja nada), `kind_of(material)` (`Shader.MODE_SPATIAL`, `MODE_CANVAS_ITEM`, `MODE_PARTICLES` o -1), `copies(type)` (se copia tal cual), `paints(type)` (dibuja algo él mismo), `is_2d(ghost)`.

## Querés → escribí

| Querés | Escribí |
|---|---|
| Una bala que traba la primera vez que se dispara | Nada: `scan` encuentra el `@export var bullet: PackedScene` del spawner |
| Una escena que tu código carga por ruta | Agregala a `scenes` (o exportala como `PackedScene` donde se usa) |
| Un material que tu código pone después (un destello de golpe) | Agregalo a `materials` |
| Un ciclo de día que cambia de entorno | Nada si son exports; si no, agregalos a `environments` |
| Un cambio de menú a nivel con barra | `WarmupScreen.change_scene(get_tree(), path)`, y `failed` para devolver el botón |
| El look de tu pantalla | Una escena heredada de `warmup_screen.tscn`, en `screen` y en `change_scene` |
| Que tu propia carga maneje la pantalla | `show_progress(ratio, text)` y `close()` |
| Un nivel que espera al precalentado | Conectá `finished`, o `progressed` para tu propia barra |
| Precalentar de nuevo (después de cargar contenido nuevo) | `start()` cuando ya terminó (todo de nuevo, con la pantalla) |

## Tips

- **Precalentá en el nivel de verdad.** Qué shaders se compilan depende de las luces, sombras, niebla y environment que los rodean: un precalentado en una escena vacía puede perderse las variantes que el juego necesita. Las copias 3D reciben la luz que llega al punto frente a la cámara; un efecto que aparece al lado de una lámpara en otro cuarto puede compilar igual la pasada de esa luz la primera vez.
- **Una escena por ruta es invisible para `scan`.** `load("res://fx/" + name + ".tscn")` no se puede encontrar; exportá la escena o listala.
- **Guardá en la escena lo que tu código pone.** Un material que tu script asigna en `_ready`, o una malla que arma, no está en la copia (no corre ningún script); guardalo en la escena o agregá el material a `materials`.
- **Menos por tanda mantiene la barra andando.** Un frame puede compilar varios shaders; con `per_batch` en 2 o 4 la pantalla se mueve suave en un teléfono lento.
- **Forward+ / Mobile.** Godot 4.4+ ya compila mucho al cargar; el Warmup cubre el resto (lo que entra al árbol después). Prendé lo que cambia las variantes de shader (MSAA, calidad de sombras, GI) antes del precalentado, no durante el juego.
- **Lo que deja afuera:** CSG, soft bodies, reflection probes, GI, occluders, tile maps, video y una `ViewportTexture` no se copian (hornearían, chocarían, recortarían o apuntarían a un viewport que la copia no tiene). Una malla con esqueleto oculta en el nivel se copia sin su esqueleto; mejor listá su escena. Un material de cielo o niebla se dibuja con `environments`.

## Tests

```bash
godot --headless --path warmupkit_lab --import
godot --headless --path warmupkit_lab --script res://addons/warmup_kit/tests/warmup_test_runner.gd
```

`WARMUPKIT TESTS PASS (n)`. El tirón en sí, con ventana: `warmupkit_lab/run/stutter.sh` (ver el README del lab).
