# <img src="icons/roto_kit.svg" width="32" height="32" alt=""> RotoKit

Movimiento que parece rotoscopiado, dibujado pose por pose sobre película: un personaje se mueve a pasos, unas pocas poses por segundo, mientras la cámara, la luz y todo lo demás siguen suaves. Animás como siempre, con claves suaves (en Blender, en el editor); RotoKit lo reproduce a pasos y mantiene su velocidad:

- **`Rotoscope`** (Node): va al lado del AnimationPlayer o del AnimationTree que mueve a un personaje. Se encarga de avanzarlos y solo los mueve en sus pasos, por todo el tiempo que pasó desde el paso anterior. Los modificadores del esqueleto (IK, look-at, spring bones), los visuales que mueve el código (`held`) y un cuerpo que se mueve por root motion dan los pasos con ellos.
- **`RotoBeat`** (Resource): el ritmo. Pasos por segundo (`fps`), cuánto dura cada pose (al azar, o con un patrón como 2, 2, 1, 3) y `jitter`. `presets/` trae en unos, en dos, en tres, dibujado a mano y stop motion.
- **`RotoClock`** (RefCounted): cuándo caen los pasos, como datos puros, para llevar cualquier otra cosa a pasos (el tiempo de un shader, un sprite, una luz).

2D y 3D, todos los renderers, también la web: solo decide cuándo se mueven las animaciones. Sin autoload, sin red.

## Qué hace Godot y qué agrega el kit

| | Godot 4.7 | RotoKit |
|---|---|---|
| `AnimationMixer.callback_mode_process` = Manual + `advance()` | Avanza una animación cuando tu código lo dice, por el tiempo que le pasa tu código | Un ritmo que dice cuándo (duraciones al azar o con un patrón, jitter), el tiempo conservado, el modo devuelto, varios mixers y esqueletos a la vez |
| Claves con interpolación Nearest, o menos claves | Poses a pasos horneadas en cada animación: hay que retocar cada clip, y las mezclas y el root motion siguen suaves | Cualquier animación, sin tocarla; las mezclas, el root motion y los modificadores también van a pasos; otro ritmo en un segundo |
| `Engine.max_fps`, un `physics_ticks_per_second` bajo | Todo el juego entrecortado | Solo lo que elegís |
| `floor(TIME * fps)` en un shader | Un shader a pasos | `stepped` y `RotoClock` le dan los mismos pasos a cualquier cosa |

## Instalar

```bash
./install.sh --addon /path/to/godot-project roto_kit
```

Habilitá el plugin **RotoKit**: agrega la tira de poses y **Preview in steps** al inspector del Rotoscope. `Rotoscope` está en Crear nodo y anda sin él.

## En 3 pasos

1. Agregá un `Rotoscope` al lado del AnimationPlayer o del AnimationTree que mueve a un personaje (o arriba): toma todos los que hay bajo su padre, y cada Skeleton3D de ahí que tenga un modificador. Para elegir, listalos en `mixers` y `skeletons`.
2. Elegí un `beat`: arrastrá uno de `addons/roto_kit/presets/` (en dos, el de por defecto, son 12 poses por segundo), o poné tus propios números. El inspector dibuja las poses de los próximos dos segundos; prendé **Preview in steps** y reproducí la animación desde el panel Animación para verla a pasos en la vista 3D.
3. Corré el juego y reproducí las animaciones como siempre: solo avanzan en los pasos. Una malla bajo un cuerpo que mueven la física o el código va en `held`; un cuerpo que camina por root motion, en `root_motion_body`. `stepped(moved_s)` avisa cada paso, para llevar a pasos cualquier otra cosa del aspecto.

```
Doll (CharacterBody3D)
├── Model (el .glb: Skeleton3D, mallas)
│   └── Skeleton3D
│       └── LookAt (LookAtModifier3D)      # también a pasos
├── AnimationPlayer                         # claves suaves, como se animó
└── Rotoscope                               # beat = presets/hand_drawn.tres; held = [Model]
```

```gdscript
var _pose_time := 0.0


func _ready() -> void:
	%Rotoscope.stepped.connect(_on_pose)


# El reloj propio de un material, en los mismos pasos (una línea dibujada a mano que hierve).
func _on_pose(moved_s: float) -> void:
	_pose_time += moved_s
	%Body.material_override.set_shader_parameter(&"pose_time", _pose_time)
```

