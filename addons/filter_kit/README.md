# <img src="icons/filter_kit.svg" width="32" height="32" alt=""> FilterKit

Estilos de pantalla para un juego 2D o 3D: la imagen terminada dibujada otra vez con una paleta (la de una consola de 8 bits, los cuatro verdes de una portátil, tinta negra sobre papel), píxeles grandes, tramado, un contorno, una corrección de color, una franja de desenfoque (una maqueta), resplandor, líneas de televisor de tubo, grano de película, una viñeta, lo que le hace a la imagen una cámara de verdad (lente, obturador, compresión), el aire que hierve alrededor de algo, la imagen entera a la deriva o vista doble, o un círculo por el que se mira. Un `ScreenFilter` lo dibuja en una sola pasada a pantalla completa debajo del HUD, en Compatibility (WebGL 2), Forward+ y Mobile, y en las vistas 2D y 3D del editor.

- **`ScreenFilter`** (Node): va en cualquier lugar de la escena. Dibuja su `style` en una capa de canvas propia (`layer`, −1 por defecto): encima de la imagen 3D y de las capas de canvas debajo de esa capa, debajo del resto (el HUD). `amount` lo mezcla con la imagen. `overrides` cambian un valor sobre todos los estilos: un juego de pixel art conserva sus propios píxeles con `pixel_size` 0.
- **`FilterStyle`** (Resource): cómo se ve. Cada etapa está apagada en 0 y entonces no cuesta nada. `styles/` trae 22.
- **`ScreenWarp3D`** (Node3D): algo alrededor de lo que la imagen se deforma. Va en el medio de la cosa; `radius` es su tamaño y `strength` cuánto.

Sin estilo, con `amount` 0 o con un estilo que no cambia nada, el filtro se oculta. Sin autoload, sin red, sin reglas.

## Qué hace Godot y qué agrega el kit

| | Godot 4.8 | FilterKit |
|---|---|---|
| Un shader que lee la pantalla | Un `ColorRect` con un shader `canvas_item` que lee `hint_screen_texture`: el shader lo escribís vos | El shader, cada etapa apagada en 0, y 22 estilos para arrancar |
| Paletas | — | Hasta 64 colores, elegidos como el ojo juzga los colores (OKLab), como una rampa de oscuro a claro, o en filas elegidas por zona de la pantalla; tramado ordenado entre los dos colores alrededor de cada píxel; leídas de un PNG de Lospec, un `.hex`, un `.txt` de paint.net o un `.gpl` con **Load palette** |
| Pixelado | Dibujar el juego en un SubViewport chico y agrandarlo (todo el juego, el HUD también, a ese tamaño) | Píxeles grandes de píxeles enteros de pantalla sobre la imagen terminada, medidos en píxeles a 1080 líneas; ninguno para un juego que tiene los suyos |
| Corrección de color | Los ajustes del `Environment` (brillo, contraste, saturación, una LUT) sobre la imagen 3D | Exposición, contraste, saturación, gamma, temperatura, tinte, virado partido, un solo color (con un tono que se salva), negros lavados, y una LUT después de todo eso; también sobre 2D |
| La lente y el sensor | — | Curva de gran angular sin esquinas negras, aberración que crece hacia los bordes, barrido y filas atrasadas al girar la cámara 3D, bloques y ruido en lo oscuro |
| El editor | Un shader que lee la pantalla se ve en la vista 2D; la vista 3D no dibuja capas de canvas | El estilo en la vista 2D y en las cuatro vistas 3D |
| HDR 2D | Forward+ y Mobile guardan el 2D en luz lineal entonces | El filtro la lee y la escribe como la muestra la pantalla, así un estilo se ve igual |

## Instalar

```bash
./install.sh --addon /path/to/godot-project filter_kit
```

Habilitá el plugin **FilterKit** para el botón **Load palette** y la manija de un `ScreenWarp3D` (las clases y la vista previa andan sin él).

## En 3 pasos

1. Agregá un `ScreenFilter` al nivel (o a una escena que siempre está) y arrastrá un estilo de `addons/filter_kit/styles/` a `style`. La vista 2D o 3D lo muestra.
2. Poné `layer`. En un juego 3D dejá −1: un HUD en la capa 0 o más arriba queda limpio. En un juego 2D el mundo se dibuja en la capa 0, así que el filtro va en la 1 y el HUD en la 2 o más arriba (el filtro avisa).
3. Desde el juego: `style` desde un menú de opciones (null: ninguno), `amount` para suavizarlo, y en un juego de pixel art `set_override(&"pixel_size", 0.0)` para que los estilos solo cambien los colores.

```
Level (Node3D)
├── WorldEnvironment
├── Player
│   └── Camera3D
├── ScreenFilter              # style = styles/nes.tres; layer −1
└── Hud (CanvasLayer)         # capa 1: nunca filtrado
```

```
Level (Node2D)
├── World …                   # capa 0
├── ScreenFilter              # style = styles/game_boy.tres; layer 1
└── Hud (CanvasLayer)         # capa 2: nunca filtrado
```

```gdscript
const LOOKS := {
	"off": null,
	"8-bit": preload("res://addons/filter_kit/styles/nes.tres"),
	"film": preload("res://addons/filter_kit/styles/film.tres"),
}


func _ready() -> void:
	%ScreenFilter.set_override(&"pixel_size", 0.0)   # un juego de pixel art: los colores, no más píxeles


func _on_look_picked(id: String) -> void:
	%ScreenFilter.style = LOOKS[id]
```

## Ejemplo mínimo

`examples/minimal/minimal.tscn` (la escena principal del lab, F5): una cámara da vueltas alrededor de una escena chica iluminada (una casa, árboles, un sendero, una lámpara). ← / → cambian el estilo, ↑ / ↓ su cantidad, P conserva los propios píxeles de la imagen en todos los estilos (un override), 0 no dibuja ninguno. La ayuda está en una capa de canvas encima del filtro y nunca se filtra.

## Aire caliente, un portal (`ScreenWarp3D`)

