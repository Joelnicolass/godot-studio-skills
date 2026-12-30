# <img src="icons/ground_kit.svg" width="32" height="32" alt=""> GroundKit

Un suelo que cede: barro, nieve, arena, hojarasca o lo que quieras. Las huellas lo hunden de verdad, los terrones mueven la malla y el agua se junta en lo bajo. Cada material dice cuánto se hunde, si levanta borde y si guarda la forma.

GroundKit **no tiene** reglas de juego, red ni autoload.

Es para **Forward+**. En Mobile también se ve. En Compatibility (la web) no: el suelo no se dibuja, y el nodo lo avisa en el editor.

## Instalar

```bash
./install.sh --addon /path/to/godot-project ground_kit
```

No hay nada que configurar.

## Con un nodo

1. Agregá un `SoftGround3D` a tu escena y poné en `layers` una capa: `layers/mud.tres`, `layers/sand.tres` o `layers/snow.tres`.
2. Agregá un `GroundSteps3D` a tu personaje, a la altura de los pies, y elegí en `mark` qué pisa: `marks/boot.tres`, `marks/bare_foot.tres` o `marks/round.tres`.

Caminá: quedan las huellas.

## Con una función

Todo lo demás que apoye en el suelo deja su marca con `press`:

```gdscript
ground.press(preload("res://addons/ground_kit/marks/round.tres"), barrel.global_position)
ground.press(paw, where, angle, 1.5)  # girada, y una vez y media más honda
ground.height_at(where)               # dónde está el suelo
```

Y el terreno sale de dos imágenes:

```gdscript
ground.set_shape(heights, cover, Rect2(-50, -50, 100, 100))
```

`heights` tiene metros en el rojo (`FORMAT_RF`). En `cover`, rojo, verde, azul y alfa dicen cuánto hay de cada capa.

`examples/surfaces/surfaces.tscn` (F6): barro, arena y nieve, con dos que caminan. Un clic deja una marca redonda.

## Tu propia capa

Un `GroundLayer` es un recurso: tres texturas y unos números.

| Para que sea | `softness` | `rim` | `holds_shape` | `wetness` | `pressed_tint` |
| --- | --- | --- | --- | --- | --- |
| Barro | 1 | 1,2 | 1 | 0,8 | oscuro |
| Nieve | 2,6 | 0,5 | 0,8 | 0 | celeste |
| Arena seca | 1,3 | 1,4 | 0,25 | 0 | casi igual |
| Roca | 0 | – | – | 0 | – |

`lumps_m` es el alto de los terrones. También tuercen los bordes entre capas y los taludes: si algo se ve recto o cuadrado, subilo.

Con un material escaneado, esta herramienta arma las tres texturas al tamaño que quieras:

```bash
godot --headless --path <project> --script res://addons/ground_kit/tools/pack_layer.gd -- --out=res://mud --size=2048 --color=… --normal=… --height=… --roughness=… --ao=…
```

Importalas comprimidas para la GPU (*VRAM Compressed*) y con mipmaps.

## Tu propia marca

Un `GroundMark` es una imagen vista desde arriba, con el frente hacia arriba: gris medio es el ras del suelo, negro lo más hondo y blanco lo que sube alrededor. `size_m`, `depth_m` y `rim_m` le dan la medida.

## Lo que conviene saber