## Ejemplo mínimo

`examples/minimal/minimal.tscn` (la escena principal del lab, F5): un títere baila (un AnimationPlayer con claves suaves) y una bola gira a su alrededor (el código gira su órbita en cada frame, la bola está en `held`); los dos se mueven a pasos mientras el molino de la derecha gira suave. Espacio apaga y prende el Rotoscope, del 1 al 5 eligen su ritmo. `minimal.gd` solo gira la órbita y el molino y lee las teclas.

## Cómo da los pasos

- **Los pasos.** El primer frame da un paso enseguida; después una pose dura `hold / fps` segundos, con `hold` del patrón, por turno, o sorteado (un paso, más uno con `hold_chance`, hasta `max_hold`), cada uno corrido hasta `jitter` de sí mismo antes o después. Lo que un frame se pasa queda para la pose siguiente, así que en dos a 60 frames por segundo parejos cada pose dura 5 frames, y a 30 alternan 2 y 3; un frame que llega un poco tarde o temprano corre un paso un frame. Un frame más largo que una duración entera (un tirón, una pausa) es un solo paso, y el ritmo vuelve a empezar desde ahí.
- **El tiempo se conserva.** Cada paso avanza todo `moved_s`: todo el tiempo que pasó desde el paso anterior. Después de un segundo, una caminata caminó un segundo. `rotoscope.clock.restart()` hace que el próximo frame dé un paso (un patrón desde su primera duración) y conserva el tiempo; `rotoscope.step()` da un paso ya. No llames a `tick()` ni a `step()` en el reloj propio del nodo: gasta tiempo y no mueve nada.
- **Mixers.** Mientras corre, el `callback_mode_process` de cada uno es Manual y el Rotoscope llama a `advance(moved_s)` en sus pasos, si el mixer está `active` y puede procesar (un árbol que el juego apagó queda quieto). Apagado (`enabled`), fuera del árbol o liberado, cada uno recupera el modo que tenía (Idle, Physics). Un mixer lo lleva un solo Rotoscope a la vez: un segundo lo deja y avisa.
- **Un AnimationTree vuelve a empezar** cuando Godot cambia su modo de callback: su máquina de estados vuelve al principio. Así que para ir suave un rato mientras se juega (una cinemática, un momento en cámara lenta), poné `beat` en null (un paso por frame) en vez de `enabled = false`. Cambiar `mixers`, `skeletons` o `held` mientras corre deja tranquilo lo que sigue en ellos.
- **Qué encuentra.** Con `mixers` vacío, cada AnimationMixer bajo su padre, pero no los que están bajo el padre de otro Rotoscope (una escena de personaje con su propio Rotoscope conserva el suyo). Con `skeletons` vacío, cada Skeleton3D bajo su padre que tiene un `SkeletonModifier3D`. Un mixer o un esqueleto que se agrega ahí después (un arma, una parte que aparece) también lo encuentra. Un Rotoscope que pasa a otro padre toma lo que hay bajo el nuevo.
- **Esqueletos.** Su `modifier_callback_mode_process` también es Manual y hacen `advance(moved_s)` en los pasos, después de los mixers: un look-at, un IK o spring bones se mueven a pasos sobre la pose a pasos, por el tiempo de un paso entero de una vez. Godot también corre los modificadores, sin tiempo, cada vez que cambia la pose de un hueso: si el código o un mixer que el Rotoscope no lleva a pasos escriben huesos en cada frame, un IK o un look-at los siguen en cada frame.
- **Nodos en `held`.** Cada uno sale del movimiento de su padre (`top_level`, interpolación de física apagada) y, en cada paso, vuelve a donde estaba bajo su padre; con la interpolación de física prendida, a donde se dibuja el padre. Apagado, vuelve a estar bajo su padre como antes. Un Node3D bajo un Node3D, o un Node2D bajo un Node2D. Mientras lo sostiene es `top_level`: una pista de animación o el código que escriben su propio transform escriben coordenadas globales.
- **Root motion.** En cada paso, el primer mixer con un `root_motion_track` gira `root_motion_body` como giró la raíz y lo mueve como se movió, antes de los esqueletos y de los nodos en `held`: la raíz conserva su lugar bajo el cuerpo, y el cuerpo recorre el camino propio del clip. Godot da la rotación de la raíz como está en las claves, con su rotación de reposo adentro, y su movimiento en los ejes del padre de la raíz; dos ajustes dicen cómo leerlos:
  - `root_motion_rest`: **Rest** (por defecto) mide el giro desde la rotación en la que está la raíz, que el root motion no toca: la pose de un hueso (su reposo, salvo que el código lo haya posado) o la rotación propia de un nodo. La tienen los rigs exportados de un programa 3D y los hechos en Godot, también un hueso raíz girado en reposo. **None** toma las claves como el movimiento solo.
  - `root_motion_axes`: **Parent** (por defecto) lee el movimiento en los ejes del esqueleto de la raíz (o de su hueso padre, o de su nodo padre), girados, escalados o espejados bajo el cuerpo como estén. El cuerpo tiene que estar arriba de la raíz, como cuando el modelo está bajo él; un aviso dice cuando no lo está, o cuando no se encuentra el nodo de la pista. **Body** lo lee en los ejes propios del cuerpo.
  - None y Body juntos son la cuenta de la documentación de Godot: va bien para una raíz con claves sin rotación de reposo que solo gira alrededor del arriba del cuerpo, y en otro caso la saca de su camino (gatear hacia adelante sale como trepar).
  - `root_motion_mover`: un Callable que recibe en cada paso el cuerpo, su giro (en sus propios ejes) y su movimiento (en el mundo), para moverlo a la manera del juego (un cuerpo que choca). Necesita `root_motion_body`. El movimiento va por los ejes como quedan una vez que el cuerpo giró, así que aplicá el giro tal como llega. Si se libera su objeto, el cuerpo ya no se mueve y un aviso lo dice.
  - También lee el `root_motion_local` del mixer. Prendelo para un AnimationTree que mezcla clips con claves giradas entre sí, o para un clip en loop que gira: sin él, el movimiento mezclado de Godot sale corto (dos clips a 90°, mitad y mitad: 0,71 de la velocidad) y un loop que gira se corre un poco en cada vuelta. Godot pierde el root motion del avance que cruza el final de un clip que no se repite; a pasos, eso puede ser la caminata de un paso entero.