```
Fire (Node3D)
├── …                         # la cosa: su malla, su luz
└── ScreenWarp3D              # en el medio; radius, su tamaño

ScreenFilter                  # el del nivel: warp_bend 20, warp_smear 60, warp_fringe 0.3
```

1. Poné un `ScreenWarp3D` en el medio de la cosa y arrastrá su manija hasta el borde.
2. En el estilo del `ScreenFilter`, subí `warp_bend` y `warp_smear` (grupo **Warp**). Con uno de los 22 estilos, ponelos en `overrides`. Se ve en la vista 3D, quieto.
3. Desde el juego, un tween de `strength`: 0 cuando se apaga, 1 cuando arde.
4. Si se lee un círculo, subí `fray` en el nodo (0.5; 0.9 para algo lejano). Si además se va a ver de lejos, `warp_full` 60 en el estilo.

`examples/warp/warp.tscn`: una olla de brasas delante de unas columnas. 1 es aire caliente, 2 algo sobrenatural (los colores separados), Espacio lo apaga y lo prende, y 3 es un mareo.

## Un mareo, un sueño: la imagen entera (`adrift`, `echoes`)

1. En el estilo del `ScreenFilter`, subí `warp_bend` y `warp_smear` (grupo **Warp**). Con uno de los 22 estilos, ponelos en `overrides`. `echoes` no necesita nada del estilo.
2. En el `ScreenFilter`, probá `adrift` y `echoes` (grupo **Adrift**). Se ve en las vistas del editor, quieto.
3. Desde el juego, un tween de los dos, que siempre vuelva a 0:

```gdscript
func daze() -> void:
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_parallel()
	tween.tween_property(filter, "adrift", 2.0, 1.0)
	tween.tween_property(filter, "echoes", 0.75, 1.0)
	tween.chain().tween_property(filter, "adrift", 0.0, 3.0)
	tween.tween_property(filter, "echoes", 0.0, 3.0)
```

`examples/warp/warp.tscn`: la tecla 3.

## Mirar por un círculo: una mira, una linterna (`spot_`)

1. En el estilo del `ScreenFilter`, subí `spot_dim` y `spot_blur` (grupo **Spot**). Con uno de los 22 estilos, ponelos en `overrides`.
2. En el `ScreenFilter`, `spot_strength` prende el círculo, y `spot_center` y `spot_radius` dicen dónde está. Se ve en las vistas del editor.
3. Desde el juego, movelos en cada frame. Para seguir algo en 3D:

```gdscript
func _process(_delta: float) -> void:      # después de mover la cámara
	var at := target.global_position
	if camera.is_position_behind(at):
		filter.spot_strength = 0.0
		return
	var size := camera.get_viewport().get_visible_rect().size
	var middle := camera.unproject_position(at)
	var rim := camera.unproject_position(at + camera.global_basis.y * radius)   # en metros
	filter.spot_center = middle / size
	filter.spot_radius = middle.distance_to(rim) / size.y
	filter.spot_strength = 1.0
```

`examples/spot/spot.tscn`: una lente que sigue a un farol delante de unas columnas. 1 es una lente (oscura, sin foco y con el aire que hierve), 2 una mira (negra, de borde cortado); con Espacio apretado se carga: el círculo se cierra y el aire hierve más y llega más lejos.

## Cómo funciona

