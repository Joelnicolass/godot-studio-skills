# Cambios de FilterKit

## 0.9.0

- **`ScreenWarp3D.fray`**: cuán desparejo es el borde de lo que se deforma. En 0 es un anillo parejo, como hasta ahora; de ahí para arriba lo cruzan olas del tamaño de la cosa, que lo muerden de un lado y dejan otro quieto, y ya no se lee un círculo. Cada nodo tiene sus propias olas: dos antorchas no se mueven iguales.
- **`warp_full`**, en el grupo **Warp** del estilo: un `ScreenWarp3D` que en la pantalla se ve más chico que eso, por chico o por lejano, tiene el empuje, las vetas y los remolinos igual de más chicos. En 0 miden siempre lo mismo, así que de lejos la deformación es más grande que la cosa y se lee como un disco.
- `seen_by()` acepta un tercer parámetro, `frays`, donde deja lo que el shader recibe de cada uno.
- `examples/warp/`: las brasas tienen el borde desparejo.
- **Tests:** 55. `filterkit_lab`: el chequeo de píxeles y el del editor miran también el borde.

Qué actualizar: nada, los dos vienen en 0. Para algo que se ve de lejos, probá `fray` cerca de 0.9 y `warp_full` cerca de 60.

## 0.8.0

- **La imagen entera a la deriva**, en el `ScreenFilter`: `adrift` la deforma toda, en olas que van y vienen, sin nada en la escena que lo haga (un sueño, un golpe en la cabeza, un mundo que cambia). Usa el empuje, las vetas y los colores del grupo **Warp** del estilo, y pasa de 1. Con un estilo que no deforma no hace nada, y el filtro avisa.
- **`echoes`**, al lado: la imagen se ve otra vez encima de sí misma, un poco más grande y con los colores separados, por partes, como dos fotos en una. No toma nada del estilo: anda con cualquiera, también con uno que no cambia nada, y sus colores se ven en blanco y negro.
- Los dos solo cambian un número del shader, así que se animan con un tween, y en 0 no cuestan nada. En cámara lenta siguen en segundos reales, como lo que hierve alrededor del círculo, y respetan el lugar que ese círculo guarda (`spot_keep_center`).
- `examples/warp/`: 3 es un mareo, la imagen entera a la deriva que se calma sola.
- **Tests:** 53. `filterkit_lab`: el chequeo de píxeles y el del editor miran también los dos.

Qué actualizar: nada. Los 22 estilos se ven igual.

## 0.7.0

- **`spot_reach`**, en el `ScreenFilter`: hasta dónde hierve el aire afuera del círculo, en radios (1; en 0 no hierve). Antes salía de `spot_soft` y de `spot_stir`, así que un borde ancho hervía siempre lejos; ahora puede arrancar pegado al borde y crecer con una carga.
- **Lo que hierve va en lenguas** que se mueven alrededor del círculo: algunas se quedan cortas y otras llegan casi al doble de `spot_reach`.
- **Mientras el círculo hierve, el aire va en segundos reales**, como el obturador: en cámara lenta ya no se congela. Con `spot_stir` de más de 1 también hierve más rápido. Las dos cosas valen para todo el aire de ese filtro, también el de los `ScreenWarp3D`; con el círculo apagado, el de ellos sigue yendo con el tiempo del juego.
- `examples/spot/`: con Espacio, el aire también llega más lejos.
- **Tests:** 50. `filterkit_lab`: el chequeo de píxeles mira también el alcance.

Qué actualizar: si usabas `spot_warp`, elegí `spot_reach`; lo de antes era `spot_soft * (0.7 + spot_stir)`. `spot_soft` ahora solo dice qué tan ancho es el borde de lo oscuro y lo borroso.

## 0.6.0

- **Mirar por un círculo**: una mira, una linterna, una cámara que busca algo. Adentro la imagen queda como es; afuera se oscurece, se desenfoca y el aire hierve. Dónde y cuánto lo dice el `ScreenFilter`: `spot_strength` (0 apagado), `spot_center`, `spot_radius` y `spot_stir` (cuánto hierve, para que crezca con una carga). Los cuatro se pueden mover en cada frame: solo cambian números del shader. Cómo se ve va en el grupo **Spot** de `FilterStyle`, apagado en 0: `spot_dim`, `spot_blur`, `spot_soft`, `spot_warp` (con el empuje, las vetas y los colores del grupo Warp), y `spot_keep_center` y `spot_keep_radius`, un segundo lugar que se respeta, para lo que se tiene en las manos. `spots()` dice si un estilo lo hace. Si el estilo solo tiene ese grupo, con el círculo apagado el filtro no cuesta nada; el filtro avisa si está prendido y el estilo no cambia nada afuera.
- Ejemplo nuevo: `examples/spot/spot.tscn`.
- **`ScreenWarp3D.strength` pasa de 1**: empuja y barre la imagen esa cantidad de veces más lejos. Antes se cortaba en 1.
- **Los colores de la deformación** (`warp_fringe`) se abren solo a lo largo de la veta: donde la lente desenfoca más de lo que se barre, ya no tiñen el desenfoque.
- **Tests:** 49. `filterkit_lab`: el chequeo de píxeles y el del editor miran también el círculo.

