---
name: godot-roto-kit
description: >-
  Movimiento a pasos, rotoscopiado, en un juego Godot 4 (2D o 3D) con el
  addon RotoKit: un Rotoscope al lado del AnimationPlayer o del
  AnimationTree de un personaje reproduce sus animaciones suaves a unas
  pocas poses por segundo, cada pose sostenida uno o más pasos (en unos, en
  dos, en tres, al azar o con un patrón, con jitter), mientras la cámara y
  el resto de la imagen siguen suaves y cada animación mantiene su
  velocidad. Los modificadores del esqueleto (IK, look-at, spring bones),
  los visuales que mueven el código o la física (held) y el root motion van
  a pasos con él; ritmos como presets (RotoBeat), una tira de las poses y
  una vista previa a pasos en el editor, una señal stepped y un RotoClock
  para llevar a pasos cualquier otra cosa (el tiempo de un shader, una
  luz). Usar cuando el usuario quiere rotoscopia, rotoscopiado, animación
  en dos o en tres, stop motion, animación entrecortada o limitada, un
  aspecto dibujado a mano o tipo Spider-Verse, una criatura de terror que
  se mueve a tirones, un frame rate bajo para un solo personaje, o
  /add-rotoscope. No es la animación en sí, la cámara, un tope de frames
  para todo el juego, ni lo que significa la animación para el juego.
---

# Godot — movimiento a pasos, rotoscopiado (RotoKit)

Addon `addons/roto_kit/` en el proyecto del **juego**. Referencia: `addons/roto_kit/README.md`.

Si el addon no está:

```bash
./install.sh --addon /path/to/godot-project roto_kit
```

Habilitá el plugin **RotoKit** (la tira de poses y **Preview in steps** en el inspector del Rotoscope; `Rotoscope` está en Crear nodo sin él). Pedido acotado: `/add-rotoscope`. Composición: [godot-composition-first](../godot-composition-first/SKILL.md); timing y poses: [godot-animation](../godot-animation/SKILL.md) (principio 9, timing).

## Reglas

- **Solo presentación.** El Rotoscope decide cuándo avanzan las animaciones, nada más: ninguna regla lo lee. Cada cliente da sus propios pasos; en un servidor dedicado, `enabled = false`.
- **Animá suave, llevá a pasos con el kit.** Las animaciones conservan sus claves suaves (Blender, el editor); nunca hornees los pasos en las claves (interpolación Nearest, claves en dos): el ritmo es un solo ajuste, los clips siguen reutilizables y las mezclas, el root motion y los modificadores también van a pasos.
- **Un Rotoscope por ritmo.** Al lado del AnimationPlayer o del AnimationTree del personaje (encuentra cada mixer y cada esqueleto con un modificador bajo su padre). Varios personajes que posan juntos comparten un Rotoscope arriba de ellos; cada personaje con su propio ritmo tiene el suyo.
- **Un ritmo, no números en el código.** Arrancá desde `presets/` (`on_ones`, `on_twos`, `on_threes`, `hand_drawn`, `stop_motion`); un ritmo propio del juego es un `.tres` del juego. Un dueño por número: el ritmo. Si lo comparten muchos, hacelo único antes de cambiar uno.
- **Lo que mueven el código o la física va en `held`.** Una malla bajo un CharacterBody3D, un sprite en un proyectil: alcanzan a su padre solo en los pasos. El código que mueve a su padre en `_process` corre antes que el Rotoscope (un `process_priority` más bajo).
- **Suave por un rato: `beat = null`.** Un paso por frame, para una cinemática o un momento en cámara lenta. No `enabled = false` y de vuelta: Godot hace empezar de nuevo a un AnimationTree cuando cambia su modo de callback.
- **Root motion.** `root_motion_body` para un cuerpo que solo lo sigue; con colisiones, `root_motion_mover` recibe el giro y el movimiento y mueve el cuerpo a la manera del juego. Los valores por defecto sirven para los rigs de un programa 3D y los hechos en Godot (la rotación en la que está la raíz, los ejes de su esqueleto), con el modelo bajo el cuerpo; `root_motion_rest = NONE` y `root_motion_axes = BODY` solo para una raíz con claves como las espera la documentación de Godot. `root_motion_local = true` en el mixer para una mezcla de clips o un clip en loop que gira.
- **El resto en los mismos pasos.** `stepped(moved_s)` para el tiempo de un material, una luz, partículas; `RotoClock` sin nodo para cualquier otra cosa.
- **Los sonidos caen en los pasos.** Las pistas de métodos y de audio suenan hasta una duración tarde; una que tiene que caer en el frame va en un mixer que el Rotoscope no lleva a pasos.
- **Dejá la cámara suave.** Una cámara a pasos se lee como un frame rate bajo, no como animación.
- **Ningún kit depende de otro.** El juego conecta `stepped` o cambia `beat` desde su propio código.

## Árbol

```
Doll (CharacterBody3D, doll.gd)              # se mueve en _physics_process; cambia %Rotoscope.beat cuando ataca
├── Model (el .glb)
│   └── Skeleton3D
│       └── LookAt (LookAtModifier3D)        # gira hacia el jugador, también a pasos
├── AnimationPlayer                           # Crawl, Laugh: claves suaves
└── Rotoscope                                 # beat = presets/hand_drawn.tres; held = [Model]
```

Arrancá desde `addons/roto_kit/examples/minimal/minimal.tscn` (un títere y una bola a pasos, un molino suave).

## Qué va dónde

| Kit | Juego |
|---|---|
| Cuándo caen los pasos (`RotoBeat`, `RotoClock`), avanzar los mixers y los esqueletos, sostener visuales, mover un cuerpo por root motion | Las animaciones y sus claves, qué personajes van a pasos, qué ritmo |
| `stepped(moved_s)`, `step()` | Qué más se mueve en los pasos (materiales, luces, partículas), un paso forzado en un golpe |
| Presets | Sus propios ritmos (`.tres`) |

## Listo cuando

- Ningún `Rotoscope` muestra avisos y su inspector nombra lo que lleva a pasos; **Preview in steps** muestra a pasos en el editor la animación de un AnimationPlayer (un AnimationTree se ve suave).
- Jugando, el personaje se mueve en poses al ritmo elegido, mantiene su velocidad (una caminata recorre lo mismo), y la cámara y el resto siguen suaves.
- Apagado (`enabled = false`), todo vuelve a moverse suave.
- `godot --headless --path rotokit_lab --script res://addons/roto_kit/tests/roto_test_runner.gd` da `ROTOKIT TESTS PASS` (en el repo del kit).

## Antipatrones

- Animaciones con claves rehechas en dos, o interpolación Nearest, para fingir los pasos.
- `Engine.max_fps` o una física lenta para que un personaje se vea entrecortado.
- Un timer en el juego que llama a `advance()` a mano: el ritmo, el tiempo y los modos devueltos son del kit.
- Dos Rotoscopes que listan el mismo mixer (el segundo lo deja y avisa).
- La cámara o la UI a pasos.