- **Una pasada.** La capa de canvas del filtro tiene un rectángulo sobre toda la pantalla con `shaders/screen_filter.gdshader`. Lee la pantalla como está dibujada hasta ahí (la imagen 3D y las capas de canvas debajo de `layer`) y la vuelve a escribir en el estilo; las capas de canvas encima se dibujan después, como son. La capa y su rectángulo son del nodo (hijos internos): no se agrega nada a la escena ni se guarda con ella.
- **Las etapas**, en este orden, cada una apagada en 0: curva del tubo → píxeles grandes (y bordes de color) → la lente y el obturador de la cámara, y la deformación → `pixel_smooth` → compresión → franja de desenfoque y resplandor → la imagen encimada (`echoes`) → contorno → corrección de color → LUT → paleta o niveles, con tramado → el color del contorno → líneas de barrido y las columnas del tubo, `crt_brightness` → grano → viñeta → `amount`. Las líneas del tubo, el grano y la viñeta vienen después de la paleta, así que oscurecen o mueven sus colores. El contorno compara la imagen misma, no el desenfoque ni el resplandor.
- **Los tamaños siguen la altura de la pantalla.** Van en píxeles a 1080 líneas: `pixel_size` 4 son 4 píxeles de pantalla a 1080 líneas, 2 a 540 y 8 a 2160. Un píxel grande y una línea del tubo se redondean a píxeles enteros de pantalla, así todos tienen el mismo tamaño; una línea del tubo mide por lo menos 2 (una prendida, una oscura). `crt_mask_size` va en píxeles de pantalla.
- **Paletas.** El estilo ordena sus colores una vez en la CPU y se los pasa al shader (hasta 64, `MAX_COLORS`). **NEAREST** toma el color más cercano al de cada píxel en OKLab, donde las distancias son las que ve el ojo. **BRIGHTNESS** toma la paleta como una rampa de oscuro a claro (ordenada por la luminosidad sRGB, 0.299 R + 0.587 G + 0.114 B): la luminosidad de la imagen se reparte sobre la de la rampa, cae entre dos de sus colores, y el tramado elige uno de los dos. **ZONES** toma la paleta en filas de `palette_row_size` colores, cada una una rampa: cada zona cuadrada de la pantalla (`palette_zone_size`) toma la fila cuyo color medio está más cerca del de la zona, y después sus píxeles recorren esa fila como en BRIGHTNESS. Una última fila incompleta queda afuera, y también las filas después de la 16 (`MAX_ROWS`); una paleta más corta que una fila no dibuja paleta, y el filtro avisa. Pasados los 64 colores, quedan los primeros 64.
- **Leer la imagen.** `palette_keep_light` acerca la luminosidad de cada color elegido a la de la imagen (OKLab): con una paleta corta, las formas siguen separadas en vez de volverse manchas planas. Entonces los colores ya no son solo los de la paleta. `levels` posteriza cuando no hay paleta: cada canal se queda con esa cantidad de valores, contando el negro y el blanco (2: cada canal apagado o lleno).
- **El tramado** es ordenado: una matriz de Bayer de 4 × 4 u 8 × 8, o ruido, una celda por píxel grande (pixelado) o por cuadrado de `dither_size`. `dither_strength` 1 lo reparte sobre todo el escalón entre dos colores; NEAREST mueve el color de cada píxel hasta un cuarto del rango (en 1) antes de elegir, así los colores vecinos se mezclan.
- **El editor.** En la vista 2D, la capa de canvas propia del filtro muestra el estilo, sobre el cuadro del juego (el tamaño de ventana de la configuración del proyecto), no sobre toda la vista. Las vistas 3D no dibujan capas de canvas, así que un filtro de la escena editada pone un rectángulo sobre cada una de las cuatro (un material cada uno, leído de su propia pantalla); dejan pasar el mouse y se van con el filtro, con su vista previa o con el estilo. Un filtro adentro de un SubViewport tapa ese viewport, no las vistas 3D. En el editor el grano queda quieto. `preview_in_editor` apaga las dos.
- **Overrides.** Si hay alguno, el filtro dibuja una copia de `style` con ellos puestos; el archivo del estilo no cambia. Un estilo nuevo los conserva. Las claves pueden ser `String` o `StringName`, desde código tipado o no. Un nombre que no es un valor de `FilterStyle`, o un valor de otro tipo, se deja afuera y se avisa.
- **Una pantalla lineal.** En Forward+ y Mobile con HDR 2D prendido, la pantalla guarda luz lineal: el filtro codifica lo que lee a los valores de la pantalla, trabaja ahí (`amount` también mezcla ahí, así la mitad se ve a mitad de camino), y decodifica lo que escribe. Compatibility guarda los valores de la pantalla también con HDR 2D. Sigue el HDR 2D aunque cambie mientras corre el juego.
- **Alfa.** Devuelve el alfa de la pantalla: en Compatibility un SubViewport transparente sigue transparente. Forward+ y Mobile leen el alfa de la pantalla como 1, así que ahí lo que tapa queda opaco.
- **Dos filtros** se encadenan: el de la capa más alta (en la misma capa, el que va después en el árbol) dibuja sobre el resultado del otro.
- **La lente.** `lens_curve` curva las líneas hacia los bordes. Las esquinas quedan en su lugar y el centro crece, así nunca hay esquinas negras; a cambio entra menos mundo y el centro pierde algo de nitidez (0.08 le deja el 78 % de sus píxeles; 0.25, el 52 %). `lens_fov(fov, aspect)` da el `fov` para la `Camera3D` con el que se sigue viendo lo mismo de arriba a abajo (62° pasan a unos 67° con 0.08). `lens_fringe` separa el rojo y el azul: nada en el centro, más cuanto más lejos. `lens_blur` ablanda la imagen hacia las esquinas y deja el centro exactamente igual, hasta donde dice `lens_sharp`. `lens_barrel` tapa las esquinas con el borde redondo y negro del tubo: es lo único de la lente que las oscurece del todo.
- **El obturador** sigue a la `Camera3D` del viewport del filtro, sin que el juego le avise nada: con `shutter_open` la imagen se barre por donde gira, y con `shutter_roll` cada fila se lee un poco después que la de arriba, así lo vertical se inclina al girar y tiembla con un golpe. Van en segundos reales: dan lo mismo a 30 que a 144 frames, y en cámara lenta. Sigue a la cámara como se dibuja, también con interpolación de física. Solo cuenta el giro, no caminar. Un giro de más de 45° en un frame es un corte y no barre nada; una cámara ortogonal, tampoco. En el editor y en la pausa queda quieto.
- **La deformación.** Cada `ScreenWarp3D` a la vista empuja la imagen por remolinos que fluyen hacia afuera (`warp_bend`), la barre en vetas curvas (`warp_smear`) y abre esas vetas como un prisma, rojo en una punta y azul en la otra (`warp_fringe`). Es más fuerte en el borde de la cosa, llega `warp_reach` radios más afuera, y adentro casi no toca (`warp_calm`), así lo que hay ahí se sigue leyendo. Con `fray`, el borde deja de ser un anillo: lo cruzan olas del tamaño de la cosa que lo muerden de un lado y dejan otro quieto, distintas en cada nodo, y en algunos lugares llega un poco más lejos que `warp_reach`. Con `warp_full`, el que en la pantalla se ve más chico que eso se deforma en proporción, hasta un octavo: sin él, algo a 15 metros tiene remolinos más grandes que la cosa. Varios juntos hacen un solo contorno: poné uno por parte de algo que no es redondo. Deforma todo lo que la cámara ve en ese lugar, también lo que está adelante. De los que llegan a la pantalla, ganan los 8 más grandes y fuertes. Lo ve toda cámara del mismo mundo 3D que tenga su filtro, y se dibuja donde la cosa está en ese frame. Cuando la cámara lo atraviesa, se apaga de a poco entre el borde y el centro. En las vistas 3D del editor se ve quieto.
- **La imagen entera.** `adrift` la deforma toda sin ningún `ScreenWarp3D`, con los mismos remolinos: 1 es lo que dice el grupo Warp del estilo, y con más empuja y barre esa cantidad de veces más lejos. Va en olas más anchas que las cosas de la imagen, así que nunca es pareja; donde también hay un `ScreenWarp3D`, gana el más fuerte de los dos. `echoes` suma la imagen otra vez, un poco más grande y corriéndose despacio, por partes que van y vienen: solo aclara, así que se nota más sobre lo oscuro. Sus colores se separan, y se ven también en blanco y negro. Los dos se mueven a `warp_speed`, en segundos reales también en cámara lenta (los `ScreenWarp3D` de ese filtro, mientras tanto, también), y respetan `spot_keep_center` mientras el círculo está prendido.
- **Un círculo por el que se mira.** `spot_strength` lo prende, y `spot_center` (0.5, 0.5 es el centro de la pantalla) y `spot_radius` (en altos de pantalla) lo ubican; para seguir algo del mundo, `camera.unproject_position()` dividido por el tamaño del viewport. `spot_stir` multiplica lo que hierve el aire afuera (con más de 1, también más rápido) y `spot_reach` dice hasta dónde llega: los dos son lo que se anima con una carga. Mientras hierve, el aire va en segundos reales, así que en cámara lenta no se congela; el de los `ScreenWarp3D` de ese filtro, tampoco (con el círculo apagado va con el tiempo del juego). Adentro del círculo la imagen queda como es (con `spot_warp`, el aire ya hierve un poco justo antes del borde). Con `spot_radius` 0 está cerrado: no queda nada claro. Si el estilo solo tiene el grupo Spot, el filtro no cuesta nada mientras el círculo está apagado.
- **La compresión** trabaja solo en lo oscuro: el detalle débil se pierde y quedan bloques de casi un tono, como en un video guardado.
- **Un tono que se salva.** Con `mono`, los colores cerca de `mono_keep_color` se quedan como son (`mono_keep`): sangre en una noche en blanco y negro. Se juzga el color de la imagen antes de los bordes de color, así la aberración no se salva por roja. El blanco y negro le saca el color a la imagen, no a la lente: los bordes de `lens_fringe` se siguen viendo.
- **Un color de cine.** Poné `luts/neutral.png` en una esquina de una captura del juego, cambiale los colores a la imagen entera en cualquier editor de fotos, recortá la tira y guardala como PNG: esa es la `lut_picture`. En Godot se importa como viene (sin compresión y sin mipmaps).
- **Trabajo en cada frame.** Solo mientras dibuja, el filtro revisa el HDR 2D, mira cuánto giró la cámara (con el obturador prendido) y cuenta los frames del grano (`grain_fps`; el grano se detiene mientras el juego está en pausa). `enabled` en false, `amount` en 0 o sin estilo lo esconden y cortan eso.

