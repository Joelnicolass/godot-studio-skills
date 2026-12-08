# Cambios de RotoKit

## 0.1.1

- Arreglado el root motion de una raíz girada en reposo, como la tiene la mayoría de los rigs exportados de un programa 3D: el cuerpo recorría el camino del clip girado (gatear hacia adelante salía como trepar). Ahora el giro y el movimiento se leen relativos a la rotación en la que está la raíz (la pose de un hueso, la rotación propia de un nodo) y en los ejes de su padre (un esqueleto, un hueso padre o un nodo padre, girado, escalado o espejado bajo el cuerpo como esté), así el cuerpo recorre el camino propio del clip: revisado contra el clip reproducido como está en las claves, a menos de 1 mm y 0,1°, en rigs inclinados, escalados, espejados, bajo un hueso posado, con una raíz Node3D o con el nodo Skeleton3D mismo como raíz.
- `root_motion_rest` (`REST`, `NONE`) y `root_motion_axes` (`PARENT`, `BODY`) eligen cómo; `NONE` con `BODY` es la cuenta de la documentación de Godot, para una raíz que solo gira alrededor del arriba del cuerpo.
- Una raíz Node3D con una rotación propia que el clip no tiene en sus claves ahora camina girada por ella (0.1.0 la dejaba afuera); `root_motion_rest = NONE` la lee como antes.
- `root_motion_mover`: un Callable que recibe el cuerpo, su giro y su movimiento en cada paso, para moverlo a la manera del juego (un cuerpo que choca). Si se libera su objeto, el cuerpo no se mueve y un aviso lo dice.
- Avisos nuevos: un root motion track cuyo nodo no se encuentra, un cuerpo que no está arriba de la raíz.
- El README recomienda `root_motion_local` para mezclas y para clips en loop que giran.
- Un AnimationPlayer en pausa (`pause()`, detenido, o al final de su animación) queda quieto, como lo deja Godot: 0.1.0 lo seguía moviendo en sus pasos, así que un personaje al que le decían que parara seguía gateando en el lugar.
- Apareció cuando el lab de la pradera pasó su muñeca al kit. 55 tests; el chequeo del editor también ve los dos ajustes nuevos (44).

## 0.1.0

Primera versión:

- `Rotoscope` (Node): movimiento a pasos, el resto de la imagen suave. Toma los AnimationPlayer y AnimationTree bajo su padre (o los de `mixers`), pone su process callback en Manual y llama a `advance()` solo en sus pasos, por todo el tiempo que pasó desde el paso anterior, así cada animación mantiene su velocidad. Un mixer que no está `active` o no puede procesar queda quieto; los mixers y los esqueletos que se agregan después bajo el padre también los encuentra.
  - `skeletons`: los modificadores de un Skeleton3D (IK, look-at, spring bones) dan sus pasos después de los mixers, por el mismo tiempo; con la lista vacía, cada Skeleton3D con un modificador bajo su padre.
  - `held`: los visuales que mueven el código o la física (un Node3D bajo un Node3D, un Node2D bajo un Node2D) guardan su lugar entre pasos y alcanzan a su padre en cada paso; la interpolación de física, apagada mientras los sostiene.
  - `root_motion_body`: lo mueve el root motion del primer mixer con un `root_motion_track`, en los pasos, como lo hace la documentación de Godot (gira, después se mueve por sus ejes ya girados; respeta `root_motion_local`).
  - `stepped(moved_s)`, `step()`, `found_mixers()`, `found_skeletons()`, `is_stepping()`, `stepper_of(node)`, `clock` (el núcleo).
  - Apagado (`enabled`), fuera del árbol o liberado, cada mixer y esqueleto recupera su modo y cada nodo en `held` vuelve a estar bajo su padre. Un mixer lo lleva un solo Rotoscope a la vez; en los nodos del juego no escribe nada más que sus modos.
  - `rng_seed` (0: una semilla propia, distinta en cada nodo) o el `rng` del juego.
  - Editor: las poses de los próximos dos segundos dibujadas en el inspector, lo que lleva a pasos, **Another take** para un ritmo al azar, **Preview in steps** (lo que reproduce el panel Animación en un AnimationPlayer se mueve a pasos; cada mixer recupera su modo antes de guardar y al apagarlo), avisos (sin ritmo, nada que llevar a pasos, un nodo que no puede sostener, un cuerpo sin root motion track).
- `RotoBeat` (Resource): `fps`, cuánto dura cada pose (`holds`: con un `pattern` por turno, o al azar con `hold_chance` y `max_hold`) y `jitter`; en dos por defecto. Presets `on_ones`, `on_twos`, `on_threes`, `hand_drawn` y `stop_motion`.
- `RotoClock` (RefCounted): cuándo caen los pasos, como datos puros (`tick()`, `step()`, `restart()`, `upcoming_holds_s()`). Lo que un frame se pasa queda para la pose siguiente, así que en dos a 60 frames por segundo parejos cada pose dura 5 frames; un frame más largo que una duración es un solo paso. `restart()` conserva el tiempo desde el último paso.
- Ejemplo `examples/minimal` (un títere y una bola a pasos, un molino suave), `rotokit_lab` con sus tests, un chequeo del editor y una sonda con ventana. Probado con ventana en Compatibility, Forward+ y Mobile, y en un build web (WebGL 2).