- **Orden.** Da los pasos en su propio `_process`. La física corre antes en cada frame, así que un cuerpo movido en `_physics_process` se alcanza en el mismo frame; el código que mueve en `_process` al padre de un nodo en `held` tiene que correr antes (un `process_priority` más bajo que el del Rotoscope). Los Tweens corren después de todos los `_process`: al padre de un nodo en `held` movido por un Tween se lo alcanza un frame tarde, salvo que el Tween corra en la física (`set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)`).
- **En el editor** no toma nada hasta **Preview in steps**: entonces lo que reproduce el panel Animación en un AnimationPlayer se mueve a pasos, con los modificadores de los esqueletos (ni `held` ni el root motion). Un AnimationTree se ve suave: el editor lo reproduce con un player propio. Antes de guardar le devuelve a cada mixer su modo y los vuelve a tomar después; apagado, devuelve todo. No se guarda nada de la vista previa; apagala antes de duplicar un mixer o de guardar como escena una rama con uno, que copiarían su modo Manual.

## El ritmo (`RotoBeat`)

| | Qué hace | en unos | en dos | en tres | dibujado a mano | stop motion |
|---|---|---|---|---|---|---|
| `fps` | Pasos por segundo | 24 | 24 | 24 | 10 | 12 |
| `holds` | PATTERN (por turno) o RANDOM (al azar) | PATTERN | PATTERN | PATTERN | RANDOM | RANDOM |
| `pattern` | Pasos que dura cada pose, por turno | 1 | 2 | 3 | — | — |
| `hold_chance`, `max_hold` | La probabilidad de un paso más, el máximo | — | — | — | 0.35, 2 | 0.2, 2 |
| `jitter` | Cada paso hasta esta parte de su duración antes o después | 0 | 0 | 0 | 0 | 0.15 |
| | Poses por segundo en promedio | 24 | 12 | 8 | 7.4 | 10 |