## Los números (el estilo)

| Grupo | Valor | Por defecto | Qué hace |
|---|---|---|---|
| | `title` | "" | El nombre que muestra un menú (sirve una clave de traducción) |
| | `amount` | 1 | Cuánto del estilo se dibuja sobre la imagen: 0 la imagen como es, 1 el estilo entero |
| Pixels | `pixel_size` | 0 | Tamaño de un píxel grande, en píxeles a 1080 líneas (4: 270 filas). 0: ninguno |
| | `pixel_smooth` | 0 | 0: cada píxel grande toma el color de su centro (nítido, titila cuando la imagen se mueve); 1: el promedio de cuatro muestras adentro |
| Lens | `lens_curve` | 0 | Cuánto curva la imagen una lente ancha (0.08 una cámara chica, 0.25 un ojo de pez), sin esquinas negras |
| | `lens_fringe` | 0 | Cuánto se separan el rojo y el azul en las esquinas, en píxeles a 1080 líneas; nada en el centro |
| | `lens_blur` | 0 | Cuánto se desenfocan las esquinas: el radio del disco en que se vuelve un punto, en píxeles a 1080 líneas (6 un teléfono, 16 una lente ancha barata) |
| | `lens_sharp` | 0.45 | Hasta dónde queda nítida la imagen con `lens_blur`: 0 solo el centro, 1 hasta las esquinas |
| | `lens_barrel` | 0 | Cuánto de las esquinas tapa el tubo de la lente, negro y redondo (0.4 una cámara de acción, 1 una mirilla) |
| Shutter | `shutter_open` | 0 | Segundos que el obturador queda abierto: cuánto se barre la imagen al girar (0.02 cine, 0.008 nítido) |
| | `shutter_roll` | 0 | Segundos que el sensor tarda en leer de arriba a abajo: cuánto se inclina lo vertical al girar (0.015 un teléfono) |
| Warp | `warp_bend` | 0 | Cuánto empuja la imagen el aire alrededor de un `ScreenWarp3D`, en píxeles a 1080 líneas |
| | `warp_smear`, `warp_fringe` | 0, 0 | El largo de las vetas en que se barre ahí (píxeles a 1080 líneas), y cuánto se abren en colores |
| | `warp_reach`, `warp_calm` | 1, 0.8 | Hasta dónde llega desde el borde, en radios, y cuánto se respeta lo de adentro |
| | `warp_full` | 0 | Qué radio tiene que tener un `ScreenWarp3D` en la pantalla (píxeles a 1080 líneas) para deformar como dice acá; más chico, por chico o por lejano, empuja y barre en proporción. 0: siempre igual |
| | `warp_size`, `warp_speed` | 160, 0.4 | El tamaño de un remolino (píxeles a 1080 líneas), y cuántos pasan por segundo |
| Spot | `spot_dim`, `spot_blur` | 0, 0 | Cuánto se oscurece la imagen afuera del círculo del `ScreenFilter`, y cuánto se desenfoca (el radio del disco, en píxeles a 1080 líneas) |
| | `spot_soft` | 0.5 | En cuánto llega a eso desde el borde, en radios: 0 es un corte |
| | `spot_warp` | 0 | Cuánto hierve el aire desde el borde hacia afuera, con el empuje, las vetas y los colores del grupo Warp (con `warp_bend` y `warp_smear` en 0, nada) |
| | `spot_keep_center`, `spot_keep_radius` | (0.5, 0.8), 0 | Otro lugar redondo que queda como es, también sin deformar: su centro en la pantalla y su radio, en altos de pantalla |
| Compression | `compression_strength`, `compression_size` | 0, 8 | Cuánto perdió en lo oscuro un video guardado, y el lado de un bloque en píxeles a 1080 líneas |
| Blur band | `blur_size` | 0 | Cuánto se desenfoca la imagen lejos de una franja nítida (una maqueta, tilt-shift), en píxeles a 1080 líneas |
| | `blur_center`, `blur_band`, `blur_falloff` | 0.55, 0.15, 0.3 | Dónde está la franja (0 arriba, 1 abajo), la mitad de su alto, y a qué distancia de ella el desenfoque es pleno (fracciones de la pantalla) |
| Bloom | `bloom_strength` | 0 | Cuánto brillan las partes claras sobre lo que tienen alrededor |
| | `bloom_threshold`, `bloom_size`, `bloom_tint` | 0.6, 16, blanco | Qué tan claro tiene que ser un píxel para brillar (0 a 1), hasta dónde llega el brillo (píxeles a 1080 líneas), su color |
| Outline | `outline_width` | 0 | Una línea donde la imagen cambia, en píxeles a 1080 líneas (al menos un píxel grande) |
| | `outline_threshold`, `outline_color_weight`, `outline_color` | 0.2, 0.5, casi negro | Qué tan grande tiene que ser un cambio para hacer una línea (menos: más líneas), cuánto cuenta un cambio de color además de la luminosidad, el color de la línea |
| Grade | `exposure`, `contrast`, `saturation`, `gamma` | 1, 1, 1, 1 | Multiplica la luz; contraste alrededor del gris medio; 0 gris, más de 1 colores más fuertes; tonos medios más claros con más de 1 |
| | `temperature`, `tint` | 0, 0 | −1 frío, 1 cálido; −1 verde, 1 magenta |
| | `split_strength`, `split_balance`, `shadow_tint`, `highlight_tint` | 0, 0.5, gris, gris | Virado partido: las sombras se inclinan a un color, las luces a otro (gris medio: ninguno) |
| | `mono`, `mono_tint` | 0, blanco | La imagen en un solo color (blanco: blanco y negro; ocre: sepia) |
| | `mono_keep`, `mono_keep_color`, `mono_keep_range` | 0, rojo, 45° | Con `mono`: cuánto se salvan los colores de ese tono, cuál es, y cuánto se puede alejar un color de él en la rueda de colores |
| | `fade`, `fade_color` | 0, gris cálido | Los negros suben hacia un color (película lavada) |
| LUT | `lut_picture`, `lut_strength` | ninguna, 1 | Un color de cine hecho afuera: una tira PNG de 1024 × 32 que dice en qué se convierte cada color, después de la corrección de arriba; y cuánto se nota |
| Palette | `palette_colors` | vacía | Los colores (hasta 64); vacía: sin paleta. **Load palette** los lee de un archivo |
| | `palette_mode` | NEAREST | NEAREST, BRIGHTNESS o ZONES (arriba) |
| | `palette_row_size`, `palette_zone_size` | 4, 48 | ZONES: colores por fila, y el lado de una zona en píxeles a 1080 líneas |
| | `palette_keep_light` | 0 | Cuánto de la luminosidad propia de la imagen conserva cada píxel (0 a 1) |
| | `levels` | 0 | Sin paleta: valores que se queda cada canal, contando el negro y el blanco (posterizar; 2: apagado o lleno). 0: nada |
| Dither | `dither_strength`, `dither_pattern`, `dither_size` | 0, Bayer 4, 1 | Cuánto se traman los escalones (0 bandas planas), el patrón, la celda sin pixelado (píxeles a 1080 líneas) |
| CRT | `crt_curve` | 0 | Cuánto se abomba el vidrio (0 a 0.3) |
| | `crt_scanlines`, `crt_line_size` | 0, 4.5 | Qué tan oscuro es el espacio entre líneas, y el alto de una línea sin pixelado, redondeado a píxeles enteros de pantalla y de por lo menos 2 (pixelado: una línea por fila de píxeles grandes) |
| | `crt_mask`, `crt_mask_size` | 0, 2 | Cuánto se ven las columnas roja, verde y azul del tubo, y el ancho de una columna en píxeles de pantalla |
| | `crt_fringe` | 0 | Cuánto se separan el rojo y el azul, en píxeles grandes (píxeles a 1080 líneas sin pixelado) |
| | `crt_brightness` | 1 | Multiplica la luz, para compensar lo que oscurecen las líneas |
| Grain | `grain_strength`, `grain_size`, `grain_fps` | 0, 2, 24 | Grano: cuánto, qué tan grande, grano nuevo por segundo (quieto en el editor) |
| | `grain_shadows` | 0 | Dónde se ve más: 0 en los tonos medios (película), 1 en lo oscuro (el sensor de una cámara de noche) |
| Vignette | `vignette_strength`, `vignette_radius` | 0, 0.4 | Qué tan oscuras quedan las esquinas, y desde dónde empieza a partir del centro |

