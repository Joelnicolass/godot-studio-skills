# Cambios de RotoKit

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
