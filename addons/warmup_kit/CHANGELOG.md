# Cambios de WarmupKit

## 0.1.2

- **El destello del ejemplo se ve igual en la web.** `examples/minimal/burst_flash.gdshader` aclara su color en lineal: en Compatibility (el renderer de la web), que toma los colores tal como vienen, el destello salía más oscuro. Forward+ y Mobile dibujan exactamente como antes.

Nada que actualizar en tu proyecto.

## 0.1.1

- **Sin errores por las partículas de una copia.** Una copia prendía sus partículas antes de estar en el árbol, y un CPUParticles3D pide entonces su transformación global: Godot imprimía «Condition "!is_inside_tree()" is true» una vez por copia, decenas de veces por Warmup (lo encontró el runner de Agsy). Ahora las partículas empiezan a emitir cuando la copia entra al árbol.

Nada que actualizar en tu proyecto.

## 0.1.0

Primera versión:

- `Warmup` (Node): dibuja una vez, detrás de una pantalla de carga, lo que un nivel muestra después, así la primera vez que aparece en el juego no hay tirón mientras se compila su shader.
  - Qué: `scenes`, `materials`, `environments` y `scan` (prendido de entrada), que encuentra las escenas, materiales y entornos de los exports de tus scripts, los sigue en tus propios tipos de recurso y en las escenas que nombran, y toma los nodos que arrancan ocultos o sin emitir. Deja afuera los nodos del propio kit y una escena con su propio Warmup (otro nivel).
  - Dónde: las copias 3D frente a la cámara, en una grilla que entra en lo que ve (una cámara propia si el nivel todavía no tiene); cada copia 2D en el canvas del nivel y en una capa debajo de la pantalla; cada entorno en la cámara durante una tanda.
  - Cuánto: `per_batch` a la vez, `frames_per_batch` frames cada tanda, y toda la lista de nuevo mientras una pasada tuvo un frame lento (`max_passes`, 3): un driver puede saltearse el frame que sigue a una compilación larga, y una tanda dibujada ahí nunca compilaba.
  - `progressed(ratio)` y `finished`; `start()` (o `auto_start`), y `start()` otra vez precalienta todo de nuevo. Sigue con el árbol en pausa, y termina en el acto sin pantalla (un servidor dedicado, tests headless).
  - Editor: avisos (nada para precalentar, sin pantalla, un material de cielo o de niebla) y un botón **List what it warms**.
- `WarmupScreen` (CanvasLayer, `warmup_screen.tscn`): una barra y lo que está haciendo. `change_scene(tree, path)` tapa un cambio de escena: primero se dibuja (`frames_before_load`), carga la escena en un hilo, la cambia y se le pasa al Warmup de la escena nueva (o se cierra); `failed(path)` cuando la escena no carga; una segunda llamada mientras hay un cambio en camino devuelve esa pantalla. `show_progress` y `close` para tu propia carga. Para tu look, una escena heredada.
- `WarmupGhost`: una copia de lo que dibuja una escena, un material o un nodo, armada desde la escena guardada (también escenas heredadas y puestas adentro) sin instanciarla. Solo se copian las clases que dibujan, con alfa entero; scripts, física, sonido, video, timers, cámaras y animation players no.
- `WarmupPlan`: la lista de qué precalentar, cada cosa una vez, entregada por tandas. Un nodo oculto que el nivel libera antes de su turno se saltea (cuenta como dado), así un nivel que libera nodos mientras precalienta no corta la carga.
- Ejemplo `examples/minimal` (un menú y un nivel con una ráfaga), `warmupkit_lab` con sus tests, un chequeo en el editor y `run/stutter.sh`, que mide el tirón con ventana: en Compatibility 225–334 ms sin precalentar y 3–8 ms precalentado (un frame en reposo); en Forward+, ninguna pipeline compilada durante el juego una vez precalentado.