## Los 22 estilos

| Archivo | Título | Qué es |
|---|---|---|
| `pixel_fine.tres`, `pixel_chunky.tres` | Fine pixels, Chunky pixels | Píxeles grandes (3 y 6), el segundo con 24 niveles |
| `nes.tres` | 8-bit (NES) | Los 55 colores de la NES (NEAREST), píxeles de 4.5, tramado leve |
| `game_boy.tres`, `game_boy_pocket.tres` | Game Boy, Game Boy Pocket | Cuatro verdes, o cuatro grises oliva, como una rampa (BRIGHTNESS), tramados |
| `game_boy_color.tres` | Game Boy Color | Filas de cuatro colores elegidas por zona (ZONES) |
| `pico_8.tres`, `sweetie_16.tres`, `endesga_32.tres` | PICO-8, Sweetie 16, Endesga 32 | Esas paletas (NEAREST), conservando algo de la luminosidad de la imagen |
| `one_bit_classic.tres`, `one_bit_ink.tres` | 1 bit, classic; 1 bit, ink | Dos colores como una rampa, tramados del todo; el segundo, tinta sobre papel con contorno |
| `warm.tres`, `cold.tres`, `teal_orange.tres` | Warm, Cold, Teal and orange | Correcciones de color |
| `sepia.tres`, `noir.tres` | Sepia, Noir | Un solo color, con viñeta |
| `film.tres` | Film | Grano, negros lavados, más cálido |
| `crt.tres` | Tube TV | Píxeles grandes, una pantalla curva, líneas de barrido, las columnas del tubo, bordes de color |
| `diorama.tres`, `diorama_polished.tres` | Diorama, Polished diorama | Una franja de desenfoque (una maqueta); el segundo con resplandor, corrección de color y grano |
| `bloom.tres` | Soft bloom | Resplandor solo |
| `ink.tres` | Inked | Un contorno sobre 10 niveles |