Por defecto es en dos. Un cambio se ve desde la pose siguiente, también mientras corre; el inspector muestra solo los campos de las duraciones que usa. Muchos Rotoscopes pueden compartir un ritmo: para cambiar el de un solo personaje, hacelo único (el menú del ritmo → **Make Unique**) o guardá una copia. En código, `beat.poses_per_second()`, `average_hold()` e `is_random()`.

## API

### `Rotoscope` (Node)

| | |
|---|---|
| `enabled: bool` | Apagado: todo se mueve en cada frame, como sin él (cada mixer y esqueleto con su modo, los nodos en `held` bajo su padre) |
| `beat: RotoBeat` | El ritmo (por defecto: en dos). Null: un paso por frame |
| `mixers: Array[AnimationMixer]` | Las animaciones que lleva a pasos; vacío: todas las que hay bajo su padre (no bajo el padre de otro Rotoscope) |
| `skeletons: Array[Skeleton3D]` | Los esqueletos cuyos modificadores lleva a pasos; vacío: cada uno con un `SkeletonModifier3D` bajo su padre |
| `held: Array[Node]` | Visuales que guardan su lugar entre pasos (Node3D o Node2D) |
| `root_motion_body: Node3D` | Lo mueve el root motion del primer mixer con un `root_motion_track`; vacío: el root motion es del juego |
| `root_motion_rest: RootRest` | `REST` (por defecto: medido desde la rotación en la que está la raíz) o `NONE` (sus claves solas) |
| `root_motion_axes: RootAxes` | `PARENT` (por defecto: el esqueleto o el nodo padre de la raíz, como está bajo el cuerpo) o `BODY` (los del cuerpo) |
| `root_motion_mover: Callable` | `func(body, turn: Quaternion, motion: Vector3)` en cada paso, en vez de que el Rotoscope gire (en los ejes del cuerpo) y mueva (en el mundo) el cuerpo; necesita `root_motion_body` |
| `rng_seed: int`, `rng: RandomNumberGenerator` | Su propio azar desde `rng_seed` (0: una semilla propia en cada corrida), o el del juego en `rng` (entonces `rng_seed` no lo toca; null: otra vez el propio) |
| `clock: RotoClock` | El núcleo: `moved_s`, `since_step_s`, `steps_taken`, `upcoming_holds_s()`, `restart()` (el próximo frame da un paso, con el tiempo conservado). Leelo; los pasos, con el `step()` del nodo |
| `signal stepped(moved_s)` | Un paso: todo avanzó `moved_s` |
| `step()` | Un paso ya (mientras corre); el siguiente, una duración entera después |
| `found_mixers()`, `found_skeletons()` | Lo que lleva a pasos (las listas, o lo que encuentra) |
| `is_stepping() -> bool` | En un árbol, prendido y corriendo (o en vista previa) |
| `static stepper_of(node) -> Rotoscope` | El Rotoscope que lleva ahora a pasos un mixer o un esqueleto, o null |
| `preview_in_editor: bool` | Solo en el editor: **Preview in steps** (no se guarda) |
| Editor | La tira de las poses de los próximos dos segundos y lo que lleva a pasos (en el inspector); **Another take** para un ritmo al azar; avisos: sin ritmo, nada que llevar a pasos, un nodo en `held` que no puede sostener, un cuerpo sin root motion track, un root motion track cuyo nodo no se encuentra, un cuerpo que no está arriba de la raíz |

### `RotoBeat` (Resource)

`fps`, `holds` (`Holds.RANDOM`, `Holds.PATTERN`), `hold_chance`, `max_hold`, `pattern`, `jitter`; `average_hold()`, `poses_per_second()`, `is_random()`.

### `RotoClock` (RefCounted)

`RotoClock.new(beat, rng)`; `beat`, `rng`, `moved_s`, `since_step_s`, `steps_taken`; `tick(delta) -> bool` (true cuando cae un paso: avanzá `moved_s`), `step() -> float` (un paso ya), `restart()` (el próximo tick da un paso; el tiempo desde el último paso se conserva), `next_hold() -> int` (avanza el patrón, sortea al azar), `upcoming_holds_s(count, rng = null) -> PackedFloat32Array` (los segundos de las próximas poses, sin avanzar). Un ritmo que sortea números necesita `rng`; sin uno dura 1 paso, sin jitter, y lo dice una vez. Constante `EARLY_S`.

