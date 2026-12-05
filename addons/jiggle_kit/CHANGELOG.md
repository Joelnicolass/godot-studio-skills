# Cambios de JiggleKit

## 0.1.0

Primera versión:

- `Jiggle3D` (Node3D): hace blandas las mallas. Una grilla de partículas (`particles_per_axis`, 3 × 3 × 3 por defecto, hasta 64) sobre la caja de las mallas; cada una persigue su lugar con un resorte y tira de sus vecinas. El lado sostenido (`held_side`: abajo, arriba, atrás, adelante, izquierda o derecha) queda quieto, el resto es más blando y su punta lo más blanda; la gravedad y el arrastre del aire pesan más cuanto más lejos del lado sostenido; `max_offset_m` le pone un tope.
  - Pasos fijos de 1 / `step_hz` (más cuando un tirón firme entre vecinas los necesita, hasta `max_steps_per_frame` por frame), y lo que sobra de un frame pasa al siguiente: el mismo movimiento da lo mismo a 30, 60, 144 o 240 fps. El resorte propio de cada partícula se resuelve de forma implícita, así que es estable con cualquier firmeza; la amortiguación entre vecinas no frena un giro rígido.
  - `push(velocity, at, reach)` (justo después de `reset()`, espera al paso siguiente), `reset()`, `rebuild()`, `lattice` (el núcleo).
  - Oculto (o con todas sus mallas ocultas), no da pasos; quieto, duerme hasta que algo se mueve; de vuelta en un árbol, arranca en reposo; con escala cero, espera a tener tamaño.
  - Cada Jiggle3D dobla su propia copia de cada material con el shader de jiggle, y de sus materiales `next_pass` con él; `own_material(mesh)` le da esa copia al juego. Los otros materiales quedan como están. El margen de culling de las mallas crece lo que el tope y vuelve cuando suelta una malla, que entonces se dibuja como se modeló.
  - Editor: la grilla dibujada en la vista 3D (la capa sostenida en naranja), avisos (una malla sin el shader, una malla con esqueleto, una doblada por dos Jiggle3D, mallas planas, una escala despareja, una forma demasiado firme para seguirle el paso, demasiadas partículas) y un botón **Wobble** que la sacude unos segundos sin guardar nada.
- `JiggleSphere3D` (Node3D): una bola donde nunca entra (una cabeza bajo un sombrero); una parte que descansa adentro puede quedar tan adentro como descansa. **Fit to parent mesh**.
- `JiggleProfile` (Resource): los números (los de por defecto son un sombrero), y los presets `hat`, `jelly`, `ear` y `belly`.
- `JiggleLattice` (RefCounted): la matemática, datos puros.
- `jiggle.gdshaderinc` (`jiggle_bend()`: el doblez trilineal, sus normales y tangentes, las esferas por vértice) y `jiggle_standard.gdshader`.
- Ejemplo `examples/minimal` (un caminante con sombrero y orejas que cuelgan, una gelatina), `jigglekit_lab` con sus tests, un chequeo del editor y una sonda de capturas. Probado en Compatibility, Forward+ y Mobile con ventana, y en un build web (WebGL 2).