Los títulos están en inglés, como el resto del kit; un juego traducido los usa como claves de traducción.

## Cuánto cuesta cada etapa

Lecturas de pantalla por píxel, donde la etapa está prendida: la imagen y su celda 2, los bordes de color 2 (los del tubo y los de la lente son las mismas), el barrido del obturador 8 (solo mientras la cámara gira), los bordes borrosos de la lente 14 (solo donde desenfocan, y ahí incluyen las del obturador), las vetas de la deformación 18 (solo donde deforma, y ahí incluyen las del obturador, la lente y el círculo; con `adrift`, en toda la pantalla), la imagen encimada 3 (solo donde se ve), lo desenfocado afuera del círculo 14 (son las mismas que las de la lente), la compresión 4, `pixel_smooth` 4, la franja de desenfoque 12 (donde desenfoca), el resplandor 12, el contorno 4, ZONES 5. La LUT lee 2 veces su propia imagen. La paleta compara cada píxel con cada color (NEAREST, hasta 64) o recorre la rampa (BRIGHTNESS y ZONES), sin lecturas. La corrección de color, la curva de la lente, las filas atrasadas, el tramado, las líneas de pantalla, el grano y la viñeta son aritmética. Cada etapa apagada se saltea. El estilo más pesado, `diorama_polished` (franja de desenfoque y resplandor), lee la pantalla 26 veces por píxel; no está medido.

Medido en una M4, Forward+, 1600 × 900 (mediana de 40 frames, dos rondas iguales hasta 0,02 ms): la pasada con una sola etapa de aritmética **0,38 ms**, y encima de eso la curva de la lente 0,00, `lens_fringe` 0,08, la compresión 0,06, `mono` con un tono que se salva 0,02, el grano 0,01, el obturador 0,00 quieto y 0,10 girando. Todas juntas, 0,55 ms quieto y 0,65 girando. `lens_blur`, medido después adentro de un juego (14 px, `lens_sharp` 0.5): cerca de 0,4 ms, con mucho ruido en la medición; `lens_barrel` es aritmética. Una LUT, medida igual: cerca de 0,1 ms. La deformación, medida en un juego a 1920 × 1080 con ocho `ScreenWarp3D` en el centro de la pantalla: 0,5 ms mientras se ven, nada cuando no; `fray` y `warp_full` en los ocho, medidos en el ejemplo a 1600 × 900, hasta 0,3 ms más. El círculo, medido en un juego a 1920 × 1080 con la versión 0.6.0 (desenfoque 7, `spot_warp` 1, `spot_stir` 2): 0,5 ms mientras se ve, junto con la deformación de lo que tenía adentro. La imagen entera, medida en el ejemplo a 1600 × 900 en Forward+: `adrift` cerca de 1,5 ms, lo mismo con 1 que con 3 (vetas de 120), `echoes` solo 0,3, y los dos juntos 1,5; en un juego a 1920 × 1080, los dos juntos, alrededor de 1 ms. Es lo más caro del kit: para un momento, no para todo el juego en una máquina chica.

## API

### `ScreenFilter` (Node)

| | |
|---|---|
| `style: FilterStyle` | Cómo se ve (vacío: no se dibuja nada). Un valor cambiado en él llega al filtro enseguida |
| `enabled` | Apagado: no se dibuja nada, y `amount` se conserva (true) |
| `amount` | Multiplica el `amount` del estilo (1). Solo cambia ese número en el shader: se puede animar con un tween |
| `spot_strength`, `spot_center`, `spot_radius` | El círculo por el que se mira: cuánto se nota, de 0 a 1 (0), dónde está en la pantalla (0.5, 0.5) y su radio en altos de pantalla (0.3; 0 es cerrado). Cómo se ve lo de afuera es del estilo, grupo Spot |
| `spot_stir` | Cuánto hierve el aire afuera del círculo, por el `spot_warp` del estilo (1): con más de 1 empuja la imagen esa cantidad de veces más lejos y hierve más rápido |
| `spot_reach` | Hasta dónde hierve desde el borde, en radios del círculo (1; en 0, nada). Va en lenguas: algunas se quedan cortas y otras llegan casi al doble |
| `adrift` | Cuánto se deforma la imagen entera (0): 1 es lo que dice el grupo Warp del estilo, y con más empuja esa cantidad de veces más lejos. Se puede animar con un tween |
| `echoes` | Cuánto de la imagen se ve otra vez encima de sí misma, de 0 a 1 (0). Anda con cualquier estilo |
| `layer` | La capa de canvas donde dibuja (−1): tapa la imagen 3D y las capas de debajo |
| `overrides: Dictionary` | Valores sobre todos los estilos, por nombre (claves `String` o `StringName`). Asigná un diccionario nuevo: un valor cambiado adentro no se ve |
| `set_override(name, value)`, `clear_override(name)` | Un override, puesto o devuelto al estilo. Un nombre que no es un valor, o un valor del tipo equivocado, se avisa |
| `preview_in_editor` | Muestra el estilo en las vistas 2D y 3D del editor (true) |
| `drawn_style() -> FilterStyle` | Lo que dibuja: sin overrides, el estilo mismo (compartido: un cambio en él cambia todos los filtros que lo usan), o una copia con ellos |
| `material() -> ShaderMaterial` | El material del filtro, para leerlo. Lo que le escribas se pierde en el próximo cambio y nunca llega a las vistas 3D del editor |
| `picture_turn(before, after, delta, projection) -> Vector3` (static) | Cómo mueve la imagen una cámara que giró de una `Basis` a otra: lo que usa el obturador |
| `linear_screen(viewport) -> bool` (static) | Si el 2D de ese viewport está en luz lineal (HDR 2D en Forward+ o Mobile) |
| `SHADER` | `shaders/screen_filter.gdshader` |
| Avisos | Sin estilo; un override que no es un valor del estilo o tiene el tipo equivocado; una paleta ZONES más corta que una fila; una `lut_picture` que no es una tira tan ancha como su alto al cuadrado; el círculo prendido con un estilo que no cambia nada afuera; `adrift` prendido con un estilo que no deforma; nodos 2D en la capa 0 con `layer` 0 o menos |