Qué actualizar: si un tween o una cuenta le daba a `strength` más de 1 y contaba con el corte, ponele un `minf(…, 1.0)`.

## 0.5.0

- **La imagen que se deforma alrededor de algo**: aire caliente sobre un fuego, un portal, una criatura que no tendría que estar ahí. Un nodo nuevo, `ScreenWarp3D` (`radius`, `strength`), en el medio de la cosa; el `ScreenFilter` de ese viewport lo dibuja solo. Cómo se ve va en el grupo **Warp** de `FilterStyle`, apagado en 0: `warp_bend` (cuánto empuja la imagen), `warp_smear` (vetas curvas), `warp_fringe` (las vetas se abren en colores, también en blanco y negro), `warp_reach`, `warp_calm` (cuánto se respeta lo de adentro), `warp_size` y `warp_speed`. Hasta 8 a la vez, entre los que llegan a la pantalla; juntos hacen un solo contorno.
- **En el editor**: la deformación se ve, quieta, en las vistas 3D; el tamaño del nodo son tres círculos con una manija, y el nodo avisa si ningún filtro de la escena deforma. `warps()` en `FilterStyle` dice si un estilo lo hace.
- Ejemplo nuevo: `examples/warp/warp.tscn`.
- **Tests:** 46. `filterkit_lab`: el chequeo de píxeles y el del editor miran también la deformación.

Qué actualizar: nada. Los 22 estilos se ven igual.

## 0.4.0

- **Una LUT**, en `FilterStyle`: `lut_picture` (una tira PNG de 1024 × 32, o de otro tamaño tan ancha como su alto al cuadrado) y `lut_strength`. Va después de la corrección de color y antes de la paleta. `luts/neutral.png` es la que no cambia nada, para arrancar. `lut_size()` dice de cuántos pasos es, y el nodo avisa si la imagen no tiene esa forma.
- **`lens_fringe` se ve también en blanco y negro.** `mono` le sacaba el color a las franjas junto con el de la imagen; ahora cada color se corrige en su lugar. En los bordes borrosos, el rojo y el azul quedan tan separados como donde la imagen es nítida.
- `lens_fringe` llega a 32 px en el inspector.
- **Tests:** 37. `filterkit_lab`: el chequeo de píxeles mira también la LUT y los bordes de color en blanco y negro.

Qué actualizar: un estilo con `lens_fringe` y `mono` pasa a mostrar los bordes de color; bajá `lens_fringe` si es mucho.

## 0.3.0

- **Los bordes de una lente chica**, en `FilterStyle`, apagados en 0: `lens_blur` (la imagen se ablanda hacia las esquinas, como lo que una lente barata no llega a enfocar) y `lens_sharp` (hasta dónde queda nítida); con `lens_fringe`, lo borroso toma los colores de los bordes. `lens_barrel`: las esquinas negras y redondas del tubo de la lente.
- El obturador y los bordes borrosos se leen en una sola vuelta: con los dos prendidos no se suman las lecturas.
- **Arreglo:** un `grain_size` que no daba píxeles enteros de pantalla (1.5 a 1080 líneas) dibujaba una cuadrícula sobre el grano. Ahora se redondea.
- **Arreglo:** con `pixel_size`, el barrido del obturador ensuciaba los píxeles grandes; cada uno vuelve a ser de un solo color.
- `filterkit_lab`: el chequeo de píxeles mira también los bordes borrosos, el tubo y los píxeles grandes debajo de la lente y el obturador.

Qué actualizar: nada. Un `grain_size` con decimales puede verse un poco más fino o más grueso.

## 0.2.0

