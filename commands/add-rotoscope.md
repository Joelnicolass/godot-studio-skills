---
description: "Movimiento a pasos, rotoscopiado (addon RotoKit): un Rotoscope reproduce las animaciones suaves de un personaje a unas pocas poses por segundo (en dos, en tres, dibujado a mano, stop motion) mientras el resto de la imagen sigue suave; los modificadores, los visuales sostenidos y el root motion van a pasos con él."
---

Agregá **movimiento a pasos** al **proyecto Godot del juego** con el addon RotoKit:
- un `Rotoscope` al lado del AnimationPlayer o del AnimationTree de cada personaje (o grupo de personajes) que va a pasos, con un ritmo (un preset o uno propio del juego);
- los visuales que mueven el código o la física en `held`, un cuerpo con root motion en `root_motion_body`;
- lo demás del aspecto que se mueve en los pasos, conectado a `stepped`.

Después la persona juega y mira; el agente arma y explica.

**No** es la animación en sí, una cámara, un tope de frames para todo el juego, ni lo que significa la animación para el juego.

Cargar: `godot-roto-kit`, `godot-composition-first`, `godot-animation`.

Si falta `addons/roto_kit/`:

```bash
./install.sh --addon /ABS/GODOT_ROOT roto_kit
```

Habilitá **RotoKit**. Si está cargada `godot-studio-workflow`: orquestador → árbol (este chat si son 1–3 archivos; si no, `studio-tech-lead`) → OK → `studio-developer`. Sin subagente extra.

## 1. Alcance

Si falta, preguntá en un solo lote:

1. Qué personajes o cosas van a pasos, y qué sigue suave (la cámara, el jugador, el resto).
2. La sensación: pareja como cine en dos o en tres, despareja como dibujo a mano o stop motion; cuántas poses por segundo. Una referencia (una película, un juego, un video) ayuda.
3. ¿Posan juntos, o cada uno con su ritmo? ¿Cambia el ritmo (más rápido en un ataque)?
4. Cómo se mueve cada uno: su propio AnimationPlayer o AnimationTree, root motion, un cuerpo que mueven el código o la física, modificadores en su esqueleto (look-at, IK, spring bones).
5. Qué más tiene que moverse en los mismos pasos: un material que hierve, una luz, partículas, sonidos.

## 2. Plan

Mostrá el árbol de archivos antes de tocar el juego (`[+]` nuevo, `[~]` cambia, `[-]` se borra), por ejemplo:

```
[~] project.godot                                  # plugin RotoKit
[~] characters/doll/doll.tscn                      # Rotoscope al lado de su AnimationPlayer; held = [Model]
[+] characters/doll/doll_beat.tres                 # RotoBeat desde presets/hand_drawn.tres, ajustado
[~] characters/doll/doll.gd                        # beat = el ritmo de ataque mientras ataca
[~] characters/doll/doll_material.gd               # pose_time avanzado en stepped
```

Arrancá desde `addons/roto_kit/examples/minimal/minimal.tscn`.

## 3. Implementar

Seguí [godot-roto-kit](../skills/godot-roto-kit/SKILL.md) y `addons/roto_kit/README.md`.

- Un `Rotoscope` al lado del mixer de cada personaje que va a pasos (uno arriba de un grupo que posa junto); un preset en `beat`, o el `.tres` del juego.
- `held` para mallas bajo cuerpos que mueven el código o la física; `root_motion_body` para un cuerpo que sigue el root motion (`root_motion_mover` para uno que choca).
- Las otras cosas del juego que van a pasos, conectadas a `stepped(moved_s)`.
- Decile a la persona cómo revisarlo: seleccionar el Rotoscope, mirar la tira, prender **Preview in steps** y reproducir la animación desde el panel Animación (la de un AnimationPlayer; un AnimationTree se ve suave); después jugar (con una tecla de debug que pase su `beat` a null y de vuelta, si el juego tiene una, para comparar).

## 4. Listo cuando

- Ningún `Rotoscope` muestra avisos, y cada uno nombra lo que lleva a pasos.
- Jugando, los personajes se mueven en poses a su ritmo, mantienen su velocidad, y la cámara y el resto siguen suaves.
- Nada de reglas del juego dentro de `addons/roto_kit`.

## Antipatrones

- Rehacer las claves de las animaciones en dos en vez de un ritmo.
- `Engine.max_fps` para un solo personaje.
- La cámara o la UI a pasos.
- Los números de un ritmo en el código del juego en vez de un `.tres`.