- **Hasta cuatro capas** por suelo. La primera es la que hay donde ninguna imagen dice otra cosa.
- **La colisión sigue a `heights`**, no a los terrones ni a las huellas: son centímetros, y así la cámara no tiembla.
- **Charcos.** El agua aparece sola en lo bajo de una capa muy mojada. Para un charco en un lugar exacto, pasale a `set_shape` una cuarta imagen con la altura del agua, y `SoftGround3D.NO_WATER` donde no hay.
- **Reflejos.** `water_reflections` hace que los charcos reflejen lo que se ve alrededor. Lo que queda fuera de la imagen no está, ni lo transparente (humo, niebla, vidrio): ahí reflejan el cielo. A más de 40 m, y con una cámara ortogonal, reflejan solo el cielo. Anda junto con una `ReflectionProbe` y con SDFGI. Si ya usás los reflejos del `Environment` (`ssr_enabled`), dejalo apagado: sería pagar dos veces. `reflection_steps` (24) dice en cuántos pasos busca: con 10 cuesta menos, se pierden los troncos finos y lejanos y los bordes quedan con grano. Cambia en el momento: sirve para una opción gráfica.
- **`wetness` del nodo** moja o seca todo junto: sirve para la lluvia.
- **Las huellas aparecen de a poco**, por manchas de ruido, en `appear_s` segundos (0,5). Con 0 aparecen de golpe.
- **Las huellas quedan.** Se recuerdan las últimas `max_marks` (8192) y se dibujan las que están cerca. No se guardan en la partida.
- **El nodo se mueve, pero no se gira ni se escala.**
- **Con varios suelos en la escena**, elegí en `ground` cuál pisa cada `GroundSteps3D`. Vacío, usa el primero.
- **Una cámara por suelo**: el detalle sigue a la cámara activa.
- **Lluvia.** `rain` (de 0 a 1) hace anillos en los charcos de cerca. Se leen por lo que reflejan: con un cielo liso y sin luz directa casi no se notan. Las gotas que caen las pone el juego.
- **La ola solo se ve.** `show_wave` no mueve la colisión, ni las huellas, ni lo que está parado encima: a los personajes los sube el juego, si hace falta. Con TAA, FSR 2 o MetalFX puede quedar una estela suave donde pasa, porque Godot no sabe que ese suelo se movió.
- **Costo.** En una Apple M4, a 1600×900 y con cuatro capas, unos 3,3 ms de GPU más la sombra de la luz. Para bajarlo: menos `cells`, o apagar `fine_shadows` (0,8 ms) o `cast_shadows` (0,5 ms). `water_reflections` suma entre 1,4 y 1,6 ms, medido adentro de un juego con el bosque a los costados; los del `Environment`, en la misma escena, 5,3. Con agua en todo el suelo que se ve, 3,1 ms.

## API

| `SoftGround3D` | |
| --- | --- |
| `layers`, `wetness` | De qué está hecho |
| `set_shape(heights, cover, area, water)` | La forma |
| `set_shade(image)` | Cuánta luz tapa lo que hay encima (rojo, 0 a 1): la sombra de contacto |
| `shade_feet(places, radii)` | Lo mismo al pie de cada árbol, poste o roca |
| `press(mark, where, angle, strength, is_mirrored)` | Deja una marca |
| `show_wave(center, radius, height, width)` | Una ola que lo levanta al pasar. Se llama en cada cuadro mientras corre |
| `marks.count()`, `marks.clear()`, `marks.near(at)` | Las que hay |
| `height_at(where)`, `layers_at(where)` | Qué hay en un lugar |
| `SoftGround3D.of(node)` | El suelo de la escena |
| `finest_cell_m`, `cells`, `reach_m`, `detail_reach_m`, `fine_shadows`, `cast_shadows`, `water_reflections`, `reflection_steps`, `rain`, `appear_s`, `max_marks`, `collision_layer` | Detalle y costo |

| Lo demás | |
| --- | --- |
| `GroundSteps3D` | `mark`, `ground`, `stride_m`, `width_m`, `toes_out`, `weight`, `reach_down_m`, señal `stepped(where, is_left)` para el sonido |
| `GroundLayer` | Un material del suelo |
| `GroundMark` | Lo que deja algo al apoyar |

## Tests

```bash
godot --path <project> --script res://addons/ground_kit/tests/ground_test_runner.gd
```

Con `--headless` corren todos, pero los que miran lo que se dibuja no comprueban nada: necesitan una ventana.