- **Lo que le hace a la imagen una cámara de verdad**, en `FilterStyle`, cada etapa apagada en 0 como las demás: `lens_curve` (una lente ancha sin esquinas negras) y `lens_fringe` (aberración que es cero en el centro); `shutter_open` (la imagen se barre al girar) y `shutter_roll` (el sensor lee de arriba a abajo: lo vertical se inclina), en segundos; `compression_strength` y `compression_size` (bloques y detalle perdido en lo oscuro).
- `grain_shadows`: el grano más fuerte en lo oscuro, como el sensor de una cámara de noche. En 0, el grano de película de siempre.
- `mono_keep`, `mono_keep_color`, `mono_keep_range`: con `mono`, un tono que conserva su color.
- `FilterStyle.lens_fov(fov, aspect)`: cuánto abrir la cámara para ver lo mismo a través de la lente.
- `ScreenFilter` sigue solo el giro de la `Camera3D` de su viewport cuando el obturador está prendido (`picture_turn()`, static, es la cuenta). Quieto en el editor y en la pausa.
- El costo medido en una GPU, en el README.
- **Tests:** 36. `filterkit_lab`: el chequeo de píxeles mira también la lente, el obturador, la compresión y el tono que se salva.

Qué actualizar: nada. Los 22 estilos se ven igual.

## 0.1.1

- Cargar una paleta `.gpl` usa `Color.from_rgba8` en lugar de `Color8`, que Godot marca como obsoleto. Los mismos colores.

Qué actualizar: nada.

## 0.1.0

- **`ScreenFilter`** (Node): vuelve a dibujar la imagen terminada en un estilo, en una sola pasada a pantalla completa sobre una capa de canvas propia (`layer`, −1: encima de la imagen 3D y de las capas de debajo, debajo del HUD), en Compatibility (WebGL 2), Forward+ y Mobile. `amount` lo mezcla con la imagen sobre los valores de la pantalla (un tween cambia solo ese número), `enabled` lo esconde; `overrides` (y `set_override()`, `clear_override()`) ponen valores sobre todos los estilos sin cambiar su archivo, desde código tipado o no. Se ve en la vista 2D del editor y en las cuatro vistas 3D (`preview_in_editor`), se oculta y no trabaja en cada frame cuando no hay nada que dibujar, lee y escribe una pantalla lineal (HDR 2D en Forward+ y Mobile) como la muestra la pantalla, conserva el alfa de la pantalla (Compatibility) y se encadena con un segundo filtro. Avisos: sin estilo, un override que no es un valor del estilo o tiene el tipo equivocado, una paleta ZONES más corta que una fila, nodos 2D en la capa 0 con `layer` 0 o menos.
- **`FilterStyle`** (Resource): cada etapa apagada en 0, los tamaños en píxeles a 1080 líneas. Píxeles grandes de píxeles enteros de pantalla, una franja de desenfoque, resplandor, un contorno, una corrección de color (exposición, contraste, saturación, gamma, temperatura, tinte, virado partido, un solo color, negros lavados), una paleta de hasta 64 colores (NEAREST en OKLab, BRIGHTNESS como una rampa tramada, ZONES en filas elegidas por zona) o niveles, tramado ordenado (Bayer 4, Bayer 8, ruido), `palette_keep_light`, líneas de televisor de tubo de píxeles enteros de pantalla (curva, líneas de barrido, las columnas del tubo, bordes de color), grano de película y una viñeta. El contorno compara la imagen, no el desenfoque ni el resplandor. El shader no lee `TIME`. Paletas leídas de una imagen, un `.hex`, un `.txt` de paint.net o un `.gpl`.
- 22 estilos en `styles/`: píxeles finos y gruesos, 8 bits (NES), Game Boy, Game Boy Pocket, Game Boy Color, PICO-8, Sweetie 16, Endesga 32, 1 bit clásico y tinta, cálido, frío, verde azulado y naranja, sepia, noir, película, televisor de tubo, maqueta, maqueta pulida, resplandor suave, entintado.
- El plugin agrega **Load palette** a los colores de un estilo (se deshace con Ctrl+Z).
- `examples/minimal/`: una escena chica iluminada debajo de cada estilo, con la ayuda encima sin filtrar.
- `filterkit_lab`: 30 tests; un chequeo de píxeles en cada renderer (sin estilo y con un estilo que no cambia nada devuelve la imagen, también con HDR 2D; los estilos de paleta dibujan solo colores de la paleta; los píxeles grandes son de un solo color; la mitad del amount queda a mitad de camino, también con HDR 2D; los niveles; líneas del tubo de 2 píxeles en una pantalla chica; el contorno igual debajo del resplandor; un SubViewport transparente; dos filtros encadenados; el HUD encima y el 2D de la capa debajo de −1 quedan intactos); un chequeo en el editor (37); una hoja con todos los estilos.

Lo pidió un juego que tenía estos looks propios y vio que la mayoría tapaba la imagen: los estilos de paleta conservan algo de su luminosidad, y un juego de pixel art conserva sus propios píxeles con `pixel_size` 0.