### `ScreenWarp3D` (Node3D)

| | |
|---|---|
| `radius` | El tamaño de la cosa, en metros (0.5; la escala del nodo no lo cambia): la imagen se deforma desde ahí hacia afuera |
| `strength` | Cuánto (1): 1 es lo que dice el estilo, y con más empuja y barre esa cantidad de veces más lejos. En 0 no cuesta nada; se puede animar con un tween |
| `fray` | Cuán desparejo es su borde, de 0 a 1 (0): en 0 es un anillo, cerca de 1 se pierde en la imagen y no se lee un círculo. Cada nodo tiene sus propias olas |
| `seen_by(camera, reach = 1.0, frays = []) -> PackedVector4Array` (static) | Los que ve esa cámara, como los recibe el shader; `reach` es el `warp_reach` del estilo, y en `frays` (un `PackedVector2Array`) deja, en el mismo orden, el `fray` de cada uno y dónde están sus olas. `MOST` (8) es el máximo; `FRAY_REACH` (1.6), cuántas veces `reach` llega uno desparejo |
| Aviso | Los filtros de la escena no deforman: `warp_bend` y `warp_smear` en 0 (sin ningún filtro en la escena no dice nada) |

### `FilterStyle` (Resource)

Los valores de arriba; cada cambio emite `changed` (menos el de `title`, que no dibuja nada). `amount` queda entre 0 y 1. `draws(spot_on = true)` (false cuando `amount` es 0, todas las etapas están apagadas o una paleta ZONES es más corta que una fila; con `spot_on` false no cuenta el grupo Spot), `warps()` (si deforma alrededor de un `ScreenWarp3D`), `spots()` (si cambia algo afuera del círculo), `uniforms() -> Dictionary` (los uniforms del shader; los arrays son copias), `palette_order()` (los colores como los recibe el shader), `lens_fov(fov, aspect) -> float` (cuánto abrir la cámara para ver lo mismo a través de la lente), `lut_size() -> int` (los pasos de la LUT: 32 en una tira de 1024 × 32; 0 sin ella o con otra forma). Asigná a `palette_colors` un array nuevo: un color agregado en el lugar llega a los filtros en su próximo cambio. Static: `read_palette(path, limit = 64)` (una imagen, un `.hex`, un `.txt` de paint.net o un `.gpl`; vacía si no se puede leer), `palette_from_image(image, limit = 64)`, `palette_from_text(text)`, `palette_from_gpl(text)`, `to_oklab(color)`, `lightness(color)`. `PaletteMode` (`NEAREST`, `BRIGHTNESS`, `ZONES`), `DitherPattern` (`BAYER_4`, `BAYER_8`, `NOISE`), `MAX_COLORS` (64), `MAX_ROWS` (16).

### Shader

`shaders/screen_filter.gdshader` incluye `filter_color.gdshaderinc` (luminosidad, sRGB a lineal y de vuelta, OKLab, los patrones de tramado, un hash). Sus uniforms son los valores del estilo con los mismos nombres (menos `title`, `grain_fps` y `warp_speed`), más `amount`, `linear_screen`, `grain_frame`, `turn`, `warps`, `warp_frays`, `warp_count`, `warp_time`, `spot`, `spot_stir`, `spot_reach`, `adrift` y `echoes`, que escribe el filtro. No lee `TIME`: un filtro quieto no le cuesta nada al editor.

## Querés → escribís