## Querés → escribís

| Querés | Escribís |
|---|---|
| Un personaje a pasos, el resto suave | Un `Rotoscope` al lado de su AnimationPlayer |
| Animación en dos (en tres) | `beat = presets/on_twos.tres` (`on_threes.tres`) |
| Despareja, hecha a mano | `presets/hand_drawn.tres` o `stop_motion.tres`, o `jitter` |
| Un ritmo propio | `pattern = [2, 2, 1, 3]`, o RANDOM con `hold_chance` |
| Varios personajes con un ritmo | Un Rotoscope arriba de todos (o cada uno listado en `mixers`) |
| Cada personaje con su ritmo | Un Rotoscope por personaje, cada uno con su ritmo |
| La cabeza que gira hacia el jugador, también a pasos | El `LookAtModifier3D` en su esqueleto: lo encuentra con el esqueleto |
| Una malla bajo un cuerpo que mueve la física | `held = [Model]` |
| Una caminata por root motion | `root_motion_track` en el mixer, `root_motion_body = el cuerpo` |
| Root motion con colisiones | `root_motion_mover = func(body, turn, motion): body.quaternion *= turn; body.move_and_collide(motion)` |
| Root motion con claves como las espera la documentación de Godot (sin rotación de reposo, un giro solo alrededor del arriba del cuerpo) | `root_motion_rest = NONE`, `root_motion_axes = BODY` |
| Root motion de una mezcla de clips, o de un clip en loop que gira | `root_motion_local = true` en el mixer |
| Un material, una luz o partículas en los mismos pasos | `stepped.connect(...)` y avanzalos `moved_s` |
| El tiempo de un shader a pasos, sin Rotoscope | `RotoClock.new(beat, rng)`; `if clock.tick(delta): time += clock.moved_s` |
| Acción más rápida en unos, más lenta en dos | Cambiá `beat` en el juego (en unos mientras ataca) |
| Suave por un rato (una cinemática) | `beat = null`, después el ritmo de vuelta |
| Los mismos pasos en cada corrida | `rng_seed`, o el `rng` de la partida |

## Consejos

- **Los sonidos y las pistas de métodos** suenan en los pasos, hasta una duración tarde (a 12 poses por segundo, menos de un doceavo de segundo). Un sonido que tiene que caer en el frame va en un mixer que el Rotoscope no lleva a pasos.
- **Partículas y sprites.** Un `AnimatedSprite2D`/`3D` ya dibuja por poses (la velocidad de sus SpriteFrames); un `GPUParticles` consigue un ritmo parejo con su propio `fixed_fps` e `interpolate` apagado. Para los mismos pasos exactos, movelos desde `stepped`.
- **Animá suave.** Poné claves como siempre: llevar a pasos una animación suave da poses limpias. Una animación con claves en dos llevada a pasos en dos puede caer entre sus claves.
- **La cámara sigue suave.** Una cámara a pasos parece un frame rate roto, no animación.
- **Pausa.** El Rotoscope sigue su `process_mode`: en pausa, sus mixers también se frenan. Un mixer que tiene que correr en pausa no es uno para llevar a pasos. Un AnimationPlayer en pausa con `pause()` (o detenido) queda quieto, como lo deja Godot.
- **Red.** Los pasos son solo cómo se ve: cada cliente da los suyos. El estado del juego (posiciones, el tiempo de una animación) queda donde lo guarda el juego.
- **Un servidor dedicado** no dibuja nada: dejá ahí el Rotoscope apagado (`enabled = false`) y las animaciones corren como siempre.

## Tests

```bash
godot --headless --path rotokit_lab --import
godot --headless --path rotokit_lab --script res://addons/roto_kit/tests/roto_test_runner.gd
```

`ROTOKIT TESTS PASS (55)`. En el editor de verdad: `godot --headless --editor --path rotokit_lab -- --rotokit-editor-check` (`ROTOKIT EDITOR CHECK PASS (44)`). Con ventana: `godot --path rotokit_lab --script res://probe/steps.gd -- <carpeta>` mira la imagen del ejemplo durante dos segundos (el títere cambia solo en sus pasos, el molino en cada frame).