| Querés | Escribís |
|---|---|
| Un look retro sobre un juego 3D | Un `ScreenFilter` con `styles/nes.tres` (u otro), `layer` −1 |
| Lo mismo en un juego 2D | `layer` 1, la capa de canvas del HUD en 2 o más |
| Un juego de pixel art con otros colores, sin más píxeles | `set_override(&"pixel_size", 0.0)` |
| Un estilo de paleta que tapa la imagen | Subí `palette_keep_light` (0.3 a 0.6), bajá `pixel_size`, o `amount` debajo de 1 |
| Un tramado más grueso en un juego de pixel art | `set_override(&"dither_size", 2.0)` (el tamaño de su propio píxel) |
| Una paleta de Lospec | Un `FilterStyle` nuevo, **Load palette** con el PNG (a cualquier escala), `.hex`, `.txt` de paint.net o `.gpl` |
| Los cuatro tonos de una portátil | `palette_mode` BRIGHTNESS, cuatro colores, `dither_strength` 0.6 |
| Un estilo por nivel o por clima | Un `.tres` cada uno (una copia de un estilo del kit), poné `style` al entrar |
| Estilos en un menú de opciones | Una lista de los estilos del juego; `style = elegido`; `title` para la etiqueta |
| Que un estilo aparezca de a poco | Un tween de `amount` de 0 a 1 |
| Esconderlo un rato (un modo foto) | `enabled = false` |
| El HUD nunca filtrado | Su capa de canvas encima de la `layer` del filtro |
| Un HUD filtrado también | La `layer` del filtro encima de la del HUD |
| Un televisor de tubo | `styles/crt.tres`; `crt_curve` 0 para una pantalla plana |
| Una maqueta | `styles/diorama.tres`; `blur_center` donde está la acción |
| El color de una película, o el que hizo alguien de color | Una LUT en `lut_picture`, hecha a partir de `luts/neutral.png`; `lut_strength` para suavizarla |
| Blanco y negro | `styles/noir.tres`, o `mono` 1 en cualquier estilo |
| Blanco y negro donde se ve la sangre | `mono` 1, `mono_keep` 1 y el tono en `mono_keep_color` |
| La cámara de un cuerpo o de un teléfono | `lens_curve` 0.08, `lens_fringe` 2.5, `lens_blur` 10, `lens_barrel` 0.3, `shutter_open` 0.012, `shutter_roll` 0.014, `compression_strength` 0.45, grano con `grain_shadows` 1 y una viñeta; `camera.fov = style.lens_fov(62.0, aspect)` |
| Aire caliente alrededor de un fuego | Un `ScreenWarp3D` en el fuego; en el estilo `warp_bend` 20, `warp_smear` 60, `warp_fringe` 0.3 (`examples/warp/heat.tres`) |
| Que no se lea un círculo alrededor de la cosa | `fray` 0.5 a 0.9 en su `ScreenWarp3D` |
| Que lo que se ve de lejos no parezca un disco | Lo mismo, y `warp_full` 60 en el estilo |
| Algo sobrenatural, con la imagen rota en colores | Lo mismo con `warp_smear` 120 y `warp_fringe` 1; un tween de `strength` cuando aparece |
| Un mareo, un sueño, un golpe, un lugar que cambia | `warp_bend` 30, `warp_smear` 120 y `warp_fringe` 1 en el estilo; un tween de `adrift` a 2 y de `echoes` a 0.75, y los dos de vuelta a 0 |
| Ver doble, sin que nada se deforme | Un tween de `echoes`, con cualquier estilo |
| Una mira que se carga, o una linterna que quema | `spot_dim` 0.5, `spot_blur` 7, `spot_soft` 1.3, `spot_warp` 1; en cada frame, `spot_center` sobre la cosa, y `spot_stir` y `spot_reach` con la carga (`examples/spot/lens.tres`) |
| Una mira de rifle, un catalejo | `spot_dim` 1 y `spot_soft` 0 (`examples/spot/scope.tres`); `spot_strength` 1 al apuntar y 0 al dejar |
| Que la imagen no se barra al girar (una opción para quien se marea) | `set_override(&"shutter_open", 0.0)`, y lo mismo con `shutter_roll` y `lens_curve`; y el juego no mueve `adrift` ni `echoes`, o los mueve menos |

## Consejos

- **Pixel art.** Un juego dibujado en pixel art ya tiene sus píxeles: pixelarlo otra vez encima corre sus bordes a una segunda grilla. Quedate con la paleta y el tramado, sacá los píxeles: `set_override(&"pixel_size", 0.0)`, y `dither_size` del tamaño del píxel propio del juego.
- **Una paleta corta tapa formas.** Dos formas de distinto color pero igual luminosidad se vuelven un solo color. `palette_keep_light` les devuelve la luminosidad, o una paleta con más escalones; NEAREST con muchos colores las separa mejor.
- **El lugar del HUD.** El filtro tapa lo que está debajo de su `layer`. Un Control colgado directo de una escena 3D está en la capa 0: encima del filtro en −1, nunca filtrado.
- **Un filtro por vista.** Tapa su viewport. Un SubViewport que se tiene que filtrar aparte lleva un filtro adentro. Dos filtros en una vista se encadenan (arriba).
- **Los píxeles grandes siguen la altura de la pantalla**: un estilo conserva su look cuando la ventana crece o se achica, redondeado a píxeles enteros de pantalla (en una ventana chica un píxel grande o una línea pueden correrse un píxel, y las líneas del tubo nunca miden menos de 2 píxeles). Para una cantidad fija de filas, poné `pixel_size` en 1080 / filas.
- **Un juego de pixel art con el modo de estiramiento `viewport`** dibuja en su propio tamaño y se escala después: el filtro trabaja en ese tamaño, así `dither_size` 1 y `pixel_size` 0 siguen los píxeles propios del juego. Con `canvas_items` trabaja en el tamaño de la ventana.
- **Un estilo cambiado en el juego** cambia todos los filtros que lo usan, y su archivo en el editor. Para retocar un filtro, usá `overrides`, o una copia del estilo (`style.duplicate()`).
- **La lente mueve la imagen, no el mundo.** El centro de la pantalla no se corre, así una mira anda igual; un cartel dibujado en el HUD con `unproject_position()` o un clic del mouse caen un poco corridos cerca de los bordes.
- **La lente estira el centro**: con el 3D ya dibujado a media resolución, un `lens_curve` alto se nota blando.
- **Un `ScreenWarp3D` detrás de una pared** también deforma la pared: el filtro lee solo la imagen. Si se nota, bajá su `strength` cuando el juego sepa que la cosa no se ve.
- **Un modo foto con el juego en pausa**: el filtro en pausa no sigue a la cámara, así que la deformación queda donde estaba en la pantalla. Poné su `process_mode` en Always.
- **Un servidor dedicado** no dibuja nada: no hay pantalla que leer.

## Créditos

Las paletas son de conocimiento común, guardadas solo como valores de color: la paleta de la NES es la aproximación de siempre de los emuladores; los cuatro tonos de la Game Boy y de la Pocket y las filas de la Game Boy Color son aproximaciones; los 16 colores de PICO-8 son los de PICO-8, de Lexaloffle; Sweetie 16 es de GrafxKid y Endesga 32 de ENDESGA (las dos de Lospec).

## Tests

```bash
godot --headless --path filterkit_lab --import
godot --headless --path filterkit_lab --script res://addons/filter_kit/tests/filter_test_runner.gd
```

`FILTERKIT TESTS PASS (n)`. Con ventana: `godot --path filterkit_lab res://checks/filter_check.tscn` revisa los píxeles en cada renderer (sumá `--rendering-method forward_plus` o `mobile`); `godot --editor --path filterkit_lab -- --filterkit-editor-check` lo revisa en el editor real; `godot --path filterkit_lab res://probe/sheet.tscn -- --out=<carpeta>` guarda una imagen por estilo.
